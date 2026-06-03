from __future__ import annotations

import argparse
from datetime import datetime
from pathlib import Path


ROOT = Path(__file__).resolve().parent
MARKER_FILE = ROOT / "buddy_agent_log.txt"

VALID_MARKERS = {
    "start",
    "thinking",
    "touch",
    "heartbeat",
    "speaking",
    "output",
    "success",
    "done",
    "error",
    "fail",
    "idle",
}


def send_marker(marker: str, note: str = "") -> Path:
    marker = marker.strip().lower()
    if marker.startswith("[buddy:") and marker.endswith("]"):
        marker = marker[7:-1].strip().lower()
    elif marker.startswith("buddy:"):
        marker = marker[6:].strip().lower()

    if marker not in VALID_MARKERS:
        valid = ", ".join(sorted(VALID_MARKERS))
        raise ValueError(f"Unsupported marker '{marker}'. Valid markers: {valid}")

    MARKER_FILE.parent.mkdir(parents=True, exist_ok=True)
    line = f"[buddy:{marker}]"
    if note:
        line += f" {note}"

    with MARKER_FILE.open("a", encoding="utf-8") as file:
        file.write(line + "\n")

    return MARKER_FILE


def start(note: str = "") -> Path:
    return send_marker("start", note)


def touch(note: str = "") -> Path:
    return send_marker("touch", note)


def speaking(note: str = "") -> Path:
    return send_marker("speaking", note)


def success(note: str = "") -> Path:
    return send_marker("success", note)


def error(note: str = "") -> Path:
    return send_marker("error", note)


def idle(note: str = "") -> Path:
    return send_marker("idle", note)


def main() -> int:
    parser = argparse.ArgumentParser(description="Append a Buddy text marker.")
    parser.add_argument("marker", help="start/thinking/touch/speaking/success/error/idle")
    parser.add_argument("note", nargs="*", help="Optional note")
    args = parser.parse_args()

    note = " ".join(args.note).strip()
    path = send_marker(args.marker, note)
    print(f"{datetime.now().isoformat(timespec='seconds')} wrote {args.marker} to {path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
