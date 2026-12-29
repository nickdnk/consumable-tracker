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

## Warcraft DB (WoW Forever data)
Source for Forever item/spell/enchant IDs: https://forever.warcraftdb.com. Pages are client-rendered (WebFetch sees only `{{ }}` templates) → use JSON API via `tools/wdb.py` (stdlib Python, runs on host, not Docker).

```bash
tools/wdb.py search major firestone   # name search: items, spells, enchantments. Max 10 hits → narrow query ("firestone 3")
tools/wdb.py item 5522 13602          # class/ilvl + Use/Equip spell IDs + tooltip text
tools/wdb.py spell 1237152            # stats, effects, ranks, tooltip
tools/wdb.py enchant 8059             # enchantment name
tools/wdb.py tab spell 1237152 used-by-item   # raw node tab rows
tools/wdb.py raw data/node/item/5522  # any /api/ path
```

Endpoints (`https://forever.warcraftdb.com/api/...`):
- `v1/search?q=<text>` → `[{id, type: item|spell|enchantment|..., name}]`, 10 max.
- `data/node/<item|spell|enchantment>/<id>` → `data` (basic fields), `extra` (spell: `spell_stats`, `spell_effects`), `tabs` (slug + count).
- `data/node/<node>/<id>/tab/<slug>` → `rows`. Tabs: item `created-by`; spell `ranks`, `used-by-item`.
- `v1/tooltip/<item|spell|enchantment>/<id>` → `{html, name}`. Item Use/Equip spell IDs only here: `data-tooltip="spell:<id>"`. Unknown id → HTML page, not JSON.

Gotchas:
- Item→enchant link missing: item `enchantment_id` null, spell effects show opaque `Effect 360` (Forever imbue) with no link. Get spell→enchant from wago.tools instead (below).
- No duration on warcraftdb. Real duration: wago.tools `db2 SpellItemEnchantment ID=<enchant>` → `Duration` (seconds; code stores minutes). Never assume one imbue's duration from another (warlock stones 120 min vs mage scrolls 60).
- Multiple ranks: items separate IDs, spells via `ranks` tab, enchants numbered by name. Map every rank.

### wago.tools (raw client DB2, fills warcraftdb gaps)
`tools/wdb.py db2 <Table> <Col>=<val> [product]`. Products: `wowf` = Forever (default), `wow_classic_era`, `wow_anniversary`.
- Spell → enchant: `db2 SpellEffect SpellID=<spell>` → `EffectMiscValue_0` (seen on Effect 360, Forever imbue).
- Enchant → duration/name: `db2 SpellItemEnchantment ID=<enchant>` → `Duration` (s), `Name_lang`. Spell `SpellMisc.DurationIndex` is 0 for imbues, so don't use it.
- Item → spell: warcraftdb item tooltip (`tools/wdb.py item <id>`). ItemEffect table has no item ID column.
- API: `https://wago.tools/api/builds` (latest version per product), `https://wago.tools/db2/<Table>/csv?build=<ver>&filter[<Col>]=exact:<val>`.

### Verify hardcoded enchants
`tools/verify_enchants.py [era sod tbc wotlk forever]` → dumps `mappedEnchantItems`/`mappedEnchantSpells` per version (`tools/dump_enchants.lua` in test image) and checks enchant ID (item → ItemEffect → SpellEffect), charges (SpellItemEnchantment.Charges) and duration. Run after touching enchant tables.
- Duration source: Forever = DB2 `Duration`. Era/TBC/Wrath keep duration server-side → Wowhead tooltip text ("lasts for 30 minutes"). `?` rows = no duration in tooltip, unchecked.
- Known, expected fails: Rockbiter on TBC (server-side dummy spell, no client link) and Wrath (removed); Crippling II / Mind-numbing II–III on Wrath (removed ranks).
- Products: era/sod `wow_classic_era`, tbc `wow_anniversary`, wotlk `wow_classic_titan`, forever `wowf`. Cache: `$TMPDIR/wago-cache`.

### Verify hardcoded buffs
`tools/verify_buffs.py [--names] [era tbc wotlk forever]` → dumps `mappedItemBuffs` per version (`tools/dump_buffs.lua` in test image) and checks item → Use spell → triggered spells reach the mapped buff. `--names` also lists items/spells whose constant differs from client name. Run after touching item or buff tables.
- Expect 0 fails. Buffs that work in game but have no client link (Bobbing Apple, Winter Veil Cookie → 24870) are listed in `CONFIRMED` in the script.

### Other
- Classic Era data: Wowhead tooltip JSON `https://nether.wowhead.com/classic/tooltip/<item|spell>/<id>` (Classic items/spells can differ from Forever, e.g. warlock stones are off-hand items there).

## References
WoW API docs (warcraft.wiki.gg). Verify events/fns exist in Classic/TBC (version badges on each page).
- API index: https://warcraft.wiki.gg/wiki/World_of_Warcraft_API
- FrameXML functions: https://warcraft.wiki.gg/wiki/FrameXML_functions
- LUA environment: https://warcraft.wiki.gg/wiki/Lua_functions