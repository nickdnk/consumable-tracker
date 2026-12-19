-- Unit tests for validator.lua. Run via busted.
-- Loads stubs/wow.lua (mock WoW API), populates WowMockFixtures, then
-- loads util.lua + validator.lua and wires the validator deps to the real
-- utils.* and ns.mapped* tables.

-- ===== Load stubs (provides mock WoW globals) =====
local function loadModule(path, ns)
    local loader, err = loadfile(path)
    if not loader then
        error("could not load " .. path .. ": " .. tostring(err))
    end
    return loader("ConsumableTracker", ns)
end

local ns = {}
loadModule("stubs/wow.lua", ns)
loadModule("Locale/enUS.lua", ns)

-- TBC for Adamantite Sharpening Stone, Deadly Poison VII enchant mappings.
WowMockFixtures.expansionLevel = 1

-- ===== Populate mock fixtures =====
-- Each item record matches the real GetItemInfo return shape (see WowItem in
-- stubs/wow.lua). Values are real Classic data; the stub projects them straight into the
-- API return tuple — no faking, no per-test seeding.
local function item(id, name, itemType, itemSubType, equipLoc, classID, subClassID)
    return {
        itemID = id,
        name = name,
        link = string.format("|cffffffff|Hitem:%d::::::::1:::::|h[%s]|h|r", id, name),
        quality = 2,
        itemLevel = 60,
        minLevel = 35,
        itemType = itemType,
        itemSubType = itemSubType,
        stackCount = 20,
        equipLoc = equipLoc,
        iconFileDataID = 99999,
        sellPrice = 0,
        classID = classID,
        subClassID = subClassID,
        bindType = 0,
        expansionID = 1,
    }
end
WowMockFixtures.items = {
    [16971] = item(16971, "Clamlette Surprise", "Consumable", "Food & Drink", "", 0, 5),
    [12215] = item(12215, "Heavy Kodo Stew", "Consumable", "Food & Drink", "", 0, 5),
    [12218] = item(12218, "Monster Omelette", "Consumable", "Food & Drink", "", 0, 5),
    [27657] = item(27657, "Blackened Basilisk", "Consumable", "Food & Drink", "", 0, 5),
    [22824] = item(22824, "Elixir of Major Strength", "Consumable", "Elixir", "", 0, 2),
    [23529] = item(23529, "Adamantite Sharpening Stone", "Trade Goods", "Materials", "", 7, 4),
    [22054] = item(22054, "Deadly Poison VII", "Consumable", "Other", "", 0, 8),
    [22841] = item(22841, "Major Fire Protection Potion", "Consumable", "Potion", "", 0, 1),
    [22846] = item(22846, "Major Shadow Protection Potion", "Consumable", "Potion", "", 0, 1),
}
local function spell(id, name)
    return { spellID = id, name = name, rank = "", iconID = 99999, castTime = 0, minRange = 0, maxRange = 0 }
end
WowMockFixtures.spells = {
    [19710] = spell(19710, "Well Fed +12"),
    [33263] = spell(33263, "Well Fed SP"),
    [11405] = spell(11405, "Elixir of Major Strength"),
    [28583] = spell(28583, "Major Fire Protection"),
    [28538] = spell(28538, "Major Shadow Protection"),
    [25898] = spell(25898, "Greater Blessing of Kings"),
    [2636] = spell(2636, "Sharpening Stone Enchant"),
    [2643] = spell(2643, "Deadly Poison VII Proc"),
}
WowMockFixtures.itemSpells = {
    [22841] = 28583,
    [22846] = 28538,
    [22824] = 11405,
}

-- ===== Load real addon modules =====
loadModule("util.lua", ns)
loadModule("validator.lua", ns)
---@diagnostic disable-next-line: missing-fields
_G.ConsumableTrackerAddon = {}
loadModule("pure.lua", ns)
loadModule("protections.lua", ns)

local utils = ns.utils
local Validate = ns.Validator.Validate

describe("Validator.Validate", function()
    describe("root shape", function()
        it("rejects non-table config", function()
            local code, rows, err = Validate(false, "nope")
            assert.equals(2, code)
            assert.is_nil(rows)
            assert.matches("must be a table", err)
        end)
        it("accepts empty config (empty profile)", function()
            local code, rows = Validate(false, {})
            assert.equals(0, code)
            assert.same({}, rows)
        end)
        it("rejects mixed dict+sequence config", function()
            local mixed = { { name = "A", buffs = { 25898 } } }
            mixed.foo = "bar"
            local code, _, err = Validate(false, mixed)
            assert.equals(2, code)
            assert.matches("LUA sequence", err)
        end)
    end)

    describe("row shape", function()
        it("rejects row not a table", function()
            local code, _, err = Validate(false, { "not a table" })
            assert.equals(2, code)
            assert.matches("is not a table", err)
        end)
        it("rejects unknown row key", function()
            local code, _, err = Validate(false, {
                { name = "X", items = { 16971 }, foobar = 1 },
            })
            assert.equals(2, code)
            assert.matches("unknown key 'foobar'", err)
        end)
        it("rejects missing name", function()
            local code, _, err = Validate(false, { { items = { 16971 } } })
            assert.equals(2, code)
            assert.matches("non%-empty 'name'", err)
        end)
        it("rejects empty name", function()
            local code, _, err = Validate(false, { { name = "", items = { 16971 } } })
            assert.equals(2, code)
            assert.matches("non%-empty 'name'", err)
        end)
        it("rejects when buffs/items/enchants all missing", function()
            local code, _, err = Validate(false, { { name = "X" } })
            assert.equals(2, code)
            assert.matches("must have a 'buffs', 'enchants' or 'items'", err)
        end)
        it("rejects when buffs and items both defined", function()
            local code, _, err = Validate(false, {
                { name = "X", items = { 16971 }, buffs = { 19710 } },
            })
            assert.equals(2, code)
            assert.matches("both", err)
        end)
        it("rejects negative warning", function()
            local code, _, err = Validate(false, {
                { name = "X", items = { 16971 }, warning = -5 },
            })
            assert.equals(2, code)
            assert.matches("'warning'", err)
        end)
        it("rejects non-number minimum", function()
            local code, _, err = Validate(false, {
                { name = "X", items = { 16971 }, minimum = "5" },
            })
            assert.equals(2, code)
            assert.matches("'minimum'", err)
        end)
        it("rejects minimum <= 0", function()
            local code, _, err = Validate(false, {
                { name = "X", items = { 16971 }, minimum = 0 },
            })
            assert.equals(2, code)
            assert.matches("'minimum'", err)
        end)
        it("rejects minimum on a buffs-only row", function()
            local code, _, err = Validate(false, {
                { name = "X", buffs = { 19710 }, minimum = 5 },
            })
            assert.equals(2, code)
            assert.matches("'minimum'", err)
        end)
        it("accepts a valid minimum on an items row and carries it to the resolved row", function()
            local code, rows = Validate(false, {
                { name = "X", items = { 16971 }, minimum = 5 },
            })
            assert.equals(0, code)
            assert.equals(5, rows[1].minimum)
        end)
        it("accepts a valid minimum on an enchants row (oils/sharpening stones)", function()
            local code, rows = Validate(false, {
                { name = "X", enchants = { 23529 }, slot = "mainhand", minimum = 3 },
            })
            assert.equals(0, code)
            assert.equals(3, rows[1].minimum)
        end)
        it("accepts a valid minimum on a buffs row paired with an ingredient", function()
            local code, rows = Validate(false, {
                { name = "X", buffs = { 19710 }, ingredient = 22054, minimum = 4 },
            })
            assert.equals(0, code)
            assert.equals(4, rows[1].minimum)
            assert.equals(22054, rows[1].ingredientItem.itemID)
        end)
    end)

    describe("ingredient", function()
        it("rejects non-number ingredient", function()
            local code, _, err = Validate(false, {
                { name = "X", buffs = { 19710 }, ingredient = "22054" },
            })
            assert.equals(2, code)
            assert.matches("'ingredient'", err)
        end)
        it("rejects ingredient <= 0", function()
            local code, _, err = Validate(false, {
                { name = "X", buffs = { 19710 }, ingredient = 0 },
            })
            assert.equals(2, code)
            assert.matches("'ingredient'", err)
        end)
        it("rejects ingredient on an items row", function()
            local code, _, err = Validate(false, {
                { name = "X", items = { 16971 }, ingredient = 22054 },
            })
            assert.equals(2, code)
            assert.matches("'ingredient'", err)
        end)
        it("rejects ingredient on an enchants row", function()
            local code, _, err = Validate(false, {
                { name = "X", enchants = { 23529 }, slot = "mainhand", ingredient = 22054 },
            })
            assert.equals(2, code)
            assert.matches("'ingredient'", err)
        end)
        it("resolves the ingredient to a ResolvedItem on the row", function()
            local code, rows = Validate(false, {
                { name = "X", buffs = { 19710 }, ingredient = 22054 },
            })
            assert.equals(0, code)
            assert.is_not_nil(rows[1].ingredientItem)
            assert.equals(22054, rows[1].ingredientItem.itemID)
            assert.equals("Deadly Poison VII", rows[1].ingredientItem.name)
        end)
        it("returns code 1 (retry) when ingredient item isn't in the cache yet", function()
            -- 99999 isn't seeded in WowMockFixtures, so ValidateItem returns nil.
            local code = Validate(false, {
                { name = "X", buffs = { 19710 }, ingredient = 99999 },
            })
            assert.equals(1, code)
        end)
        it("ignoreItemError=true swallows the missing ingredient and reports code 1", function()
            local code, rows = Validate(true, {
                { name = "X", buffs = { 19710 }, ingredient = 99999 },
            })
            assert.equals(1, code)
            assert.is_nil(rows)
        end)
    end)

    describe("slot", function()
        it("rejects 'slot' without 'enchants'", function()
            local code, _, err = Validate(false, {
                { name = "X", items = { 16971 }, slot = "mainhand" },
            })
            assert.equals(2, code)
            assert.matches("does not have 'enchants'", err)
        end)
        it("rejects 'enchants' without 'slot'", function()
            local code, _, err = Validate(false, {
                { name = "X", enchants = { 23529 } },
            })
            assert.equals(2, code)
            assert.matches("does not have a 'slot'", err)
        end)
        it("rejects invalid slot value", function()
            local code, _, err = Validate(false, {
                { name = "X", enchants = { 23529 }, slot = "foo" },
            })
            assert.equals(2, code)
            assert.matches("invalid enchant slot", err)
        end)
        it("accepts multiple rows on the same slot with different enchant ids", function()
            local code = Validate(false, {
                { name = "A", enchants = { 23529 }, slot = "mainhand" },
                { name = "B", enchants = { 22054 }, slot = "mainhand" },
            })
            assert.equals(0, code)
        end)
        it("rejects the same enchant id appearing twice on the same slot across rows", function()
            local code, _, err = Validate(false, {
                { name = "A", enchants = { 23529 }, slot = "mainhand" },
                { name = "B", enchants = { 23529 }, slot = "mainhand" },
            })
            assert.equals(2, code)
            assert.matches("duplicate", err)
        end)
    end)

    describe("items (bare ID form)", function()
        it("accepts a single item with mapped buff", function()
            local code, rows = Validate(false, {
                { name = "Food", items = { 16971 } },
            })
            assert.equals(0, code)
            assert.equals(1, #rows[1].buffs)
            assert.equals(16971, rows[1].buffs[1].item.itemID)
            assert.equals(19710, rows[1].buffs[1].spell.spellID)
        end)
        it("merges multiple bare items sharing same buff into one multi-item entry", function()
            local code, rows = Validate(false, {
                { name = "Well Fed", items = { 16971, 12215, 12218 } },
            })
            assert.equals(0, code)
            assert.equals(1, #rows[1].buffs)
            local buff = rows[1].buffs[1]
            assert.is_true(buff.isMultiItem)
            assert.equals(3, #buff.item)
            assert.equals(16971, buff.item[1].itemID)
            assert.equals(12215, buff.item[2].itemID)
            assert.equals(12218, buff.item[3].itemID)
        end)
        it("keeps distinct buffs as separate entries on same row", function()
            local code, rows = Validate(false, {
                { name = "Mixed", items = { 16971, 27657 } },
            })
            assert.equals(0, code)
            assert.equals(2, #rows[1].buffs)
        end)
        it("merges non-adjacent same-buff items: { x, y, z } where x and z share a buff", function()
            -- 16971 and 12215 share buff 19710; 27657 is a different buff between them.
            -- Validator should still group 16971 + 12215 into one multi-item entry.
            local code, rows = Validate(false, {
                { name = "Interleaved", items = { 16971, 27657, 12215 } },
            })
            assert.equals(0, code)
            assert.equals(2, #rows[1].buffs)
            local grouped = rows[1].buffs[1]
            assert.is_true(grouped.isMultiItem)
            assert.equals(2, #grouped.item)
            assert.equals(16971, grouped.item[1].itemID)
            assert.equals(12215, grouped.item[2].itemID)
            local singleton = rows[1].buffs[2]
            assert.is_false(singleton.isMultiItem)
            assert.equals(27657, singleton.item.itemID)
        end)
        it("rejects same buff across different rows", function()
            local code, _, err = Validate(false, {
                { name = "A", items = { 16971 } },
                { name = "B", items = { 12215 } },
            })
            assert.equals(2, code)
            assert.matches("duplicate spell '19710'", err)
        end)
        it("rejects duplicate item id on same row", function()
            local code, _, err = Validate(false, {
                { name = "X", items = { 16971, 16971 } },
            })
            assert.equals(2, code)
            assert.matches("duplicate item '16971'", err)
        end)
        it("rejects enchant item placed in 'items'", function()
            local code, _, err = Validate(false, {
                { name = "X", items = { 23529 } },
            })
            assert.equals(2, code)
            assert.matches("enchant item '23529'", err)
        end)
        it("rejects item with no on-use ability", function()
            local code, _, err = Validate(false, {
                { name = "X", items = { 99999 } },
            })
            assert.equals(1, code)
            assert.matches("invalid item", err)
        end)
        it("ignoreItemError swallows invalid items and reports code 1", function()
            local code, rows = Validate(true, {
                { name = "X", items = { 99999, 16971 } },
            })
            assert.equals(1, code)
            assert.is_nil(rows)
        end)
        it("rejects duplicate protection item across rows", function()
            local code, _, err = Validate(false, {
                { name = "Fire A", items = { 22841 } },
                { name = "Fire B", items = { 22841 } },
            })
            assert.equals(2, code)
            assert.matches("duplicate", err)
        end)
    end)

    describe("items (object form)", function()
        it("accepts { ids = {...}, buff = N } with single item", function()
            local code, rows = Validate(false, {
                { name = "X", items = { { ids = { 16971 }, buff = 19710 } } },
            })
            assert.equals(0, code)
            local buff = rows[1].buffs[1]
            assert.is_false(buff.isMultiItem)
            assert.equals(16971, buff.item.itemID)
        end)
        it("accepts { ids = {...}, buff = N } with multiple items as isMultiItem", function()
            local code, rows = Validate(false, {
                { name = "X", items = { { ids = { 16971, 12215 }, buff = 19710 } } },
            })
            assert.equals(0, code)
            local buff = rows[1].buffs[1]
            assert.is_true(buff.isMultiItem)
            assert.equals(2, #buff.item)
        end)
        it("rejects missing 'buff' in object form", function()
            local code, _, err = Validate(false, {
                { name = "X", items = { { ids = { 16971 } } } },
            })
            assert.equals(2, code)
            assert.matches("missing property 'buff'", err)
        end)
        it("rejects missing 'ids' in object form", function()
            local code, _, err = Validate(false, {
                { name = "X", items = { { buff = 19710 } } },
            })
            assert.equals(2, code)
            assert.matches("missing or invalid 'ids'", err)
        end)
        it("rejects duplicate item id within object form", function()
            local code, _, err = Validate(false, {
                { name = "X", items = { { ids = { 16971, 16971 }, buff = 19710 } } },
            })
            assert.equals(2, code)
            assert.matches("duplicate item ID '16971'", err)
        end)
    end)

    describe("enchants", function()
        it("accepts mainhand enchant item", function()
            local code, rows = Validate(false, {
                { name = "Stone", enchants = { 23529 }, slot = "mainhand" },
            })
            assert.equals(0, code)
            assert.equals(utils.ENCHANT_SLOT_MAINHAND, rows[1].enchantSlot)
            assert.equals(23529, rows[1].buffs[1].item.itemID)
        end)
        it("rejects duplicate enchant item on row", function()
            local code, _, err = Validate(false, {
                { name = "Stone", enchants = { 23529, 23529 }, slot = "mainhand" },
            })
            assert.equals(2, code)
            assert.matches("duplicate enchant item '23529'", err)
        end)
        it("rejects non-enchant in enchants list", function()
            local code, _, err = Validate(false, {
                { name = "X", enchants = { 99999 }, slot = "mainhand" },
            })
            assert.equals(2, code)
            assert.matches("does not map to a known enchant", err)
        end)
    end)

    describe("buffs (spell-only)", function()
        it("accepts spell-only row", function()
            local code, rows = Validate(false, {
                { name = "Kings", buffs = { 25898 } },
            })
            assert.equals(0, code)
            assert.equals(25898, rows[1].buffs[1].spell.spellID)
        end)
        it("rejects invalid spell ID", function()
            local code, _, err = Validate(false, {
                { name = "X", buffs = { 99999 } },
            })
            assert.equals(2, code)
            assert.matches("invalid spell", err)
        end)
        it("rejects duplicate spell across rows", function()
            local code, _, err = Validate(false, {
                { name = "A", buffs = { 25898 } },
                { name = "B", buffs = { 25898 } },
            })
            assert.equals(2, code)
            assert.matches("duplicate spell '25898'", err)
        end)
    end)
end)

describe("Validator.Validate missing item IDs", function()
    -- 99998/99999 aren't seeded in WowMockFixtures, so ValidateItem returns nil for them.
    it("lists the uncached item when strict validation stops at it", function()
        local code, _, err, missing = Validate(false, { { name = "X", items = { 99999 } } })
        assert.equals(1, code)
        assert.is_not_nil(err)
        assert.same({ [99999] = true }, missing)
    end)
    it("lists every uncached item across rows when lenient", function()
        local code, rows, err, missing = Validate(true, {
            { name = "A", items = { 16971, 99999 } },
            { name = "B", buffs = { 25898 }, ingredient = 99998 },
        })
        assert.equals(1, code, err)
        assert.is_nil(rows)
        assert.same({ [99998] = true, [99999] = true }, missing)
    end)
    it("flags an uncached item inside an { ids, buff } object when lenient", function()
        local code, _, _, missing = Validate(true, {
            { name = "X", items = { { ids = { 16971, 99999 }, buff = 19710 } } },
        })
        assert.equals(1, code)
        assert.same({ [99999] = true }, missing)
    end)
    it("leaves malformed item IDs out of the missing list", function()
        local code, _, _, missing = Validate(true, {
            { name = "X", items = { { ids = { 16971, 1.5, 0, -5 }, buff = 19710 } } },
        })
        assert.equals(1, code)
        assert.same({}, missing)
    end)
    it("returns no missing list when everything resolves", function()
        local code, _, _, missing = Validate(true, { { name = "X", items = { 16971 } } })
        assert.equals(0, code)
        assert.is_nil(missing)
    end)
end)
