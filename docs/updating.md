# Updating Telegram Desktop

Tilegram is a patch on top of one Telegram Desktop tag, written in
`TDESKTOP_VERSION`. Every update costs conflicts, a long build and a live
check, so the rule is:

**Update rarely and only when it's needed:** a security fix, a Telegram API
change that breaks the client, or a large new feature worth the work. Not
every release.

## What Tilegram touches in Telegram

Almost all of Tilegram lives in its own files, which never conflict:
`Telegram/SourceFiles/tilegram/` and `Telegram/cmake/tilegram.cmake`. Telegram's
own files carry only hooks:

| File | What for |
| --- | --- |
| `mainwidget.cpp`, `.h` | Hands the chat area to the workspace: tray height, the chat list only on demand, the history widget's geometry. The biggest part and most of the conflicts |
| `history/history_widget.cpp`, `.h` | No background without a chat, the panel's fill, the emoji button toggles the stickers tile |
| `window/section_widget.cpp` | Calls `Tilegram::PaintSectionWallpaper` |
| `window/notifications_manager.h` | Offers notifications to the shell as toasts |
| `window/main_window.cpp`, `mainwindow.cpp` | Translucent, frameless window when the customization is found |
| `window/window_session_controller.cpp` | No folders sidebar in the workspace |
| `core/application.cpp` | Font and chat shape read before styles start |
| `core/shortcuts.cpp` | Frees Alt+Up and Alt+Down for binds |
| `settings/sections/settings_main.cpp` | The Tilegram button in settings |
| `platform/linux/specific_linux.cpp`, `platform/win/specific_win.cpp` | Tilegram's own profile folder |
| `CMakeLists.txt` | One `include(cmake/tilegram.cmake)` |
| `lib_ui` (`patches/lib_ui.patch`) | A small change in the submodule |

When adding something, keep to this: logic goes to `tilegram/`, a Telegram
file gets a call or a property check, not a block of code.

## Steps

1. Pick the tag: the oldest one that has what you need.
2. `./update-tdesktop.sh <tag>`. It refuses if `patches/` are behind
   `tdesktop/void-build`; then run `./export-patches.sh` and commit first.
   It tags the current state as `tilegram-before-<tag>`, puts the branch on
   the new tag and applies the whole patch at once with a 3-way merge.
3. Resolve the conflicts it lists (`<<<<<<<` markers). Most are in
   `mainwidget.cpp`: keep Telegram's new code and put the Tilegram hook back
   into it.
4. Build with `./build.sh`. Code in `tilegram/` that uses Telegram's
   internal API may stop compiling; fix it there.
5. Tests: `ctest --test-dir tdesktop/out/customization --output-on-failure`
   (see [development.md](development.md)).
6. Check live (below).
7. Commit in `tdesktop/void-build`, `./export-patches.sh`, commit
   `patches/` and `TDESKTOP_VERSION` here.

The 7.0.4 → 7.5.2 update (2026-12-09): 14 conflicts in four files
(`mainwidget.cpp` 11, `shortcuts.cpp`, `main_window.cpp`,
`section_widget.cpp` one each). Then, in the build and live:
- 7.5 needs Rust libraries, a newer WebRTC (tg_owt) and FFmpeg 8:
  `build-rust-deps.sh`, `build-webrtc.sh`, `build-ffmpeg.sh` build them at
  the revisions in Telegram's Docker file.
- `listPaintEmpty` takes `QPainter&` instead of `Painter&`.
- The main window is drawn through QRhi, Vulkan where it works; QML must
  use the same graphics API (`MakeShell` in `host.cpp`).
- Chats open through a new section ("New chat view", on by default) that
  bypasses HistoryWidget: off while Tilegram runs (`mainwidget.cpp`).
- lib_ui passes pango's include dirs with `/usr/include` to one file, which
  breaks `#include_next <math.h>`: filtered out in `lib_ui/CMakeLists.txt`.

## Live check

- The window: transparent, no frame, the tray on its edge.
- Chats open as panels, split, close, swap and resize with the mouse; focus
  moves with binds and follows the mouse.
- Inactive panels stay live: new messages, header, "typing…".
- The chat list (`chat_list`), search, forwarding a message (the list opens
  for choosing a chat).
- Toasts: reply, Mark as read, reactions.
- The stickers tile sends to the chat clicked last; the emoji button toggles
  it.
- Wallpaper: Telegram's, `wallpaper_opacity`, your own picture.
- The Tilegram page in settings, the theme menu, `tilegramctl`.
- Telegram's own settings, calls, media viewer: nothing covers them.

## Going back

```sh
git -C tdesktop/void-build switch -C tilegram-void tilegram-before-<tag>
git -C tdesktop/void-build submodule update --recursive
git -C tdesktop/void-build/Telegram/lib_ui apply ../../../../patches/lib_ui.patch
git checkout TDESKTOP_VERSION
```
