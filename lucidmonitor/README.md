# Lucid System Monitor

A separate Quickshell application using Lucid's theme and UI components.
Supports Lucid 1.21.1 and later. Requires Python 3; NVIDIA metrics optionally use
an existing `nvidia-smi` installation. No additional Python packages are needed.

Launch `lucidmonitor/monitor`, or find **System Monitor** in the app launcher.
Its name and interface follow Lucid's language preference; automatic selection
uses `LC_ALL`, `LC_MESSAGES`, then `LANG`. English, Turkish, German, Spanish and
Russian are supported, with locale-aware numbers. Language changes take effect
without reopening the application.

The interface uses a compact navigation rail, large Material 3 Expressive cards,
shared shape/progress components and the installed wallpaper palette.

## Pages

- **Overview:** large resource cards, per-core utilization/frequency/history, most active processes, OS, CPU model, hostname,
  kernel and uptime. Resource cards open their detail pages.
- **Processes:** search name, PID, user or command; filter your own processes;
  sort by process name, PID, user, CPU, memory, disk read/write rate or state.
  Select a process to inspect its parent PID, threads, state, elapsed/CPU time,
  priority, RSS/virtual memory, open file count, command, executable, working
  directory and control group. Command/path text can be selected and copied.
- **Processor:** overall and individual logical core graphs, average clock,
  temperature, 1/5/15-minute load, architecture and thread count.
- **Memory:** utilization, available/free memory, cache, buffers, shared memory,
  kernel slab and swap history.
- **Disks:** local mounted filesystems and available space; per-device read/write
  graphs and busy percentage. The aggregate excludes device-mapper/md layers
  to avoid counting physical I/O twice. Filesystems sharing a device are listed
  once, so Btrfs subvolumes do not duplicate free space.
- **Network:** total and per-interface download/upload graphs, accumulated
  traffic since boot, link state, MAC, errors and dropped packets.
- **Graphics:** driver, GPU utilization, video memory and temperature where the
  driver exposes them. Missing driver counters are marked unavailable.

Refresh every 1, 2 or 5 seconds, pause measurement, or refresh manually. Graphs
retain 60 samples. Changing the interval clears history. Resuming starts a new
rate baseline, so CPU and I/O rates need a second sample.

Process CPU uses one logical core as 100% and can exceed 100%. The overview CPU
is normalized to the whole machine. Shared pages can appear in multiple RSS
values. Memory categories overlap. Virtual network interfaces can count the
same traffic more than once. Loopback is excluded. `/proc` permissions can hide
processes, command lines, I/O and process details; unavailable values show `—`.

End process sends SIGTERM; force quit sends SIGKILL. Both require confirmation
and only your own processes can be signalled. A pidfd plus start-time check
prevents signalling another process after PID reuse. No privilege escalation is
used. Closing the window stops the collector and exits this app.

## Install without upgrading Lucid

From the checkout:

```sh
python3 lucidmonitor/install-addon.py
```

This copies only `monitor.qml` and `lucidmonitor/`, merges missing translation
keys, and registers the desktop entry. Existing files are backed up under
`~/.local/state/lucid/monitor-backups/`. The running Lucid version, preferences,
key bindings and theme configuration are kept. `--target PATH` chooses another
existing installation. Open the application after installing:

```sh
~/.config/quickshell/lucidmonitor/monitor
```

The regular Lucid installer registers the application too.

## Controls and validation

Ctrl+F searches; Ctrl+1…7 switches pages; Ctrl+Q / Ctrl+W closes; Escape dismisses
the confirmation. Double-clicking a process toggles its details.
`monitor --quit` exits, `monitor --foreground` prints runtime logs, and
`monitor --install` only registers the desktop entry for the current copy.

```sh
python3 -m unittest discover -s support/tests -p test_monitor.py
python3 support/i18n-check.py --lang tr --strict lucidmonitor
```
