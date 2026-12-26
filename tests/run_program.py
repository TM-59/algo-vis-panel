"""Integration: start a built executable in a separate process and check its output and exit (CTest calls one at a time).

Usage: run_program.py sample <executable> | run_program.py panel <executable>
- sample: standard output is the single line "Hello, world!" and the exit code is 0.
- panel: inside a pseudo terminal (pty, TERM=xterm, 80x24) the ncurses panel draws "Hello, Panel!",
  and after one key is sent it exits with code 0 (the ncurses/panel library and terminal boundary). No network access.
"""

import fcntl
import os
import pty
import select
import signal
import struct
import subprocess
import sys
import termios
import time

TIMEOUT_SECONDS = 10
MESSAGE = b"Hello, Panel!"


def check_sample(program: str) -> None:
    run = subprocess.run([program], capture_output=True, text=True, timeout=TIMEOUT_SECONDS, check=False)
    if run.returncode != 0 or run.stdout != "Hello, world!\n":
        raise SystemExit(f"sample: exit {run.returncode}, stdout {run.stdout!r}")


def read_until(fd: int, needle: bytes | None, deadline: float) -> bytes:
    """Read the terminal until needle appears, the program closes it, or the deadline passes."""
    seen = b""
    while (needle is None or needle not in seen) and time.monotonic() < deadline:
        ready, _, _ = select.select([fd], [], [], 0.1)
        if ready:
            try:
                chunk = os.read(fd, 4096)
            except OSError:
                break
            if not chunk:
                break
            seen += chunk
    return seen


def stop(pid: int) -> None:
    os.kill(pid, signal.SIGKILL)
    os.waitpid(pid, 0)


def check_panel(program: str) -> None:
    pid, fd = pty.fork()
    if pid == 0:
        os.execve(program, [program], dict(os.environ, TERM="xterm"))
    fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 80, 0, 0))
    deadline = time.monotonic() + TIMEOUT_SECONDS
    screen = read_until(fd, MESSAGE, deadline)
    if MESSAGE not in screen:
        stop(pid)
        raise SystemExit(f"panel: message not drawn ({len(screen)} bytes)")
    os.write(fd, b"q")
    read_until(fd, None, deadline)
    while time.monotonic() < deadline:
        done, status = os.waitpid(pid, os.WNOHANG)
        if done:
            code = os.waitstatus_to_exitcode(status)
            if code != 0:
                raise SystemExit(f"panel: exit {code}")
            return
        time.sleep(0.05)
    stop(pid)
    raise SystemExit("panel: did not exit after a key")


def main() -> None:
    if len(sys.argv) != 3 or sys.argv[1] not in {"sample", "panel"}:
        raise SystemExit("usage: run_program.py sample|panel <program>")
    {"sample": check_sample, "panel": check_panel}[sys.argv[1]](sys.argv[2])


if __name__ == "__main__":
    main()
