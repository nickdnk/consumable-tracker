-- Unit tests for the pure row-edit grid helpers in pure.lua.

local ns = {}
local function loadModule(path)
    local loader, err = loadfile(path)
    if not loader then
        error("could not load " .. path .. ": " .. tostring(err))
    end
    return loader("ConsumableTracker", ns)
end

loadModule("stubs/wow.lua")
loadModule("Locale/enUS.lua")
loadModule("util.lua")
_G.ConsumableTrackerAddon = _G.ConsumableTrackerAddon or {}
loadModule("protections.lua")
loadModule("pure.lua")
local Pure = ns.Pure

describe("Pure.RowEditEntryKey", function()
    it("returns explicit .buff on a multi-item table", function()
        assert.equals(123, Pure.RowEditEntryKey({ buff = 123, ids = { 1, 2 } }, {}))
    end)

    it("falls back to mappedItemBuffs for bare integers", function()
        assert.equals(456, Pure.RowEditEntryKey(7, { [7] = 456 }))
    end)

    it("returns nil for bare item not in mapping", function()
        assert.is_nil(Pure.RowEditEntryKey(99, { [7] = 456 }))
    end)
end)

describe("Pure.RowEditCells", function()
    it("flattens a buffs row", function()
        local row = { name = "X", buffs = { 100, 200, 300 } }
        local cells = Pure.RowEditCells(row, {})
        assert.equals(3, #cells)
        assert.equals(100, Pure.RowEditCellId(cells[1]))
        assert.equals(row.buffs, cells[1].sourceArray)
        assert.equals(1, cells[1].sourceIndex)
        assert.is_nil(cells[1].groupKey)
        assert.is_nil(cells[1].parentArray)
    end)

    it("flattens an enchants row", function()
        local row = { name = "X", enchants = { 50, 60 } }
        local cells = Pure.RowEditCells(row, {})
        assert.equals(2, #cells)
        assert.equals(60, Pure.RowEditCellId(cells[2]))
        assert.equals(row.enchants, cells[2].sourceArray)
        assert.is_nil(cells[2].groupKey)
    end)

    it("returns buffs when both buffs and items are present (buffs wins)", function()
        local row = { name = "X", buffs = { 10 }, items = { 20 } }
        local cells = Pure.RowEditCells(row, {})
        assert.equals(1, #cells)
        assert.equals(10, Pure.RowEditCellId(cells[1]))
    end)

    it("derives groupKey for bare items from mappedItemBuffs", function()
        local row = { name = "X", items = { 7, 8, 9 } }
        local cells = Pure.RowEditCells(row, { [7] = 555, [8] = 555, [9] = 999 })
        assert.equals(555, cells[1].groupKey)
        assert.equals(555, cells[2].groupKey)
        assert.equals(999, cells[3].groupKey)
        assert.equals(row.items, cells[1].sourceArray)
        assert.equals(1, cells[1].sourceIndex)
    end)

    it("expands a multi-item entry into one cell per sub-id", function()
        local multi = { buff = 777, ids = { 11, 22, 33 } }
        local row = { name = "X", items = { multi } }
        local cells = Pure.RowEditCells(row, {})
        assert.equals(3, #cells)
        for i, c in ipairs(cells) do
            assert.equals(777, c.groupKey)
            assert.equals(multi.ids, c.sourceArray)
            assert.equals(i, c.sourceIndex)
            assert.equals(row.items, c.parentArray)
            assert.equals(1, c.parentIndex)
        end
        assert.equals(11, Pure.RowEditCellId(cells[1]))
        assert.equals(33, Pure.RowEditCellId(cells[3]))
    end)

    it("handles mixed bare + multi in one row", function()
        local multi = { buff = 888, ids = { 41, 42 } }
        local row = { name = "X", items = { 7, multi, 9 } }
        local cells = Pure.RowEditCells(row, { [7] = 100, [9] = 200 })
        assert.equals(4, #cells)
        assert.equals(100, cells[1].groupKey)
        assert.equals(888, cells[2].groupKey)
        assert.equals(888, cells[3].groupKey)
        assert.equals(200, cells[4].groupKey)
        -- bare item parent = source
        assert.is_nil(cells[1].parentArray)
        -- multi sub-cells: source is the ids table, parent is the items table
        assert.equals(multi.ids, cells[2].sourceArray)
        assert.equals(row.items, cells[2].parentArray)
        assert.equals(2, cells[2].parentIndex)
    end)

    it("returns empty for a row with no buffs/enchants/items", function()
        assert.equals(0, #Pure.RowEditCells({ name = "X" }, {}))
    end)
end)

describe("Pure.RowEditSwap", function()
    it("swaps slots within the same group (buffs)", function()
        local row = { buffs = { 10, 20, 30 } }
        local cells = Pure.RowEditCells(row, {})
        local ok = Pure.RowEditSwap(cells[1], cells[3], {})
        assert.is_true(ok)
        assert.same({ 30, 20, 10 }, row.buffs)
    end)

    it("swaps slots within a multi-item ids[]", function()
        local multi = { buff = 1, ids = { 11, 22, 33 } }
        local row = { items = { multi } }
        local cells = Pure.RowEditCells(row, {})
        local ok = Pure.RowEditSwap(cells[1], cells[3], {})
        assert.is_true(ok)
        assert.same({ 33, 22, 11 }, multi.ids)
    end)

    it("returns false for nil / identical cells", function()
        local row = { buffs = { 1 } }
        local cells = Pure.RowEditCells(row, {})
        assert.is_false(Pure.RowEditSwap(nil, cells[1], {}))
        assert.is_false(Pure.RowEditSwap(cells[1], nil, {}))
        assert.is_false(Pure.RowEditSwap(cells[1], cells[1], {}))
    end)

    it("later→earlier: dragging cells[2] onto cells[1] inserts before", function()
        local mapping = { [7] = 100, [8] = 200 }
        local row = { items = { 7, 8 } }
        local cells = Pure.RowEditCells(row, mapping)
        local ok = Pure.RowEditSwap(cells[2], cells[1], mapping)
        assert.is_true(ok)
        assert.same({ 8, 7 }, row.items)
    end)

    it("earlier→later: dragging cells[1] onto cells[2] inserts after", function()
        -- Same two-item row dragged in the opposite direction also swaps positions —
        -- the source slides past the target on whichever side it came from.
        local mapping = { [7] = 100, [8] = 200 }
        local row = { items = { 7, 8 } }
        local cells = Pure.RowEditCells(row, mapping)
        local ok = Pure.RowEditSwap(cells[1], cells[2], mapping)
        assert.is_true(ok)
        assert.same({ 8, 7 }, row.items)
    end)

    it("later→earlier: bare item lifted before multi group", function()
        local mapping = { [9] = 500 }
        local multi = { buff = 111, ids = { 41, 42 } }
        local row = { items = { multi, 9 } }
        local cells = Pure.RowEditCells(row, mapping)
        local ok = Pure.RowEditSwap(cells[3], cells[1], mapping)
        assert.is_true(ok)
        assert.equals(9, row.items[1])
        assert.equals(multi, row.items[2])
        assert.equals(2, #row.items)
    end)

    it("earlier→later: bare item dropped onto multi group lands after", function()
        -- Lone item at items[1] dropped onto multi group at items[2] → multi shifts to
        -- items[1], lone lands at items[2]. Cells: [G1,G2,lone] from drag-source
        -- perspective.
        local mapping = { [9] = 500 }
        local multi = { buff = 111, ids = { 41, 42 } }
        local row = { items = { 9, multi } }
        local cells = Pure.RowEditCells(row, mapping)
        local ok = Pure.RowEditSwap(cells[1], cells[2], mapping)
        assert.is_true(ok)
        assert.equals(multi, row.items[1])
        assert.equals(9, row.items[2])
        assert.equals(2, #row.items)
    end)

    it("later→earlier: preserves group internal order during cross-group insert-before", function()
        local mapping = { [1] = 100, [2] = 100, [3] = 100, [4] = 200, [5] = 200 }
        local row = { items = { 1, 2, 3, 4, 5 } }
        local cells = Pure.RowEditCells(row, mapping)
        local ok = Pure.RowEditSwap(cells[5], cells[1], mapping)
        assert.is_true(ok)
        assert.same({ 4, 5, 1, 2, 3 }, row.items)
    end)

    it("earlier→later: preserves group internal order during cross-group insert-after", function()
        -- group A (100) = positions 1,2,3 ; group B (200) = positions 4,5. Drag any A
        -- cell onto any B cell → A's block (1,2,3) lands after B's block (4,5).
        local mapping = { [1] = 100, [2] = 100, [3] = 100, [4] = 200, [5] = 200 }
        local row = { items = { 1, 2, 3, 4, 5 } }
        local cells = Pure.RowEditCells(row, mapping)
        local ok = Pure.RowEditSwap(cells[1], cells[5], mapping)
        assert.is_true(ok)
        assert.same({ 4, 5, 1, 2, 3 }, row.items)
    end)

    it("dragging a trailing singleton onto an earlier multi-group inserts before it (regression)", function()
        local multi = { buff = 100, ids = { 11, 12, 13, 14, 15, 16 } }
        local mapping = { [20] = 200, [30] = 300, [40] = 400 }
        local row = { items = { multi, 20, 30, 40 } }
        local cells = Pure.RowEditCells(row, mapping)
        local ok = Pure.RowEditSwap(cells[9], cells[1], mapping)
        assert.is_true(ok)
        assert.equals(40, row.items[1])
        assert.equals(multi, row.items[2])
        assert.equals(20, row.items[3])
        assert.equals(30, row.items[4])
        assert.equals(4, #row.items)
    end)

    it("dragging a leading singleton onto a following multi-group inserts after it (regression)", function()
        -- Mirror of the trailing-singleton case: lone at items[1] dragged onto multi at
        -- items[2..] should slot after the group, not pile up before it.
        local multi = { buff = 100, ids = { 11, 12, 13, 14 } }
        local mapping = { [20] = 200, [30] = 300 }
        local row = { items = { 20, multi, 30 } }
        local cells = Pure.RowEditCells(row, mapping) -- 1 + 4 + 1 = 6 cells
        local ok = Pure.RowEditSwap(cells[1], cells[3], mapping)
        assert.is_true(ok)
        assert.equals(multi, row.items[1])
        assert.equals(20, row.items[2])
        assert.equals(30, row.items[3])
        assert.equals(3, #row.items)
    end)

    it("preserves parent array identity (no reassignment)", function()
        local mapping = { [7] = 100, [8] = 200 }
        local row = { items = { 7, 8 } }
        local originalRef = row.items
        local cells = Pure.RowEditCells(row, mapping)
        Pure.RowEditSwap(cells[1], cells[2], mapping)
        assert.equals(originalRef, row.items)
    end)

    it("no-ops when source and target share parentArray but groups are empty (defensive)", function()
        -- Construct a cell with a stale groupKey that doesn't match any entry. The function
        -- should detect zero members and bail rather than mutate.
        local row = { items = { 7, 8 } }
        local cells = Pure.RowEditCells(row, {})
        cells[1].groupKey = 9999 -- fake a key with no matching entries
        local ok = Pure.RowEditSwap(cells[1], cells[2], {})
        assert.is_false(ok)
        assert.same({ 7, 8 }, row.items)
    end)
end)

describe("Pure.RowEditGroupSizes", function()
    it("returns empty for cells without groupKey", function()
        local row = { buffs = { 1, 2, 3 } }
        local cells = Pure.RowEditCells(row, {})
        assert.same({}, Pure.RowEditGroupSizes(cells))
    end)

    it("counts cells per groupKey", function()
        local row = { items = { 1, 2, 3, 4 } }
        local mapping = { [1] = 100, [2] = 100, [3] = 200, [4] = 300 }
        local cells = Pure.RowEditCells(row, mapping)
        local sizes = Pure.RowEditGroupSizes(cells)
        assert.equals(2, sizes[100])
        assert.equals(1, sizes[200])
        assert.equals(1, sizes[300])
    end)

    it("counts multi-item sub-cells against their shared buff", function()
        local multi = { buff = 555, ids = { 11, 22, 33 } }
        local row = { items = { multi } }
        local cells = Pure.RowEditCells(row, {})
        local sizes = Pure.RowEditGroupSizes(cells)
        assert.equals(3, sizes[555])
    end)

    it("ignores cells with nil groupKey when counting", function()
        local mapping = { [1] = 100, [2] = 100 }
        local row = { items = { 1, 2, 99 } }
        local cells = Pure.RowEditCells(row, mapping)
        local sizes = Pure.RowEditGroupSizes(cells)
        assert.equals(2, sizes[100])
        assert.is_nil(sizes[99])
    end)

    it("crosses the 2-member threshold when a second item with the same buff is added", function()
        -- Before add: 1 bare item with mapped buff 100 → singleton, would not be tinted.
        local mapping = { [1] = 100, [2] = 100 }
        local row = { items = { 1 } }
        local before = Pure.RowEditGroupSizes(Pure.RowEditCells(row, mapping))
        assert.equals(1, before[100])

        -- Add another item that maps to the same buff via the insert-position helper.
        local pos = Pure.RowEditInsertPosition(row.items, 2, mapping)
        table.insert(row.items, pos, 2)

        -- After add: group reaches 2, so the modal would now tint both cells.
        local after = Pure.RowEditGroupSizes(Pure.RowEditCells(row, mapping))
        assert.equals(2, after[100])
    end)
end)

describe("Pure.RowEditInsertPosition", function()
    it("appends when the new item has no mapped buff", function()
        local items = { 1, 2, 3 }
        assert.equals(4, Pure.RowEditInsertPosition(items, 99, { [1] = 100, [2] = 100 }))
    end)

    it("appends when no existing entry shares the new item's buff", function()
        local items = { 1, 2 }
        local mapping = { [1] = 100, [2] = 200, [99] = 300 }
        assert.equals(3, Pure.RowEditInsertPosition(items, 99, mapping))
    end)

    it("inserts right after the last bare entry sharing the buff", function()
        local items = { 1, 2, 3, 4 }
        -- group A (100) = {1, 3} ; group B (200) = {2, 4}
        local mapping = { [1] = 100, [2] = 200, [3] = 100, [4] = 200, [99] = 100 }
        -- new item 99 shares buff 100 → insert after item 3 (last match), at position 4
        assert.equals(4, Pure.RowEditInsertPosition(items, 99, mapping))
    end)

    it("inserts after a matching multi-item entry", function()
        local multi = { buff = 555, ids = { 41, 42 } }
        local items = { 1, multi, 3 }
        local mapping = { [1] = 100, [3] = 300, [99] = 555 }
        -- new item maps to buff 555, multi's buff is 555 → insert after multi (position 3)
        assert.equals(3, Pure.RowEditInsertPosition(items, 99, mapping))
    end)

    it("handles items at the start of the array", function()
        local items = { 1, 2, 3 }
        local mapping = { [1] = 100, [2] = 200, [3] = 300, [99] = 100 }
        assert.equals(2, Pure.RowEditInsertPosition(items, 99, mapping))
    end)
end)

describe("Pure.ResolveIdLookup", function()
    -- Real Classic IDs. WowMockFixtures.items/spells/itemSpells ship pre-populated with these
    -- (see stubs/wow.lua), and ns.mappedEnchantItems / mappedEnchantSpells / mappedItemBuffs
    -- come from util.lua. Tests just reference the names below.
    local ELIXIR_OF_GIANTS = ns.mappedItems.ELIXIR_OF_GIANTS -- 9206: item w/ on-use spell
    local JUJU_MIGHT = ns.mappedItems.JUJU_MIGHT -- 12460: item, NOT in any ns.mapped* table
    local BUZZARD_WING = ns.mappedItems.BARBECUED_BUZZARD_WING -- 4457: item in mappedItemBuffs → 19709
    local WIZARD_OIL = ns.mappedItems.WIZARD_OIL -- 20750: item in mappedEnchantItems
    local WINDFURY_SPELL = ns.mappedImbues.WINDFURY_WEAPON_1 -- 8232: spell in mappedEnchantSpells
    local WELL_FED_SPELL = ns.mappedItemBuffs[BUZZARD_WING] -- 19709: known buff spell

    it("buffs row + known spell id: returns (BUFFS, name)", function()
        local label, err = Pure.ResolveIdLookup({ buffs = { 999 } }, WELL_FED_SPELL)
        assert.equals("Well Fed", label)
        assert.is_false(err)
    end)

    it("buffs row + id valid as item but not as spell: nil for retry, no false type_mismatch", function()
        -- BUZZARD_WING (4457) IS a valid item, but buffs row must not consult the item
        -- namespace and claim type_mismatch — spell/item IDs share the integer namespace.
        local label, err = Pure.ResolveIdLookup({ buffs = { 999 } }, BUZZARD_WING)
        assert.is_nil(label)
        assert.is_false(err)
    end)

    it("items row + valid+usable item: returns name", function()
        local label = Pure.ResolveIdLookup({ items = { 999 } }, ELIXIR_OF_GIANTS)
        assert.equals("Elixir of Giants", label)
    end)

    it("items row + id that's not an item: type_mismatch", function()
        -- WELL_FED_SPELL is a spell-namespace id, not seeded in items → definitive type_mismatch.
        local label, err = Pure.ResolveIdLookup({ items = { 999 } }, WELL_FED_SPELL)
        assert.is_nil(label)
        assert.is_true(err)
    end)

    it("items row + valid item without usable spell or mapped buff: still accepted as checklist", function()
        -- JUJU_MIGHT has no GetItemSpell entry and isn't in mappedItemBuffs, so there's no
        -- on-use to track. We still accept it: the row falls back to checklist mode
        -- (count + minimum) instead of tracking an aura.
        local label, err = Pure.ResolveIdLookup({ items = { 999 } }, JUJU_MIGHT)
        assert.is_false(err)
        assert.is_not_nil(label)
    end)

    it("items row + item without GetItemSpell but mapped buff: ok", function()
        local label = Pure.ResolveIdLookup({ items = { 999 } }, BUZZARD_WING)
        assert.equals("Barbecued Buzzard Wing", label)
    end)

    it("enchants row + mapped enchant item: returns name", function()
        local label = Pure.ResolveIdLookup({ enchants = { 999 } }, WIZARD_OIL)
        assert.equals("Wizard Oil", label)
    end)

    it("enchants row + mapped imbue spell: returns name", function()
        local label = Pure.ResolveIdLookup({ enchants = { 999 } }, WINDFURY_SPELL)
        assert.equals("Windfury Weapon", label)
    end)

    it("enchants row + unmapped id: type_mismatch", function()
        -- JUJU_MIGHT exists as an item but isn't in mappedEnchantItems/Spells.
        local label, err = Pure.ResolveIdLookup({ enchants = { 999 } }, JUJU_MIGHT)
        assert.is_nil(label)
        assert.is_true(err)
    end)

    it("enchants row + mapped item with uncached name: nil for retry (no bare-id label)", function()
        -- Drop the cached item record briefly: mapping still confirms it's an enchant, but
        -- GetItemInfo returns nil — caller must retry, not commit "20750" as a label.
        local cached = _G.WowMockFixtures.items[WIZARD_OIL]
        _G.WowMockFixtures.items[WIZARD_OIL] = nil
        local label, err = Pure.ResolveIdLookup({ enchants = { 999 } }, WIZARD_OIL)
        _G.WowMockFixtures.items[WIZARD_OIL] = cached
        assert.is_nil(label)
        assert.is_false(err)
    end)

    it("enchants row + mapped spell with uncached name: nil for retry", function()
        local cached = _G.WowMockFixtures.spells[WINDFURY_SPELL]
        _G.WowMockFixtures.spells[WINDFURY_SPELL] = nil
        local label, err = Pure.ResolveIdLookup({ enchants = { 999 } }, WINDFURY_SPELL)
        _G.WowMockFixtures.spells[WINDFURY_SPELL] = cached
        assert.is_nil(label)
        assert.is_false(err)
    end)
end)

describe("Pure.FindRowContainingId", function()
    local function buffsRow(name, ids)
        return { name = name, buffs = ids }
    end
    local function itemsRow(name, ids)
        return { name = name, items = ids }
    end
    local function enchantsRow(name, slot, ids)
        return { name = name, enchants = ids, slot = slot }
    end

    it("returns nil + nil when id is absent", function()
        local config = { buffsRow("A", { 1, 2 }), itemsRow("B", { 100 }) }
        local idx, name = Pure.FindRowContainingId(config, 999)
        assert.is_nil(idx)
        assert.is_nil(name)
    end)

    it("locates an id in a buffs row", function()
        local config = { buffsRow("A", { 1, 2 }), buffsRow("B", { 3 }) }
        local idx, name = Pure.FindRowContainingId(config, 3)
        assert.equals(2, idx)
        assert.equals("B", name)
    end)

    it("locates an id in an items row (bare integer)", function()
        local config = { itemsRow("X", { 100 }) }
        local idx, name = Pure.FindRowContainingId(config, 100)
        assert.equals(1, idx)
        assert.equals("X", name)
    end)

    it("locates an id in an items row (MultiItemBuff form)", function()
        local config = { itemsRow("X", { { ids = { 500, 501 }, buff = 9000 } }) }
        local idx, name = Pure.FindRowContainingId(config, 501)
        assert.equals(1, idx)
        assert.equals("X", name)
    end)

    it("flags same-slot enchant duplicates", function()
        local config = { enchantsRow("MH-1", "mainhand", { 23529 }) }
        local idx = Pure.FindRowContainingId(config, 23529, enchantsRow("MH-2", "mainhand", {}))
        assert.equals(1, idx)
    end)

    it("ignores cross-slot enchant matches when editing an enchant row", function()
        -- Same id on OH should not block adding it to MH.
        local config = { enchantsRow("OH", "offhand", { 23529 }) }
        local idx = Pure.FindRowContainingId(config, 23529, enchantsRow("MH", "mainhand", {}))
        assert.is_nil(idx)
    end)

    it("without editingRow, finds cross-slot enchants (slot-agnostic mode)", function()
        local config = { enchantsRow("OH", "offhand", { 23529 }) }
        local idx, name = Pure.FindRowContainingId(config, 23529)
        assert.equals(1, idx)
        assert.equals("OH", name)
    end)

    it("editingRow as a non-enchant row keeps slot-agnostic search", function()
        -- Editing a buffs row shouldn't get the cross-slot pass treatment.
        local config = { enchantsRow("OH", "offhand", { 23529 }) }
        local idx = Pure.FindRowContainingId(config, 23529, buffsRow("Buffs", { 1 }))
        assert.equals(1, idx)
    end)
end)

describe("Pure.RowKind", function()
    local rk = ns.rowKey
    it("returns BUFFS when buffs array is populated", function()
        assert.equals(rk.BUFFS, Pure.RowKind({ buffs = { 1 } }))
    end)
    it("returns ENCHANTS when enchants array is populated", function()
        assert.equals(rk.ENCHANTS, Pure.RowKind({ enchants = { 1 } }))
    end)
    it("returns ITEMS by elimination (default branch)", function()
        assert.equals(rk.ITEMS, Pure.RowKind({ items = { 1 } }))
        assert.equals(rk.ITEMS, Pure.RowKind({}))
    end)
end)

describe("Pure.RowEditColorIndex", function()
    it("returns deterministic index for the same buff ID", function()
        for _, id in ipairs({ 1, 25, 1000, 99999 }) do
            local a = Pure.RowEditColorIndex(id, 16)
            local b = Pure.RowEditColorIndex(id, 16)
            assert.equals(a, b)
        end
    end)

    it("respects paletteSize bound", function()
        for id = 1, 100 do
            local idx = Pure.RowEditColorIndex(id, 6)
            assert.is_true(idx >= 0 and idx < 6)
        end
    end)

    it("spreads adjacent IDs across the palette", function()
        -- The multiplicative hash should not assign consecutive IDs to the same index for a
        -- 16-color palette; check at least 5 distinct colors across 16 sequential IDs.
        local seen = {}
        for id = 1, 16 do
            seen[Pure.RowEditColorIndex(id, 16)] = true
        end
        local count = 0
        for _ in pairs(seen) do
            count = count + 1
        end
        assert.is_true(count >= 5)
    end)

    it("returns nil for non-numeric keys", function()
        assert.is_nil(Pure.RowEditColorIndex(nil, 6))
        assert.is_nil(Pure.RowEditColorIndex("abc", 6))
        assert.is_nil(Pure.RowEditColorIndex({}, 6))
    end)

    it("returns nil when paletteSize is non-positive", function()
        assert.is_nil(Pure.RowEditColorIndex(10, 0))
        assert.is_nil(Pure.RowEditColorIndex(10, -1))
    end)
end)
