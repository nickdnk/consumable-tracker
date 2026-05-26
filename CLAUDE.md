# CLAUDE.md

ConsumableTracker = WoW Classic addon. Tracks active buffs/consumables/enchants. Lua + Ace3.

## Stack
- Lua 5.1 (WoW runtime). Ace3 libs in `Libs/`.
- Tests: busted. Lint: lua-language-server. Fmt: stylua.

## Layout
- `core.lua` — main logic, biggest file.
- `pure.lua` — pure fns, easy test.
- `validator.lua` — config validation.
- `defaults.lua` — per-class default configs.
- `util.lua` — helpers.
- `settings.lua` — AceConfig options.
- `protections.lua` — addon-conflict guards.
- `undoEditBox.lua` — edit box widget.
- Load order = `ConsumableTracker.toc`. New file → add to TOC.
- Tests: `tests/spec/*_spec.lua`. Stubs: `stubs/` (fake WoW API).

## dev.sh
All dev runs in Docker. `dev.sh` forwards args to dispatcher in `consumable-tracker-test` container.

```bash
./dev.sh build       # build test image (run first / after Dockerfile change)
./dev.sh test        # busted tests/spec/
./dev.sh lint        # lua-language-server --check
./dev.sh fmt         # stylua . (write)
./dev.sh fmt-check   # stylua --check (no write)
./dev.sh package     # build dist/ConsumableTracker-<ver>.zip
./dev.sh all         # fmt-check + lint + test + package
```

Build once before other cmds. Then `./dev.sh all` before commit.

## Rules
- stylua: Config `stylua.toml`. Run `fmt` before commit.
- Pure logic → `pure.lua` → testable without WoW API.
- New tracked file in TOC or it won't load nor package (`package` copies only TOC-referenced files).
- Saved vars per-char: `ConsumableTrackerWindowPosition`, `ConsumableTrackerConfiguration`, `ConsumableTrackerAddonProtections`.
- Config = Lua table, portable. `/consumabletracker reset` → wipe to class default.

## Version
Bump `## Version:` in `ConsumableTracker.toc`. Drives zip name in `package`.

## References
WoW API docs (warcraft.wiki.gg). Verify events/fns exist in Classic/TBC (version badges on each page).
- API index: https://warcraft.wiki.gg/wiki/World_of_Warcraft_API
- FrameXML functions: https://warcraft.wiki.gg/wiki/FrameXML_functions
- LUA environment: https://warcraft.wiki.gg/wiki/Lua_functions