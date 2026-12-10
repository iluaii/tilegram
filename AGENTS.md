# Agent instructions

## Language

- Everything in the repository is written in English: code comments
  (here and in `tdesktop/void-build`), README and docs, comments in TOML
  and QML, messages printed by scripts.

## Commits

- No trailers: no `Co-Authored-By:` or any other line about tools or
  assistants, neither in this repository nor in `tdesktop/void-build`.
- The subject is one short English line, as in `git log`.
- Native changes are committed in `tdesktop/void-build`, then
  `./export-patches.sh` updates `patches/`, and the patches are committed
  here.

## Building

- Run client builds (`./build.sh`, `cmake --build`) in the background, never
  in the foreground: the session stays free while it compiles.
- At most 3 jobs (`./build.sh` defaults to 3 and runs at low priority) unless
  the user asks for more for that one build: each compiler process takes up
  to 2 GB and more jobs froze the machine.
