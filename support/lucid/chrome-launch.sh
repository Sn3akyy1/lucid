#!/usr/bin/env bash
# chrome-launch.sh [chrome arguments...]
#
# launches Google Chrome with a managed BrowserThemeColor policy masked out.
# another shell (caelestia) writes that policy as root, pinning a fixed dark
# frame colour; Chrome then stays dark in light mode no matter what the desktop
# says. Lucid themes apps through the portal, so Chrome should follow the
# system itself. masking the policy file in a private mount namespace needs no
# root and leaves every other managed policy in place.
#
# installed as ~/.local/bin/google-chrome-stable and called from Lucid's
# google-chrome.desktop entry, so launcher, dock and terminal all come through
# here. without such a policy, bwrap, or user namespaces, Chrome runs normally.

set -u

chrome="/usr/bin/google-chrome-stable"
[[ -x "$chrome" ]] || chrome="/opt/google/chrome/google-chrome"
[[ -x "$chrome" ]] || chrome="/opt/google/chrome/chrome"

policy_dir="/etc/opt/chrome/policies/managed"
masked=()
if [[ -d "$policy_dir" ]]; then
    for f in "$policy_dir"/*.json; do
        [[ -f "$f" && -r "$f" ]] || continue
        # BrowserThemeColor is the one that overrides the light/dark scheme
        grep -q '"BrowserThemeColor"' "$f" 2>/dev/null || continue
        masked+=("$f")
    done
fi

if (( ${#masked[@]} )); then
    runtime="${XDG_RUNTIME_DIR:-$HOME/.cache/lucid}"
    [[ -d "$runtime" ]] || mkdir -p "$runtime"
    empty="$runtime/lucid-empty-chrome-policy.json"
    printf '{}\n' > "$empty"
    if command -v bwrap >/dev/null 2>&1 && bwrap --dev-bind / / true >/dev/null 2>&1; then
        args=(--dev-bind / /)
        for f in "${masked[@]}"; do
            args+=(--bind "$empty" "$f")
        done
        exec bwrap "${args[@]}" "$chrome" "$@"
    fi
fi

exec "$chrome" "$@"
