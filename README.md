<p align="center"><img src="assets/logo.svg" width="128" alt="Tilegram logo"></p>

# Tilegram

Tilegram is a Telegram Desktop fork in the spirit of Linux tiling window managers. Several chats sit side by side in one window: panels share the space, focus moves from the keyboard, and a compact tray of chat avatars and folders replaces the left column. Everything is configured in TOML, and the interface around the chats is a QML shell you can rewrite entirely or extend with your own widgets.

For example: a team chat on the left, a private conversation on the right, and the right panel split once more to keep an eye on a channel. Inactive panels are live feeds: new messages show up at once, without switching.

https://github.com/user-attachments/assets/23f67528-64aa-45b7-95b8-f988372afe61

![Three chats tiled over the wallpaper in the default theme](assets/screenshot-tiling.jpg)

<table>
  <tr>
    <td><img src="assets/screenshot-split.jpg" alt="Two chats side by side"></td>
    <td><img src="assets/screenshot-phosphor.png" alt="The phosphor theme: a green-screen terminal"></td>
  </tr>
  <tr>
    <td align="center">Two panels side by side</td>
    <td align="center"><code>phosphor</code>: the same client as a green-screen terminal</td>
  </tr>
</table>

**Status:** version 0.1.0 on Telegram Desktop 7.5.2, used every day by the author. Built and tested on Void Linux; a portable Linux archive is on the [releases page](https://github.com/iluaii/tilegram/releases). Windows builds are planned.

Tilegram is an unofficial client: it isn't made or supported by Telegram. Please report its bugs [here](https://github.com/iluaii/tilegram/issues), not to Telegram.

## Installation

### Portable archive (Linux x86_64)

Download `tilegram-<version>-linux-x86_64.tar.xz` from the [releases page](https://github.com/iluaii/tilegram/releases), unpack it anywhere and run:

```sh
tar xf tilegram-0.1.0-linux-x86_64.tar.xz
cd tilegram-0.1.0-linux-x86_64
./tilegram             # start
./tilegram --install   # optional: a launcher and icon in the application menu
```

It needs glibc 2.39 or newer (Ubuntu 24.04+, Debian 13+, Fedora 40+, Arch, Void and others of 2024 and later). Qt, FFmpeg and the other libraries come inside; graphics drivers, X11/Wayland, fonts and GLib are taken from the system. The built-in themes and shell are in `share/tilegram/customization` inside the folder. The archive is made by `./package-linux.sh` from a `./build.sh` build.

### Building from source

The source build is tested on Void Linux.

1. Dependencies are the same as for the [telegram-desktop package in Void](https://github.com/void-linux/void-packages/blob/master/srcpkgs/telegram-desktop/template) (`makedepends` and `hostmakedepends`), plus `tomlplusplus-devel`, `rust` and `cargo` (Telegram's Rust libraries), and for Telegram's own FFmpeg `nasm`, `libdav1d-devel`, `libvdpau-devel`, `libXv-devel` and `nv-codec-headers`. `./build.sh` builds FFmpeg with Telegram's security patches, WebRTC for calls and the Rust libraries at the revisions Telegram uses; the first build takes a while, later ones only redo what changed. With `ccache` and `mold` installed rebuilds are much faster.
2. API keys: go to [my.telegram.org](https://my.telegram.org) → API development tools and create an application. You'll need `api_id` and `api_hash`.
3. Download Telegram Desktop with Tilegram's patches (the version is in `TDESKTOP_VERSION`) and build:

   ```sh
   git clone https://github.com/iluaii/tilegram.git
   cd tilegram
   ./fetch-source.sh
   ./build.sh          # asks for api_id and api_hash on the first build
   ./run.sh
   ```

`./build.sh` rebuilds after an update, `./build.sh --api` asks for the keys again. The keys can also be passed as `TELEGRAM_API_ID` and `TELEGRAM_API_HASH`. The build runs at low priority with 3 jobs so the desktop stays responsive; `JOBS=n` changes that.

Tilegram doesn't share its profile with the official Telegram: on Linux it lives in `~/.local/share/tilegram`, on Windows in `%APPDATA%\Tilegram`, so you log in on the first launch. The config is `~/.config/tilegram/config.toml`. The client finds the `customization` folder by itself: next to the program, in the installation's `../share/tilegram/` or in the source tree. The `TILEGRAM_CUSTOMIZATION` and `TILEGRAM_CONFIG_DIR` variables from `run.sh` only override it. Without the customization folder plain Telegram starts.

Tilegram runs under its own app id, `io.github.iluaii.tilegram`, with its own icon, so menus, taskbars and notifications don't mix it up with the official Telegram. `run.sh` puts a launcher and icons for it into `~/.local/share/applications` and `~/.local/share/icons`; `TILEGRAM_NO_DESKTOP=1` skips that.

## Features

- **Tiling and splits.** Open chats in neighbouring panels, split panels horizontally and vertically, resize, swap and close them, with animations for each step.
- **Live panels.** Inactive panels stay live chat feeds: new messages, pictures and "typing…" show up without switching.
- **Keyboard first.** Alt+digits open chats from the tray, Alt+arrows move focus, F1 shows every bind. Binds are caught before Telegram, in any keyboard layout.
- **A tray instead of the chat list.** Avatars, folders and widgets in islands along any window edge; the full chat list and settings open as a floating card.
- **Widgets.** Clock, notes, media player, weather, system monitor and workspaces of fwm or Hyprland, as tiles, in the tray or on the background. Your own are a QML file away.
- **Themes.** TOML themes switch live with an animation; the whole Telegram interface is recolored to match. Your own shell in QML can replace everything around the chats.
- **Notifications.** Themed toasts you can reply to and react from.
- **tilegramctl.** A socket for scripts and bars: open chats, read unread counts, listen to events.

The keyboard is the main way to work with Tilegram. The whole everyday flow, from picking a folder and a chat to making a split and sending a message, works from the keys. The same actions are available with the mouse through the tray, panels and menus. Keys and interface elements call the same commands, so they behave the same way.

## Interface design

Tilegram merges Telegram Desktop's two left areas — the narrow strip with folders and settings and the chat list — into one tray inside the window. The tray can sit at the top, bottom, left or right, set in the settings or the config. The rest of the window is the workspace where chats are tiled.

The tray has two modes: **Folders and settings** and **Chats**. The mode switches with a button in the tray itself or a bind. The chat list shows the contents of the chosen folder. Navigating the tray keeps the workspace panel focused while you browse the list. Picking a chat opens it in the active panel.

By default the tray sits at the top and opens in Chats mode. Chats are a row of avatars, like browser tabs. Pinned chats are gathered at the left end of the row and set apart from the rest. Below is the workspace with nested splits. The number of panels isn't fixed in advance, only limited by the available space. [Static browser concept](concept/index.html).

### Catch zone

In both modes the tray highlights a group of at most ten items. Inside the group the numbers `1`–`9` and `0` for the tenth item are visible. The digits refer to the current group. `Alt+,` and `Alt+.` move the selection through the list (its ring shows while you move it and hides a few seconds later), and when it leaves the group the catch zone shifts, giving access to the next folders or chats. This way lists longer than ten items stay usable.

The tray can show more chats than the ten keys cover: `tray.visible_chats` sets the size of the visible window. The ten keyboard slots use a separate catch zone; the mouse wheel or `tray_scroll` moves it along the list, and the selection scrolls into view. If the items don't fit the tray at all, it scrolls inside itself instead of running over the window.

In Chats mode pinned avatars share the numbering with the regular ones. The traversal order matches the order on screen. `F1` shows the binds in a help menu over the window.

### Keyboard

`Alt` is the master key by default (`$mod` in `[vars]`). Any binding can be changed in `[binds]`, see [customization](#customization). Tray commands depend on its current mode.

| Default binding | Action |
| --- | --- |
| `Alt+1` … `Alt+0` | Pick a folder or open a chat from the catch zone. If the chat is already in the active panel, close it. The numbers show while `Alt` is held |
| `Alt+,` / `Alt+.` | Go to the previous or next folder or chat in the tray |
| ``Alt+` `` | Switch the tray mode |
| `Alt+arrow` | Move focus to the neighbouring panel in that direction |
| `Alt+Ctrl+arrow` | Swap the active panel with its neighbour in that direction |
| `Alt+Q` | Close the active panel |
| `Alt+T` | Theme menu |
| `Alt+C` / `Alt+N` / `Alt+E` | Open, focus or close the clock, notes or stickers tile |
| `F1` / `F2` | Help on the current binds / the full chat list and search |

A chat that isn't on screen opens as a new panel next to the active one, like a window in a tiling manager. If the active panel is too small to split, the chat replaces it. A click in the tray on a chat that is on the desk closes it, whichever panel it is in. Shift+click or a middle click on a chat in the tray does the opposite, and `workspace.open = "replace"` changes the default. By default every launch starts with an empty workspace. With `workspace.remember_layout = true` the layout is saved in the profile (`tilegram_layout_<id>.json` in the working folder) and restored after a launch: the same chats in the same splits and on the same desks, with the same proportions and focus. Snapshots of inactive panels' headers are saved with it so they look complete right away. Chats that no longer exist are skipped. An inactive panel stays a live chat feed with a live header (name, online status, "typing…"): new messages, animations and pictures appear at once, and the mouse wheel scrolls it without moving focus. Messages in it aren't marked as read until the panel becomes active. A click on an inactive panel makes it active and also reaches the chat, so a link or photo opens with one click.

**Desks are unfinished and off by default.** There are known bugs: no animation when switching from an empty desk to an occupied one, confusion about the active chat when moving panels. Their binds are commented out in `defaults.toml` (`Tab+digit`, `Tab+Shift+digit`, `Tab+arrows`); you can turn them on in your `config.toml` together with the `desks` tray item.

There are ten desks, as in a tiling manager: each has its own panel layout and focus. For example, three work chats on the first, two private ones on the second. One chat may sit on several desks: opening a chat that's already on another desk puts it as a panel on the current one, and that other desk stays as it was. Such a chat shares its draft and reading position. A moved panel lands next to the target desk's active panel and becomes active there. If the chat is already there, the panel just leaves the current desk. Desks aren't tied to Telegram folders: a desk keeps a layout, a folder keeps a list of chats in the tray, and switching one doesn't change the other. The `desks` tray item shows the numbers of occupied desks. While only the first desk is occupied, the numbers are hidden. With `workspace.remember_layout = true` the layouts of all desks are saved along with the current desk.

`Tab` works as a modifier in binds (`"TAB, 1"` in `[binds]`), because `Alt+Ctrl` combinations are usually taken by the window manager. While Tab is held, Tilegram catches bound keys itself. A lone Tab reaches Telegram on release, and Tab with a plain letter is typed in order. Digits and letters are recognized by the physical key, not the symbol, so `Tab+Shift+1` and `Alt+Q` work in any keyboard layout. Binds are caught before Telegram and the focused widget, so a text field can't swallow them.

`Ctrl+arrows` stay with the input field. Swapping is on `Alt+Ctrl` because `Alt+Shift` often switches the keyboard layout and never reaches the client. Focus follows the mouse with a short delay, and messages in the panel under the mouse get marked as read. `workspace.focus_follows_mouse = false` keeps focus on click only.

Focus stays on a moved panel. On Linux the window manager may intercept some combinations, so all of them can be reassigned.

### Mouse

- **`Alt+left button` and drag** moves a chat panel within the tiling. A highlight shows where it lands when the button is released.
- **`Alt+right button` and drag** resizes the panel under the cursor by the edges it is closer to, like grabbing a corner: in the bottom-right quarter the drag moves the right and bottom edges at once, however the splits are nested. The edges follow the cursor's travel, so pressing doesn't make them jump. A plain drag in the gap between panels moves that one border. A chat panel doesn't get narrower than 320 px or lower than 200 px (a widget: 160×120): below that Telegram can't lay messages out. Panels stay live while resizing. Tilegram takes mouse presses with the `[mouse]` modifiers entirely: Telegram doesn't open a context menu or start a selection.
- **A plain click** focuses a panel, picks a folder or chat and presses tray buttons. A split's divider can be dragged directly.

Mouse combinations are set in the `[mouse]` section of the same config.

### Animations

Animations have been part of the interface since the first prototype. They accompany switching the tray's mode and edge, moving the selection and the catch zone, opening a chat, changing focus, creating and closing splits, resizing and swapping panels. On quick repeated presses a transition picks up the new state without waiting for the previous animation to finish.

### Logo

A paper plane over a window split into tiles; the long tile is only an outline, a hint that every part can be restyled. The plane is drawn anew, not taken from Telegram's logo: Tilegram must not pass itself off as the official client. Files: [`assets/logo.svg`](assets/logo.svg) (color), [`assets/logo-mono.svg`](assets/logo-mono.svg) (one color, for small icons), PNG at 128 and 512 px.

## Customization

It works like Hyprland and Quickshell together. TOML sets the base: colors, tray, panels, animations, binds. QML lets you write your own shell from scratch. Both levels share one set of commands, and files are reread on save without restarting the client. Open panels and drafts stay in place.

Your files live in `${XDG_CONFIG_HOME:-~/.config}/tilegram/`, on Windows in `%LOCALAPPDATA%\tilegram\`:

| File | What it does |
| --- | --- |
| `config.toml` | Overrides any keys from [`customization/defaults.toml`](customization/defaults.toml). Only list what you change |
| `shell.qml` | Replaces the built-in shell entirely. The path can also be set in `general.shell` |
| any `*.toml` | Included with `source = ["themes/dock.toml"]` from any file |

If a file has an error, Tilegram shows it with the file and line, for example `config.toml:12:5: chat.gap: expected an integer 0…64`, and keeps running with the last correct version.

### TOML

```toml
source = ["themes/dock.toml"]   # applied before this file

[vars]
mod = "SUPER"                   # substituted as $mod into any string

[chat]
gap = 8
focus = "accent"                # a [palette] name, #RRGGBB or tg:name

[tray]
edge = "left"

[binds]
"$mod, q" = "close"
"$mod CTRL, h" = "swap l"
"ALT, w" = ""                   # an empty command removes a default bind
```

All keys with explanations are collected in [`defaults.toml`](customization/defaults.toml): `[palette]`, `[chat]`, `[workspace]`, `[notifications]`, `[sounds]`, `[background]`, `[drawer]`, `[panel]`, `[widgets]`, `[telegram]`, `[tray]` with `[tray.style]` and the tab tree `[tray.tab]`, `[animation]`, `[mouse]` and `[binds]`.

The chat list (`F2`) and Telegram's settings open as a floating card over the window. `[panel]` shapes it: `width` and `height` (0 — as Telegram sets it, the whole height), `position` (`left`, `center`, `right`), `margin` from the window edges, `shape` (`round`, or `note` with the `cut_corner` cut off), `radius`, `border` and `border_width`, `animation` (`slide`, `grow`, `fade`, `none`) with `duration_ms`, and how much the window behind it is dimmed and blurred (`dim`, `blur`).

Fonts: `[general]` `font` and `font_size` set the shell's family and base size. The built-in tray (`[tray.style]`) and toasts (`[notifications]`) take them unless they have their own `font` and `font_size`; smaller and larger text in them scales from the base size. Corners: `[tray.style]` `radius` (the tray), `item_radius` (hover and selection under items), `badge_radius` (unread counts and slot digits, half the height or more makes a pill); `[notifications]` `radius` and `button_radius`. So a theme changes the look of the built-in tray and toasts without rewriting them.

The tray's layout is in `[tray]`: `edge`, `compact` (the tray is as long as its contents), `visible_chats`, `lanes` (rows or columns) and `align` — where the tray and its items sit along the edge, `start`, `center` or `end`. In `[tray.style]` `size` is the thickness, which grows when the items need more room across, `padding` the space between the tray's edge and its first and last item, independent of the radius, `spacing` the space between items and `island_gap` the space between islands. `inset`, `item_padding`, `item_alignment`, `stretch_items`, `icon_size`, `divider_width`, `indicator_width`, `indicator_length` and `spacer_size` control cell geometry.

The built-in shell can hide the tray until the pointer reaches its window edge:
set `[tray.autohide] enabled = true`. `mode = "overlay"` leaves the entire
workspace available; `"reserve"` keeps the tray's space. `trigger_size`,
`reveal_delay_ms`, `hide_delay_ms`, `animation` (`slide`, `slide_fade` or
`none`) and `duration_ms` tune the interaction. `slide_fade` combines motion
with opacity. `curve` names a built-in curve or one from `[animation.curves]`;
it defaults to `out_cubic`. Re-entering while the tray is hiding reverses the
animation from its current position. `keep_open_on_hover`,
`keep_open_on_drawer` and `reveal_on_navigation` control when it stays open.
The `tray_toggle` command toggles it manually and can be bound in `[binds]`.
These settings reload with the rest of the config. Custom shells keep their own
layout and can implement their own handling of the `trayAction` signal.

The `[tray]` arrays `chats` and `folders` control the items and their order
in each mode. In Tilegram settings, **Tray → Items in chats mode** and
**Items in folders mode** let you show or hide buttons and widgets. To keep
folder selection visible beside chats, enable **Folders** in the chats-mode
list or add it to the array, for example:

```toml
[tray]
chats = ["folders", "gap", "pinned", "divider", "chats", "gap", "list", "theme", "settings", "mode"]
```

All folders appear in this extra list; scrolling and keyboard slots still
operate on chats in chats mode. Folder buttons select the corresponding folder.
Existing configurations retain their original layout.

For a full-width chat sidebar, select the `wide-sidebar` theme in the theme
menu or include its TOML file from your config using an absolute path or a path
relative to that config file. It uses the same
`[tray.tab]` tree as other trays, with an avatar, a flexible name and an unread
badge. Set `[tray] sidebar = true` on the left or right edge to use full-width
rows, and `[tray.style] size` for the sidebar width. Enable `[tray] resizable`
to drag its inner edge; the chosen width is saved in `settings.toml`. The
`name_max_width` (0 means no limit), `name_font_size` (0 inherits),
`name_weight` (100–900) and `content_spacing` keys in `[tray.style]` control
the name and row. Names elide when space runs out. The sidebar works with
islands, widgets, folders and the existing auto-hide modes; with `overlay`,
resizing leaves the workspace geometry unchanged. Avatar-only themes keep
their existing `[tray.tab]` and layout.

#### Modular tray blocks

The `modular-sidebar` theme demonstrates a horizontal folder selector, pinned
chats, a scrollable chat list, status widgets and a horizontal row of controls.
Select it from the theme menu or include `themes/modular-sidebar.toml`. A
non-empty `[tray.layout]` enables blocks; empty lists retain the existing
`tray.chats` and `tray.folders` layouts. Folder buttons select a folder without
switching the tray to folders mode.

```toml
[tray.layout]
start = ["folders", "pinned"]
center = ["chats"]
end = ["controls"]

[tray.blocks.folders]
items = ["folders"]
orientation = "row"
scroll = true

[tray.blocks.pinned]
items = ["pinned"]
orientation = "column"
title = "Pinned"

[tray.blocks.chats]
items = ["chats"]
orientation = "column"
stretch = true
scroll = true

[tray.blocks.controls]
items = ["list", "theme", "settings", "mode"]
orientation = "row"
align = "center"
```

Each named block can contain `pinned`, `chats`, `folders`, `spacer`,
`divider`, `gap`, `list`, `theme`, `settings`, `mode`, `desks`, and
`widget:<name>`, in any order. The three layout arrays order blocks along
the tray edge; each name may occur once. `row`, `column` and `grid` set the
internal direction independently of the edge; `rows` or `columns` set the
grid dimensions. Blocks inherit `[tray.style]`, and can override `padding`,
`spacing`, `radius`, `fill`, `border`, `border_width`, `item_padding`,
`item_radius`, `item_alignment`, `stretch_items`, `icon_size`, `font`,
`font_size`, `name_font_size`, `name_max_width`, `name_weight`,
`content_spacing`, `badge_radius`, `divider_width`, `indicator_width`,
`indicator_length` and `spacer_size`. `avatar_size` controls avatars in the
block. `margin` separates blocks, `background = false` hides its background,
and `title` adds a heading. `width`, `height`, `min_width`, `max_width`,
`min_height` and `max_height` control its geometry. `align` is `start`,
`center` or `end` within the block.

Use `stretch = true` on the block that should occupy spare space and
`scroll = true` to scroll its overflow. A scrollable column has a preferred
height of at most 400 pixels unless `max_height` is set; `stretch` lets it
fill the available space. The keyboard catch zone remains a
separate ten-item window; modular chat blocks show the full current folder.
At the edge of a scrollable block, the wheel continues to move the catch zone.
Block order is configured in TOML; drag reordering is not currently supported.

A color can be taken from the current Telegram theme: `"tg:windowBg"`, with opacity `"tg:windowBg@0.8"`. Names come from Telegram's palette, for example `windowFg`, `windowSubTextFg`, `windowActiveTextFg`, `activeButtonBg`, `dialogsUnreadBg`. When the Telegram theme changes, the config is reread by itself. `chat.wallpaper = true` (the default) draws Telegram's chat wallpaper and theme in every panel, each with its own chat's theme; `false` fills with `chat.background`. An empty desk without chats is always transparent: the shell and `palette.canvas` show beneath it. A string is a path to your own picture (`"~/Pictures/wall.jpg"`, a relative path is relative to the file it's written in): it's stretched and cropped over the whole chat area, one for all panels, and `wallpaper_opacity` applies to it the same way.

`chat.wallpaper_opacity` from 0 to 1 makes the active chat's wallpaper transparent: the shell shows through the chat, and with a transparent `palette.canvas`, the desktop. If the compositor blurs transparent windows, the background under the chats will be blurred.

#### Themes

`Alt+T` opens the theme menu above any shell. Arrows try a theme right away, `Enter` keeps it, `Esc` brings the previous one back, a click picks one, a double click picks and closes. The choice is stored in `~/.config/tilegram/theme` and applied between `defaults.toml` and `config.toml`, so your own keys from `config.toml` always win. If `config.toml` overrides a theme's keys (including through `source`), the menu shows which ones. To switch shells from the menu, don't include them in `config.toml` with `source`. The same actions are available as the commands `theme next`, `theme prev`, `theme none` and `theme <name>`.

The menu lists the built-in themes, the example shells and your own themes from `~/.config/tilegram/themes/`: a `*.toml` file or a folder with `config.toml` and, say, its own `shell.qml`. The file's first comment line becomes its description in the menu. A `general.shell` path in a theme is relative to the theme file.

Built in: `dock` — a dock at the bottom, `telegram` — colors of the current Telegram theme, `glass` — a transparent window and glass panels, `orbit`, `sidebar` and `phosphor` — custom shells. Each one switches in with its own animation (`[animation.theme]` in its file): `glass` dissolves, `dock` and `sidebar` slide, `telegram` fades, `orbit` picks one at random, `phosphor` types itself out.

#### Animations

As in Hyprland: shared `duration_ms` and `curve`, your own Bézier curves and separate settings per transition. Transition sections inherit the duration and curve unless they set their own.

```toml
[animation]
duration_ms = 180
curve = "out_cubic"

[animation.curves]
spring = [0.3, 1.25, 0.4, 1]   # y above 1 — overshoot and return

[animation.open]               # a panel appearing: appear, grow, pop, slide, drop, unfold, corner, none
style = "pop"
curve = "spring"
duration_ms = 260

[animation.close]              # closing: shrink, fade, pop, slide, fold, zoom, none
style = "cycle"                # random or cycle: pick from styles, at random or in turn
styles = ["pop", "fold", "zoom"]

[animation.move]               # swapping and resizing
[animation.focus]              # the focus border changing
[animation.desk]               # switching desks and moving to a desk (desks are unfinished): slide, fade, none
```

Built-in curves: `linear`, `ease`, `in_out_quad`, `in_out_cubic`, `out_cubic`, `out_quint`, `out_expo`, `out_back`. In QML every curve is available as `bezier`: `easing.type: Easing.BezierSpline; easing.bezierCurve: tilegram.config.animation.open.bezier.concat([1, 1])`, so your shell moves with the same curves as the panels.

#### Sounds

`[sounds]` gives actions a sound: a wav, mp3 or ogg file, relative to the config folder or starting with `~/`. Built-in names are `click` (a mouse click in the window), `type` (typing in a text field), `send` (a message is sent), `open` and `close` (a panel), `focus` (focus moves to another panel) and `toast`. `volume` goes from 0 to 1. All sounds are empty, that is silent, by default. Any other name works with the `sound <name>` command, from a bind, a widget or `tilegramctl`.

```toml
[sounds]
volume = 0.4
type = "~/sounds/key.wav"
send = "~/sounds/whoosh.ogg"
bell = "~/sounds/bell.ogg"      # "$mod, b" = "sound bell"
```

#### Binds

A bind is written as `"MODIFIERS, key" = "command"`. Modifiers: `ALT`, `CTRL`, `SHIFT`, `SUPER` and `TAB`. The key is a letter, a digit, `F1`…, or a name: `left`, `return`, `grave`, `comma`, `period` and others.

| Command | Action |
| --- | --- |
| `focus l\|r\|u\|d` | Focus the neighbouring panel |
| `swap l\|r\|u\|d` | Swap the active panel with its neighbour |
| `split next` / `replace next` | The next opened chat appears in a new split / instead of the active panel. Repeating cancels |
| `close` | Close the active panel |
| `desk 0…9` / `move_to_desk 0…9` | Go to a desk / move the active panel to it. `0` is the tenth desk. Desks are unfinished, their binds are off by default |
| `desk next\|prev` / `move_to_desk next\|prev` | The neighbouring occupied desk / moving to the next number, even an empty desk |
| `open <id\|@username> [split\|replace\|toggle\|toggle_any]` | Open a chat. `toggle` closes it if it is in the active panel, `toggle_any` if it is anywhere on the desk |
| `folder <id>` | Pick a folder, `0` — all chats |
| `tray_slot 0…9 [split\|replace\|toggle]` | A catch zone item. Without a mode — `toggle` |
| `widget <name>` / `drawer <name>` | Open, focus or close a widget tile / a tray drawer |
| `search [text]` | Search messages in the active chat, without a chat — everywhere |
| `info` | The active chat's profile |
| `theme_menu`, `theme next\|prev\|none\|<name>` | The theme menu / switching themes |
| `sound <name>` | Play a sound from `[sounds]` |
| `shell <name> [arguments]` | An event for your own shell: QML gets `onShellCommand(name, args)` |
| `exec <command>` | Run a command with `/bin/sh -c`, on Windows with `cmd /c` |
| `tray_next`, `tray_prev`, `tray_mode` | Moving through the tray and switching its mode |
| `tray_scroll next\|prev` | Moving the catch zone (the chats on `$mod+1…0`) along the list by one chat; the mouse wheel over the tray does this |
| `settings`, `chat_list`, `help`, `reload` | Settings, the full chat list, help on binds, reread the config |

### Recoloring Telegram

`[telegram] recolor = true` (the default) translates the whole Telegram theme into Tilegram's palette: messages, menus, settings, windows. The theme's neutral colors land on the scale between `surface` and `text` at the same place they had between the theme's background and text. Colors in the hue of its accent get `accent`, the rest (red, green) keep their hue. It works with any Telegram theme, light or dark. The Telegram theme itself doesn't change: turn the recolor off and it's back as it was, and `tg:name` in the config always reads its original colors. Avatars and names of people, stars, premium and gifts aren't recolored, nor are meaningful colors (red, green) while the Telegram theme and the palette are both dark or both light. Individual Telegram colors are set on top, named as in its theme editor:

```toml
[telegram.colors]
msgOutBg = "#3d342b"
dialogsUnreadBg = "unread"     # a [palette] name, #RRGGBB or tg:name
```

The chat shape is in `[telegram]` too: `bubble_radius` (bubble corner radius, 1–32, Telegram uses 16), `message_width` (the largest message width and the column width in a wide chat, 240–2000, Telegram uses 430) and `font` (a family name or `"system"`, overrides the font from Telegram's settings). Telegram reads them only at startup, so a change needs a restart. `0` and `""` keep Telegram's values.

The `telegram` theme turns the recolor off: there the shell takes its colors from Telegram instead.

### The Tilegram page in settings

Telegram's settings have a Tilegram page: the shell theme, the recolor and palette colors, the chat shape (bubble radius, message width, font — with an offer to restart), the layout (split, gaps, radius, border, focus follows mouse), the tray (which items and widgets sit in the Chats and Folders modes) and drawers, binds (the list, editing with key capture, adding and removing), notifications, plus Open config.toml, Open config folder, Reload config and a Tilegram on GitHub link. The page comes right after My Account. Changes are written to `settings.toml` next to `config.toml` and override it; the menu never touches `config.toml`. Reset settings made here deletes `settings.toml`. Binds from the menu go to `[binds]` of `settings.toml`, and a removed bind from `config.toml` becomes an empty command on top of it. The menu doesn't reorder tray items: new ones go before the mode switch, the rest is up to `config.toml`.

### QML

The shell draws the whole window. It marks where Tilegram lays out chat panels with a `Workspace` item:

```qml
import QtQuick
import Tilegram          // Workspace
import Tilegram.Ui       // built-in Tray, TrayCell, Tab, ErrorBanner

Item {
    Rectangle { anchors.fill: parent; color: tilegram.config.palette.canvas }
    Tray { id: tray; edge: "top" }
    Workspace { anchors.fill: parent; anchors.topMargin: tray.thickness }
}
```

Start from the [built-in shell](customization/shell.qml), the [example with a sidebar of all chats](customization/examples/sidebar/shell.qml) or [Orbit](customization/examples/orbit/shell.qml): a chat rail, a bar with folders and a clock, popup notifications, tooltips and a dashboard above the chats. [Phosphor](customization/examples/phosphor/shell.qml) goes furthest: a green-screen terminal with a pixel font in Telegram itself, text tabs instead of avatars, a tmux-like status line, terminal toasts and its own beeps. Orbit is included with one line: `source = ["…/customization/examples/orbit/config.toml"]`. The built-in shell is written against the same API that's available to you.

The shell can use Qt modules from the system: `QtQuick.Controls`, `QtQuick.Effects`, `QtQuick.Shapes`, `QtQuick.Particles`, `QtQuick.Layouts` and others. In the portable build, where Qt is linked statically, only the modules the built-in shell and examples import are available. The `Tilegram` module adds these types:

| Type | What it does |
| --- | --- |
| `Workspace` | The area where Tilegram lays out chat panels |
| `Overlay` | Everything inside is drawn above the chats: tooltips, notifications, dashboards. Clicks reach the overlay only inside its visible rectangles, the rest goes to the chats. Position it with `x`, `y`, `width`, `height` or `anchors.fill: parent` |
| `Process` | Runs a program, as in Quickshell: `command: ["uptime", "-p"]`, `running = true`, then `output` and the `exited(code, output)` signal |
| `SystemStats` | System load (Linux and Windows): `cpu` 0…1, `memoryUsed`, `memoryTotal`, `download`, `upload` in bytes and bytes per second, `interval` in ms, the `updated` signal |
| `Socket` | A local socket (unix, a named pipe on Windows): `path` (`$VAR` and `${VAR}` are expanded), `send(line)` and the `received(line)` signal over a persistent connection, `request(text)` — a separate connection per request, the reply arrives in `replied(request, text)`; `stream: false` — requests only. Reconnects by itself |
| `Media` | Media player over MPRIS (Linux): `title`, `artist`, `album`, `artUrl`, `identity`, `playing`, `position` and `length` in seconds; `playPause()`, `next()`, `previous()`, `seek(s)`; `player` picks a player by part of its name |
| `WebSocket` | A WebSocket client, `ws://` and `wss://`: `url`, `headers` (extra handshake headers), `connected`, `errorString`; `send(text)`, `sendBinary(data)`, `close()`, `open()`, `active`; messages arrive in `received(text)` and `binaryReceived(data)`. Reconnects by itself after 1, 2, 4… up to 30 seconds (`reconnect: false` turns it off) |
| `DBus` | The D-Bus session or system bus (Linux; `available` is false elsewhere): `bus` (`"session"` or `"system"`), `call(service, path, interface, method, args, callback, signature)`, `getProperty(service, path, interface, name, callback)`, `getAllProperties(service, path, interface, callback)` — the callback gets `(result, error)`; `watch(service, path, interface, member)` delivers signals to `signalReceived(member, args, path, interface, sender)`, empty strings match anything. `signature` gives each argument its D-Bus type (`"su"`, `"a{sv}"`, `"o"`…), otherwise integers go as `i` and fractions as `d` |
| `File` | A text file: `path` (relative — in `~/.local/share/tilegram/widgets/`, `~/` — from home), `text` updates when the file changes, `write(text)` writes atomically |
| `Backdrop` | A snapshot of what's beneath it: chats and shell. `blur` blurs it on the CPU (works without a GPU too), `radius` rounds the corners; `MultiEffect` from `QtQuick.Effects` works as well. The snapshot is taken when it appears, `refresh()` updates it, `interval` in ms refreshes it periodically |

Blur above the chats:

```qml
import QtQuick.Effects

Overlay {
    anchors.fill: parent
    Backdrop { id: under; anchors.fill: parent; visible: false }
    MultiEffect { anchors.fill: parent; source: under; blurEnabled: true; blur: 1; blurMax: 48 }
}
```

The `tilegram` object:

| Property or method | What it gives |
| --- | --- |
| `config` | The parsed config: `config.palette.accent`, `config.tray.edge` and so on. Color references are already replaced with values |
| `chatModel`, `chats` | Chats of the current folder: a model for `ListView` (role `entry`) and a plain list |
| `trayModel` | Tray items with the catch zone and the order from TOML: `entry.kind` and `entry.item` |
| `folders`, `folderMode`, `selection`, `firstSlot` | Folders and the tray state |
| `tiles` | Open panels: `id`, `name`, `active`, `x`, `y`, `width`, `height` |
| `desks` | The current and occupied desks: `number` (1…9, 0), `active`, `count`. Desks are unfinished |
| `binds` | Current binds: `keys` and `command` |
| `error` | Text of a config or QML error, empty if there are none |
| `self` | Your own profile: `id`, `name`, `avatar` |
| `hint`, `pendingOpen` | Whether the tray bind modifier is held; the pending open mode `split` or `replace` |
| `dispatch("command")` | Any command from the table above. Shortcuts: `openChat(id)`, `selectFolder(id)`, `search(text)`, `exec(command)` |
| `onMessage(message)` | A new incoming message: `chat`, `name`, `from`, `text`, `time`, `muted`, `kind` |
| `onToast(toast)`, `onToastsDismissed(chat)` | A notification for a toast: `key`, `chat`, `title`, `from`, `text`, `avatar`, `canReply`, `canRead`, `reactions` (emoji), `kind`; the chat was opened, its toasts should go |
| `claimToasts()`, `openToast(key)`, `replyToast(key, text)`, `reactToast(key, emoji)`, `readToast(key)`, `dismissToast(key)`, `releaseFocus()` | The shell shows toasts itself; actions on a toast; give the keyboard back to the chat after typing in the overlay |
| `onShellCommand(name, args)` | An event from a `shell <name>` bind |

A chat has `id`, `name`, `avatar` (a URL for `Image.source`), `unread`, `pinned`, `active`, `selected`, `slot` (`0`…`9`, or `-1` outside the catch zone), `last` (the last message's text), `time`, `muted`, `online` and `kind` (`user`, `bot`, `group`, `channel`, `saved`). The avatar of any chat is available at `image://tilegram/<id>/<any string>`. A folder has `id`, `name`, `active`, `selected` and `slot`.

### Preview

The shell and config can be checked without an account and without building Telegram, on demo chats. The preview uses the same code as the client. It needs CMake, Ninja, Qt 6 Quick Widgets and toml++ (`tomlplusplus-devel` on Void), and from the Telegram sources only Tilegram's code, so `./fetch-source.sh` without a build is enough.

```sh
./customization/preview.sh                 # ~/.config/tilegram
./customization/preview.sh path/to/folder  # another folder with config.toml and shell.qml
```

The active panel is a plain input field, each chat's draft is kept. Inactive panels show the latest messages.

### Widgets

A widget is a tile in the layout on par with chats, only with your own QML inside instead of a chat. `widget clock` opens the widget next to the focused tile; the same bind again closes it, wherever the focus is. The usual binds work from there: `focus`, `swap`, `close`, `move_to_desk`, dragging and resizing with the mouse. The Telegram chat stays open and live: the widget takes only the tile focus and the keyboard. A desk may consist of widgets alone.

Built-in widgets: `clock` (a clock and calendar, the wheel flips months), `notes` (notes that save themselves), `system` (CPU, memory, network with one-minute graphs), `media` (what's playing in any MPRIS player: cover art, seeking, buttons), `weather` (weather now and for five days from open-meteo.com, no key) and `desktops` (fwm or Hyprland workspaces: the current, occupied and urgent ones; a click switches). The clock and notes open as tiles on `Alt+C` and `Alt+N`.

`stickers` is a native one: Telegram's own emoji, sticker and GIF panel as a tile (`Alt+E`). Whatever you pick goes to the chat you clicked last, even if focus followed the mouse to another panel on the way — stickers and GIFs are sent, emoji land in its input field — so the panel can stay open next to your chats. While the tile is open, the emoji button in the input field does nothing; closing the tile gives the panel back to it. It works as a tile only, not in the tray or on the background; a `widgets/stickers.qml` of your own replaces it.

Besides a tile, a widget can go to two more places:

- **The tray.** A `widget:<name>` item in `tray.chats` or `tray.folders` shows the widget's compact look in the tray (`widgets/<name>.bar.qml` if it exists, otherwise its first letter). On hover a drawer with the full widget slides out from under the tray, in the tray's color and with concave corners where they meet. A click pins the drawer, Esc or a second click closes it, the `drawer <name>` command opens it from a bind. Each tray mode has its own widgets: by default `media` and `clock` in Chats (`weather` is commented out in `defaults.toml`), `desktops` and `system` in Folders. `[drawer]` sets how drawers behave: `open` (`hover` or `click`), `open_delay_ms` and `close_delay_ms`, `animation` (`slide` — slides out from under the tray, `grow` — grows from it, `fade` — fades in), `ears` (the concave corners), `padding` and `blur`: on a translucent tray, what's under the drawer gets blurred.
- **The background.** `[background] widgets = ["system"]` puts widgets under the chat panels, `position` picks a corner or the center. A list item can be a table with its own place and opacity: `{ name = "clock", position = "top_right", opacity = 0.8 }`. They're visible on an empty desk, in the gaps and through transparent wallpaper, and the `card_opacity` card keeps them readable on a light desktop wallpaper. With `shape = "note"` the card has one corner cut off, `cut_corner` picks which.

A widget's settings live in `[widgets.<name>]` and arrive in its `options` property (if the root declares it), changing live with the config. The built-in ones understand:

- `clock`: `time_format`, `date_format`, `bar_format`, `calendar`, `week_start`.
- `system`: `interval_ms`, `history_s`, `show` (`cpu`, `memory`, `network`), `bar_text`.
- `notes`: `file`, `title`.
- `media`: `player` (part of the name of the player to show first), `bar_width`.
- `weather`: `city` or `latitude` and `longitude`, `fahrenheit`, `refresh_min`. Until a place is set, the widget makes no requests.
- `desktops`: `compositor` (`auto`, `fwm`, `hyprland`).

Ready examples of your own widgets are in [`customization/examples/widgets/`](customization/examples/widgets/): a command's output (also in the tray), a todo list in a file, fields from JSON over HTTP and a pomodoro timer. Each shows off one of the types above.

For your own widgets `Tilegram.Ui` has `Compositor` (fwm and Hyprland workspaces: `current`, `occupied`, `urgent`, `focused`, `view(i)`) and `Weather` (the same data as the weather widget), and `tilegram.env(name)` reads an environment variable.

A few keys are shared by all widgets. `source` takes the widget from another file, so one widget opens under several names with their own settings. `width` and `height` set the size in a tray drawer and on the background, otherwise it comes from the root's `implicitWidth` and `implicitHeight`. If the root has a `filled` property, it's set to `false` in drawers and on the background, and the widget is drawn without its own card. A widget in the tray gets `vertical` when the tray is on the left or right edge, so its bar look can stack its items; the built-in ones do, and the tray widens to fit its content instead of clipping it.

```toml
[widgets.work]
source = "notes"
file = "work.txt"
title = "Work"
```

After that `widget work`, `widget:work` in the tray and `"work"` in `[background]` all work.

Your own widget is a file `~/.config/tilegram/widgets/<name>.qml` with a root `Item` or `Rectangle` that fills the tile. A file from the config overrides a built-in one with the same name, edits are picked up at once, and a QML error is shown as text right in the tile. A widget has the same things as the shell: `tilegram.config` (the palette and the whole theme), `tilegram.dispatch(...)`, `Process`, `File`. `tilegramctl widgets` lists the widgets.

```qml
import QtQuick
import Tilegram

Rectangle {
    color: tilegram.config.palette.surface
    Process { id: up; command: ["uptime", "-p"]; running: true }
    Text { anchors.centerIn: parent; text: up.output; color: tilegram.config.palette.text }
}
```

### Notifications

While the Tilegram window is active, notifications arrive as themed toasts instead of system ones. A click on a toast opens the chat, Reply opens a reply field right in the toast: Enter sends, Esc closes. Mark as read marks the chat as read without opening it and removes its toasts. Up to three emoji reactions that Telegram offers for the message sit next to them: a click puts the reaction on the message, a second click takes it back, and the toast stays. Toasts don't hide while the mouse is over them or a reply is being typed, and a chat's toasts disappear when you open it. Telegram decides which messages notify: muted chats, mentions and privacy (hiding the name or text) work as usual, and the sound is Telegram's too.

Settings are in `[notifications]`: `mode` (`auto` — toasts while the window is active, system notifications otherwise; `shell` — always toasts; `system` — always system), `position` (a window corner), `timeout_ms`, `max`, and the look: `width`, `radius`, `button_radius` (reply field and reactions), `font` and `font_size`. The `Toasts` component of the built-in shell draws the toasts. In your own `shell.qml` you can place it as `Toasts {}` or write your own with `claimToasts()` and `onToast`. If the shell hasn't claimed toasts, notifications stay system ones and nothing is lost.

### tilegramctl

Controls Tilegram from outside: from a terminal, window manager binds and panel scripts. The dependency-free client is built along with Tilegram and lies next to it (`tdesktop/out/tilegram-void/bin/tilegramctl`, `bin/` when installed). Put it in your `PATH`, for example as a link in `~/.local/bin`.

```sh
tilegramctl desk 2              # any command from [binds]
tilegramctl theme_menu
tilegramctl open 562952276812957 split
tilegramctl open @durov         # by username
tilegramctl open Linux Community split   # by name or part of it
tilegramctl show                # raise the window
tilegramctl state | jq          # desk, active chat, panels, folder, unread
tilegramctl chats | jq          # all chats: id, name, username, kind, unread, muted, pinned
tilegramctl widget clock        # open or close a widget
tilegramctl widgets             # which widgets exist
tilegramctl sound bell          # play a sound from [sounds]
tilegramctl subscribe           # an event stream, one JSON line per event
```

A name is looked up among the listed chats: first an exact case-insensitive match, then by part of the name. If several match, `tilegramctl` lists them and opens nothing. In `[binds]` `open` takes an id or `@username`. An error in a command is printed to stderr with exit code 1. Commands from `tilegramctl` work while the window is inactive too, so they can be bound in fwm.

`subscribe` first sends `{"event":"state",…}` with the current state, then events:

| Event | Fields |
| --- | --- |
| `unread` | `count`, `muted` — the total unread counter, at most every 250 ms |
| `chat` | `id`, `name` of the active chat, `null` if no chat is open |
| `desk` | `number` of the current desk |
| `folder` | `id` of the chosen folder, `0` — all chats |
| `message` | `chat`, `name`, `from`, `text`, `time`, `muted`, `kind` of an incoming message |

An unread counter for a Quickshell panel: `tilegramctl subscribe | jq --unbuffered -r 'select(.event == "unread" or .event == "state") | .count // .unread'`.

The socket: `$TILEGRAM_SOCKET`, otherwise `$XDG_RUNTIME_DIR/tilegram.sock`, otherwise `/tmp/tilegram-<uid>.sock`. On Windows a named pipe `\\.\pipe\tilegram-<user>` replaces the socket. Only your own user has access.

### Next

- Chat rules: where to open, the split direction and styling depending on the folder, type or a specific chat.
- Input modes, like Hyprland's submaps: a separate set of binds for resizing, left with `Esc`.
- A picture as the whole window background instead of a plain `palette.canvas`: wallpaper under the tray and between panels, with fill modes (stretch, center, tile), blur and dimming. Translucent panels and the tray would lie on top of it, like windows on a desktop.

## How it's made

The idea, the design and all the testing are mine; most of the code was written with Claude (Anthropic's AI) from my descriptions, then checked and corrected in daily use.

## Development

How the code is organized, where the patches are and how to run the tests: [docs/development.md](docs/development.md).

## License

GPLv3 with the OpenSSL exception, like Telegram Desktop — see [LICENSE](LICENSE).
