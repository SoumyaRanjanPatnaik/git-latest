# tests/main/wiring/stalled.py
# SPDX-License-Identifier: GPL-3.0-only
# Copyright 2026 Canonical Ltd.
#
# Accept an SSH-agent connection and never answer. The shipped probe must give
# up on its own within a few seconds and report the agent as unreachable.

import socket
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

probe = Path(sys.argv[1]).resolve()

with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp) / "stalled"
    listener = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    listener.bind(str(path))
    listener.listen()
    done = threading.Event()

    def serve():
        conn, _ = listener.accept()
        try:
            done.wait(15)
        finally:
            conn.close()

    thread = threading.Thread(target=serve, daemon=True)
    thread.start()

    started = time.monotonic()
    result = subprocess.run([str(probe), str(path)], capture_output=True, timeout=10)
    elapsed = time.monotonic() - started

    done.set()
    thread.join(2)
    listener.close()

    assert result.returncode == 2, (result.returncode, result.stderr)
    assert elapsed < 5, f"probe blocked for {elapsed:.1f}s"
