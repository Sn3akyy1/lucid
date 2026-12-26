#!/usr/bin/env python3
"""Own one replay recorder and stop it when the shell closes its input pipe."""
import argparse
import json
import os
from pathlib import Path
import selectors
import shutil
import signal
import subprocess
import sys
import time


def command(args, binary):
    if not 30 <= args.seconds <= 120 or args.fps not in (30, 60):
        raise ValueError("Invalid replay length or frame rate")
    if not args.output or args.output.startswith("-"):
        raise ValueError("Select a display")
    argv = [binary, "-w", args.output, "-c", "mp4", "-r", str(args.seconds),
            "-f", str(args.fps), "-o", str(Path(args.folder).expanduser()),
            "-sc", str(Path(__file__).resolve())]
    if args.audio:
        argv += ["-a", "default_output"]
    return argv


def emit(**data):
    print(json.dumps(data), flush=True)


def saved(file, kind):
    if kind != "replay" or not Path(file).is_file():
        return
    lang = (os.environ.get("LC_ALL") or os.environ.get("LC_MESSAGES") or os.environ.get("LANG", "en"))[:2]
    title = {"tr": "Tekrar kaydedildi", "de": "Replay gespeichert", "es": "Repetición guardada", "ru": "Повтор сохранён"}.get(lang, "Replay saved")
    try:
        subprocess.run(["notify-send", "--app-name=Lucid", "--icon=media-record", "--", title, Path(file).name], timeout=4, check=False)
    except (OSError, subprocess.SubprocessError):
        pass


def run(args):
    binary = shutil.which("gpu-screen-recorder")
    if binary is None:
        raise RuntimeError("gpu-screen-recorder is not installed")
    argv = command(args, binary)
    Path(args.folder).expanduser().mkdir(parents=True, exist_ok=True)
    child = subprocess.Popen(argv, stdout=subprocess.DEVNULL, stderr=sys.stderr, start_new_session=True)
    stop = False

    def stopping(_signum, _frame):
        nonlocal stop
        stop = True

    signal.signal(signal.SIGTERM, stopping)
    signal.signal(signal.SIGINT, stopping)
    selector = selectors.DefaultSelector()
    selector.register(sys.stdin, selectors.EVENT_READ)
    try:
        emit(state="starting")
        started = time.monotonic()
        announced = False
        while not stop:
            code = child.poll()
            if code is not None:
                raise RuntimeError("Replay recorder exited with code " + str(code))
            if not announced and time.monotonic() - started >= 1:
                emit(state="recording")
                announced = True
            for key, _ in selector.select(timeout=0.2):
                line = key.fileobj.readline()
                if not line or line.strip() == "stop":
                    stop = True
                elif line.strip() == "save" and announced:
                    child.send_signal(signal.SIGUSR1)
        child.send_signal(signal.SIGINT)
        child.wait(timeout=15)
    finally:
        selector.close()
        if child.poll() is None:
            child.terminate()
            try:
                child.wait(timeout=3)
            except subprocess.TimeoutExpired:
                child.kill()
                child.wait()
        emit(state="idle")


def main():
    # gpu-screen-recorder's save callback passes exactly: path, recording type.
    if len(sys.argv) == 3 and sys.argv[2] in ("regular", "replay", "screenshot"):
        saved(sys.argv[1], sys.argv[2])
        return
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", required=True)
    parser.add_argument("--folder", required=True)
    parser.add_argument("--seconds", type=int, default=60)
    parser.add_argument("--fps", type=int, default=30)
    parser.add_argument("--audio", action="store_true")
    run(parser.parse_args())


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        emit(state="error", error=str(error))
        sys.exit(1)
