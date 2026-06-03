from __future__ import annotations

import argparse
import sys
import time

import buddy_marker_client as buddy


def stream_reply(task: str, fail: bool = False) -> int:
    buddy.start(f"AI task started: {task}")
    print(f"Task: {task}")
    print()

    thinking_steps = [
        "Reading the request",
        "Planning the answer",
        "Checking the final shape",
    ]
    for index, step in enumerate(thinking_steps, start=1):
        print(f"[thinking {index}/{len(thinking_steps)}] {step}")
        buddy.touch(step)
        time.sleep(1)

    if fail:
        raise RuntimeError("Simulated AI workflow failure")

    buddy.speaking("AI is streaming output")
    print()
    print("Answer:")

    chunks = [
        "I received your task.",
        "The desktop buddy is now driven by text markers.",
        "A real Claude/Codex/OpenAI bridge can replace this demo body later.",
        "The ESP32 still only receives safe MQTT state updates.",
    ]
    for chunk in chunks:
        print(f"- {chunk}")
        time.sleep(1)

    buddy.success("AI task completed")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Local simulated AI workflow for ESP32 Desktop Buddy.")
    parser.add_argument("task", nargs="*", help="Task text")
    parser.add_argument("--fail", action="store_true", help="Simulate an error path")
    args = parser.parse_args()

    task = " ".join(args.task).strip() or "demo task"

    try:
        return stream_reply(task, fail=args.fail)
    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        buddy.error(f"AI task failed: {exc}")
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
