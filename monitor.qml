//@ pragma Env QSG_DISTANCEFIELD_ANTIALIASING=gray
import Quickshell
import qs.lucidmonitor

ShellRoot {
    settings.watchFiles: Quickshell.env("MONITOR_DEV") === "1"
    MonitorApp {}
}
