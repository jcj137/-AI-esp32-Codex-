from __future__ import annotations

import argparse
import json
import os
import queue
import shutil
import subprocess
import sys
import tempfile
import threading
import time
from dataclasses import dataclass
from typing import Iterable

import buddy_marker_client as buddy


@dataclass
class AdapterResult:
    ok: bool
    output: str


ROOT = os.path.dirname(os.path.abspath(__file__))
LAST_RESULT_FILE = os.path.join(ROOT, "desktop_ai_last_result.json")

DEFAULT_PROVIDER_COMMANDS = {
    "claude": "claude -p {prompt}",
    "codex": "codex exec --ask-for-approval never --sandbox read-only {prompt}",
    "openai": "",
}


def simulated_provider(prompt: str) -> Iterable[str]:
    yield "Simulated provider received the prompt."
    time.sleep(0.7)
    yield f"Prompt: {prompt}"
    time.sleep(0.7)
    yield "Replace this provider with Claude, Codex, OpenAI, or a local model later."
    time.sleep(0.7)
    yield "Keep API keys on the computer side only."


def command_provider(command: str, timeout_seconds: int = 120) -> Iterable[str]:
    process = subprocess.Popen(
        command,
        shell=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        encoding="utf-8",
        errors="replace",
    )

    assert process.stdout is not None
    output_queue: queue.Queue[str | None] = queue.Queue()

    def read_output() -> None:
        try:
            for line in process.stdout:
                output_queue.put(line.rstrip())
        finally:
            output_queue.put(None)

    reader = threading.Thread(target=read_output, daemon=True)
    reader.start()

    deadline = time.monotonic() + timeout_seconds if timeout_seconds > 0 else None
    reader_done = False
    while not reader_done:
        if deadline is not None and time.monotonic() > deadline:
            process.kill()
            raise TimeoutError(f"Command provider timed out after {timeout_seconds}s")

        try:
            line = output_queue.get(timeout=0.2)
        except queue.Empty:
            if process.poll() is not None and not reader.is_alive():
                break
            continue

        if line is None:
            reader_done = True
            continue

        yield line

    exit_code = process.wait()
    if exit_code != 0:
        raise RuntimeError(f"Command provider failed with exit code {exit_code}")


def quote_for_windows_shell(value: str) -> str:
    return subprocess.list2cmdline([value])


def get_provider_command_template(provider: str, provider_run: str = "") -> str:
    env_name = f"BUDDY_{provider.upper()}_RUN"
    template = provider_run or os.environ.get(env_name, "") or DEFAULT_PROVIDER_COMMANDS.get(provider, "")
    if not template:
        raise ValueError(
            f"No command template configured for provider '{provider}'. "
            f"Use --provider-run or set {env_name} on the computer side."
        )
    return template


def build_provider_command(provider: str, prompt: str, provider_run: str = "") -> tuple[str, str]:
    template = get_provider_command_template(provider, provider_run)
    prompt_file = tempfile.NamedTemporaryFile(
        mode="w",
        encoding="utf-8",
        suffix=f".{provider}.prompt.txt",
        delete=False,
    )
    try:
        prompt_file.write(prompt)
        prompt_file.close()
        prompt_quoted = quote_for_windows_shell(prompt)
        prompt_file_quoted = quote_for_windows_shell(prompt_file.name)

        if "{prompt" not in template:
            template = f"{template} {{prompt}}"

        command = template.format(
            prompt=prompt_quoted,
            prompt_quoted=prompt_quoted,
            prompt_text=prompt,
            prompt_file=prompt_file_quoted,
            prompt_file_path=prompt_file.name,
        )
        return command, prompt_file.name
    except Exception:
        try:
            os.remove(prompt_file.name)
        except OSError:
            pass
        raise


def configured_cli_provider(
    provider: str,
    prompt: str,
    provider_run: str = "",
    timeout_seconds: int = 120,
) -> Iterable[str]:
    command, prompt_file = build_provider_command(provider, prompt, provider_run)
    try:
        yield from command_provider(command, timeout_seconds=timeout_seconds)
    finally:
        try:
            os.remove(prompt_file)
        except OSError:
            pass


def print_provider_status() -> None:
    print("Provider status")
    print("simulated: ready")
    print("command:   ready when --run is provided")
    for provider, template in DEFAULT_PROVIDER_COMMANDS.items():
        env_name = f"BUDDY_{provider.upper()}_RUN"
        configured = os.environ.get(env_name, "") or template
        executable = configured.strip().split()[0].strip('"') if configured else ""
        found = bool(executable and shutil.which(executable))
        status = "ready" if found else "needs command"
        print(f"{provider:<9} {status}  env={env_name}  template={configured or '(not set)'}")


def write_last_result(
    provider: str,
    prompt: str,
    ok: bool,
    output: str,
    started_at: str,
    ended_at: str,
    elapsed_seconds: float,
    timeout_seconds: int,
) -> None:
    result = {
        "provider": provider,
        "ok": ok,
        "started_at": started_at,
        "ended_at": ended_at,
        "elapsed_seconds": elapsed_seconds,
        "timeout_seconds": timeout_seconds,
        "prompt": prompt,
        "output": output,
    }
    temp_file = f"{LAST_RESULT_FILE}.{os.getpid()}.tmp"
    with open(temp_file, "w", encoding="utf-8") as handle:
        json.dump(result, handle, ensure_ascii=False, indent=2)
    os.replace(temp_file, LAST_RESULT_FILE)


def preview_provider_command(provider: str, prompt: str, command: str = "", provider_run: str = "") -> None:
    if provider == "simulated":
        print("simulated provider has no external command")
        return

    if provider == "command":
        if not command:
            raise ValueError("--run is required when --provider command")
        print(command)
        return

    command_text, prompt_file = build_provider_command(provider, prompt, provider_run)
    try:
        print(command_text)
    finally:
        try:
            os.remove(prompt_file)
        except OSError:
            pass


def run_adapter(
    provider: str,
    prompt: str,
    command: str = "",
    provider_run: str = "",
    timeout_seconds: int = 120,
    dry_run: bool = False,
) -> AdapterResult:
    def mark(name: str, note: str = "") -> None:
        if dry_run:
            print(f"[dry-run marker] {name}: {note}")
            return
        buddy.send_marker(name, note)

    started_at = time.strftime("%Y-%m-%dT%H:%M:%S")
    started_monotonic = time.monotonic()
    mark("start", f"{provider} task started")
    print(f"Provider: {provider}")
    print(f"Prompt: {prompt}")
    print()

    try:
        mark("touch", "preparing provider request")
        time.sleep(0.5)

        if provider == "simulated":
            stream = simulated_provider(prompt)
        elif provider == "command":
            if not command:
                raise ValueError("--run is required when --provider command")
            stream = command_provider(command, timeout_seconds=timeout_seconds)
        elif provider in {"claude", "codex", "openai"}:
            stream = configured_cli_provider(
                provider,
                prompt,
                provider_run,
                timeout_seconds=timeout_seconds,
            )
        else:
            raise ValueError(f"Unknown provider: {provider}")

        mark("speaking", f"{provider} output started")
        output_lines: list[str] = []
        last_touch = time.monotonic()
        for chunk in stream:
            if not chunk:
                continue
            output_lines.append(chunk)
            print(chunk)
            if time.monotonic() - last_touch >= 30:
                mark("touch", f"{provider} still working")
                last_touch = time.monotonic()

        output = "\n".join(output_lines)
        mark("success", f"{provider} task completed")
        ended_at = time.strftime("%Y-%m-%dT%H:%M:%S")
        write_last_result(
            provider=provider,
            prompt=prompt,
            ok=True,
            output=output,
            started_at=started_at,
            ended_at=ended_at,
            elapsed_seconds=round(time.monotonic() - started_monotonic, 2),
            timeout_seconds=timeout_seconds,
        )
        return AdapterResult(ok=True, output=output)
    except Exception as exc:
        output = str(exc)
        mark("error", f"{provider} task failed: {exc}")
        print(f"ERROR: {exc}", file=sys.stderr)
        ended_at = time.strftime("%Y-%m-%dT%H:%M:%S")
        write_last_result(
            provider=provider,
            prompt=prompt,
            ok=False,
            output=output,
            started_at=started_at,
            ended_at=ended_at,
            elapsed_seconds=round(time.monotonic() - started_monotonic, 2),
            timeout_seconds=timeout_seconds,
        )
        return AdapterResult(ok=False, output=output)


def main() -> int:
    parser = argparse.ArgumentParser(description="Desktop-side AI adapter template for ESP32 Desktop Buddy.")
    parser.add_argument("prompt", nargs="*", help="Prompt or task text")
    parser.add_argument(
        "--provider",
        choices=["simulated", "command", "claude", "codex", "openai"],
        default="simulated",
        help="Provider placeholder to run",
    )
    parser.add_argument(
        "--run",
        "--command",
        dest="command",
        default="",
        help="Command to run when provider=command",
    )
    parser.add_argument("--dry-run", action="store_true", help="Print markers without writing them")
    parser.add_argument(
        "--provider-run",
        default="",
        help="Command template for claude/codex/openai providers. Supports {prompt} and {prompt_file}.",
    )
    parser.add_argument("--list-providers", action="store_true", help="Show provider command readiness and exit")
    parser.add_argument("--preview-command", action="store_true", help="Print the external command and exit")
    parser.add_argument(
        "--timeout-seconds",
        type=int,
        default=120,
        help="Maximum time allowed for command/AI providers. Use 0 to disable timeout.",
    )
    args = parser.parse_args()

    if args.list_providers:
        print_provider_status()
        return 0

    prompt = " ".join(args.prompt).strip() or "demo task"
    if args.preview_command:
        preview_provider_command(
            provider=args.provider,
            prompt=prompt,
            command=args.command,
            provider_run=args.provider_run,
        )
        return 0

    result = run_adapter(
        provider=args.provider,
        prompt=prompt,
        command=args.command,
        provider_run=args.provider_run,
        timeout_seconds=args.timeout_seconds,
        dry_run=args.dry_run,
    )
    return 0 if result.ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
