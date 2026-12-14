#!/usr/bin/env python3
"""Dependency-free Linux monitor. One JSON snapshot per line; no shell commands."""
import argparse
import json
import os
from pathlib import Path
import pwd
import re
import signal
import socket
import subprocess
import sys
import time

PROC = Path("/proc")


def process_stat(text):
    # comm may contain spaces and parentheses. Fields after its final ')' are fixed.
    left, right = text.index("("), text.rindex(")")
    fields = text[right + 2:].split()
    return dict(pid=int(text[:left]), name=text[left + 1:right], state=fields[0],
                ticks=int(fields[11]) + int(fields[12]), start=fields[19],
                rss=max(0, int(fields[21])), threads=int(fields[17]),
                parent=int(fields[1]), priority=int(fields[15]), nice=int(fields[16]),
                virtual=int(fields[20]))


def read_text(path, default=""):
    try:
        return Path(path).read_text(errors="replace").strip()
    except OSError:
        return default


def read_int(path):
    try:
        return int(read_text(path))
    except ValueError:
        return None


def rate(current, previous, elapsed):
    return max(0, (current - previous) / elapsed) if elapsed > 0 else 0


def volumes():
    result, seen = [], set()
    # Local block-backed mounts only: avoid blocking statvfs on offline network mounts.
    for line in read_text(PROC / "self/mountinfo").splitlines():
        left, right = line.split(" - ", 1)
        fields, fs = left.split(), right.split()
        path = re.sub(r"\\([0-7]{3})", lambda m: chr(int(m[1], 8)), fields[4])
        if path != "/" and (not fs[1].startswith("/dev/") or fields[2] in seen):
            continue
        seen.add(fields[2])
        try:
            usage = os.statvfs(path)
            result.append(dict(path=path, device=fs[1], filesystem=fs[0],
                               total=usage.f_blocks * usage.f_frsize,
                               used=(usage.f_blocks - usage.f_bfree) * usage.f_frsize,
                               free=usage.f_bavail * usage.f_frsize))
        except OSError:
            pass
    return result


def gpu_info():
    result = []
    for card in sorted(Path("/sys/class/drm").glob("card[0-9]*")):
        if "-" in card.name:
            continue
        device = card / "device"
        driver = (device / "driver").resolve().name if (device / "driver").exists() else ""
        gpu = dict(name=card.name, driver=driver, usage=read_int(device / "gpu_busy_percent"),
                   memoryUsed=read_int(device / "mem_info_vram_used"),
                   memoryTotal=read_int(device / "mem_info_vram_total"), temperature=None)
        for hw in (device / "hwmon").glob("hwmon*"):
            temp = read_int(hw / "temp1_input")
            if temp is not None:
                gpu["temperature"] = temp / 1000
        result.append(gpu)
    if any(g["driver"] == "nvidia" for g in result):
        try:
            run = subprocess.run(["nvidia-smi", "--query-gpu=name,utilization.gpu,memory.used,memory.total,temperature.gpu",
                                  "--format=csv,noheader,nounits"], capture_output=True, text=True, timeout=0.8)
            nvidia = [g for g in result if g["driver"] == "nvidia"]
            for gpu, line in zip(nvidia, run.stdout.splitlines()):
                name, usage, used, total, temp = [v.strip() for v in line.split(",")]
                gpu.update(name=name, usage=float(usage), memoryUsed=int(used) * 1048576,
                           memoryTotal=int(total) * 1048576, temperature=float(temp))
        except (OSError, ValueError, subprocess.TimeoutExpired):
            pass
    return result


def cpu_times(line):
    # guest and guest_nice are already included in user and nice.
    values = list(map(int, line.split()[1:9]))
    return sum(values), values[3] + values[4]


def cpu_percent(before, after):
    total, idle = after[0] - before[0], after[1] - before[1]
    return max(0.0, min(100.0, 100 * (1 - idle / total))) if total > 0 else 0.0


def core_frequencies(text):
    result = {}
    for block in text.split("\n\n"):
        processor = re.search(r"^processor\s*:\s*(\d+)\s*$", block, re.M)
        mhz = re.search(r"^cpu MHz\s*:\s*([\d.]+)\s*$", block, re.M)
        if processor and mhz:
            result["cpu" + processor[1]] = float(mhz[1])
    return result


class Collector:
    def __init__(self):
        self.previous_cpu = {}
        self.previous_processes = {}
        self.previous_net = {}
        self.previous_disks = {}
        self.previous_io = {}
        self.previous_at = None
        self.users = {}
        self.hz = os.sysconf("SC_CLK_TCK")
        self.page = os.sysconf("SC_PAGE_SIZE")
        cpuinfo = read_text(PROC / "cpuinfo")
        model = re.search(r"^model name\s*:\s*(.*)$", cpuinfo, re.M)
        os_info = {}
        for line in read_text('/etc/os-release').splitlines():
            if '=' in line:
                k, v = line.split('=', 1)
                os_info[k] = v.strip('"')
        self.info = dict(cpuModel=model[1] if model else "", hostname=socket.gethostname(),
                         kernel=os.uname().release, architecture=os.uname().machine,
                         os=os_info.get('PRETTY_NAME', 'Linux'))

    def sample(self):
        now = time.monotonic()
        elapsed = now - self.previous_at if self.previous_at is not None else 0
        cpus = {}
        frequencies_by_core = core_frequencies(read_text(PROC / "cpuinfo"))
        frequencies = list(frequencies_by_core.values())
        uptime = float((PROC / "uptime").read_text().split()[0])
        for line in (PROC / "stat").read_text().splitlines():
            if line.startswith("cpu"):
                cpus[line.split()[0]] = cpu_times(line)
        usage = {key: cpu_percent(self.previous_cpu.get(key, val), val)
                 for key, val in cpus.items()}
        memory = {}
        for line in (PROC / "meminfo").read_text().splitlines():
            key, val = line.split(":", 1)
            memory[key] = int(val.split()[0]) * 1024
        interfaces, net = [], {}
        for line in (PROC / "net/dev").read_text().splitlines()[2:]:
            name, data = line.split(":", 1)
            name, fields = name.strip(), data.split()
            if name == "lo":
                continue
            counters = int(fields[0]), int(fields[8])
            old = self.previous_net.get(name, counters)
            down, up = [max(0, (new - prev) / elapsed) if elapsed else 0
                        for new, prev in zip(counters, old)]
            interfaces.append(dict(name=name, down=down, up=up, received=counters[0], sent=counters[1],
                                   state=read_text('/sys/class/net/' + name + '/operstate'),
                                   address=read_text('/sys/class/net/' + name + '/address'),
                                   errors=int(fields[2]) + int(fields[10]),
                                   dropped=int(fields[3]) + int(fields[11])))
            net[name] = counters
        processes, previous, previous_io = [], {}, {}
        for directory in PROC.iterdir():
            if not directory.name.isdecimal():
                continue
            try:
                p = process_stat((directory / "stat").read_text())
                uid = directory.stat().st_uid
                if uid not in self.users:
                    try:
                        self.users[uid] = pwd.getpwuid(uid).pw_name
                    except KeyError:
                        self.users[uid] = str(uid)
                key = (p["pid"], p["start"])
                old = self.previous_processes.get(key, p["ticks"])
                p["cpu"] = max(0, (p["ticks"] - old) * 100 / self.hz / elapsed) if elapsed else 0
                p["memory"] = p.pop("rss") * self.page
                p["uid"], p["user"] = uid, self.users[uid]
                p["elapsed"] = max(0, uptime - int(p["start"]) / self.hz)
                p["cpuTime"] = p["ticks"] / self.hz
                p["readRate"], p["writeRate"] = -1, -1
                io = {}
                for line in read_text(directory / "io").splitlines():
                    k, val = line.split(":", 1)
                    io[k] = int(val)
                if io:
                    counters = io.get("read_bytes", 0), io.get("write_bytes", 0)
                    old_io = self.previous_io.get(key, counters)
                    p["readRate"], p["writeRate"] = [rate(v, old, elapsed) for v, old in zip(counters, old_io)]
                    previous_io[key] = counters
                p["command"] = ""
                try:
                    p["command"] = (directory / "cmdline").read_bytes().replace(b"\0", b" ").decode("utf-8", "replace").strip()
                except OSError:
                    pass
                p["command"] = p["command"] or "[" + p["name"] + "]"
                previous[key] = p.pop("ticks")
                processes.append(p)
            except (OSError, ValueError, IndexError):
                # Exiting processes, hidepid and permissions are normal.
                continue
        disk = os.statvfs("/")
        disks, previous_disks = [], {}
        for line in read_text(PROC / "diskstats").splitlines():
            fields = line.split()
            name = fields[2]
            if not (Path('/sys/block') / name).exists() or name.startswith(('loop', 'ram', 'zram')):
                continue
            counters = int(fields[5]) * 512, int(fields[9]) * 512, int(fields[12])
            old = self.previous_disks.get(name, counters)
            read, write, busy = [rate(v, prev, elapsed) for v, prev in zip(counters, old)]
            disks.append(dict(name=name, read=read, write=write, busy=min(100, busy / 10),
                              model=read_text('/sys/block/' + name + '/device/model')))
            previous_disks[name] = counters
        temperatures = []
        for hw in Path("/sys/class/hwmon").glob("hwmon*"):
            try:
                if (hw / "name").read_text().strip() in ("coretemp", "k10temp", "zenpower", "cpu_thermal"):
                    temperatures.append(int((hw / "temp1_input").read_text()) / 1000)
            except (OSError, ValueError):
                pass
        self.previous_cpu, self.previous_processes = cpus, previous
        self.previous_net, self.previous_at = net, now
        self.previous_disks, self.previous_io = previous_disks, previous_io
        return dict(cpu=usage.get("cpu", 0), cores=[usage[k] for k in cpus if k != "cpu"],
                    frequencies=frequencies, coreFrequencies=frequencies_by_core, info=self.info, gpus=gpu_info(),
                    coreIds=[k for k in cpus if k != "cpu"],
                    memoryTotal=memory["MemTotal"],
                    memoryUsed=memory["MemTotal"] - memory.get("MemAvailable", memory.get("MemFree", 0)),
                    swapTotal=memory.get("SwapTotal", 0),
                    swapUsed=memory.get("SwapTotal", 0) - memory.get("SwapFree", 0),
                    diskTotal=disk.f_blocks * disk.f_frsize,
                    diskUsed=(disk.f_blocks - disk.f_bfree) * disk.f_frsize,
                    diskFree=disk.f_bavail * disk.f_frsize, disks=disks, volumes=volumes(),
                    memoryAvailable=memory.get("MemAvailable", 0), memoryFree=memory.get("MemFree", 0),
                    memoryCached=memory.get("Cached", 0), memoryBuffers=memory.get("Buffers", 0),
                    memorySlab=memory.get("Slab", 0), memoryShared=memory.get("Shmem", 0),
                    down=sum(n["down"] for n in interfaces), up=sum(n["up"] for n in interfaces),
                    interfaces=interfaces, temperature=max(temperatures, default=None),
                    uptime=uptime, loads=os.getloadavg(),
                    load=os.getloadavg()[0], uid=os.getuid(), processes=processes)


def process_details(pid, start):
    directory = PROC / str(pid)
    before = process_stat((directory / "stat").read_text())
    if before["start"] != str(start):
        raise ValueError("Process changed. Refresh and select it again.")
    result = dict(pid=pid, start=start, exe=None, cwd=None, files=None, cgroup=read_text(directory / "cgroup"))
    for name in ("exe", "cwd"):
        try:
            result[name] = os.readlink(directory / name)
        except OSError:
            pass
    try:
        result["files"] = len(list((directory / "fd").iterdir()))
    except OSError:
        pass
    after = process_stat((directory / "stat").read_text())
    if after["start"] != str(start):
        raise ValueError("Process changed. Refresh and select it again.")
    return result


def end_process(pid, start, force=False):
    if pid <= 1 or pid == os.getpid():
        raise ValueError("This system process cannot be terminated.")
    # Bind the signal to this exact process, even if the PID is reused afterwards.
    fd = os.pidfd_open(pid)
    try:
        directory = PROC / str(pid)
        current = process_stat((directory / "stat").read_text())
        if current["start"] != str(start):
            raise ValueError("Process changed. Refresh and select it again.")
        if directory.stat().st_uid != os.getuid():
            raise PermissionError("You can only terminate your own processes.")
        signal.pidfd_send_signal(fd, signal.SIGKILL if force else signal.SIGTERM)
    finally:
        os.close(fd)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--interval", type=float, default=2)
    parser.add_argument("--once", action="store_true")
    parser.add_argument("--signal", nargs=3, metavar=("PID", "START", "MODE"))
    parser.add_argument("--details", nargs=2, metavar=("PID", "START"))
    args = parser.parse_args()
    if args.details:
        try:
            print(json.dumps(dict(ok=True, **process_details(int(args.details[0]), args.details[1]))))
        except (OSError, ValueError) as exc:
            print(json.dumps(dict(ok=False, error=str(exc), code=getattr(exc, 'errno', None))))
        return
    if args.signal:
        try:
            pid, start, mode = args.signal
            if mode not in ("term", "kill"):
                raise ValueError("Invalid signal.")
            end_process(int(pid), start, mode == "kill")
            print(json.dumps(dict(ok=True)))
        except (OSError, ValueError) as exc:
            print(json.dumps(dict(ok=False, error=str(exc), code=getattr(exc, 'errno', None))))
        return
    if not 0.5 <= args.interval <= 30:
        parser.error("interval must be between 0.5 and 30 seconds")
    collector = Collector()
    while True:
        started = time.monotonic()
        print(json.dumps(collector.sample(), ensure_ascii=True, separators=(",", ":")), flush=True)
        if args.once:
            return
        time.sleep(max(0, args.interval - (time.monotonic() - started)))


if __name__ == "__main__":
    try:
        main()
    except (BrokenPipeError, KeyboardInterrupt):
        pass
