# Desktop additions

- **Settings → Theme → Wallpaper by display:** select an image for each
  connected output, with separate Fill display / Fit entire image controls for
  static images on landscape and portrait screens. Reset follows the main
  wallpaper and clears that output's placement override. Images persist in
  `~/.config/lucid/wallpaper-displays.json`; placement is stored in
  `~/.config/lucid/wallpaper-layouts.json`. Existing `wallpaper-outputs.conf`
  options remain supported; a UI image override takes priority over that
  output's image. The main wallpaper still supplies the desktop palette.
  Video wallpapers remain on outputs that follow the main wallpaper.
- **Settings → Default applications:** choose applications registered for web
  links, folders, text, PDF, images, video and audio. Uses the normal desktop
  MIME associations, including HTTP and HTTPS for browsers.
- **Settings → Idle → Power source:** optionally use different dim, lock,
  screen-off and suspend times on mains power. Existing times remain the battery
  profile. The existing “Suspend on mains power too” switch still controls
  whether automatic suspend is allowed on AC. Desktop machines retain the
  existing profile.
- **Settings → Screenshots → Instant replay:** start an explicitly enabled
  30–120-second replay buffer on one output, with 30 or 60 FPS and optional
  system audio. Requires the optional `gpu-screen-recorder` package and working
  screen-capture/encoder support for the selected output. Nothing is recorded at
  login. Files go to `<recording folder>/Replays`; a notification is emitted by
  the recorder's successful-save callback. Normal recording and replay are
  mutually exclusive. The buffer stops when the shell exits. Stopping does not
  implicitly save the buffer; press Save first to keep the current moments.
- **Settings → Extensions:** local QML extensions with bar items, launcher
  commands, desktop components and settings. See [plugin API](plugins/README.md).
- **Settings → Notifications → Coding agents:** opt in to Codex completion
  notifications and Claude Code Stop hooks. The helper creates a one-time
  `.lucid-notify-backup` next to modified settings, preserves unrelated settings
  and hooks, and refuses to replace an existing custom Codex notifier. It covers
  `$CODEX_HOME`, `~/.codex`, an existing `~/.codex-cli`, and
  `$CLAUDE_CONFIG_DIR` (default `~/.claude`). Restart existing agent sessions after
  setup. Native terminal notifications and shell quiet-hours rules are unchanged.
  Prompts and answers are not included in desktop messages.

## IPC

```sh
qs ipc call replay start DP-1
qs ipc call replay save
qs ipc call replay stop
qs ipc call replay status
qs ipc call plugins list
qs ipc call plugins reload
```

Bind `qs ipc call replay save` to a key in Settings → Keybinds if desired.
No shipped or user keybinds are changed by these additions.
