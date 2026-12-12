# Local plugin API (version 1)

Plugins are directories in `~/.config/lucid/plugins/<id>/`. Each directory has
a `plugin.json`. Plugins start disabled. Enable them in Settings → Extensions;
this loads their code with the same permissions as the shell. There is no
automatic download or background update of third-party code.

```json
{
  "apiVersion": 1,
  "name": "Example",
  "description": "A bar item and launcher command",
  "bar": "Bar.qml",
  "entry": "Main.qml",
  "settings": "Settings.qml",
  "commands": [
    {
      "id": "system-info",
      "name": "System information",
      "description": "Open the system information page",
      "icon": "computer",
      "argv": ["qs", "ipc", "call", "settings", "show", "systeminfo"]
    }
  ]
}
```

All three QML entries are optional. Files must resolve inside the plugin's own
directory, including through symlinks. `bar` is a QtQuick Item with an
`implicitWidth`; the host supplies its height. Bar items appear together in the
Extensions module, which can be positioned or hidden in Settings → Bar.
`entry` is loaded once in the main shell and can own a Scope, timers, IPC
handlers, or desktop widget windows. `settings` is loaded on the Extensions
page while the plugin is enabled; its root Item should supply `implicitHeight`.
Use `import qs` for Theme, I18n and shell singletons, and `import qs.lucidprefs`
for settings controls. These imports provide the current shell API, not a
separate plugin sandbox.

Commands join the launcher's normal and `>` command searches. `argv` is an
argument array, never interpreted as a shell command. Command IDs are namespaced
as `plugin:<directory>:<command>`. Disabling a plugin removes its commands and
destroys its loaded QML objects. Plugins must clean up any external processes
they start themselves.

After installing or changing a manifest, press Refresh or run:

```sh
qs ipc call plugins reload
```

For a QML source change, disable and re-enable the plugin after a shell restart
if Qt still has the old component cached. The bundled `example` directory can
be copied into the plugin folder for a small working bar/launcher example.
