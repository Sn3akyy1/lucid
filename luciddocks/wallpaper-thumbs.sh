#!/usr/bin/env bash
# wallpaper-thumbs.sh <folder> [live] [--also <file>]
#
# lists the folder's pictures for the wallpaper strip, sorted, one
# "<path><TAB><thumbnail><TAB><kind><TAB><temp><TAB><subfolder>" a line. with
# "live" the videos come too, kind "video", their thumbnail cut from the first
# frame by ffmpeg. subfolder is the first folder under <folder> the file sits in,
# empty for one at the top: the picker makes a tab of each. the thumbnail is a small copy in
# ~/.cache/lucid/wallpaper-thumbs, or empty while there is none yet: those are
# made in the background, niced and one at a time, so the next listing has them.
# the strip used to decode every original, up to 8k, each time it opened.
# --also is the wallpaper in use when it lives outside the folder (set from
# lumen, say): it comes first, its line ending in "<TAB>temp", for as long as
# it is the one in use

set -uo pipefail

DIR="${1:-}"
shift || true
LIVE=""
if [[ "${1:-}" == live ]]; then
    LIVE=live
    shift
fi
ALSO=""
if [[ "${1:-}" == --also ]]; then
    ALSO="${2:-}"
fi
# twice the strip's hero card, covered rather than fitted
SIZE=680x422
THUMBS="$HOME/.cache/lucid/wallpaper-thumbs/$SIZE"

[[ -d "$DIR" ]] || exit 0

# inode, size and mtime name the copy, so a picture replaced in place gets a new one
NAMES=(-iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp')
[[ "$LIVE" == live ]] && NAMES+=(-o -iname '*.mp4' -o -iname '*.webm' -o -iname '*.mkv' -o -iname '*.mov' -o -iname '*.m4v')

is_video() {
    [[ "${1,,}" =~ \.(mp4|webm|mkv|mov|m4v)$ ]]
}

MISSING=()
# the outside one: a picture, or a video, whatever the live switch says, since
# it is on the desktop already
# the top folder and two levels of subfolders, hidden ones left out
MAXDEPTH=3
ROOT="${DIR%/}"

# where a file under the folder is listed: its first subfolder, or "" at the
# top. fails for one the listing never reaches
subfolder_of() {
    local rel="${1#"$ROOT"/}" slashes
    [[ "$rel" != "$1" && "/$rel" != */.* ]] || return 1
    slashes="${rel//[^\/]/}"
    (( ${#slashes} < MAXDEPTH )) || return 1
    [[ "$rel" == */* ]] && printf '%s' "${rel%%/*}"
    return 0
}

if [[ -n "$ALSO" && -f "$ALSO" ]] && ! subfolder_of "$ALSO" >/dev/null && [[ "${ALSO,,}" =~ \.(jpe?g|png|webp|mp4|webm|mkv|mov|m4v)$ ]]; then
    IFS=$'\t' read -r path key < <(find "$ALSO" -maxdepth 0 -printf '%p\t%i-%s-%T@\n')
    thumb="$THUMBS/$key.jpg"
    kind=""
    is_video "$path" && kind="video"
    if [[ -f "$thumb" ]]; then
        printf '%s\t%s\t%s\ttemp\t\n' "$path" "$thumb" "$kind"
    else
        printf '%s\t\t%s\ttemp\t\n' "$path" "$kind"
        MISSING+=("$path" "$thumb")
    fi
fi
while IFS=$'\t' read -r path rel key; do
    [[ -n "$path" && "/$rel" != */.* ]] || continue
    sub=""
    [[ "$rel" == */* ]] && sub="${rel%%/*}"
    thumb="$THUMBS/$key.jpg"
    kind=""
    is_video "$path" && kind="video"
    if [[ -f "$thumb" ]]; then
        printf '%s\t%s\t%s\t\t%s\n' "$path" "$thumb" "$kind" "$sub"
    else
        printf '%s\t\t%s\t\t%s\n' "$path" "$kind" "$sub"
        MISSING+=("$path" "$thumb")
    fi
done < <(find "$ROOT" -maxdepth "$MAXDEPTH" -type f \( "${NAMES[@]}" \) \
    -printf '%p\t%P\t%i-%s-%T@\n' | sort -t $'\t' -k1,1)

# the folder's palettes too, so that picking a picture recolours the shell
# together with it instead of a second or more after. set-wallpaper.sh works
# out the ones it has not kept yet, at low priority, one at a time
WALL_SCRIPT="$HOME/.config/hypr/scripts/wallpaper/set-wallpaper.sh"
if [[ -x "$WALL_SCRIPT" ]]; then
    ( "$WALL_SCRIPT" --warm ${LIVE:+--live} "$DIR" ) </dev/null &>/dev/null &
fi

(( ${#MISSING[@]} )) && command -v magick &>/dev/null || exit 0

mkdir -p "$THUMBS"
LOW=(nice -n 19)
command -v ionice &>/dev/null && LOW+=(ionice -c 3)
# detached from the listing's stdout, or the strip would wait for every copy
(
    exec 9>"$THUMBS/.lock"
    # a run already making copies; whatever it misses, the next listing hands on
    flock -n 9 || exit 0
    set -- "${MISSING[@]}"
    while (( $# >= 2 )); do
        src="$1" thumb="$2"
        shift 2
        [[ -f "$thumb" ]] && continue
        tmp="$thumb.$$.tmp.jpg"
        if is_video "$src"; then
            if command -v ffmpeg &>/dev/null && "${LOW[@]}" ffmpeg -v error -y -threads 1 -i "$src" -frames:v 1 \
                    -vf "scale=${SIZE%x*}:${SIZE#*x}:force_original_aspect_ratio=increase,crop=${SIZE%x*}:${SIZE#*x}" \
                    -q:v 3 "$tmp" </dev/null; then
                mv -f "$tmp" "$thumb"
            else
                rm -f "$tmp"
            fi
            continue
        fi
        # jpeg:size lets libjpeg decode a 4k or 8k original at a fraction of its size
        if "${LOW[@]}" env MAGICK_THREAD_LIMIT=1 \
                magick -define jpeg:size=1360x844 "$src[0]" -auto-orient -thumbnail "$SIZE^" \
                -strip -quality 90 "$tmp" 2>/dev/null; then
            mv -f "$tmp" "$thumb"
        else
            rm -f "$tmp"
        fi
    done
    find "$THUMBS" -type f -name '*.jpg' -mtime +120 -delete 2>/dev/null
) </dev/null &>/dev/null &
exit 0
