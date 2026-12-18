#!/usr/bin/env bash
# the apt backend for install.sh's package layer — debian name mapping,
# dpkg/apt lookups and installs, and the pipx/source fallbacks for tools
# no archive carries. sourced by pkg.sh when DISTRO=apt

# arch name -> the deb name(s) doing its job; names left out are tried
# as-is, which is also how pipx-, cargo- and hand-installed tools are seen
declare -A APT_NAMES=(
    # the shell and its windowing pieces
    [hyprland]=hyprland
    [quickshell]=quickshell
    # qt6-declarative is one package on arch and a pile of qml6-module-*
    # packages on debian; qt6-webengine's pdf module is qml6-module-qtquick-pdf
    [qt6-5compat]="libqt6core5compat6 qml6-module-qt5compat-graphicaleffects"
    [qt6-declarative]="libqt6qml6 qml6-module-qtquick qml6-module-qtquick-controls qml6-module-qtquick-layouts qml6-module-qtquick-effects qml6-module-qtquick-shapes qml6-module-qtquick-window qml6-module-qtquick-dialogs qml6-module-qt-labs-folderlistmodel"
    [qt6-multimedia]="libqt6multimedia6 qml6-module-qtmultimedia"
    [qt6-webengine]="qml6-module-qtquick-pdf libqt6pdf6"
    [qt6-imageformats]=qt6-image-formats-plugins
    # features
    [matugen]=matugen
    [jq]=jq
    [imagemagick]=imagemagick
    [git]=git
    [networkmanager]=network-manager
    [qrencode]=qrencode
    [bluez]=bluez
    [bluez-utils]=bluez
    [bluez-obex]=bluez-obexd
    [kdeconnect]=kdeconnect
    [sshfs]=sshfs
    [python-gobject]=python3-gi
    [libpulse]=libpulse0
    [wireplumber]=wireplumber
    [brightnessctl]=brightnessctl
    [upower]=upower
    [hypridle]=hypridle
    [hyprsunset]=hyprsunset
    [grim]=grim
    [wf-recorder]=wf-recorder
    [ffmpeg]=ffmpeg
    [wl-clipboard]=wl-clipboard
    [wtype]=wtype
    [cliphist]=cliphist
    [tesseract]=tesseract-ocr
    [tesseract-data-eng]=tesseract-ocr-eng
    [hyprpicker]=hyprpicker
    [python-pillow]=python3-pil
    [python-numpy]=python3-numpy
    [python-fonttools]=python3-fonttools
    [cava]=cava
    [curl]=curl
    [libnotify]=libnotify-bin
    [fastfetch]=fastfetch
    # pipx installs it as pywal; naming the binary here lets a re-run see it
    [python-pywal]=pywal
    [noto-fonts-emoji]=fonts-noto-color-emoji
    [python-dateutil]=python3-dateutil
    [xdg-utils]=xdg-utils
    [zenity]=zenity
    [polkit]="polkitd pkexec"
    [accountsservice]=accountsservice
    [gsettings-desktop-schemas]=gsettings-desktop-schemas
    [qt6ct]=qt6ct
    [xdg-desktop-portal-gtk]=xdg-desktop-portal-gtk
    [librsvg]=librsvg2-bin
    [python-cairo]=python3-cairo
    [xdg-desktop-portal-hyprland]=xdg-desktop-portal-hyprland
    [xdg-terminal-exec]=xdg-terminal-exec
    [inotify-tools]=inotify-tools
    [pipewire-audio]=pipewire-audio
    [sound-theme-freedesktop]=sound-theme-freedesktop
    [smartmontools]=smartmontools
    [udisks2]=udisks2
    [ffmpegthumbnailer]=ffmpegthumbnailer
    [gvfs]=gvfs
    # debian keeps all of gvfs's backends in the one package, wsdd included
    [gvfs-smb]=gvfs-backends
    [gvfs-nfs]=gvfs-backends
    [gvfs-dnssd]=gvfs-backends
    [gvfs-wsdd]=gvfs-backends
    [kimageformats]=kimageformat6-plugins
    # an alternative name PKG_ALTS checks, mapped the same way
    [qt6-avif-image-plugin]=qt-avif-image-plugin
    [libjpeg-turbo]=libjpeg-turbo-progs
    [exiv2]=exiv2
    # the hyprland binds and the look
    [kitty]=kitty
    [playerctl]=playerctl
    [gnome-calculator]=gnome-calculator
    [starship]=starship
    [fish]=fish
    # fonts-nerd-symbols is debian's fontconfig fallback carrying the nerd
    # glyphs the upstream jetbrains font lacks
    [ttf-jetbrains-mono-nerd]="fonts-jetbrains-mono fonts-nerd-symbols"
    # kali packages the adwaita-style gtk themes itself; elsewhere this stays
    # absent and is reported, which is the honest answer there too
    [adw-gtk-theme]=adw-gtk3-kali
    [papirus-icon-theme]=papirus-icon-theme
    # dock defaults no debian archive carries — left unmapped so they are
    # tried as-is; spotify maps to itself so a hand-installed official .deb
    # still counts via dpkg/command -v
    [spotify]=spotify
    [proton-vpn-gtk-app]=proton-vpn-gtk-app
    [sddm]=sddm
    [base-devel]="build-essential pkg-config"
)

# the few that are not packaged for debian at all but do ship on pypi;
# installed through pipx once the user has said yes to packages
declare -A PIP_NAMES=(
    # matugen is not here: the pypi project is the abandoned python rewrite;
    # the tool lucid drives is the rust one, installed from its github release
    [python-pywal]=pywal
    [spicetify-cli]=spicetify-cli
)


# every name a wanted package can go by on this distro
pkg_candidates() {
    if [[ -v APT_NAMES[$1] ]]; then
        # shellcheck disable=SC2086
        printf '%s\n' ${APT_NAMES[$1]}
    else
        printf '%s\n' "$1"
    fi
}

pkg_installed() {
    # the command -v half counts what pipx or a hand-installed .deb put
    # on PATH under a name no package claims
    dpkg-query -W -f='${db:Status-Status}' "$1" 2>/dev/null | grep -x installed >/dev/null \
        || command -v "$1" &>/dev/null
}

pkg_has_candidate() {
    local n
    for n in $(pkg_candidates "$1"); do
        apt_has "$n" && return 0
    done
    return 1
}

pkg_install() {
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y "$@"
}

apt_has() {
    # no grep -q: closing the pipe early would SIGPIPE apt-cache under pipefail
    apt-cache policy "$1" 2>/dev/null | grep -E '^ +Candidate: [0-9]' >/dev/null
}

# a split name counts only when every mapped package is installed —
# libqt6qml6 alone does not provide qt6-declarative's qml modules
pkg_fully_installed() {
    local p=$1 n all
    if [[ -n ${APT_NAMES[$p]:-} ]]; then
        all=1
        for n in ${APT_NAMES[$p]}; do
            pkg_installed "$n" || { all=0; break; }
        done
        (( all ))
        return
    fi
    for n in $(pkg_candidates "$p"); do
        pkg_installed "$n" && return 0
    done
    return 1
}

# source-build fallbacks for wanted names no deb carries, keyed by arch name.
# pypi's matugen is the abandoned python rewrite — lucid drives the rust
# one, whose static github release goes to ~/.local/bin like a pipx install
declare -A FALLBACKS=(
    [matugen]=install_matugen_release
    [awww]=install_awww_source
    [songrec]=install_songrec_source
)
install_matugen_release() {
    [[ $(uname -m) == x86_64 ]] || {
        warn "matugen publishes no $(uname -m) release binary — install it by hand"
        return 1
    }
    command -v curl &>/dev/null || return 1
    local tmp url bin
    tmp=$(mktemp -d) || return 1
    url=$(curl -fsSL --max-time 30 \
        https://api.github.com/repos/InioX/matugen/releases/latest 2>/dev/null \
        | grep -oE 'https://[^"]+-x86_64\.tar\.gz' | head -1)
    [[ -n $url ]] || { rm -rf "$tmp"; return 1; }
    curl -fsSL --max-time 300 "$url" -o "$tmp/matugen.tar.gz" 2>/dev/null \
        && tar -xzf "$tmp/matugen.tar.gz" -C "$tmp" 2>/dev/null \
        || { rm -rf "$tmp"; return 1; }
    bin=$(find "$tmp" -type f -name matugen | head -1)
    [[ -n $bin ]] || { rm -rf "$tmp"; return 1; }
    mkdir -p "$HOME/.local/bin"
    install -m755 "$bin" "$HOME/.local/bin/matugen" || { rm -rf "$tmp"; return 1; }
    rm -rf "$tmp"
    say "  matugen installed from the github release"
}

# awww has no deb and no release binaries — the wallpaper daemon is built
# from its codeberg repo; set-wallpaper.sh spawns awww-daemon itself
install_awww_source() {
    local need=()
    command -v cargo &>/dev/null || need+=(cargo rustc)
    pkg-config --exists wayland-client 2>/dev/null || need+=(libwayland-dev)
    # the build reads the protocol xmls from this directory
    [[ -d /usr/share/wayland-protocols ]] || need+=(wayland-protocols)
    pkg-config --exists liblz4 2>/dev/null || need+=(liblz4-dev)
    if (( ${#need[@]} )); then
        ask "  awww has no deb — build it from source? (installs: ${need[*]})" || return 1
        pkg_install "${need[@]}" || return 1
    fi
    command -v cargo &>/dev/null || return 1
    local tmp tag
    tmp=$(mktemp -d) || return 1
    git clone --quiet https://codeberg.org/LGFae/awww "$tmp/awww" 2>/dev/null \
        || { rm -rf "$tmp"; return 1; }
    # pin the newest tag — main would build whatever is in flight
    tag=$(git -C "$tmp/awww" tag --sort=-v:refname | head -1)
    [[ -n $tag ]] && git -C "$tmp/awww" checkout --quiet "$tag"
    if ! (cd "$tmp/awww" && cargo build --release --quiet >"$tmp/build.log" 2>&1); then
        warn "  awww did not build:"
        tail -5 "$tmp/build.log" | sed 's/^/    /'
        rm -rf "$tmp"; return 1
    fi
    mkdir -p "$HOME/.local/bin"
    install -m755 "$tmp/awww/target/release/awww" \
        "$tmp/awww/target/release/awww-daemon" "$HOME/.local/bin/" \
        || { rm -rf "$tmp"; return 1; }
    rm -rf "$tmp"
    say "  awww built from source"
}

# songrec has no deb and no linux binaries — cargo install is the path, cli
# features only since lucid never opens its gtk gui
install_songrec_source() {
    local need=()
    command -v cargo &>/dev/null || need+=(cargo rustc)
    pkg-config --exists libpulse 2>/dev/null || need+=(libpulse-dev)
    pkg-config --exists alsa 2>/dev/null || need+=(libasound2-dev)
    # soup3 is not optional in songrec's manifest — it fetches the art
    pkg-config --exists libsoup-3.0 2>/dev/null || need+=(libsoup-3.0-dev)
    pkg-config --exists libpipewire-0.3 2>/dev/null || need+=(libpipewire-0.3-dev)
    if (( ${#need[@]} )); then
        ask "  songrec has no deb — install it through cargo? (installs: ${need[*]})" || return 1
        pkg_install "${need[@]}" || return 1
    fi
    command -v cargo &>/dev/null || return 1
    cargo install --root "$HOME/.local" --locked --quiet \
        --no-default-features --features "pulse,pipewire" songrec \
        && say "  songrec installed through cargo"
}


I386_DONE=0
# steam's 32-bit libraries need the i386 architecture registered and the
# package lists refreshed before apt will even look at :i386 names
apt_enable_i386() {
    (( I386_DONE )) && return 0
    I386_DONE=1
    dpkg --print-foreign-architectures 2>/dev/null | grep -x i386 >/dev/null && return 0
    say "  ${dim}enabling i386 libraries for Steam${r}"
    sudo dpkg --add-architecture i386 && sudo apt-get update -qq \
        || warn "  could not enable i386 — Steam's 32-bit libraries may be missing"
}

# the same idea as steam_drivers, in deb names: 32-bit vulkan for the gpus
# present, and nvidia's own driver when that is what is installed
steam_drivers() {
    apt_enable_i386
    local card vendor out="" seen=" " pkgs
    for card in /sys/class/drm/card*; do
        [[ ${card##*/} =~ ^card[0-9]+$ && -r $card/device/vendor ]] || continue
        vendor=$(< "$card/device/vendor")
        [[ $seen == *" $vendor "* ]] && continue
        seen+="$vendor "
        case $vendor in
            0x1002|0x8086|0x1af4)
                out+=" mesa-vulkan-drivers:i386 libvulkan1:i386" ;;
            # the 32-bit half must match nvidia's userspace on disk; with no
            # proprietary driver the card runs nouveau and gets the mesa set
            0x10de)
                pkgs=$(dpkg-query -W -f='${Package}\n' 'libnvidia-gl-*' 2>/dev/null \
                    | sed 's/$/:i386/' | tr '\n' ' ')
                if [[ -n $pkgs ]]; then
                    out+=" $pkgs"
                elif [[ ! -r /proc/driver/nvidia/version ]]; then
                    out+=" mesa-vulkan-drivers:i386 libvulkan1:i386"
                fi ;;
        esac
    done
    # a vm or anything unrecognised gets the software driver, never nvidia's
    [[ -n $out ]] || out=" mesa-vulkan-drivers libvulkan1"
    printf '%s\n' "${out# }"
}

# a never-synced package database makes every lookup fail, so real packages
# get misread as unavailable and nothing installs. check against a package
# that is guaranteed present rather than trusting the db exists.
pkg_db_check() {
    if ! apt_has bash; then
        warn "your apt package lists are empty or stale — package lookups will fail."
        warn "run this first, then re-run the installer:"
        warn "    sudo apt-get update"
        ask "  Continue anyway (dependencies will likely be skipped)?" || die "stopped. run 'sudo apt-get update' and try again."
    fi
}

pkg_preflight() {
    command -v apt-get &>/dev/null || die "apt-get not found"
    say "  debian (apt)    ${grn}ok${r}"
}

pkg_gui_packages() {
    echo "quickshell libqt6core5compat6 libqt6qml6 qml6-module-qtquick-controls qml6-module-qtmultimedia qt6-image-formats-plugins python3"
}

# the cursor plugin's missing build deps on this distro, into PLUGIN_NEEDS
pkg_plugin_build_deps() {
    PLUGIN_NEEDS=()
    { command -v make && command -v g++ && command -v pkg-config; } || PLUGIN_NEEDS+=(build-essential pkg-config)
    # arch's hyprland package ships the headers; debian splits them out
    pkg-config --exists hyprland 2>/dev/null || PLUGIN_NEEDS+=(hyprland-dev)
    # the plugin renders cursors through gbm; debian keeps its header in
    # libgbm-dev where arch's mesa package already carries it
    [[ -f /usr/include/gbm.h ]] || PLUGIN_NEEDS+=(libgbm-dev)
    command -v git &>/dev/null || PLUGIN_NEEDS+=(git)
}

# debian splits hyprland's dialog helpers out; without them config-error
# and permission dialogs have nothing to draw with
PKG_SESSION_EXTRA=(hyprland-guiutils)
ABSENT_NOTE="not in the apt repos:"
PKG_HINT=""

pkg_dock_skip() { return 1; }

# on apt spotify itself is never installable, so a wanted-but-absent
# spotify must not drag spicetify into the pipx path
pkg_spicetify_needed() { have_pkg spotify; }

# wanted names are arch-spelled; each becomes the deb(s) apt knows,
# deduplicated — gvfs's four arch packages are one deb here
pkg_classify() {
    REPO_PKGS=(); ABSENT=()
    local p n found
    declare -A APT_SEEN=()
    for p in "${missing[@]}"; do
        found=0
        for n in $(pkg_candidates "$p"); do
            apt_has "$n" || continue
            found=1
            if [[ -z ${APT_SEEN[$n]+x} ]]; then
                APT_SEEN[$n]=1
                REPO_PKGS+=("$n")
            fi
        done
        (( found )) || ABSENT+=("$p")
    done
}

pkg_install_absent() {
    local p
    # pypi names go through pipx, rust ones through their release
    # or source; the rest are named so the user can fetch them
    local -a pip_missing=() resolved=() remaining=()
    for p in "$@"; do
        [[ -n ${PIP_NAMES[$p]:-} ]] && pip_missing+=("$p")
    done
    if (( ${#pip_missing[@]} )); then
        command -v pipx &>/dev/null || pkg_install pipx || true
        for p in "${pip_missing[@]}"; do
            if pipx install "${PIP_NAMES[$p]}" &>/dev/null; then
                say "  ${PIP_NAMES[$p]} installed through pipx"
                resolved+=("$p")
            else
                DEPS_OK=0
                warn "could not install ${PIP_NAMES[$p]} (pipx)"
            fi
        done
    fi
    for p in "$@"; do
        [[ -n ${FALLBACKS[$p]:-} ]] && "${FALLBACKS[$p]}" && resolved+=("$p")
    done
    for p in "$@"; do
        [[ " ${resolved[*]} " == *" $p "* ]] || remaining+=("$p")
    done
    # dock apps the archive does not carry are expected misses;
    # anything else absent is a real gap
    for p in "${remaining[@]}"; do
        case " ${PKG_DOCK[*]} " in
            *" $p "*) ;;
            *) DEPS_OK=0 ;;
        esac
    done
    warn "not in the apt repos — install by hand if you want them: ${remaining[*]}"
}
