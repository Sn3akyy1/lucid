//@ pragma Env QSG_DISTANCEFIELD_ANTIALIASING=gray
// qt's default subpixel text splits into colour fringes on translucent surfaces.
// print, lucid's printers app: its own quickshell instance beside the shell,
// started by lucidprint/print
import QtQuick
import Quickshell
import qs.lucidprint

ShellRoot {
    // an app keeps its window: saving anything in the tree would otherwise
    // reload it and close the window. PRINT_DEV=1 for working on it
    settings.watchFiles: Quickshell.env("PRINT_DEV") === "1"

    PrintApp {
    }

}
