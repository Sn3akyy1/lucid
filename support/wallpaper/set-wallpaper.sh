#!/usr/bin/env bash
# set-wallpaper.sh <path-to-image-or-video> [dark|light|auto]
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
# the wallpaper is set first because it is the only step you actually see.
# ~/.config/lucid/wallpaper-outputs.conf, if it exists, overrides single outputs.

set -euo pipefail

WALLPAPER="${1:-}"
CACHE_DIR="$HOME/.cache"
CURRENT_WALL_FILE="$CACHE_DIR/current_wallpaper"
CURRENT_LIVE_FILE="$CACHE_DIR/current_live_wallpaper"
CURRENT_THEME_FILE="$CACHE_DIR/current_theme"
CURRENT_MODE_FILE="$CACHE_DIR/current_mode"
LUCID_DIR="$HOME/.config/lucid"
WALL_RULES_FILE="$LUCID_DIR/wallpaper-outputs.conf"

CURRENT_THEME="$(cat "$CURRENT_THEME_FILE" 2>/dev/null || echo matugen)"
MODE="${2:-}"
if [[ -z "$MODE" ]]; then
    if grep -qE '"autoColorMode"[[:space:]]*:[[:space:]]*true' "$HOME/.config/quickshell/lucidprefs/prefs.json" 2>/dev/null; then
        MODE=auto
    else
        MODE="$(cat "$CURRENT_MODE_FILE" 2>/dev/null || echo dark)"
    fi
fi

usage() {
    echo "usage: $(basename "$0") <path-to-image-or-video> [dark|light|auto]"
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
if [[ "${WALLPAPER,,}" =~ \.(mp4|webm|mkv|mov|m4v)$ ]]; then
    command -v ffmpeg &>/dev/null || { echo "error: a video wallpaper needs ffmpeg" >&2; exit 1; }
    LIVE="$WALLPAPER"
    FRAME_DIR="$CACHE_DIR/lucid/live-frames"
    FRAME="$FRAME_DIR/$(printf '%s|%s' "$LIVE" "$(stat -c %Y "$LIVE" 2>/dev/null || echo 0)" | sha1sum | cut -c1-16).jpg"
    if [[ ! -f "$FRAME" ]]; then
        mkdir -p "$FRAME_DIR"
        if ! ffmpeg -v error -y -i "$LIVE" -frames:v 1 -q:v 2 "$FRAME.$$.jpg" </dev/null; then
            rm -f "$FRAME.$$.jpg"
            echo "error: could not read a frame from $LIVE" >&2
            exit 1
        fi
        mv -f "$FRAME.$$.jpg" "$FRAME"
    fi
    touch "$FRAME"
    find "$FRAME_DIR" -type f -mtime +60 -delete 2>/dev/null || true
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
fi

# per-output overrides, one rule a line:  <output>  <extra args for img>
# any argument that is a file becomes that output's image, the rest are passed
# through, so a portrait screen can letterbox instead of crop, or show its own
# picture. every other output gets $WALLPAPER, in the same pass, so nothing
# fades twice
declare -A WALL_RULES=()
if [[ -f "$WALL_RULES_FILE" ]]; then
    while read -r RULE_OUT RULE_ARGS; do
        [[ -z "${RULE_OUT:-}" || "$RULE_OUT" == \#* ]] && continue
        WALL_RULES["$RULE_OUT"]="$RULE_ARGS"
    done < "$WALL_RULES_FILE"
fi

OUTPUTS=()
if [[ ${#WALL_RULES[@]} -gt 0 ]] && command -v hyprctl &>/dev/null; then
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
        set_output "$OUT_IMG" "$OUT" ${OUT_ARGS[@]+"${OUT_ARGS[@]}"}
    done
fi

[[ -n "${WALL_DEMO:-}" ]] && exit 0

# decided here rather than by the shell afterwards: a second run to switch the
# mode would put the picture up again, dropping a video for its frame and pulling
# the picker back to a picture it has moved past
if [[ "$MODE" == auto ]]; then
    MODE=$("$LUCID_DIR/wallpaper-mode.sh" "$WALLPAPER" 2>/dev/null) || MODE=""
    [[ "$MODE" == light || "$MODE" == dark ]] || MODE="$(cat "$CURRENT_MODE_FILE" 2>/dev/null || echo dark)"
    [[ "$MODE" == light ]] || MODE=dark
fi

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

# the picture is up; everything below only re-derives colours, and that is what
# stuttered the whole desktop. browsing the wallpaper strip sets a picture every
# half second or so, so the work is split by who is looking at it:
#
#   colours   the palette the shell reads, worked out once no new picture has
#             been asked for in COLOUR_SETTLE. a picture only passed through
#             never reaches imagemagick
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
COLOUR_LOCK="$CACHE_DIR/lucid-colours.lock"
COLOUR_WANT="$CACHE_DIR/lucid-colours.want"
COLOUR_DONE="$CACHE_DIR/lucid-colours.done"
APPS_DONE="$CACHE_DIR/lucid-colours.apps"
# matugen's scheme for the picture last derived, which the apps stage renders from
SCHEME="$CACHE_DIR/lucid/wallpaper-scheme.json"
SHELL_PALETTE="$CACHE_DIR/quickshell/matugen.json"
COLOUR_SETTLE=0.9
APPS_SETTLE=3

export MAGICK_THREAD_LIMIT="${MAGICK_THREAD_LIMIT:-2}"
export OMP_NUM_THREADS="${OMP_NUM_THREADS:-2}"
LOW=(nice -n 19)
command -v ionice &>/dev/null && LOW+=(ionice -c 3)

# the mtime is in there so that overwriting a wallpaper in place still counts
# as a change; nothing else about the request can move the palette. the file's
# own mtime is when the newest request came in, which is what settle waits on
{
    printf '%s\n' "$CURRENT_THEME" "$MODE"
    stat -c %Y "$WALLPAPER" 2>/dev/null || echo 0
    printf '%s\n' "$WALLPAPER"
} > "$COLOUR_WANT"

settle() {
    # returns once nothing new has been asked for in $1 seconds
    local left
    while :; do
        left=$(awk -v now="$EPOCHREALTIME" -v s="$1" \
            -v at="$(stat -c %.3Y "$COLOUR_WANT" 2>/dev/null || echo 0)" \
            'BEGIN { d = at + s - now; printf "%.3f", (d > 0 && d <= s) ? d : 0 }')
        [[ "$left" == "0.000" ]] && return 0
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

derive_colours() {
    local theme="$1" mode="$2" wallpaper="$3"
    local wal_args=()
    SKIPPED=0

    case "$theme" in
    matugen)
        if ! command -v matugen &>/dev/null; then
            echo "warning: matugen not installed, colours unchanged" >&2
            return 0
        fi
        superseded && { SKIPPED=1; return 0; }
        # --source-color-index keeps it non-interactive, so it can't hang on a
        # picker prompt it will never receive from a keybind
        if [[ -x "$LUCID_DIR/render-templates.sh" ]]; then
            # the scheme type, contrast and starting colour set in Settings -> Colours
            local MATUGEN_SCHEME=scheme-tonal-spot MATUGEN_CONTRAST=0 SOURCE_INDEX=0
            if [[ -f "$LUCID_DIR/matugen-options.sh" ]]; then
                # shellcheck source=../lucid/matugen-options.sh
                . "$LUCID_DIR/matugen-options.sh"
                SOURCE_INDEX=$(matugen_source_index "$wallpaper")
            fi
            # matugen only works out the scheme. the shell's own template is
            # rendered from it here, every other one in the apps stage
            mkdir -p "$(dirname "$SCHEME")"
            scheme_from() {
                "${LOW[@]}" matugen image "$wallpaper" -m "$mode" -t "$MATUGEN_SCHEME" --contrast "$MATUGEN_CONTRAST" \
                    --source-color-index "$1" --dry-run --json hex --include-image-in-json true -q > "$SCHEME.tmp"
            }
            # an index past the colours this image has falls back to its most
            # dominant, quietly: matugen's complaint about it is expected
            if { [[ "$SOURCE_INDEX" != 0 ]] && scheme_from "$SOURCE_INDEX" 2>/dev/null; } || scheme_from 0; then
                mv -f "$SCHEME.tmp" "$SCHEME"
                superseded && { SKIPPED=1; return 0; }
                "${LOW[@]}" "$LUCID_DIR/render-templates.sh" "$SCHEME" "$mode" matugen \
                    --only-output "$SHELL_PALETTE" || true
            else
                rm -f "$SCHEME.tmp" "$SCHEME"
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
            superseded && { SKIPPED=1; return 0; }
            "${LOW[@]}" "$LUCID_DIR/apply-theme.sh" --shell-only pywal "$mode" \
                || echo "warning: could not apply the pywal palette" >&2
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
            # every template, the shell's again among them: an identical palette
            # costs the shell nothing, and the record Settings shows stays whole.
            # the renderer reloads hyprland if a template wrote its colours
            "${LOW[@]}" "$LUCID_DIR/render-templates.sh" "$SCHEME" "$mode" matugen || true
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
    settle "$APPS_SETTLE"
    # a newer picture came in meanwhile, and its colours come first
    cmp -s "$COLOUR_WANT" "$COLOUR_DONE" || continue
    mapfile -t DONE < "$COLOUR_DONE"
    # 9>&- so that whatever apply-theme.sh leaves running in the background
    # (spicetify, matugen for steam) cannot hold the lock open after this exits
    apply_apps "${DONE[0]}" "${DONE[1]}" 9>&-
    cp "$COLOUR_DONE" "$APPS_DONE"
done

echo "done: $WALLPAPER ($MODE, theme: $CURRENT_THEME)"
