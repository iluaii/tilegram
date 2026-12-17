# Development

## Repository layout

There's no copy of Telegram Desktop here — only what Tilegram changes in it:

- `TDESKTOP_VERSION` — the Telegram Desktop tag Tilegram is built on (now `v7.5.2`); the scripts read it from there;
- `patches/tdesktop.patch` — all tdesktop changes against that tag, including Tilegram's code in `Telegram/SourceFiles/tilegram/` and `Telegram/cmake/tilegram.cmake`;
- `patches/lib_ui.patch` — a change to the `Telegram/lib_ui` submodule against the revision pinned by that tag;
- `patches/tg_owt.patch` — a fix to Telegram's WebRTC (tg_owt), applied by `build-webrtc.sh` on top of the revision Telegram's build uses: camera enumeration leaked a file descriptor for every V4L2 node without video capture (a webcam's metadata node, for one);
- `customization/` — the built-in QML shell, `defaults.toml`, themes, widgets, examples, the preview and tests.

`./fetch-source.sh` clones that tag of tdesktop into `tdesktop/void-build` (the `tdesktop/` folder is in `.gitignore`) and applies the patches. Changes to tdesktop are made there: commit them in `tdesktop/void-build`, then `./export-patches.sh` updates `patches/`, and you commit those here. Moving to a newer Telegram Desktop: [updating.md](updating.md).

Everything is written in English: code comments, docs, comments in TOML and QML, script messages. Commit subjects are one short English line.

## Code

Tilegram's code lives in `Telegram/SourceFiles/tilegram/`:

| File | What it does |
| --- | --- |
| `config` | Parses TOML: defaults, the user config, themes, `settings.toml`, `source`, `$vars`, binds and commands, with errors pointing at file and line |
| `shell` | Loads the QML shell, exposes the `tilegram` object and QML types, runs binds and commands, the tilegramctl socket |
| `workspace` | The tiling tree: panels, splits, focus, desks, animations, mouse drag and resize |
| `host` | Connects all of that to Telegram: chats, folders, unread counters, toasts, live panels, layout saving |
| `live_chat` | An inactive panel: a live message list of its chat with its own theme |
| `settings_section` | The Tilegram page in Telegram's settings |
| `telegram_theme`, `recolor` | Recoloring Telegram's theme with the palette |
| `startup` | Finding the customization and config folders, the chat shape read before styles start |
| `sounds` | Action sounds on Telegram's audio engine |
| `control`, `tilegramctl` | The local socket and its command-line client |
| `widget_types`, `system_stats` | `Socket`, `Media`, `SystemStats` for widgets |
| `wallpaper` | The chat background with `[chat]` wallpaper settings |

The rest of the patch touches Telegram in a few places (the full list is in [updating.md](updating.md)): `MainWidget` hands the chat area to the workspace, `HistoryWidget` draws nothing without a chat, the notification manager offers notifications to the shell as toasts, and the Linux and Windows platform code gives Tilegram its own profile folder.

## Tests and preview

The config and shell tests and the shell preview with demo chats build without Telegram and without an account. They need CMake, Ninja, Qt 6 Quick Widgets and toml++, plus Tilegram's sources from `tdesktop/void-build`, so run `./fetch-source.sh` first.

```sh
cmake -S customization -B tdesktop/out/customization -G Ninja
cmake --build tdesktop/out/customization
ctest --test-dir tdesktop/out/customization --output-on-failure
```

On 2,000 chats the tests check how many tray rows and images update when a counter or photo changes, how many chats the tray shows (`visible_chats`) and that its items and islands stay inside it, as well as errors with line numbers, `source`, variables, binds, QML reloads, the workspace, widgets, toasts and key handling. More on the preview in the README, section Preview.

## Building the client

`./build.sh` builds on Void Linux with system libraries. It runs at low priority with 3 jobs: tdesktop compiles at 1–1.5 GB of memory per job, and a fully parallel build can freeze a desktop.
