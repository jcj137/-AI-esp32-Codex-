from __future__ import annotations

import time

import buddy_marker_client as buddy


def main() -> int:
    buddy.start("Python demo started")
    try:
        for step in range(1, 4):
            time.sleep(1)
            buddy.touch(f"Python demo step {step}/3")

        buddy.speaking("Python demo is preparing output")
        time.sleep(1)

        print("Hello from a Python tool connected to ESP32 Desktop Buddy.")
        buddy.success("Python demo finished")
        return 0
    except Exception as exc:
        buddy.error(f"Python demo failed: {exc}")
        raise


if __name__ == "__main__":
    raise SystemExit(main())
