# Widget examples

Each file is a ready widget and a sample of one of the types available in QML.
Copy the one you want into `~/.config/tilegram/widgets/` (on Windows
`%LOCALAPPDATA%\tilegram\widgets\`) and open it with `widget <name>`, a bind
or a `widget:<name>` tray item. Edits to the file are picked up at once.
Settings go to `[widgets.<name>]` of your `config.toml`; each file lists
them at the top.

| File | What it shows | Built on |
|---|---|---|
| `command.qml`, `command.bar.qml` | Any command's output on a timer, the first line in the tray | `Process` |
| `todo.qml` | A todo list in a text file: `[ ] task`, `[x] done` | `File` |
| `json.qml` | Fields from JSON over HTTP: repository stars, a rate, a status | `XMLHttpRequest` |
| `pomodoro.qml` | A 25/5 timer with a system notification | `Timer`, `Process` |
| `battery.qml` | Battery charge and state from UPower, live (Linux) | `DBus` |
| `websocket.qml`, `websocket.bar.qml` | A live WebSocket feed: numbers as a value with a chart, text as the latest messages; the value and an arrow in the tray | `WebSocket` |

Example settings:

```toml
[widgets.command]
command = "uptime -p"
interval_s = 10

[widgets.websocket]
url = "wss://example.com/feed"
field = "text"

[widgets.json]
url = "https://api.github.com/repos/telegramdesktop/tdesktop"
fields = [{ label = "Stars", path = "stargazers_count" }]

[tray]
chats = ["pinned", "divider", "chats", "widget:command", "mode"]

[binds]
"$mod, p" = "widget pomodoro"
```

One widget can open several times with different settings:
`[widgets.disk] source = "command"`, `command = "df -h /"`.
