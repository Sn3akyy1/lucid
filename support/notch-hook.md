# Application notch hook (version 1)

The hook exposes connection-owned slots in Lucid's existing bar. Nothing appears
until an application opens a slot. No bar preference, module order or keybind is
changed. Slots follow the bar's current appearance, including notch mode.

Connect to the local Unix stream socket:

```text
$XDG_RUNTIME_DIR/lucid-notch.sock
```

Messages are UTF-8 JSON, one object per newline. The server greets a connection
with `{"event":"ready","version":1}`. It replies to every request with
`{"rid":...,"ok":true,"data":...}` or `{"rid":...,"ok":false,"error":"..."}`.
`rid` is optional and is copied to the reply for correlation. Click events can
arrive between replies. No commands or application code run inside the shell.

## Open and place a notch

```json
{"rid":1,"op":"open","args":{"id":"status","text":"Working","icon":"sync","after":"notifications"}}
```

The reply contains the application-local `id` and a connection-specific `key`.
Repeated `open` for the same ID replaces that connection's slot. IDs on other
connections are independent.

Fields:

| Field | Default | Meaning |
| --- | --- | --- |
| `id` | Required | 1–64 letters/digits, dots, colons, underscores or hyphens; starts with a letter/digit |
| `text` | Empty | Plain text, up to 256 characters |
| `icon` | Empty | Material symbol name; no image URL is loaded |
| `zone` | `right` | `left`, `center` or `right` |
| `index` | `-1` | Slot index in the zone; `-1` appends |
| `before` | Empty | Place immediately before an existing module key |
| `after` | Empty | Place immediately after an existing module key |
| `screen` | Empty | Output name, such as `HDMI-A-1`; empty selects the primary bar |
| `width` | `0` | Automatic width, or a fixed width of 24–600 logical pixels |
| `progress` | `-1` | Hidden, or a fraction between 0 and 1 |
| `enabled` | `true` | Accept clicks; false dims the slot |

`before` and `after` are mutually exclusive. A found anchor takes priority over
the zone/index and follows the anchor if the user moves that module. If the
anchor is not shown, the slot falls back to zone/index. Built-in anchors include
`start`, `workspaces`, `media`, `tray`, `apps`, `clock`, `window`,
`notifications`, `system`, `privacy`, and `power`. A target output must have a
Lucid bar enabled. Changing `screen` moves the slot without adding another one.

## Update, close, and receive clicks

```json
{"rid":2,"op":"update","args":{"id":"status","text":"Halfway","progress":0.5}}
{"rid":3,"op":"update","args":{"id":"status","after":"","zone":"center","index":0}}
{"rid":4,"op":"close","args":{"id":"status"}}
```

`update` changes only the supplied fields and requires an existing ID on the
same connection. Set an old anchor to `""` when switching to zone/index or to
the opposite anchor. `close` is idempotent. `{"op":"list"}` lists only the
connection's own slots; `{"op":"ping"}` returns the protocol version.

Clicks are delivered only to the owner:

```json
{"event":"click","id":"status","button":"left"}
```

Buttons are `left`, `middle`, or `right`. The application can act on the event
itself; the shell does not execute a callback command.

Keep the socket connected for as long as the slot should exist. Disconnecting
or exiting removes every slot owned by that connection. After a shell reload,
reconnect and open the desired slots again; slots are not persisted. Limits are
8 slots per connection, 64 total, and 32 connections. Messages are limited to
8192 characters per line.

## Discover and inspect

```sh
qs ipc call notch endpoint
qs ipc call notch status
```

These are read-only: they do not create a notch.

## Minimal Python integration

This is client integration code, not an autostart entry. Nothing runs until an
application explicitly connects:

```python
import json
import os
import socket

with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as connection:
    connection.connect(os.path.join(os.environ["XDG_RUNTIME_DIR"], "lucid-notch.sock"))
    stream = connection.makefile("r", encoding="utf-8")
    print(json.loads(stream.readline()))  # ready
    connection.sendall((json.dumps({
        "rid": 1,
        "op": "open",
        "args": {"id": "status", "text": "Working", "after": "notifications"},
    }) + "\n").encode())
    for line in stream:
        event = json.loads(line)
        # Dispatch replies and click events in the application's event loop.
        print(event)
```
