-- Sanity checks on ns.mapped* tables loaded from util.lua.

local ns = {}
local function loadModule(path)
    local loader = assert(loadfile(path))
    return loader("ConsumableTracker", ns)
end
loadModule("stubs/wow.lua")
loadModule("Locale/enUS.lua")
WowMockFixtures.expansionLevel = 2
loadModule("util.lua")

describe("ns.mappedItems vs ns.mappedImbues", function()
    it("have no overlapping ID values", function()
        -- mappedEnchantItems is keyed by item ID, mappedEnchantSpells by spell ID.
        -- Validator.processEnchant looks up the same input value in both tables;
        -- if any item ID equalled any imbue spell ID, the result would be
        -- ambiguous, so the two ID spaces must stay disjoint.
        local seen = {}
        for name, id in pairs(ns.mappedItems) do
            seen[id] = "mappedItems." .. name
        end
        for name, id in pairs(ns.mappedImbues) do
            assert.is_nil(
                seen[id],
                string.format("mappedImbues.%s (%d) collides with %s", name, id, tostring(seen[id]))
            )
        end
    end)
end)

describe("ns.mappedSpellBuffs", function()
    it("maps Soul Link's cast to the buff it applies", function()
        assert.same({ 25228 }, ns.mappedSpellBuffs[19028])
    end)
    it("maps every cast to a different ID that isn't itself a mapped cast", function()
        for cast, buffs in pairs(ns.mappedSpellBuffs) do
            for _, buff in ipairs(buffs) do
                assert.is_true(cast ~= buff)
                assert.is_nil(ns.mappedSpellBuffs[buff])
            end
        end
    end)
end)
