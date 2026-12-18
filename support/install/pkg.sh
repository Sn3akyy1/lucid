#!/usr/bin/env bash
# the package layer install.sh is orchestrated around: distro detection,
# the shared package tables, and wanted-package resolution. the distro
# lives in distros/<distro>.sh — a new one is a file there plus a line in
# the detection below. a backend provides the pkg_* lookups and installs
# (pkg_candidates, pkg_install, steam_drivers, pkg_classify,
# pkg_install_absent, ...) plus PKG_SESSION_EXTRA, ABSENT_NOTE and
# PKG_HINT. sourced by install.sh, which owns say/warn/ask/die and
# everything after this

# the lists below are arch names; each backend maps them to its own
# package names, and whatever no archive carries is named, never guessed at
DISTRO=""
if [[ -f /etc/arch-release ]] || { [[ ! -f /etc/debian_version ]] && command -v pacman &>/dev/null; }; then
    DISTRO=pacman
elif [[ -f /etc/debian_version ]] || command -v apt-get &>/dev/null; then
    DISTRO=apt
fi

[[ -n $DISTRO ]] || die "this installer supports Arch Linux and Debian-based distros (apt). see the README for a manual install."
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/distros/$DISTRO.sh"

# fail here, not mid-install, when a backend misses part of the interface —
# some hooks only run behind flags like --look or --apps
for fn in pkg_candidates pkg_installed pkg_has_candidate pkg_install \
          pkg_fully_installed pkg_db_check pkg_preflight pkg_gui_packages \
          pkg_plugin_build_deps pkg_dock_skip pkg_spicetify_needed \
          pkg_classify pkg_install_absent steam_drivers; do
    declare -F "$fn" &>/dev/null || die "distros/$DISTRO.sh does not provide $fn"
done
for var in PKG_SESSION_EXTRA ABSENT_NOTE PKG_HINT; do
    declare -p "$var" &>/dev/null || die "distros/$DISTRO.sh does not set $var"
done
unset fn var

# a package already covered by an equivalent one the user chose themselves.
# without this a re-run keeps trying to install vscodium-bin over vscodium
declare -A PKG_ALTS=(
    [vscodium-bin]="vscodium vscodium-git visual-studio-code-bin code codium"
    [zen-browser-bin]="zen-browser zen-browser-avx2-bin"
    [vesktop]="vesktop-bin discord"
    [spotify]="spotify-launcher"
    [ttf-jetbrains-mono-nerd]="nerd-fonts ttf-jetbrains-mono"
    [adw-gtk-theme]="adw-gtk3 adw-gtk3-git"
    [qt6ct]="qt6ct-kde"
    [xdg-desktop-portal-gtk]="xdg-desktop-portal-gnome xdg-desktop-portal-kde"
    [kimageformats]="qt6-avif-image-plugin"
    [spicetify-cli]="spicetify-cli-git spicetify"
)

# required — the shell will not start or will visibly break without these.
# qt6-webengine is here for the qt pdf module it carries: lumen's preview pane
# imports it, and a window with an import it can't resolve doesn't load at all,
# which would take SUPER+E and every app's file dialog with it
PKG_REQUIRED=(hyprland quickshell qt6-5compat qt6-declarative qt6-multimedia qt6-webengine)
# each of these backs one feature; missing ones degrade that feature only
PKG_FEATURES=(
    matugen jq imagemagick
    # importing a colour scheme from a git url clones it (add-theme.py)
    git
    networkmanager qrencode bluez bluez-utils bluez-obex
    kdeconnect sshfs python-gobject
    libpulse wireplumber brightnessctl upower hypridle hyprsunset
    grim wf-recorder ffmpeg wl-clipboard wtype cliphist
    tesseract tesseract-data-eng hyprpicker
    python-pillow python-numpy python-fonttools
    cava songrec curl libnotify awww fastfetch
    python-pywal noto-fonts-emoji
    # subscribed calendars: the repeats and time zones inside .ics files
    python-dateutil
    # the shell is the session's own polkit agent; polkitd and its setuid
    # helper are the backend it drives
    xdg-utils zenity polkit
    # the accounts page reads and writes users through this, and asks the
    # shell's polkit dialog whenever a change needs an administrator
    accountsservice
    # the environment page writes the desktop's appearance through these, and
    # the file chooser kde connect sends files with comes from the gtk portal.
    # librsvg renders a cursor theme again when its shadow is turned off, and
    # draws lucid's own pointer (bibata modern in the palette) through python-cairo
    gsettings-desktop-schemas qt6ct xdg-desktop-portal-gtk librsvg python-cairo
    # sharing the screen (browsers, Discord, OBS) goes through Hyprland's own portal
    xdg-desktop-portal-hyprland
    # the launcher's $ mode runs a command in the user's terminal through this
    xdg-terminal-exec
    # the camera on/off toast hears /dev/video* opened and closed through this
    inotify-tools
    # the Sound page's Left/Right test: pw-play, and the voice that names each side
    pipewire-audio sound-theme-freedesktop
    # the Storage page: a drive's health, and mounting or ejecting one
    smartmontools udisks2
    # the desktop icons: video and music thumbnails, and the drives and trash they show
    ffmpegthumbnailer gvfs
    # lumen's network drives past sftp and ftp, which gvfs reaches alone: windows
    # shares and most nas drives, nfs, webdav and the computers nearby (through
    # avahi), and windows computers nearby
    gvfs-smb gvfs-nfs gvfs-dnssd gvfs-wsdd
    # pictures: qt draws webp, tiff, tga and icns through its image plugins and
    # avif through kde's, in lens, the photo widget and the what's new sheet.
    # jpegtran and exiv2 let lens turn a jpeg without encoding it again
    qt6-imageformats kimageformats libjpeg-turbo exiv2
)
# invoked by the shipped Hyprland binds and the Lucid look. without these the
# config installs fine but its keys do nothing and the prompt renders as boxes.
# the file manager is not among them: SUPER+E opens lumen, which is part of the
# shell (lucidlumen/), and lumen is every app's file dialog too
PKG_HYPR=(
    kitty playerctl gnome-calculator
    starship fish ttf-jetbrains-mono-nerd adw-gtk-theme papirus-icon-theme
)
# the dock's default pins. these are the apps Lucid ships pinned, so the dock
# is not a row of blank letter tiles on a fresh install. --no-apps skips them.
# order matches the dock; steam is filtered out below unless multilib is on
PKG_DOCK=(
    zen-browser-bin vscodium-bin vesktop
    spotify proton-vpn-gtk-app steam
)

# true when the package, or anything standing in for it, is installed
have_pkg() {
    local p
    for p in "$1" ${PKG_ALTS[$1]:-}; do
        pkg_fully_installed "$p" && return 0
    done
    return 1
}

# resolves and installs every wanted package for the enabled features;
# sets DEPS_OK for the caller's final warning
pkg_install_wanted() {
    local WITH_HYPR=$1 WITH_LOOK=$2 WITH_APPS=$3
    local -a WANTED missing repo_pkgs dock_missing STEAM_DRIVERS
    local p m spotify_wanted=0
    missing=(); DEPS_OK=1

    pkg_db_check

    WANTED=("${PKG_REQUIRED[@]}" "${PKG_FEATURES[@]}")
    [[ $WITH_HYPR -eq 1 || $WITH_LOOK -eq 1 ]] && WANTED+=("${PKG_HYPR[@]}" "${PKG_SESSION_EXTRA[@]}")

    if [[ $WITH_APPS -eq 1 ]]; then
        for p in "${PKG_DOCK[@]}"; do
            pkg_dock_skip "$p" && continue
            WANTED+=("$p")
        done
    fi

    # lucid's spotify theme is a spicetify one, and the look puts it on: with
    # spotify coming or already here, spicetify comes with it. one installed by its
    # own script (into ~/.spicetify) counts
    [[ " ${WANTED[*]} " == *" spotify "* ]] && spotify_wanted=1
    if [[ $WITH_LOOK -eq 1 ]] && ! command -v spicetify &>/dev/null && [[ ! -x "$HOME/.spicetify/spicetify" ]] \
        && pkg_spicetify_needed "$spotify_wanted"; then
        WANTED+=(spicetify-cli)
    fi

    # named in the same transaction as steam, so the package manager never has to
    # pick. a re-run adds what an earlier install left out (its only 32-bit driver)
    if [[ " ${WANTED[*]} " == *" steam "* ]] && pkg_has_candidate steam; then
        read -ra STEAM_DRIVERS <<< "$(steam_drivers)"
        WANTED+=("${STEAM_DRIVERS[@]}")
    fi

    for p in "${WANTED[@]}"; do
        have_pkg "$p" || missing+=("$p")
    done

    if [[ ${#missing[@]} -eq 0 ]]; then
        say "  everything is already installed"; return 0
    elif [[ $SKIP_DEPS -eq 1 ]]; then
        DEPS_OK=0
        say "  ${ylw}missing (--skip-deps, not installing):${r}"
        printf '    %s\n' "${missing[@]}"; return 0
    fi

    # split by what the configured repos actually carry, so one unresolvable
    # name can never take the whole batch down with it
    pkg_classify
    repo_pkgs=("${REPO_PKGS[@]}")

    (( ${#repo_pkgs[@]} )) && say "  from the repos: ${repo_pkgs[*]}"
    (( ${#ABSENT[@]} )) && say "  $ABSENT_NOTE ${ABSENT[*]}"

    # the dock apps are the bulk of the download and the part people are most
    # likely to want out of, so name them rather than burying them in the list
    dock_missing=()
    for p in "${PKG_DOCK[@]}"; do
        for m in "${missing[@]}"; do [[ "$m" == "$p" ]] && dock_missing+=("$p") && break; done
    done
    if (( ${#dock_missing[@]} )); then
        say "  ${dim}of those, the dock's default apps: ${dock_missing[*]}${r}"
        say "  ${dim}(several GB$PKG_HINT) — pass --no-apps to skip them)${r}"
    fi

    if ! ask "  install these now?"; then
        DEPS_OK=0
        warn "skipping. features backed by the missing packages will not work."
        return 0
    fi
    if (( ${#repo_pkgs[@]} )); then
        if pkg_install "${repo_pkgs[@]}"; then
            say "  repo packages installed"
        else
            DEPS_OK=0
            warn "some packages failed to install — continuing anyway"
        fi
    fi
    (( ${#ABSENT[@]} )) && pkg_install_absent "${ABSENT[@]}"
}
