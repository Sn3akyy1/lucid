#!/usr/bin/env bash
# set-wallpaper.sh <path-to-image-or-video> [dark|light|auto]
# set-wallpaper.sh --warm [--live] <picture-or-folder>...
#
# sets the wallpaper, then regenerates colours if the active theme derives
# them from the image. ~/.cache/current_theme decides:
#   matugen  — matugen works out the scheme, render-templates.sh renders every
#              template in its config from it
#   pywal    — wal extracts, gen-pywal-palette.py maps it to material roles
#   anything else — a static theme owns its palette, so colours are left alone
#
# the mode argument is remembered in ~/.cache/current_mode, so a later wallpaper
# change keeps whichever of light/dark the desktop is currently in instead of
# silently dropping back to dark. auto, or no mode with Settings -> Theme ->
# Follow the wallpaper on, picks light or dark from how bright the picture is
# (a video's first frame), in this same run.
#
# the shell's palette is kept per picture, so a picture that has been set
# before has its colours put up together with it, rather than a second or more
# later once they have been worked out again. --warm works them out ahead of
# time for pictures never set, at low priority and touching nothing the
# desktop reads: a folder means the pictures in it, with --live its videos too.
# the wallpaper picker asks for its folder each time it lists it.
#
# the picture (and that kept palette) go first because they are what you see.
# ~/.config/lucid/wallpaper-outputs.conf, if it exists, overrides single outputs.

set -euo pipefail

CACHE_DIR="$HOME/.cache"
CURRENT_WALL_FILE="$CACHE_DIR/current_wallpaper"
CURRENT_LIVE_FILE="$CACHE_DIR/current_live_wallpaper"
CURRENT_THEME_FILE="$CACHE_DIR/current_theme"
CURRENT_MODE_FILE="$CACHE_DIR/current_mode"
LUCID_DIR="$HOME/.config/lucid"
WALL_RULES_FILE="$LUCID_DIR/wallpaper-outputs.conf"

CURRENT_THEME="$(cat "$CURRENT_THEME_FILE" 2>/dev/null || echo matugen)"

COLOUR_LOCK="$CACHE_DIR/lucid-colours.lock"
COLOUR_WANT="$CACHE_DIR/lucid-colours.want"
COLOUR_DONE="$CACHE_DIR/lucid-colours.done"
APPS_DONE="$CACHE_DIR/lucid-colours.apps"
# matugen's scheme for the picture last derived, which the apps stage renders from
SCHEME="$CACHE_DIR/lucid/wallpaper-scheme.json"
SHELL_PALETTE="$CACHE_DIR/quickshell/matugen.json"
# the shell's palette as the colour stage works it out, before it goes up
DERIVED="$CACHE_DIR/lucid/wallpaper-palette.json"
# one palette per picture, theme and mode, named by palette_key
PALETTE_DIR="$CACHE_DIR/lucid/palettes"
# held around a write of the shell's palette and nothing longer, so putting a
# kept one up never waits behind imagemagick, matugen or the apps
PALETTE_LOCK="$CACHE_DIR/lucid-palette.lock"
COLOUR_SETTLE=0.9
APPS_SETTLE=3

export MAGICK_THREAD_LIMIT="${MAGICK_THREAD_LIMIT:-2}"
export OMP_NUM_THREADS="${OMP_NUM_THREADS:-2}"
LOW=(nice -n 19)
command -v ionice &>/dev/null && LOW+=(ionice -c 3)

is_video() {
    [[ "${1,,}" =~ \.(mp4|webm|mkv|mov|m4v)$ ]]
}

auto_mode_on() {
    grep -qE '"autoColorMode"[[:space:]]*:[[:space:]]*true' "$HOME/.config/quickshell/lucidprefs/prefs.json" 2>/dev/null
}

live_frame() {
    # video [low]: prints the picture of its first frame, cutting it the first
    # time. low is for work nobody waits on: niced, and the decoder held to two
    # threads (they go before -i: after it they would only cap the encoder)
    local video="$1" dir="$CACHE_DIR/lucid/live-frames" frame cmd=(ffmpeg)
    [[ "${2:-}" == low ]] && cmd=("${LOW[@]}" ffmpeg -threads 2)
    frame="$dir/$(printf '%s|%s' "$video" "$(stat -c %Y "$video" 2>/dev/null || echo 0)" | sha1sum | cut -c1-16).jpg"
    if [[ ! -f "$frame" ]]; then
        mkdir -p "$dir"
        if ! "${cmd[@]}" -v error -y -i "$video" -frames:v 1 -q:v 2 "$frame.$$.jpg" </dev/null; then
            rm -f "$frame.$$.jpg"
            return 1
        fi
        mv -f "$frame.$$.jpg" "$frame"
    fi
    printf '%s' "$frame"
}

matugen_options() {
    # picture: the scheme type, contrast and starting colour set in Settings ->
    # Colours, into the caller's MATUGEN_SCHEME, MATUGEN_CONTRAST, SOURCE_INDEX
    MATUGEN_SCHEME=scheme-tonal-spot MATUGEN_CONTRAST=0 SOURCE_INDEX=0
    if [[ -f "$LUCID_DIR/matugen-options.sh" ]]; then
        # shellcheck source=../lucid/matugen-options.sh
        . "$LUCID_DIR/matugen-options.sh"
        SOURCE_INDEX=$(matugen_source_index "$1")
    fi
}

matugen_dump() {
    # picture mode index, with the caller's options: matugen's scheme as json.
    # --source-color-index keeps it non-interactive, so it can't hang on a
    # picker prompt it will never receive from a keybind
    "${LOW[@]}" matugen image "$1" -m "$2" -t "$MATUGEN_SCHEME" --contrast "$MATUGEN_CONTRAST" \
        --source-color-index "$3" --dry-run --json hex --include-image-in-json true -q
}

matugen_scheme() {
    # picture mode file: matugen works out the scheme, and renders nothing
    local img="$1" mode="$2" out="$3" MATUGEN_SCHEME MATUGEN_CONTRAST SOURCE_INDEX
    matugen_options "$img"
    # an index past the colours this image has falls back to its most
    # dominant, quietly: matugen's complaint about it is expected
    if { [[ "$SOURCE_INDEX" != 0 ]] && matugen_dump "$img" "$mode" "$SOURCE_INDEX" > "$out.tmp" 2>/dev/null; } ||
        matugen_dump "$img" "$mode" 0 > "$out.tmp"; then
        mv -f "$out.tmp" "$out"
    else
        rm -f "$out.tmp"
        return 1
    fi
}

palette_key() {
    # theme mode picture: prints the name the picture's palette is kept under,
    # made of everything that can move it. fails for a static theme
    local theme="$1" mode="$2" img="$3" f opts=() tools=() MATUGEN_SCHEME MATUGEN_CONTRAST SOURCE_INDEX
    case "$theme" in
    pywal)
        tools=("$LUCID_DIR/gen-pywal-palette.py" "$LUCID_DIR/lucid_palette.py" "$(command -v wal || true)")
        ;;
    matugen)
        matugen_options "$img"
        opts=("$MATUGEN_SCHEME" "$MATUGEN_CONTRAST" "$SOURCE_INDEX")
        tools=("$(command -v matugen || true)" "$LUCID_DIR/render-templates.sh"
            "$HOME/.config/matugen/templates/quickshell-colors.json")
        ;;
    *)
        return 1
        ;;
    esac
    {
        printf '%s\n' "$theme" "$mode" "$img" ${opts[@]+"${opts[@]}"}
        # a first frame is named after its video, and touched each time it is set
        if [[ "$img" == "$CACHE_DIR/lucid/live-frames/"* ]]; then
            stat -c %s "$img" 2>/dev/null || true
        else
            stat -c '%Y %s' "$img" 2>/dev/null || true
        fi
        # an update to whatever builds the palette may change what it makes
        for f in "${tools[@]}"; do
            [[ -n "$f" && -e "$f" ]] && stat -c %Y "$f"
        done
        true
    } | sha1sum | cut -c1-16
}

palette_kept() {
    # theme mode picture: prints the picture's kept palette, if it has one
    local key
    key=$(palette_key "$@") || return 1
    [[ -s "$PALETTE_DIR/$key.json" ]] || return 1
    # in use, so not one for the age tidy
    touch "$PALETTE_DIR/$key.json" 2>/dev/null || true
    printf '%s' "$PALETTE_DIR/$key.json"
}

palette_keep() {
    # file theme mode picture: keeps file as the picture's palette
    local key
    key=$(palette_key "$2" "$3" "$4") || return 0
    mkdir -p "$PALETTE_DIR"
    cmp -s "$1" "$PALETTE_DIR/$key.json" && return 0
    cp "$1" "$PALETTE_DIR/.$key.$$" && mv -f "$PALETTE_DIR/.$key.$$" "$PALETTE_DIR/$key.json"
}

palette_put() {
    # file: puts it up as the shell's palette, only if that changes it: the
    # shell crossfades on every write of the file, an identical one included
    cmp -s "$1" "$SHELL_PALETTE" && return 0
    mkdir -p "$(dirname "$SHELL_PALETTE")"
    cp "$1" "$SHELL_PALETTE"
}

palette_make() {
    # theme mode picture file: works the picture's palette out into file
    # without touching anything the desktop reads. the only other write is to
    # pywal's own scheme cache, which wal reads the same way once it is set
    local work rc=0
    case "$1" in
    pywal)
        "${LOW[@]}" "$LUCID_DIR/gen-pywal-palette.py" "$2" --image "$3" --out "$4" &>/dev/null || rc=1
        ;;
    matugen)
        work=$(mktemp -d) || return 1
        { matugen_scheme "$3" "$2" "$work/scheme.json" 2>/dev/null &&
            "${LOW[@]}" "$LUCID_DIR/render-templates.sh" "$work/scheme.json" "$2" matugen \
                --only-output "$SHELL_PALETTE" --shell-to "$4" &>/dev/null; } || rc=1
        rm -rf "$work"
        ;;
    *)
        rc=1
        ;;
    esac
    return $rc
}

request_for() {
    # theme mode picture: the request a run setting that picture writes to .want
    printf '%s\n' "$1" "$2"
    stat -c %Y "$3" 2>/dev/null || echo 0
    printf '%s' "$3"
}

put_if_newest() {
    # theme mode picture file: puts file up as the shell's palette while that
    # picture is still the newest one asked for. under the palette lock, so it
    # can never land after a newer picture's
    local req
    req=$(request_for "$1" "$2" "$3")
    exec 8>"$PALETTE_LOCK"
    if flock -w 2 8 && [[ -f "$COLOUR_WANT" && "$(<"$COLOUR_WANT")" == "$req" ]]; then
        palette_put "$4" || true
    fi
    exec 8>&-
}

warm_palettes() {
    # [--live] picture-or-folder...: works out every palette not kept yet, for
    # the theme and mode in use, one picture at a time.
    #
    # a folder is a listing (the picker's), worked through after a pause and by
    # one run at a time: a run already warming leaves this one nothing to do,
    # and whatever it misses the next listing hands on. pictures alone are one
    # about to be picked (Lumen offering "Set as wallpaper"), so they start at
    # once, and one picked before its palette was ready gets it put up here
    local live=0 folders=0 arg img mode key tmp list=()
    if [[ "${1:-}" == --live ]]; then
        live=1
        shift
    fi
    case "$CURRENT_THEME" in
    pywal) command -v wal &>/dev/null || return 0 ;;
    matugen) command -v matugen &>/dev/null && [[ -x "$LUCID_DIR/render-templates.sh" ]] || return 0 ;;
    *) return 0 ;;
    esac
    mkdir -p "$PALETTE_DIR"

    for arg in "$@"; do
        if [[ -d "$arg" ]]; then
            folders=1
            while IFS= read -r -d '' img; do
                list+=("$img")
            done < <(find "$arg" -maxdepth 1 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \
                -o -iname '*.webp' -o -iname '*.mp4' -o -iname '*.webm' -o -iname '*.mkv' -o -iname '*.mov' \
                -o -iname '*.m4v' \) -print0 | sort -z)
        elif [[ -f "$arg" ]]; then
            list+=("$arg")
        fi
    done

    if (( folders )); then
        exec 7>"$PALETTE_DIR/.warm.lock"
        flock -n 7 || return 0
        # after the picker that asked has drawn its strip and started its thumbnails
        sleep 2
    fi
    for img in ${list[@]+"${list[@]}"}; do
        # the theme changed: its own palettes come with the picker's next ask
        [[ "$(cat "$CURRENT_THEME_FILE" 2>/dev/null || echo matugen)" == "$CURRENT_THEME" ]] || break
        if is_video "$img"; then
            (( live )) && command -v ffmpeg &>/dev/null || continue
            img=$(live_frame "$img" low 2>/dev/null) || continue
        elif ! [[ "${img,,}" =~ \.(jpe?g|png|webp)$ ]]; then
            continue
        fi
        # the mode this picture would be set in
        mode=""
        auto_mode_on && mode=$("$LUCID_DIR/wallpaper-mode.sh" "$img" 2>/dev/null) || true
        [[ "$mode" == light || "$mode" == dark ]] || mode="$(cat "$CURRENT_MODE_FILE" 2>/dev/null || echo dark)"
        [[ "$mode" == light ]] || mode=dark
        key=$(palette_key "$CURRENT_THEME" "$mode" "$img") || continue
        [[ -s "$PALETTE_DIR/$key.json" ]] && continue
        tmp="$PALETTE_DIR/.$key.$$"
        if palette_make "$CURRENT_THEME" "$mode" "$img" "$tmp"; then
            mv -f "$tmp" "$PALETTE_DIR/$key.json"
            # picked meanwhile: up it goes now rather than after the colour stage
            put_if_newest "$CURRENT_THEME" "$mode" "$img" "$PALETTE_DIR/$key.json"
        else
            rm -f "$tmp"
        fi
    done
    find "$PALETTE_DIR" -maxdepth 1 -type f -name '*.json' -mtime +90 -delete 2>/dev/null || true
}

if [[ "${1:-}" == --warm ]]; then
    shift
    warm_palettes "$@"
    exit 0
fi

WALLPAPER="${1:-}"
MODE="${2:-}"
if [[ -z "$MODE" ]]; then
    if auto_mode_on; then
        MODE=auto
    else
        MODE="$(cat "$CURRENT_MODE_FILE" 2>/dev/null || echo dark)"
    fi
fi

usage() {
    echo "usage: $(basename "$0") <path-to-image-or-video> [dark|light|auto]"
    echo "       $(basename "$0") --warm [--live] <picture-or-folder>..."
    exit 1
}

[[ -z "$WALLPAPER" ]] && { echo "error: no wallpaper path given" >&2; usage; }

WALLPAPER="${WALLPAPER/#\~/$HOME}"

[[ -f "$WALLPAPER" ]] || { echo "error: file not found: $WALLPAPER" >&2; exit 1; }

if [[ "$MODE" != "dark" && "$MODE" != "light" && "$MODE" != "auto" ]]; then
    echo "error: mode must be dark, light or auto (got: $MODE)" >&2
    usage
fi

# a video is a live wallpaper. its first frame is what this script sets, and
# what the colours come from, so everything that reads current_wallpaper keeps
# getting a picture; the video goes in current_live_wallpaper, and the shell
# (LiveWall.qml) plays it over that frame, which is where it starts
LIVE=""
if is_video "$WALLPAPER"; then
    command -v ffmpeg &>/dev/null || { echo "error: a video wallpaper needs ffmpeg" >&2; exit 1; }
    LIVE="$WALLPAPER"
    FRAME=$(live_frame "$LIVE") || { echo "error: could not read a frame from $LIVE" >&2; exit 1; }
    touch "$FRAME"
    find "$CACHE_DIR/lucid/live-frames" -type f -mtime +60 -delete 2>/dev/null || true
    WALLPAPER="$FRAME"
fi

# wallpaper daemon: awww, falling back to swww
if command -v awww &>/dev/null; then
    WP_CLI=awww; WP_DAEMON=awww-daemon
elif command -v swww &>/dev/null; then
    WP_CLI=swww; WP_DAEMON="swww-daemon"
else
    echo "error: neither awww nor swww is installed" >&2
    exit 1
fi

if ! "$WP_CLI" query &>/dev/null; then
    "$WP_DAEMON" &>/dev/null &
    sleep 0.5
fi

DEFAULT_TRANS=(--transition-type fade --transition-duration 1 --transition-fps 60)
TRANS_ARGS=("${DEFAULT_TRANS[@]}")

# the transition chosen in Settings -> Theme, written by the shell to
# transition.conf as KEY=value lines. read line by line, never sourced: only the
# keys below are looked at and every value must match its pattern, so a damaged
# or hostile file falls back to the plain fade. WALL_POS (x,y as fractions, y
# from the bottom) is the picker saying where the chosen card sits.
load_transition() {
    local conf="$LUCID_DIR/wallpaper-transition.conf" k v
    local type=fade duration=1 angle="" origin=center bezier="" wave=""
    if [[ -f "$conf" ]]; then
        while IFS='=' read -r k v || [[ -n "$k" ]]; do
            case "$k" in
            TYPE)
                [[ "$v" =~ ^(none|simple|fade|left|right|top|bottom|wipe|wave|grow|center|any|outer|random)$ ]] && type=$v ;;
            DURATION)
                [[ "$v" =~ ^[0-9]+([.][0-9]+)?$ ]] && awk -v d="$v" 'BEGIN{exit !(d > 0)}' && duration=$v ;;
            ANGLE) [[ "$v" =~ ^[0-9]{1,3}$ ]] && angle=$v ;;
            ORIGIN) [[ "$v" =~ ^(center|card|cursor)$ ]] && origin=$v ;;
            BEZIER) [[ "$v" =~ ^[0-9.]+(,[0-9.]+){3}$ ]] && bezier=$v ;;
            WAVE) [[ "$v" =~ ^[0-9]+,[0-9]+$ ]] && wave=$v ;;
            esac
        done < "$conf"
    fi
    TRANS_ARGS=(--transition-type "$type" --transition-duration "$duration" --transition-fps 60)
    [[ "$type" == wipe || "$type" == wave ]] && [[ -n "$angle" ]] && TRANS_ARGS+=(--transition-angle "$angle")
    [[ "$type" == wave && -n "$wave" ]] && TRANS_ARGS+=(--transition-wave "$wave")
    [[ "$type" != none && "$type" != simple && -n "$bezier" ]] && TRANS_ARGS+=(--transition-bezier "$bezier")
    if [[ "$type" == grow || "$type" == outer ]]; then
        local pos=center
        if [[ "$origin" == card && "${WALL_POS:-}" =~ ^[0-9]*[.]?[0-9]+,[0-9]*[.]?[0-9]+$ ]]; then
            pos=$WALL_POS
        elif [[ "$origin" == cursor ]] && command -v hyprctl &>/dev/null && command -v jq &>/dev/null; then
            local cur mon
            cur=$(hyprctl cursorpos 2>/dev/null | tr -d ' ')
            mon=$(hyprctl monitors -j 2>/dev/null | jq -r '(map(select(.focused))[0] // .[0]) | "\(.x) \(.y) \(.width / .scale) \(.height / .scale)"')
            if [[ "$cur" =~ ^[0-9]+,[0-9]+$ && -n "$mon" ]]; then
                pos=$(awk -v c="$cur" -v m="$mon" 'BEGIN{split(c,a,",");split(m,b," ");
                    x=(a[1]-b[1])/b[3]; y=1-(a[2]-b[2])/b[4];
                    if (x<0) x=0; if (x>1) x=1; if (y<0) y=0; if (y>1) y=1;
                    printf "%.3f,%.3f", x, y}')
            fi
        fi
        TRANS_ARGS+=(--transition-pos "$pos")
    fi
}
load_transition

# the daemon decodes the whole original on every switch, 0.36 s for an 8k jpeg
# before the fade can even start. a copy scaled to the screen decodes in a
# fraction of that, so each picture gets one, made after its first use
FIT_DIR="$CACHE_DIR/lucid/wallpaper-fit"
FIT_SIZE=""
if command -v magick &>/dev/null && command -v jq &>/dev/null && command -v hyprctl &>/dev/null; then
    FIT_SIZE=$(hyprctl monitors -j 2>/dev/null | jq -r '
        [.[] | if (.transform % 2) == 1 then [.height, .width] else [.width, .height] end]
        | if length == 0 then empty else "\(map(.[0]) | max)x\(map(.[1]) | max)" end' 2>/dev/null || true)
fi
FIT_TODO=()

fit_key() {
    local mtime
    mtime=$(stat -c %Y "$1" 2>/dev/null || echo 0)
    printf '%s|%s|%s' "$1" "$mtime" "$FIT_SIZE" | sha1sum | cut -c1-16
}

fit_copy() {
    # sets FIT_IMG to what the daemon should load: the scaled copy when there is
    # one. not printed, because a $( ) subshell would lose FIT_TODO
    local img="$1" key
    FIT_IMG="$img"
    [[ -n "$FIT_SIZE" && "${img,,}" =~ \.(jpe?g|png|webp)$ ]] || return 0
    key=$(fit_key "$img")
    if [[ -f "$FIT_DIR/$key.jpg" ]]; then
        touch "$FIT_DIR/$key.jpg"
        FIT_IMG="$FIT_DIR/$key.jpg"
    elif [[ ! -f "$FIT_DIR/$key.orig" ]]; then
        FIT_TODO+=("$img")
    fi
}

make_fit_copies() {
    # runs after the fade, niced: scales each new picture to cover the largest
    # screen, or leaves a .orig marker when it is already close to that size
    local img key dims sw sh tw th tmp
    mkdir -p "$FIT_DIR"
    tw=${FIT_SIZE%x*}; th=${FIT_SIZE#*x}
    for img in "$@"; do
        key=$(fit_key "$img")
        dims=$(magick identify -ping -format '%w %h' "$img[0]" 2>/dev/null) || continue
        read -r sw sh <<<"$dims"
        # under a third more pixels than the screen is not worth a second file
        if (( sw * sh * 3 <= tw * th * 4 )); then
            : > "$FIT_DIR/$key.orig"
            continue
        fi
        tmp="$FIT_DIR/.$key.$$.jpg"
        if magick "$img[0]" -auto-orient -resize "${tw}x${th}^" \
                -quality 95 -sampling-factor 4:4:4 "$tmp" 2>/dev/null; then
            mv -f "$tmp" "$FIT_DIR/$key.jpg"
        else
            rm -f "$tmp"
        fi
    done
    find "$FIT_DIR" -type f -mtime +60 -delete 2>/dev/null || true
}

set_output() {
    # $1 image, $2 output ("" for every one), rest passed to the daemon.
    # extra args may be --resize no or fit, which need the original's own size.
    # if the daemon refuses the chosen transition the plain fade still changes
    # the picture
    local img="$1" out="$2"; shift 2
    if [[ $# -eq 0 ]]; then
        fit_copy "$img"
        img="$FIT_IMG"
    fi
    local target=()
    [[ -n "$out" ]] && target=(-o "$out")
    "$WP_CLI" img "$img" ${target[@]+"${target[@]}"} "${TRANS_ARGS[@]}" "$@" \
        || "$WP_CLI" img "$img" ${target[@]+"${target[@]}"} "${DEFAULT_TRANS[@]}" "$@" \
        || { [[ -n "$out" ]] && echo "warning: could not set the wallpaper on $out" >&2; }
}

put_kept() {
    # a picture set (or warmed) before has its palette kept, and up it goes
    # now, with the picture: the shell's crossfade takes about as long to start
    # as the daemon's fade does
    local kept
    kept=$(palette_kept "$CURRENT_THEME" "$MODE" "$WALLPAPER") || return 0
    put_if_newest "$CURRENT_THEME" "$MODE" "$WALLPAPER" "$kept"
}

# WALL_DEMO=1 is Settings -> Theme -> Try transition. The picture is already on
# screen, so a transition to it would show nothing: put a flat colour taken from
# the picture up first, then run the real transition. Only the background moves;
# the colours and the saved wallpaper stay as they are.
if [[ -n "${WALL_DEMO:-}" ]]; then
    DEMO_HEX=""
    command -v magick &>/dev/null && DEMO_HEX=$(magick "$WALLPAPER" -resize '1x1!' -modulate 55 -format '%[hex:u.p{0,0}]' info: 2>/dev/null | tr -dc '0-9A-Fa-f' | head -c 6 | tr a-f A-F)
    [[ ${#DEMO_HEX} -eq 6 ]] || DEMO_HEX=101018
    "$WP_CLI" img "0x$DEMO_HEX" --transition-type none &>/dev/null || true
    sleep 0.3
else
    # decided here rather than by the shell afterwards: a second run to switch
    # the mode would put the picture up again, dropping a video for its frame
    # and pulling the picker back to a picture it has moved past. and before
    # the picture goes up, so that its kept palette can go up with it
    if [[ "$MODE" == auto ]]; then
        MODE=$("$LUCID_DIR/wallpaper-mode.sh" "$WALLPAPER" 2>/dev/null) || MODE=""
        [[ "$MODE" == light || "$MODE" == dark ]] || MODE="$(cat "$CURRENT_MODE_FILE" 2>/dev/null || echo dark)"
        [[ "$MODE" == light ]] || MODE=dark
    fi

    # the request, for the colour stage below. the mtime is in there so that
    # overwriting a wallpaper in place still counts as a change; nothing else
    # about the request can move the palette. the file's own mtime is when the
    # newest request came in, which is what settle waits on. written before the
    # picture goes up: from here on no older run still at work can put its
    # palette up over this one's
    REQUEST=$(request_for "$CURRENT_THEME" "$MODE" "$WALLPAPER")
    printf '%s\n' "$REQUEST" > "$COLOUR_WANT"
    put_kept
fi

# per-output overrides, one rule a line:  <output>  <extra args for img>
# any argument that is a file becomes that output's image, the rest are passed
# through, so a portrait screen can letterbox instead of crop, or show its own
# picture. every other output gets $WALLPAPER, in the same pass, so nothing
# fades twice
declare -A WALL_RULES=()
declare -A WALL_IMAGES=()
declare -A WALL_FITS=()
# The settings UI stores images separately so paths keep their spaces and quotes.
if [[ -f "$LUCID_DIR/wallpaper-displays.json" ]]; then
    while IFS= read -r -d '' OUT && IFS= read -r -d '' IMAGE; do
        [[ -f "$IMAGE" ]] && WALL_IMAGES["$OUT"]="$IMAGE"
    done < <(python3 - "$LUCID_DIR/wallpaper-displays.json" <<'PY'
import json
import sys
try:
    with open(sys.argv[1]) as stream:
        rules = json.load(stream)
    for output, image in rules.items():
        if isinstance(output, str) and isinstance(image, str) and '\0' not in output + image:
            sys.stdout.buffer.write(output.encode() + b'\0' + image.encode() + b'\0')
except (OSError, ValueError, AttributeError):
    pass
PY
    )
fi
if [[ -f "$LUCID_DIR/wallpaper-layouts.json" ]]; then
    while IFS= read -r -d '' OUT && IFS= read -r -d '' FIT; do
        WALL_FITS["$OUT"]="$FIT"
    done < <(python3 - "$LUCID_DIR/wallpaper-layouts.json" <<'PY'
import json
import sys
try:
    with open(sys.argv[1]) as stream:
        rules = json.load(stream)
    for output, fit in rules.items():
        if isinstance(output, str) and '\0' not in output and fit in ('crop', 'fit'):
            sys.stdout.buffer.write(output.encode() + b'\0' + fit.encode() + b'\0')
except (OSError, ValueError, AttributeError):
    pass
PY
    )
fi
if [[ -f "$WALL_RULES_FILE" ]]; then
    while read -r RULE_OUT RULE_ARGS; do
        [[ -z "${RULE_OUT:-}" || "$RULE_OUT" == \#* ]] && continue
        WALL_RULES["$RULE_OUT"]="$RULE_ARGS"
    done < "$WALL_RULES_FILE"
fi

OUTPUTS=()
if [[ $(( ${#WALL_RULES[@]} + ${#WALL_IMAGES[@]} + ${#WALL_FITS[@]} )) -gt 0 ]] && command -v hyprctl &>/dev/null; then
    while read -r NAME; do
        [[ -n "$NAME" ]] && OUTPUTS+=("$NAME")
    done < <(hyprctl monitors | awk '/^Monitor /{print $2}')
fi

if [[ ${#OUTPUTS[@]} -eq 0 ]]; then
    set_output "$WALLPAPER" ""
else
    for OUT in "${OUTPUTS[@]}"; do
        OUT_IMG="$WALLPAPER"
        OUT_ARGS=()
        for ARG in ${WALL_RULES[$OUT]:-}; do
            ARG="${ARG/#\~/$HOME}"
            if [[ -f "$ARG" ]]; then
                OUT_IMG="$ARG"
            else
                OUT_ARGS+=("$ARG")
            fi
        done
        if [[ -n "${WALL_IMAGES[$OUT]:-}" ]]; then
            OUT_IMG="${WALL_IMAGES[$OUT]}"
        fi
        if [[ -n "${WALL_FITS[$OUT]:-}" ]]; then
            FILTERED_ARGS=()
            SKIP_ARG=0
            for ARG in "${OUT_ARGS[@]}"; do
                if (( SKIP_ARG )); then SKIP_ARG=0; continue; fi
                case "$ARG" in
                    --resize|--fill-color) SKIP_ARG=1 ;;
                    --resize=*|--fill-color=*|--no-resize) ;;
                    *) FILTERED_ARGS+=("$ARG") ;;
                esac
            done
            OUT_ARGS=("${FILTERED_ARGS[@]}" --resize "${WALL_FITS[$OUT]}" --fill-color 000000)
        fi
        set_output "$OUT_IMG" "$OUT" ${OUT_ARGS[@]+"${OUT_ARGS[@]}"}
    done
fi

[[ -n "${WALL_DEMO:-}" ]] && exit 0

mkdir -p "$CACHE_DIR"
# first, so whoever reads current_wallpaper on its change finds the video already.
# the second line is what awww was given, which the player fades to when a
# video gives way to a picture
printf '%s\n%s\n' "$LIVE" "$WALLPAPER" > "$CURRENT_LIVE_FILE"
printf '%s' "$WALLPAPER" > "$CURRENT_WALL_FILE"
printf '%s' "$MODE" > "$CURRENT_MODE_FILE"

if [[ ${#FIT_TODO[@]} -gt 0 ]]; then
    # once a browse has moved on, and one picture at a time: a burst through the
    # strip used to start a full-size resize for every picture it passed
    mkdir -p "$FIT_DIR"
    ( sleep 3; flock "$FIT_DIR/.lock" nice -n 19 ionice -c 3 env MAGICK_THREAD_LIMIT=2 \
        bash -c "$(declare -f fit_key make_fit_copies); FIT_DIR='$FIT_DIR' FIT_SIZE='$FIT_SIZE' make_fit_copies \"\$@\"" _ "${FIT_TODO[@]}" \
    ) &>/dev/null &
fi

# the picture is up, and so is its palette if it had one kept; everything below
# re-derives colours, and that is what stuttered the whole desktop. browsing
# the wallpaper strip sets a picture every half second or so, so the work is
# split by who is looking at it:
#
#   colours   the palette the shell reads, worked out once no new picture has
#             been asked for in COLOUR_SETTLE. a picture only passed through
#             never reaches imagemagick. it goes up only if it differs from
#             what is up (a kept palette usually is it already), and is kept
#   apps      everything else: kitty, vscodium, discord, spotify, steam, the gtk
#             theme bounce (which restyles every gtk, firefox and electron
#             window there is) and the login screen. nobody sees those while
#             browsing, so they wait for APPS_SETTLE of quiet and run once
#
# and three guards on both:
#
#   low priority, two threads   imagemagick takes every core by default, and
#                               eight busy cores starve hyprland and the shell
#                               of frames however cheap their own work is
#   one at a time, newest wins  overlapping runs multiplied the work
#   skip when nothing moved     same theme, mode and picture means the colours
#                               on disk are already the right ones

settle() {
    # returns once nothing new has been asked for in $1 seconds. with "colours"
    # also as soon as a picture whose colours are not done has been: the apps
    # wait for quiet, a new picture's colours must not wait for the apps
    local left
    while :; do
        left=$(awk -v now="$EPOCHREALTIME" -v s="$1" \
            -v at="$(stat -c %.3Y "$COLOUR_WANT" 2>/dev/null || echo 0)" \
            'BEGIN { d = at + s - now; printf "%.3f", (d > 0 && d <= s) ? d : 0 }')
        [[ "$left" == "0.000" ]] && return 0
        if [[ "${2:-}" == colours ]]; then
            cmp -s "$COLOUR_WANT" "$COLOUR_DONE" || return 0
            # a tenth of a second at a time, so a new picture is seen within one
            (( 10#${left/./} > 100 )) && left=0.100
        fi
        sleep "$left"
    done
}

same_picture() {
    # the newest request keeps the picture last derived and only moves the theme
    # or the mode: a single click rather than a browse, so it need not wait
    [[ -f "$COLOUR_DONE" && "$(sed -n '3,4p' "$COLOUR_WANT")" == "$(sed -n '3,4p' "$COLOUR_DONE")" ]]
}

superseded() {
    # a newer picture was asked for while this one was being worked out
    ! cmp -s "$COLOUR_WANT" "$SNAP"
}

hypr_reload() {
    # in turn with the pointer's setcursors, which are recolouring it right now:
    # a reload can set the cursor plugin loading its copy of the theme, and a
    # setcursor meanwhile takes Hyprland down (#142)
    local ct="$HOME/.config/quickshell/lucidprefs/cursortheme.py"
    if [[ -f "$ct" ]] && command -v python3 &>/dev/null; then
        python3 "$ct" reload &>/dev/null || true
    else
        hyprctl reload &>/dev/null || true
    fi
}

# derive_colours sets this instead of returning non-zero, which set -e would
# turn into an exit
SKIPPED=0

put_derived() {
    # file theme mode picture: the palette just worked out goes up for the
    # shell, unless a newer picture was asked for meanwhile (whose own palette
    # may well be up already), and is kept for the next time this one is set
    exec 8>"$PALETTE_LOCK"
    flock 8
    if superseded; then
        SKIPPED=1
    else
        palette_put "$1" || echo "warning: could not put the palette up" >&2
    fi
    exec 8>&-
    # it is this picture's palette either way
    palette_keep "$@" || true
}

derive_colours() {
    local theme="$1" mode="$2" wallpaper="$3"
    local wal_args=() name
    SKIPPED=0

    case "$theme" in
    matugen)
        if ! command -v matugen &>/dev/null; then
            echo "warning: matugen not installed, colours unchanged" >&2
            return 0
        fi
        superseded && { SKIPPED=1; return 0; }
        if [[ -x "$LUCID_DIR/render-templates.sh" ]]; then
            # matugen only works out the scheme. the shell's own template is
            # rendered from it here, every other one in the apps stage
            mkdir -p "$(dirname "$SCHEME")"
            if matugen_scheme "$wallpaper" "$mode" "$SCHEME"; then
                superseded && { SKIPPED=1; return 0; }
                rm -f "$DERIVED"
                "${LOW[@]}" "$LUCID_DIR/render-templates.sh" "$SCHEME" "$mode" matugen \
                    --only-output "$SHELL_PALETTE" --shell-to "$DERIVED" || true
                if [[ -s "$DERIVED" ]]; then
                    put_derived "$DERIVED" "$theme" "$mode" "$wallpaper"
                fi
                rm -f "$DERIVED"
            else
                rm -f "$SCHEME"
                echo "warning: matugen could not read $wallpaper, colours unchanged" >&2
            fi
        else
            # no renderer: matugen renders every template in one go, so the
            # apps stage is left only the login screen and the prompt
            "${LOW[@]}" matugen image "$wallpaper" -m "$mode" --source-color-index 0
            hypr_reload
        fi
        ;;
    pywal)
        if ! command -v wal &>/dev/null; then
            echo "warning: pywal not installed, colours unchanged" >&2
            return 0
        fi
        # -n leaves the wallpaper alone, it is already set above; -l extracts a
        # light terminal palette, which is what the light branch of the generator
        # expects to be handed
        wal_args=(-i "$wallpaper" -n -s -t -e -q)
        [[ "$mode" == "light" ]] && wal_args+=(-l)
        "${LOW[@]}" wal "${wal_args[@]}" || echo "warning: wal failed" >&2
        if "${LOW[@]}" "$LUCID_DIR/gen-pywal-palette.py" "$mode"; then
            # the palette the generator just wrote for this mode, which is the
            # one apply-theme.sh would hand the shell
            name=quickshell.json
            [[ "$mode" == "light" ]] && name=quickshell-light.json
            put_derived "$LUCID_DIR/themes/pywal/$name" "$theme" "$mode" "$wallpaper"
        else
            echo "warning: pywal palette generation failed" >&2
        fi
        ;;
    *)
        # a static theme owns its palette; only the login screen's copy of the
        # wallpaper moves, and that is the apps stage's
        echo "static theme ($theme) — colours unchanged"
        ;;
    esac
}

apply_apps() {
    local theme="$1" mode="$2"

    case "$theme" in
    matugen)
        if [[ -x "$LUCID_DIR/render-templates.sh" && -s "$SCHEME" ]]; then
            # every template, the shell's into a file nobody reads: the record
            # Settings shows stays whole, and the shell keeps what the colour
            # stage put up, or what a newer picture put up since. the renderer
            # reloads hyprland if a template wrote its colours
            "${LOW[@]}" "$LUCID_DIR/render-templates.sh" "$SCHEME" "$mode" matugen \
                --shell-to "$DERIVED" || true
            rm -f "$DERIVED"
        fi
        # matugen writes the palette from its own templates and never reaches
        # apply-theme.sh, so this is the only place the login screen can follow it
        "${LOW[@]}" "$LUCID_DIR/sync-sddm.sh" 2>/dev/null || true
        # the prompt too: a template would own the whole file, this only its palette
        "${LOW[@]}" "$LUCID_DIR/sync-starship.sh" 2>/dev/null || true
        ;;
    pywal)
        "${LOW[@]}" "$LUCID_DIR/apply-theme.sh" --apps-only pywal "$mode" \
            || echo "warning: could not mirror the pywal palette" >&2
        hypr_reload
        ;;
    *)
        # the palette stays put but the login screen still carries the wallpaper
        "${LOW[@]}" "$LUCID_DIR/sync-sddm.sh" 2>/dev/null || true
        ;;
    esac
}

exec 9>"$COLOUR_LOCK"
# waiting is what makes the hand-off race-free: a run that gave up here would
# have to hope the holder reads the request it wrote a moment ago
if ! flock -w 120 9; then
    echo "colours: another run still has the lock, left it the request" >&2
    exit 0
fi

# no palette on disk at all means the record of what was derived is worthless
[[ -f "$SHELL_PALETTE" ]] || rm -f "$COLOUR_DONE" "$APPS_DONE"

# whoever holds the lock works on the newest request, not its own, so a burst
# of previews costs one run of each stage, not one run each
SNAP=""
trap 'rm -f "$SNAP"' EXIT
while :; do
    while ! cmp -s "$COLOUR_WANT" "$COLOUR_DONE"; do
        same_picture || settle "$COLOUR_SETTLE"
        SNAP=$(mktemp "$CACHE_DIR/lucid-colours.XXXXXX")
        cp "$COLOUR_WANT" "$SNAP"
        mapfile -t WANT < "$SNAP"
        derive_colours "${WANT[0]}" "${WANT[1]}" "${WANT[3]}" 9>&-
        if [[ $SKIPPED -eq 1 ]]; then
            # wal already rewrote its cache for the skipped picture, so even a
            # request matching the last applied one has to be derived again
            rm -f "$SNAP" "$COLOUR_DONE"
        else
            mv "$SNAP" "$COLOUR_DONE"
        fi
    done
    cmp -s "$COLOUR_DONE" "$APPS_DONE" && break
    settle "$APPS_SETTLE" colours
    # a newer picture came in meanwhile, and its colours come first
    cmp -s "$COLOUR_WANT" "$COLOUR_DONE" || continue
    mapfile -t DONE < "$COLOUR_DONE"
    # 9>&- so that whatever apply-theme.sh leaves running in the background
    # (spicetify, matugen for steam) cannot hold the lock open after this exits
    apply_apps "${DONE[0]}" "${DONE[1]}" 9>&-
    cp "$COLOUR_DONE" "$APPS_DONE"
done

echo "done: $WALLPAPER ($MODE, theme: $CURRENT_THEME)"
