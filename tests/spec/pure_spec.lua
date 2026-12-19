-- Unit tests for pure.lua. No WoW API needed; functions are pure.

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
-- protections.lua attaches helper methods to the global addon object; stub it for loading.
_G.ConsumableTrackerAddon = _G.ConsumableTrackerAddon or {}
loadModule("protections.lua") -- real ns.protectionPots (keyed by absorb-buff spell ID)
loadModule("pure.lua")
local Pure = ns.Pure

local WARNING = ns.utils.ActiveBarWarningColor
local NO_ITEM = ns.utils.NoItemColor
local GREEN = ns.utils.ActiveLabelColor

describe("Pure.GetGroupType", function()
    it("returns 'raid' when in raid", function()
        assert.equals("raid", Pure.GetGroupType(true, true))
        assert.equals("raid", Pure.GetGroupType(true, false))
    end)
    it("returns 'party' when grouped but not raid", function()
        assert.equals("party", Pure.GetGroupType(false, true))
    end)
    it("returns 'solo' when not grouped", function()
        assert.equals("solo", Pure.GetGroupType(false, false))
    end)
end)

describe("Pure.ShouldBeVisible", function()
    it("'always' is true in all group types", function()
        assert.is_true(Pure.ShouldBeVisible("always", "solo"))
        assert.is_true(Pure.ShouldBeVisible("always", "party"))
        assert.is_true(Pure.ShouldBeVisible("always", "raid"))
    end)
    it("'raid' is true only in raid", function()
        assert.is_false(Pure.ShouldBeVisible("raid", "solo"))
        assert.is_false(Pure.ShouldBeVisible("raid", "party"))
        assert.is_true(Pure.ShouldBeVisible("raid", "raid"))
    end)
    it("'raid_party' is true in raid or party", function()
        assert.is_false(Pure.ShouldBeVisible("raid_party", "solo"))
        assert.is_true(Pure.ShouldBeVisible("raid_party", "party"))
        assert.is_true(Pure.ShouldBeVisible("raid_party", "raid"))
    end)
    it("unknown visibility returns false", function()
        assert.is_false(Pure.ShouldBeVisible("foo", "raid"))
    end)
end)

describe("Pure.GetAverageForProtection", function()
    it("floors the average of min and max", function()
        assert.equals(2900, Pure.GetAverageForProtection({ min_value = 2800, max_value = 3000 }))
        assert.equals(0, Pure.GetAverageForProtection({ min_value = 0, max_value = 1 }))
        assert.equals(50, Pure.GetAverageForProtection({ min_value = 50, max_value = 50 }))
    end)
end)

describe("Pure.ResolveProtectionFromPotion", function()
    local state = { min = 2800, max = 4001, average = 3400, absorbed = 200 }
    it("uses min when configured", function()
        local remaining, maxValue = Pure.ResolveProtectionFromPotion(state, "min")
        assert.equals(2600, remaining)
        assert.equals(2800, maxValue)
    end)
    it("uses avg when configured", function()
        local remaining, maxValue = Pure.ResolveProtectionFromPotion(state, "avg")
        assert.equals(3200, remaining)
        assert.equals(3400, maxValue)
    end)
    it("uses max when configured", function()
        local remaining, maxValue = Pure.ResolveProtectionFromPotion(state, "max")
        assert.equals(3801, remaining)
        assert.equals(4001, maxValue)
    end)
end)

describe("Pure.DetermineIconForNonActiveSpell", function()
    ---@param opts { icon:integer, name:string, useable:boolean }
    ---@return ResolvedBuff
    local function spellBuff(opts)
        return { spell = { icon = opts.icon, name = opts.name, isUseable = opts.useable }, item = nil }
    end
    ---@param opts { itemID:integer, name:string, icon:integer, count:integer? }
    ---@return ResolvedBuff
    local function itemBuff(opts)
        return {
            spell = nil,
            item = { itemID = opts.itemID, name = opts.name, icon = opts.icon, count = opts.count or 0 },
            isMultiItem = false,
        }
    end
    ---@param items ResolvedItem[]
    ---@return ResolvedBuff
    local function multiItemBuff(items)
        return { spell = nil, item = items, isMultiItem = true }
    end

    it("single spell buff: uses spell icon + name + warning color when useable", function()
        ---@type ResolvedRow
        local row = {
            isSelected = true,
            isMissingOrBelowWarning = true,
            clickable = true,
            name = "Kings",
            buffs = { spellBuff({ icon = 100, name = "Greater Blessing of Kings", useable = true }) },
        }
        local icon, name, color, hasUseable = Pure.DetermineIconForNonActiveSpell(row)
        assert.equals(100, icon)
        assert.equals("Kings", name) -- row name wins; spell name no longer surfaced
        assert.same(WARNING, color)
        assert.is_true(hasUseable)
    end)

    it("single spell buff not useable: no-item color", function()
        ---@type ResolvedRow
        local row = {
            isSelected = true,
            isMissingOrBelowWarning = true,
            clickable = true,
            name = "Kings",
            buffs = { spellBuff({ icon = 100, name = "Greater Blessing of Kings", useable = false }) },
        }
        local _, _, color, hasUseable = Pure.DetermineIconForNonActiveSpell(row)
        assert.same(NO_ITEM, color)
        assert.is_false(hasUseable)
    end)

    it("single item with count > 0: uses item icon and warning color", function()
        ---@type ResolvedRow
        local row = {
            isSelected = true,
            isMissingOrBelowWarning = true,
            clickable = true,
            name = "Food",
            totalItemCount = 5,
            buffs = { itemBuff({ itemID = 1, name = "Bread", icon = 200, count = 5 }) },
        }
        local icon, name, color = Pure.DetermineIconForNonActiveSpell(row)
        assert.equals(200, icon)
        assert.equals("Food", name)
        assert.same(WARNING, color)
    end)

    it("single item with count == 0: uses item icon as fallback, no-item color", function()
        ---@type ResolvedRow
        local row = {
            isSelected = true,
            isMissingOrBelowWarning = true,
            clickable = true,
            name = "Food",
            totalItemCount = 0,
            buffs = { itemBuff({ itemID = 1, name = "Bread", icon = 201, count = 0 }) },
        }
        local icon, _, color = Pure.DetermineIconForNonActiveSpell(row)
        assert.equals(201, icon)
        assert.same(NO_ITEM, color)
    end)

    it("minimum met (count >= minimum): green color", function()
        ---@type ResolvedRow
        local row = {
            isSelected = true,
            isMissingOrBelowWarning = true,
            clickable = true,
            name = "Food",
            totalItemCount = 5,
            minimum = 5,
            buffs = { itemBuff({ itemID = 1, name = "Bread", icon = 200, count = 5 }) },
        }
        local _, _, color = Pure.DetermineIconForNonActiveSpell(row)
        assert.same(GREEN, color)
    end)

    it("minimum not met (0 < count < minimum): stays warning color", function()
        ---@type ResolvedRow
        local row = {
            isSelected = true,
            isMissingOrBelowWarning = true,
            clickable = true,
            name = "Food",
            totalItemCount = 3,
            minimum = 5,
            buffs = { itemBuff({ itemID = 1, name = "Bread", icon = 200, count = 3 }) },
        }
        local _, _, color = Pure.DetermineIconForNonActiveSpell(row)
        assert.same(WARNING, color)
    end)

    it("multi-spell row with no items: uses row name + first useable spell icon", function()
        ---@type ResolvedRow
        local row = {
            isSelected = true,
            isMissingOrBelowWarning = true,
            clickable = true,
            name = "Aspect",
            buffs = {
                spellBuff({ icon = 300, name = "Aspect of the Hawk", useable = false }),
                spellBuff({ icon = 301, name = "Aspect of the Monkey", useable = true }),
            },
        }
        local icon, name, color, hasUseable = Pure.DetermineIconForNonActiveSpell(row)
        assert.equals(301, icon)
        assert.equals("Aspect", name)
        assert.same(WARNING, color)
        assert.is_true(hasUseable)
    end)

    it("multi-spell row with no useable spells: falls back to first spell icon, no-item color", function()
        ---@type ResolvedRow
        local row = {
            isSelected = true,
            isMissingOrBelowWarning = true,
            clickable = true,
            name = "Aspect",
            buffs = {
                spellBuff({ icon = 300, name = "X", useable = false }),
                spellBuff({ icon = 301, name = "Y", useable = false }),
            },
        }
        local icon, _, color = Pure.DetermineIconForNonActiveSpell(row)
        assert.equals(300, icon)
        assert.same(NO_ITEM, color)
    end)

    it("multi-item buff: uses first item with count>0", function()
        ---@type ResolvedRow
        local row = {
            isSelected = true,
            isMissingOrBelowWarning = true,
            clickable = true,
            name = "Well Fed",
            totalItemCount = 3,
            buffs = {
                multiItemBuff({
                    { itemID = 1, name = "A", icon = 401, count = 0 },
                    { itemID = 2, name = "B", icon = 402, count = 3 },
                }),
            },
        }
        local icon = Pure.DetermineIconForNonActiveSpell(row)
        assert.equals(402, icon)
    end)

    it("multi-item buff all zero counts: falls back to first item icon", function()
        ---@type ResolvedRow
        local row = {
            isSelected = true,
            isMissingOrBelowWarning = true,
            clickable = true,
            name = "Well Fed",
            totalItemCount = 0,
            buffs = {
                multiItemBuff({
                    { itemID = 1, name = "A", icon = 401, count = 0 },
                    { itemID = 2, name = "B", icon = 402, count = 0 },
                }),
            },
        }
        local icon, _, color = Pure.DetermineIconForNonActiveSpell(row)
        assert.equals(401, icon)
        assert.same(NO_ITEM, color)
    end)

    it("mixed spell + item row: name forced to row name when count + spell present", function()
        ---@type ResolvedRow
        local row = {
            isSelected = true,
            isMissingOrBelowWarning = true,
            clickable = true,
            name = "Combo",
            totalItemCount = 2,
            buffs = {
                spellBuff({ icon = 500, name = "Buff", useable = true }),
                itemBuff({ itemID = 1, name = "Potion", icon = 501, count = 2 }),
            },
        }
        local _, name, color, hasUseable = Pure.DetermineIconForNonActiveSpell(row)
        assert.equals("Combo", name)
        assert.is_true(hasUseable)
        assert.same(WARNING, color)
    end)

    it("enchant row prefixes name with MH marker", function()
        ---@type ResolvedRow
        local row = {
            isSelected = true,
            isMissingOrBelowWarning = true,
            clickable = true,
            name = "Sharpening",
            enchantSlot = 16,
            totalItemCount = 1,
            buffs = { itemBuff({ itemID = 1, name = "Stone", icon = 600, count = 1 }) },
        }
        local _, name = Pure.DetermineIconForNonActiveSpell(row)
        assert.matches("%[MH%]", name)
        assert.matches("Sharpening", name)
    end)

    it("enchant row prefixes name with OH marker", function()
        ---@type ResolvedRow
        local row = {
            isSelected = true,
            isMissingOrBelowWarning = true,
            clickable = true,
            name = "Poison",
            enchantSlot = 17,
            totalItemCount = 1,
            buffs = { itemBuff({ itemID = 1, name = "Deadly", icon = 700, count = 1 }) },
        }
        local _, name = Pure.DetermineIconForNonActiveSpell(row)
        assert.matches("%[OH%]", name)
        assert.matches("Poison", name)
    end)
end)

describe("Pure.PlaceDroppedItem", function()
    -- Buff resolver: item 100->buff 900, item 101->buff 900 (shares), item 200->buff 901.
    local function resolver(itemID)
        local map = { [100] = 900, [101] = 900, [200] = 901 }
        return map[itemID]
    end
    -- Real protection-school resolver: item -> absorb buff (mappedItemBuffs) -> protectionPots school.
    local function school(itemID)
        local buff = ns.mappedItemBuffs[itemID]
        local pot = buff and ns.protectionPots[buff]
        return pot and pot.school
    end
    -- Two real protection items sharing the "All" school (Greater / Lesser Ward of Shielding).
    local WARD_A = ns.mappedItems.GREATER_WARD_OF_SHIELDING
    local WARD_B = ns.mappedItems.LESSER_WARD_OF_SHIELDING

    it("adds a new single-item row when nothing matches", function()
        local config = {}
        local placement, idx = Pure.PlaceDroppedItem(config, 100, "Potion", resolver, school, false)
        assert.equals("added", placement)
        assert.equals(1, idx)
        assert.same({ 100 }, config[1].items)
        assert.equals("Potion", config[1].name)
    end)

    it("merges into an items row sharing the same buff", function()
        local config = { { name = "Heal", items = { 100 } } }
        local placement, idx = Pure.PlaceDroppedItem(config, 101, "Other", resolver, school, false)
        assert.equals("merged", placement)
        assert.equals(1, idx)
        assert.same({ 100, 101 }, config[1].items)
        assert.equals(1, #config) -- no new row
    end)

    it("merges into a multi-item (buff/ids) row sharing the same buff", function()
        local config = { { name = "Heal", items = { { buff = 900, ids = { 100 } } } } }
        local placement, idx = Pure.PlaceDroppedItem(config, 101, "Other", resolver, school, false)
        assert.equals("merged", placement)
        assert.equals(1, idx)
        -- appended as a bare ID; validator regroups by shared buff
        assert.same({ { buff = 900, ids = { 100 } }, 101 }, config[1].items)
    end)

    it("reports duplicate when the exact item is already tracked", function()
        local config = { { name = "Heal", items = { 100 } } }
        local placement, idx = Pure.PlaceDroppedItem(config, 100, "Other", resolver, school, false)
        assert.equals("duplicate", placement)
        assert.equals(1, idx)
        assert.same({ 100 }, config[1].items) -- unchanged
    end)

    it("reports duplicate when the buff is tracked by a spell-only row", function()
        local config = { { name = "Aura", buffs = { 900 } } }
        local placement, idx = Pure.PlaceDroppedItem(config, 100, "Other", resolver, school, false)
        assert.equals("duplicate", placement)
        assert.equals(1, idx)
        assert.is_nil(config[1].items)
    end)

    it("adds a new row when buff differs from all existing rows", function()
        local config = { { name = "Heal", items = { 100 } } }
        local placement, idx = Pure.PlaceDroppedItem(config, 200, "Agi", resolver, school, false)
        assert.equals("added", placement)
        assert.equals(2, idx)
        assert.same({ 200 }, config[2].items)
    end)

    it("adds a new row when the item has no resolvable buff", function()
        local config = {}
        local placement = Pure.PlaceDroppedItem(config, 999, "Mystery", resolver, school, false)
        assert.equals("added", placement)
        assert.same({ 999 }, config[1].items)
    end)

    it("merges a protection item into the row already holding its damage school", function()
        local config = { { name = "Protection", items = { WARD_A } } }
        local placement, idx = Pure.PlaceDroppedItem(config, WARD_B, "Other", resolver, school, false)
        assert.equals("merged", placement)
        assert.equals(1, idx)
        assert.same({ WARD_A, WARD_B }, config[1].items)
    end)

    it("adds a new row when the protection school isn't tracked yet", function()
        local config = { { name = "Heal", items = { 100 } } }
        local placement, idx = Pure.PlaceDroppedItem(config, WARD_B, "Wards", resolver, school, false)
        assert.equals("added", placement)
        assert.equals(2, idx)
        assert.same({ WARD_B }, config[2].items)
    end)

    it("inserts a new row at the top when insertAtTop is true", function()
        local config = { { name = "Existing", items = { 100 } } }
        local placement, idx = Pure.PlaceDroppedItem(config, 200, "Agi", resolver, school, true)
        assert.equals("added", placement)
        assert.equals(1, idx)
        assert.same({ 200 }, config[1].items)
        assert.equals("Existing", config[2].name)
    end)

    it("ignores insertAtTop when merging into an existing row", function()
        local config = { { name = "Other", items = { 999 } }, { name = "Heal", items = { 100 } } }
        local placement, idx = Pure.PlaceDroppedItem(config, 101, "Other", resolver, school, true)
        assert.equals("merged", placement)
        assert.equals(2, idx) -- merged into the existing buff-900 row, not prepended
        assert.same({ 100, 101 }, config[2].items)
        assert.equals(2, #config)
    end)
end)

describe("Pure.PlaceDroppedSpell", function()
    local function resolver(itemID)
        local map = { [100] = 900 }
        return map[itemID]
    end
    local function school()
        return nil
    end

    it("adds a new spell-only row when nothing matches", function()
        local config = {}
        local placement, idx = Pure.PlaceDroppedSpell(config, 555, "Blessing", resolver, school, false)
        assert.equals("added", placement)
        assert.equals(1, idx)
        assert.same({ 555 }, config[1].buffs)
        assert.equals("Blessing", config[1].name)
    end)

    it("reports duplicate when the spell is already a buffs entry", function()
        local config = { { name = "Aura", buffs = { 555 } } }
        local placement, idx = Pure.PlaceDroppedSpell(config, 555, "Other", resolver, school, false)
        assert.equals("duplicate", placement)
        assert.equals(1, idx)
        assert.equals(1, #config)
    end)

    it("reports duplicate when the spell is the buff produced by a tracked item", function()
        local config = { { name = "Heal", items = { 100 } } }
        local placement, idx = Pure.PlaceDroppedSpell(config, 900, "Other", resolver, school, false)
        assert.equals("duplicate", placement)
        assert.equals(1, idx)
    end)

    it("inserts a new row at the top when insertAtTop is true", function()
        local config = { { name = "Existing", buffs = { 111 } } }
        local placement, idx = Pure.PlaceDroppedSpell(config, 222, "Blessing", resolver, school, true)
        assert.equals("added", placement)
        assert.equals(1, idx)
        assert.same({ 222 }, config[1].buffs)
        assert.equals("Existing", config[2].name)
    end)

    it("ignores insertAtTop when reporting duplicate against an existing buffs row", function()
        local config = { { name = "Other", buffs = { 111 } }, { name = "Aura", buffs = { 555 } } }
        local placement, idx = Pure.PlaceDroppedSpell(config, 555, "Other", resolver, school, true)
        assert.equals("duplicate", placement)
        assert.equals(2, idx)
        assert.equals(2, #config) -- no new row inserted
    end)
end)

describe("Pure.DeepCopy", function()
    it("returns scalars unchanged", function()
        assert.equals(5, Pure.DeepCopy(5))
        assert.equals("x", Pure.DeepCopy("x"))
        assert.is_nil(Pure.DeepCopy(nil))
    end)

    it("copies nested tables by value", function()
        local src = { name = "Heal", items = { 100, 101 }, meta = { a = { b = 1 } } }
        local copy = Pure.DeepCopy(src)
        assert.same(src, copy)
        assert.is_true(src ~= copy)
        assert.is_true(src.items ~= copy.items)
        assert.is_true(src.meta.a ~= copy.meta.a)
    end)

    it("mutating the copy does not affect the source", function()
        local src = { { name = "Heal", items = { 100 } } }
        local copy = Pure.DeepCopy(src)
        copy[1].items[#copy[1].items + 1] = 101
        copy[2] = { name = "New", items = { 200 } }
        assert.same({ 100 }, src[1].items)
        assert.is_nil(src[2])
    end)
end)

describe("Pure.RemoveTrackedId", function()
    local KNOWN_A = 16971 -- CLAMLETTE_SURPRISE → buff 19710 in ns.mappedItemBuffs
    local KNOWN_B = 12215 -- shares buff 19710

    it("removes a bare item from row.items", function()
        local config = { { name = "R", items = { KNOWN_A, KNOWN_B } } }
        Pure.RemoveTrackedId(config, 1, KNOWN_A)
        assert.equals(1, #config[1].items)
        assert.equals(KNOWN_B, config[1].items[1])
    end)

    it("drops the MultiItemBuff entirely when its last id is removed", function()
        local config = { { name = "R", items = { { buff = 19710, ids = { KNOWN_A } } } } }
        local removedRow = Pure.RemoveTrackedId(config, 1, KNOWN_A)
        assert.is_true(removedRow)
        assert.equals(0, #config)
    end)

    it("leaves a 1-id MultiItemBuff intact (normalization is the saver's job)", function()
        local config = { { name = "R", items = { { buff = 19710, ids = { KNOWN_A, KNOWN_B } } } } }
        Pure.RemoveTrackedId(config, 1, KNOWN_A)
        assert.equals(1, #config[1].items)
        assert.equals("table", type(config[1].items[1]))
        assert.equals(19710, config[1].items[1].buff)
        assert.equals(1, #config[1].items[1].ids)
        assert.equals(KNOWN_B, config[1].items[1].ids[1])
    end)
end)

describe("Pure.NormalizeConfig", function()
    local KNOWN_A = 16971 -- mapped → buff 19710
    local KNOWN_B = 12215 -- mapped → buff 19710
    local OTHER_BUFF_ITEM = 27657 -- mapped → a different known buff (NOT 19710)
    local UNKNOWN_BUFF = 9999991 -- not present in ns.mappedBuffItems
    local UNKNOWN_ITEM = 9999990 -- not present in ns.mappedItemBuffs

    it("unwraps entries to bare ids when every id actually produces the entry's buff", function()
        local config = { { name = "R", items = { { buff = 19710, ids = { KNOWN_A, KNOWN_B } } } } }
        Pure.NormalizeConfig(config)
        assert.equals(2, #config[1].items)
        assert.equals(KNOWN_A, config[1].items[1])
        assert.equals(KNOWN_B, config[1].items[2])
    end)

    it("strips ids that don't produce the known buff (unknown items)", function()
        local config = { { name = "R", items = { { buff = 19710, ids = { KNOWN_A, UNKNOWN_ITEM, KNOWN_B } } } } }
        Pure.NormalizeConfig(config)
        assert.equals(2, #config[1].items)
        assert.equals(KNOWN_A, config[1].items[1])
        assert.equals(KNOWN_B, config[1].items[2])
    end)

    it("strips ids that map to a different known buff", function()
        -- OTHER_BUFF_ITEM is in mappedItemBuffs but maps to a DIFFERENT buff, so it doesn't
        -- belong on this row even though we know about it.
        local config = { { name = "R", items = { { buff = 19710, ids = { KNOWN_A, OTHER_BUFF_ITEM } } } } }
        Pure.NormalizeConfig(config)
        assert.equals(1, #config[1].items)
        assert.equals(KNOWN_A, config[1].items[1])
    end)

    it("removes a row entirely when normalization empties it", function()
        local config = { { name = "R", items = { { buff = 19710, ids = { UNKNOWN_ITEM, OTHER_BUFF_ITEM } } } } }
        Pure.NormalizeConfig(config)
        assert.equals(0, #config)
    end)

    it("keeps non-empty rows when normalization empties an adjacent row", function()
        local config = {
            { name = "Empty", items = { { buff = 19710, ids = { UNKNOWN_ITEM } } } },
            { name = "Survivor", items = { KNOWN_A } },
        }
        Pure.NormalizeConfig(config)
        assert.equals(1, #config)
        assert.equals("Survivor", config[1].name)
    end)

    it("preserves {buff, ids} when the buff is unknown to us", function()
        -- We have no mapping for `buff`; the user's entry is the only source of truth.
        local config = { { name = "R", items = { { buff = UNKNOWN_BUFF, ids = { KNOWN_A, UNKNOWN_ITEM } } } } }
        Pure.NormalizeConfig(config)
        assert.equals(1, #config[1].items)
        assert.equals("table", type(config[1].items[1]))
        assert.equals(UNKNOWN_BUFF, config[1].items[1].buff)
        assert.equals(2, #config[1].items[1].ids)
    end)

    it("leaves bare items alone", function()
        local config = { { name = "R", items = { KNOWN_A, KNOWN_B } } }
        Pure.NormalizeConfig(config)
        assert.equals(KNOWN_A, config[1].items[1])
        assert.equals(KNOWN_B, config[1].items[2])
    end)

    it("mutates the row.items table in place (keeps the table identity)", function()
        local items = { { buff = 19710, ids = { KNOWN_A } } }
        local config = { { name = "R", items = items } }
        Pure.NormalizeConfig(config)
        assert.equals(items, config[1].items)
        assert.equals(KNOWN_A, items[1])
    end)
end)

describe("Pure.RemoveRow", function()
    it("removes the row at the given index", function()
        local config = { { name = "A" }, { name = "B" }, { name = "C" } }
        Pure.RemoveRow(config, 2)
        assert.equals(2, #config)
        assert.equals("A", config[1].name)
        assert.equals("C", config[2].name)
    end)

    it("removes the only row, leaving an empty config", function()
        local config = { { name = "A" } }
        Pure.RemoveRow(config, 1)
        assert.equals(0, #config)
    end)

    it("is a no-op for an out-of-range index", function()
        local config = { { name = "A" } }
        Pure.RemoveRow(config, 5)
        assert.equals(1, #config)
        assert.equals("A", config[1].name)
    end)
end)

describe("Pure.PlaceDroppedEnchant", function()
    it("adds a new enchant row with the slot when none exists", function()
        local config = {}
        local placement, idx = Pure.PlaceDroppedEnchant(config, 700, "mainhand", "Mana Oil", false, true)
        assert.equals("added", placement)
        assert.equals(1, idx)
        assert.same({ 700 }, config[1].enchants)
        assert.equals("mainhand", config[1].slot)
        assert.equals("Mana Oil", config[1].name)
    end)

    it("merges into the existing enchant row for that slot", function()
        local config = { { name = "MH", enchants = { 700 }, slot = "mainhand" } }
        local placement, idx = Pure.PlaceDroppedEnchant(config, 701, "mainhand", "Other", false, true)
        assert.equals("merged", placement)
        assert.equals(1, idx)
        assert.same({ 700, 701 }, config[1].enchants)
    end)

    it("keeps mainhand and offhand on separate rows", function()
        local config = { { name = "MH", enchants = { 700 }, slot = "mainhand" } }
        local placement, idx = Pure.PlaceDroppedEnchant(config, 800, "offhand", "OH", false, true)
        assert.equals("added", placement)
        assert.equals(2, idx)
        assert.equals("offhand", config[2].slot)
        assert.same({ 800 }, config[2].enchants)
    end)

    it("reports duplicate when the enchant is already on the slot row", function()
        local config = { { name = "MH", enchants = { 700 }, slot = "mainhand" } }
        local placement, idx = Pure.PlaceDroppedEnchant(config, 700, "mainhand", "Other", false, true)
        assert.equals("duplicate", placement)
        assert.equals(1, idx)
        assert.same({ 700 }, config[1].enchants)
    end)

    it("inserts a new enchant row at the top when insertAtTop is true", function()
        local config = { { name = "Existing", items = { 100 } } }
        local placement, idx = Pure.PlaceDroppedEnchant(config, 700, "mainhand", "Mana Oil", true, true)
        assert.equals("added", placement)
        assert.equals(1, idx)
        assert.equals("Mana Oil", config[1].name)
        assert.equals("Existing", config[2].name)
    end)

    it("ignores insertAtTop when merging into the existing matching-slot row", function()
        local config = {
            { name = "Other", items = { 100 } },
            { name = "MH", enchants = { 700 }, slot = "mainhand" },
        }
        local placement, idx = Pure.PlaceDroppedEnchant(config, 701, "mainhand", "Other", true, true)
        assert.equals("merged", placement)
        assert.equals(2, idx)
        assert.same({ 700, 701 }, config[2].enchants)
        assert.equals(2, #config)
    end)

    it("merges into the existing matching-slot row when merge=true (explicit)", function()
        local config = { { name = "MH", enchants = { 700 }, slot = "mainhand" } }
        local placement, idx = Pure.PlaceDroppedEnchant(config, 701, "mainhand", "Other", false, true)
        assert.equals("merged", placement)
        assert.equals(1, idx)
        assert.same({ 700, 701 }, config[1].enchants)
        assert.equals(1, #config)
    end)

    it("creates a new row instead of merging when merge=false", function()
        local config = { { name = "MH", enchants = { 700 }, slot = "mainhand" } }
        local placement, idx = Pure.PlaceDroppedEnchant(config, 701, "mainhand", "Second", false, false)
        assert.equals("added", placement)
        assert.equals(2, idx) -- appended; insertAtTop=false
        assert.same({ 700 }, config[1].enchants) -- existing row untouched
        assert.same({ 701 }, config[2].enchants)
        assert.equals("Second", config[2].name)
    end)

    it("still reports duplicate when merge=false and the id is already on the slot", function()
        local config = { { name = "MH", enchants = { 700 }, slot = "mainhand" } }
        local placement, idx = Pure.PlaceDroppedEnchant(config, 700, "mainhand", "Other", false, false)
        assert.equals("duplicate", placement)
        assert.equals(1, idx)
        assert.equals(1, #config)
    end)
end)

describe("Pure.MoveRow", function()
    it("moves a row down, landing on the target row", function()
        local config = { { name = "A" }, { name = "B" }, { name = "C" }, { name = "D" }, { name = "E" } }
        local ok = Pure.MoveRow(config, 1, 5)
        assert.is_true(ok)
        assert.same({ "B", "C", "D", "E", "A" }, {
            config[1].name,
            config[2].name,
            config[3].name,
            config[4].name,
            config[5].name,
        })
    end)

    it("moves a row up, landing on the target row", function()
        local config = { { name = "A" }, { name = "B" }, { name = "C" }, { name = "D" }, { name = "E" } }
        local ok = Pure.MoveRow(config, 5, 1)
        assert.is_true(ok)
        assert.same({ "E", "A", "B", "C", "D" }, {
            config[1].name,
            config[2].name,
            config[3].name,
            config[4].name,
            config[5].name,
        })
    end)

    it("moves a middle row to another middle position", function()
        local config = { { name = "A" }, { name = "B" }, { name = "C" }, { name = "D" }, { name = "E" } }
        local ok = Pure.MoveRow(config, 2, 4)
        assert.is_true(ok)
        assert.same({ "A", "C", "D", "B", "E" }, {
            config[1].name,
            config[2].name,
            config[3].name,
            config[4].name,
            config[5].name,
        })
    end)

    it("swaps two adjacent rows when dst is src+1", function()
        local config = { { name = "A" }, { name = "B" }, { name = "C" } }
        local ok = Pure.MoveRow(config, 1, 2)
        assert.is_true(ok)
        assert.equals("B", config[1].name)
        assert.equals("A", config[2].name)
        assert.equals("C", config[3].name)
    end)

    it("no-ops when both indices are equal", function()
        local config = { { name = "A" }, { name = "B" } }
        local ok = Pure.MoveRow(config, 1, 1)
        assert.is_false(ok)
        assert.equals("A", config[1].name)
    end)

    it("no-ops when an index is out of range", function()
        local config = { { name = "A" }, { name = "B" } }
        local ok = Pure.MoveRow(config, 1, 5)
        assert.is_false(ok)
        assert.equals("A", config[1].name)
        assert.equals("B", config[2].name)
    end)
end)

describe("Pure.ParseShareLinkText", function()
    it("parses a plain link label", function()
        local sender, profile, err = Pure.ParseShareLinkText("[ConsumableTracker: Lynel - Default]")
        assert.is_nil(err)
        assert.equals("Lynel", sender)
        assert.equals("Default", profile)
    end)

    it("parses a link with realm-suffixed sender", function()
        local sender, profile, err = Pure.ParseShareLinkText("[ConsumableTracker: Lynel-Nek'Rosh - Default]")
        assert.is_nil(err)
        assert.equals("Lynel-Nek'Rosh", sender)
        assert.equals("Default", profile)
    end)

    it("parses a profile name with spaces", function()
        local sender, profile, err = Pure.ParseShareLinkText("[ConsumableTracker: Lynel - My Best Profile]")
        assert.is_nil(err)
        assert.equals("Lynel", sender)
        assert.equals("My Best Profile", profile)
    end)

    it("strips color escapes before matching", function()
        local sender, profile, err = Pure.ParseShareLinkText("|cffffff00[ConsumableTracker: Lynel - Default]|r")
        assert.is_nil(err)
        assert.equals("Lynel", sender)
        assert.equals("Default", profile)
    end)

    it("ignores leading/trailing junk around the marker", function()
        local sender, profile, err =
            Pure.ParseShareLinkText("something junk [ConsumableTracker: Lynel - Default] trailing")
        assert.is_nil(err)
        assert.equals("Lynel", sender)
        assert.equals("Default", profile)
    end)

    it("returns no_match when the marker is absent", function()
        local sender, profile, err = Pure.ParseShareLinkText("hello world")
        assert.is_nil(sender)
        assert.is_nil(profile)
        assert.equals("no_match", err)
    end)

    it("returns no_match when the separator is missing", function()
        local sender, profile, err = Pure.ParseShareLinkText("[ConsumableTracker: LynelDefault]")
        assert.is_nil(sender)
        assert.is_nil(profile)
        assert.equals("no_match", err)
    end)

    it("returns no_match on a truncated marker", function()
        local sender, profile, err = Pure.ParseShareLinkText("[ConsumableTracker: Lynel - Default")
        assert.is_nil(sender)
        assert.is_nil(profile)
        assert.equals("no_match", err)
    end)

    it("returns missing_profile when profile is empty", function()
        local sender, profile, err = Pure.ParseShareLinkText("[ConsumableTracker: Lynel - ]")
        assert.is_nil(sender)
        assert.is_nil(profile)
        assert.equals("missing_profile", err)
    end)

    it("returns not_string for non-string input", function()
        local sender, profile, err = Pure.ParseShareLinkText(nil)
        assert.is_nil(sender)
        assert.is_nil(profile)
        assert.equals("not_string", err)

        sender, profile, err = Pure.ParseShareLinkText(42)
        assert.is_nil(sender)
        assert.is_nil(profile)
        assert.equals("not_string", err)
    end)
end)

describe("ns.MigrateProfileConfig", function()
    local CURRENT_VERSION = ns.CONFIG_DEFAULTS.version

    -- Build a fresh profileConfig matching what AceDB hands us in-game (deep-copy of
    -- ns.CONFIG_DEFAULTS), optionally overlaying per-test overrides on top.
    ---@param overrides table?
    ---@return ConsumableTrackerConfiguration
    local function freshConfig(overrides)
        local cfg = Pure.DeepCopy(ns.CONFIG_DEFAULTS)
        for k, v in pairs(overrides or {}) do
            cfg[k] = v
        end
        return cfg
    end

    -- Reset the SavedVariables-style globals and the mock addon before each test so
    -- prior runs don't bleed state. Default: legacy globals nil, addon has Print +
    -- db.profile with an empty profile list.
    before_each(function()
        _G.ConsumableTrackerConfiguration = nil
        _G.ConsumableTrackerWindowPosition = nil
        _G.ConsumableTrackerAddon.Print = function() end
        -- Mock shape: only the fields ns.MigrateProfileConfig reads. The full AceDB
        -- object has many more fields + methods we don't exercise, so suppress the
        -- missing-fields complaint with a directive scoped to this single assignment.
        ---@diagnostic disable-next-line: missing-fields
        _G.ConsumableTrackerAddon.db = { profile = { profiles = {}, active = 1 } }
    end)

    it("brand-new char (no legacy globals, AceDB-default config) is a no-op", function()
        -- A freshly-created profile already carries the current schema via CONFIG_DEFAULTS,
        -- so the migration has nothing to do — `firstMigration` is false, fields untouched.
        local profileConfig = freshConfig()
        local first = ns.MigrateProfileConfig(profileConfig, CURRENT_VERSION)
        assert.is_false(first)
        assert.equals(CURRENT_VERSION, profileConfig.version)
        -- Defaults pass straight through untouched.
        assert.is_true(profileConfig.warnInChat)
        assert.equals("SFX", profileConfig.alarmChannel)
        assert.equals(17, profileConfig.rowSize)
        assert.is_false(profileConfig.rightAlign)
        assert.is_true(profileConfig.showIdOnTooltip)
        assert.equals("avg", profileConfig.initialProtectionValue)
        assert.equals("both", profileConfig.protectionPotionMode)
        assert.equals("always", profileConfig.mainVisibility)
        assert.equals("table", type(profileConfig.minimap))
        assert.is_false(profileConfig.minimap.hide)
    end)

    it("v10 char (already-migrated) just stamps the version, no shape change", function()
        local profileConfig = freshConfig({ version = 10, rowSize = 24, alarmSound = "custom.ogg" })
        local first = ns.MigrateProfileConfig(profileConfig, CURRENT_VERSION)
        assert.is_false(first)
        assert.equals(CURRENT_VERSION, profileConfig.version)
        assert.equals(24, profileConfig.rowSize)
        assert.equals("custom.ogg", profileConfig.alarmSound)
    end)

    it("folds legacy ConsumableTrackerConfiguration into profileConfig and nils the global", function()
        _G.ConsumableTrackerConfiguration = { version = 10, rowSize = 22, alarmSound = "legacy.ogg", rightAlign = true }
        local profileConfig = freshConfig({ alarmSound = "default.ogg" })
        local first = ns.MigrateProfileConfig(profileConfig, CURRENT_VERSION)
        assert.is_true(first)
        assert.equals(22, profileConfig.rowSize)
        assert.equals("legacy.ogg", profileConfig.alarmSound)
        assert.is_true(profileConfig.rightAlign)
        assert.equals(CURRENT_VERSION, profileConfig.version)
        assert.is_nil(_G.ConsumableTrackerConfiguration)
    end)

    it("folds legacy ConsumableTrackerWindowPosition into profileConfig.windowPosition and nils the global", function()
        _G.ConsumableTrackerWindowPosition = { x = 123, y = 456, width = 250, anchor = "BOTTOM" }
        local profileConfig = freshConfig()
        -- Wipe windowPosition so the legacy fold-in test exercises the "missing" path.
        profileConfig.windowPosition = nil
        ns.MigrateProfileConfig(profileConfig, CURRENT_VERSION)
        assert.equals("table", type(profileConfig.windowPosition))
        assert.equals(123, profileConfig.windowPosition.x)
        assert.equals(456, profileConfig.windowPosition.y)
        assert.equals(250, profileConfig.windowPosition.width)
        assert.equals("BOTTOM", profileConfig.windowPosition.anchor)
        assert.is_nil(_G.ConsumableTrackerWindowPosition)
    end)

    it("folds legacy globals in even when stored version is already current", function()
        -- Legacy globals' presence is the trigger; stored version doesn't matter.
        -- An already-migrated stored version means the user updated, was migrated, then
        -- (somehow) acquired legacy SavedVars again. We still pull them in + nil them.
        _G.ConsumableTrackerConfiguration = { rowSize = 14 }
        local profileConfig = freshConfig({ version = CURRENT_VERSION, rowSize = 30 })
        local first = ns.MigrateProfileConfig(profileConfig, CURRENT_VERSION)
        assert.is_true(first)
        assert.equals(14, profileConfig.rowSize) -- legacy overwrites
        assert.is_nil(_G.ConsumableTrackerConfiguration)
    end)

    it("v2 migration converts the active profile's enchant field to slot", function()
        -- Realistic 1.x-shape rows: each carries an `enchants` array so the v10
        -- NormalizeConfig pass (which runs in the same call when starting from v1)
        -- doesn't drop them as empty. The v2 step only touches the legacy `enchant`
        -- field → `slot` field; everything else passes through.
        ---@diagnostic disable-next-line: missing-fields
        _G.ConsumableTrackerAddon.db.profile = {
            active = 7,
            profiles = {
                {
                    id = 7,
                    name = "Active",
                    buffs = {
                        { enchant = "mainhand", name = "MH", enchants = { 12404 } },
                        { enchant = "offhand", name = "OH", enchants = { 12404 } },
                        { name = "Other", buffs = { 11735 } },
                    },
                },
                {
                    id = 8,
                    name = "Other",
                    buffs = { { enchant = "mainhand", name = "Untouched", enchants = { 12404 } } },
                },
            },
        }
        local profileConfig = freshConfig({ version = 1 })
        ns.MigrateProfileConfig(profileConfig, CURRENT_VERSION)
        local activeBuffs = _G.ConsumableTrackerAddon.db.profile.profiles[1].buffs
        assert.equals("mainhand", activeBuffs[1].slot)
        assert.is_nil(activeBuffs[1].enchant)
        assert.equals("offhand", activeBuffs[2].slot)
        assert.is_nil(activeBuffs[3].slot) -- no enchant → untouched
        -- The non-active profile's buffs stay as-is (v2 migration is active-only).
        local otherBuffs = _G.ConsumableTrackerAddon.db.profile.profiles[2].buffs
        assert.equals("mainhand", otherBuffs[1].enchant)
        assert.is_nil(otherBuffs[1].slot)
    end)

    it("v10 migration normalizes every profile's buffs (unwraps known buff entries)", function()
        ---@diagnostic disable-next-line: missing-fields
        _G.ConsumableTrackerAddon.db.profile = {
            active = 1,
            profiles = {
                {
                    id = 1,
                    name = "P1",
                    buffs = {
                        { name = "R", items = { { buff = 19710, ids = { 16971, 12215 } } } },
                    },
                },
                {
                    id = 2,
                    name = "P2",
                    buffs = {
                        { name = "R", items = { { buff = 99999, ids = { 16971 } } } },
                    },
                },
            },
        }
        local profileConfig = freshConfig({ version = 9 })
        ns.MigrateProfileConfig(profileConfig, CURRENT_VERSION)
        local profiles = _G.ConsumableTrackerAddon.db.profile.profiles
        -- P1 had a known buff → entry unwrapped to bare ids
        assert.equals(16971, profiles[1].buffs[1].items[1])
        assert.equals(12215, profiles[1].buffs[1].items[2])
        -- P2 had an unknown buff → entry preserved
        assert.equals("table", type(profiles[2].buffs[1].items[1]))
        assert.equals(99999, profiles[2].buffs[1].items[1].buff)
    end)

    it("v9 migration bumps below-20 itemIconSize up to 20", function()
        local profileConfig = freshConfig({ version = 8, itemIconSize = 12 })
        ns.MigrateProfileConfig(profileConfig, CURRENT_VERSION)
        assert.equals(20, profileConfig.itemIconSize)
    end)

    it("legacy minimap nested table survives the v7 step when already present", function()
        local profileConfig = freshConfig({
            version = 6,
            minimap = { hide = true, custom = 42 },
        })
        ns.MigrateProfileConfig(profileConfig, CURRENT_VERSION)
        assert.is_true(profileConfig.minimap.hide)
        assert.equals(42, profileConfig.minimap.custom) -- v7 step only sets when missing
    end)

    it("calls ConsumableTrackerAddon:Print when legacy globals trigger a migration", function()
        local printed = {}
        _G.ConsumableTrackerAddon.Print = function(_, msg)
            printed[#printed + 1] = msg
        end
        _G.ConsumableTrackerConfiguration = { version = 10 }
        ns.MigrateProfileConfig(freshConfig(), CURRENT_VERSION)
        assert.equals(1, #printed)
        assert.equals("Profile migration complete.", printed[1])
    end)

    it("does not Print when there are no legacy globals (no migration runs)", function()
        local printed = {}
        _G.ConsumableTrackerAddon.Print = function(_, msg)
            printed[#printed + 1] = msg
        end
        ns.MigrateProfileConfig(freshConfig(), CURRENT_VERSION)
        assert.equals(0, #printed)
    end)
end)

describe("Pure.ItemWaitReceive", function()
    it("ignores items that aren't awaited", function()
        local pending = { [1] = true }
        assert.equals("ignored", Pure.ItemWaitReceive(pending, 2, true))
        assert.is_true(pending[1])
    end)
    it("keeps waiting while other items are pending", function()
        local pending = { [1] = true, [2] = true }
        assert.equals("waiting", Pure.ItemWaitReceive(pending, 1, true))
        assert.is_nil(pending[1])
        assert.is_true(pending[2])
    end)
    it("is done when the last awaited item arrives", function()
        local pending = { [1] = true, [2] = true }
        Pure.ItemWaitReceive(pending, 1, true)
        assert.equals("done", Pure.ItemWaitReceive(pending, 2, true))
        assert.is_nil(next(pending))
    end)
    it("fails when the server reports an awaited item doesn't exist", function()
        local pending = { [1] = true, [2] = true }
        assert.equals("failed", Pure.ItemWaitReceive(pending, 1, nil))
    end)
    it("treats an item that couldn't be queried as answered, so the reload retries it", function()
        local pending = { [1] = true, [2] = true }
        assert.equals("waiting", Pure.ItemWaitReceive(pending, 1, false))
        assert.equals("done", Pure.ItemWaitReceive(pending, 2, false))
    end)
    it("ignores a repeat event for an item that already arrived", function()
        local pending = { [1] = true, [2] = true }
        Pure.ItemWaitReceive(pending, 1, true)
        assert.equals("ignored", Pure.ItemWaitReceive(pending, 1, true))
    end)
end)

describe("Pure.FoldoutLayout", function()
    local owned = { false, true, false, true }
    it("keeps config order and shows everything for 'all'", function()
        local order, shown = Pure.FoldoutLayout(owned, "all")
        assert.same({ 1, 2, 3, 4 }, order)
        assert.equals(4, shown)
    end)
    it("moves owned buttons to the front, keeping config order, for 'owned_first'", function()
        local order, shown = Pure.FoldoutLayout(owned, "owned_first")
        assert.same({ 2, 4, 1, 3 }, order)
        assert.equals(4, shown)
    end)
    it("shows only owned buttons for 'owned_only'", function()
        local order, shown = Pure.FoldoutLayout(owned, "owned_only")
        assert.same({ 2, 4, 1, 3 }, order)
        assert.equals(2, shown)
    end)
    it("shows nothing for 'owned_only' when nothing is owned", function()
        local _, shown = Pure.FoldoutLayout({ false, false }, "owned_only")
        assert.equals(0, shown)
    end)
    it("treats an unknown mode as 'all'", function()
        local order, shown = Pure.FoldoutLayout(owned, nil)
        assert.same({ 1, 2, 3, 4 }, order)
        assert.equals(4, shown)
    end)
end)
