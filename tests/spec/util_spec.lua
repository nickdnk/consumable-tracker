-- Unit tests for ns.utils helpers that depend on the WoW API stubs.

local ns = {}
local function loadModule(path)
    local loader = assert(loadfile(path))
    return loader("ConsumableTracker", ns)
end
loadModule("stubs/wow.lua")
loadModule("Locale/enUS.lua")
loadModule("util.lua")
loadModule("validator.lua")
_G.ConsumableTrackerAddon = _G.ConsumableTrackerAddon or {}
loadModule("protections.lua")
loadModule("pure.lua")

describe("ns.utils.ValidateSpell", function()
    it("marks a character-known spell as knownById = true", function()
        -- Windfury Weapon (8232) is seeded with known = true in WowMockFixtures.
        local spell = ns.utils.ValidateSpell(8232)
        assert.is_not_nil(spell)
        ---@cast spell ResolvedSpell
        assert.equals(8232, spell.spellID)
        assert.equals("Windfury Weapon", spell.name)
        assert.is_true(spell.knownById)
        assert.is_true(spell.isUseable)
    end)

    it("marks an applied-buff spell (Well Fed) as knownById = false", function()
        -- Well Fed (19709) exists in the fixtures but lacks a `known` flag — the character
        -- doesn't actually cast it; it's an effect applied by food items.
        local spell = ns.utils.ValidateSpell(19709)
        assert.is_not_nil(spell)
        ---@cast spell ResolvedSpell
        assert.equals(19709, spell.spellID)
        assert.equals("Well Fed", spell.name)
        assert.is_false(spell.knownById)
        assert.is_false(spell.isUseable)
    end)

    it("returns nil for a spell ID absent from the spellbook entirely", function()
        -- 99999 isn't seeded in WowMockFixtures.spells, so GetSpellInfo returns nil.
        assert.is_nil(ns.utils.ValidateSpell(99999))
    end)
end)

describe("Pure.DetermineIconForNonActiveSpell + IsSpellKnown pipeline", function()
    -- End-to-end: a real spell ID flows through a row config → ns.Validator.Validate (which
    -- calls ns.utils.ValidateSpell → IsSpellKnown stub) → resolved row → Pure.Determine...
    -- "Unknown to the character" propagates from the fixture's `known` flag all the way to
    -- the muted "no item" coloring users see in-game.

    local warningColor = ns.utils.ActiveBarWarningColor
    local noItemColor = ns.utils.NoItemColor

    ---@param config table
    ---@return ResolvedRow
    local function validatedRow(config)
        local code, rows, err = ns.Validator.Validate(false, config)
        assert.equals(0, code, err)
        assert.is_not_nil(rows)
        ---@cast rows ResolvedRow[]
        return rows[1]
    end

    it("treats a row whose only spell is unknown to the character as 'no item' (muted)", function()
        -- Well Fed (19709) has known = false in the fixture.
        local row = validatedRow({ { name = "Well Fed", buffs = { 19709 } } })
        local _, _, color, hasUseable = ns.Pure.DetermineIconForNonActiveSpell(row)
        assert.is_false(hasUseable)
        assert.same(noItemColor, color)
    end)

    it("treats a row with a character-known spell as warning-colored (useable)", function()
        -- Windfury Weapon (8232) has known = true in the fixture.
        local row = validatedRow({ { name = "Windfury", buffs = { 8232 } } })
        local _, _, color, hasUseable = ns.Pure.DetermineIconForNonActiveSpell(row)
        assert.is_true(hasUseable)
        assert.same(warningColor, color)
    end)

    it("multi-spell row: one known + one unknown → warning (any useable wins)", function()
        local row = validatedRow({ { name = "Mixed", buffs = { 19709, 8232 } } })
        local icon, _, color, hasUseable = ns.Pure.DetermineIconForNonActiveSpell(row)
        assert.is_true(hasUseable)
        assert.same(warningColor, color)
        -- The icon should belong to the only useable spell (Windfury), not the unknown
        -- Well-Fed effect that came first in the buffs list.
        assert.equals(row.buffs[2].spell.icon, icon)
    end)
end)
