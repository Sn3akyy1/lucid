#!/usr/bin/env bash
# the pacman backend for install.sh's package layer — pacman/AUR lookups
# and installs. sourced by pkg.sh when DISTRO=pacman

# every name a wanted package can go by on this distro
pkg_candidates() { printf '%s\n' "$1"; }

pkg_installed() { pacman -Qq "$1" &>/dev/null; }

pkg_has_candidate() { pacman -Si "$1" &>/dev/null; }

pkg_install() { sudo pacman -S --needed --noconfirm "$@"; }

pkg_fully_installed() {
    local n
    for n in $(pkg_candidates "$1"); do
        pkg_installed "$n" && return 0
    done
    return 1
}

# a couple of the dock's AUR packages need something in place before the build
# will even start. without this the package silently drops out of the install
# with a warning, and the dock is left drawing a blank letter tile for it.
SPOTIFY_KEY=E1096BCBFF6D418796DE78515384CE82BA52C83A
aur_prepare() {
    # the spotify PKGBUILD verifies its .deb against Spotify's own signing
    # key. that key ships in nobody's keyring, so a fresh machine fails with
    # "unknown public key" every time. import it first; the download server is
    # the PKGBUILD's own, with a keyserver as the fallback
    [[ "$1" == spotify ]] || return 0
    gpg --list-keys "$SPOTIFY_KEY" &>/dev/null && return 0
    say "  importing Spotify's package signing key"
    if curl -sS https://download.spotify.com/debian/pubkey_5384CE82BA52C83A.gpg 2>/dev/null \
         | gpg --import - &>/dev/null; then
        return 0
    fi
    gpg --keyserver keyserver.ubuntu.com --recv-keys "$SPOTIFY_KEY" &>/dev/null \
        || warn "  could not import Spotify's signing key — the build may fail"
}


# the vulkan drivers, 64 and 32-bit, for the gpus this machine actually has.
# steam's are virtual dependencies, and --noconfirm settles each one with its
# first provider: nvidia-utils and lib32-nvidia-utils. on an intel or amd box
# with no 32-bit driver yet, that leaves the client and every 32-bit game
# without vulkan, and nvidia's userspace on a machine with no nvidia card
steam_drivers() {
    local card vendor out="" seen=" " known=0
    for card in /sys/class/drm/card*; do
        [[ ${card##*/} =~ ^card[0-9]+$ && -r $card/device/vendor ]] || continue
        vendor=$(< "$card/device/vendor")
        [[ $seen == *" $vendor "* ]] && continue
        seen+="$vendor "
        case $vendor in
            0x1002) out+=" vulkan-radeon lib32-vulkan-radeon" ;;
            0x8086) out+=" vulkan-intel lib32-vulkan-intel" ;;
            0x1af4) out+=" vulkan-virtio lib32-vulkan-virtio" ;;
            # the 32-bit half has to match nvidia-utils, so it is named only
            # beside that exact package; a legacy branch keeps its own, and
            # with no proprietary driver at all the card runs nouveau
            0x10de)
                known=1
                if pacman -Qq nvidia-utils &>/dev/null; then
                    out+=" lib32-nvidia-utils"
                elif [[ ! -r /proc/driver/nvidia/version ]]; then
                    out+=" vulkan-nouveau lib32-vulkan-nouveau"
                fi ;;
        esac
    done
    # a vm or anything unrecognised gets the software driver, never nvidia's
    [[ -n $out || $known -eq 1 ]] || out=" vulkan-swrast lib32-vulkan-swrast"
    printf '%s\n' "${out# }"
}

# a never-synced package database makes every lookup fail, so real packages
# get misread as unavailable and nothing installs. check against a package
# that is guaranteed present rather than trusting the db exists.
pkg_db_check() {
    if ! pacman -Si bash &>/dev/null; then
        warn "your pacman database is empty or stale — package lookups will fail."
        warn "run this first, then re-run the installer:"
        warn "    sudo pacman -Syu"
        ask "  Continue anyway (dependencies will likely be skipped)?" || die "stopped. run 'sudo pacman -Syu' and try again."
    fi
}

pkg_preflight() {
    command -v pacman &>/dev/null || die "pacman not found"
    AUR=""
    for helper in paru yay; do
        command -v "$helper" &>/dev/null && { AUR="$helper"; break; }
    done
    say "  arch linux      ${grn}ok${r}"
    say "  aur helper      ${AUR:-${ylw}none${r}}"
}

pkg_gui_packages() {
    echo "quickshell qt6-5compat qt6-declarative qt6-multimedia qt6-imageformats python"
}

# the cursor plugin's missing build deps on this distro, into PLUGIN_NEEDS
pkg_plugin_build_deps() {
    PLUGIN_NEEDS=()
    { command -v make && command -v g++ && command -v pkg-config; } || PLUGIN_NEEDS+=(base-devel)
    command -v git &>/dev/null || PLUGIN_NEEDS+=(git)
}

PKG_SESSION_EXTRA=()
ABSENT_NOTE="not in your repos, will try the aur:"
PKG_HINT=", mostly from the aur"

# steam lives in multilib. with that repo off the lookup fails, the
# name gets misread as an AUR package and the build fails much later
pkg_dock_skip() {
    [[ $1 == steam ]] || return 1
    grep -q '^\[multilib\]' /etc/pacman.conf 2>/dev/null && return 1
    say "  ${dim}skipping steam — the multilib repo is not enabled${r}"
    return 0
}

pkg_spicetify_needed() { have_pkg spotify || [[ $1 -eq 1 ]]; }

pkg_classify() {
    REPO_PKGS=(); ABSENT=()
    local p
    for p in "${missing[@]}"; do
        if pacman -Si "$p" &>/dev/null; then REPO_PKGS+=("$p"); else ABSENT+=("$p"); fi
    done
}

pkg_install_absent() {
    local p
    if [[ -n "$AUR" ]]; then
        # one at a time: a single bad name shouldn't block the rest
        for p in "$@"; do
            aur_prepare "$p"
            "$AUR" -S --needed --noconfirm "$p" || {
                DEPS_OK=0; warn "could not install $p"
            }
        done
    else
        DEPS_OK=0
        warn "no AUR helper (paru/yay) — install manually: $*"
    fi
}
