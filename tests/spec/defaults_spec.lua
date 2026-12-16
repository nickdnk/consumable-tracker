-- Class default configs: weapon enchants that stack must not share a row.

---@param projectId integer?
---@param classIndex integer
---@return BuffConfig[] rows, table ns
local function buildDefaults(projectId, classIndex)
    local ns = {}
    local function loadModule(path)
        local loader = assert(loadfile(path))
        return loader("ConsumableTracker", ns)
    end
    local savedProject, savedAddon, savedUnitClass = _G.WOW_PROJECT_ID, _G.ConsumableTrackerAddon, _G.UnitClass
    loadModule("stubs/wow.lua")
    WowMockFixtures.expansionLevel = 0
    loadModule("Locale/enUS.lua")
    _G.WOW_PROJECT_ID = projectId
    rawset(_G, "ConsumableTrackerAddon", {})
    _G.UnitClass = function()
        return "", "", classIndex
    end
    loadModule("util.lua")
    rawset(ns.api, "IsSpellKnown", function()
        return false
    end)
    loadModule("pure.lua")
    loadModule("defaults.lua")
    local rows = _G.ConsumableTrackerAddon:BuildDefaultConfig()
    _G.WOW_PROJECT_ID, _G.ConsumableTrackerAddon, _G.UnitClass = savedProject, savedAddon, savedUnitClass
    return rows, ns
end

---@param rows BuffConfig[]
---@return string[]
local function enchantRows(rows)
    local out = {}
    for _, row in ipairs(rows) do
        if row.enchants then
            out[#out + 1] = row.slot .. ":" .. row.name
        end
    end
    return out
end

describe("default weapon enchant rows", function()
    it("never mix imbues with temporary enchants on WoW Forever", function()
        for _, classIndex in ipairs({ 1, 2, 3, 4, 5, 7, 8, 9, 11 }) do
            local rows, ns = buildDefaults(18, classIndex)
            for _, row in ipairs(rows) do
                for _, id in ipairs(row.enchants or {}) do
                    assert.equals(ns.Pure.IsImbue(row.enchants[1]), ns.Pure.IsImbue(id), row.name)
                end
            end
        end
    end)

    it("split rogue poisons from stones on WoW Forever", function()
        assert.same({
            "mainhand:Poison",
            "offhand:Poison",
            "mainhand:Sharpening/Weight Stone",
            "offhand:Sharpening/Weight Stone",
        }, enchantRows((buildDefaults(18, 4))))
    end)

    it("split shaman imbues from mana oil on WoW Forever", function()
        assert.same({ "mainhand:Imbue", "mainhand:Mana Oil" }, enchantRows((buildDefaults(18, 7))))
    end)

    it("give mages an imbue scroll row next to wizard oil on WoW Forever", function()
        assert.same({ "mainhand:Imbue", "mainhand:Wizard Oil" }, enchantRows((buildDefaults(18, 8))))
    end)

    it("keep one row per weapon on Classic Era", function()
        assert.same({ "mainhand:Wizard Oil" }, enchantRows((buildDefaults(nil, 8))))
        assert.same(
            { "mainhand:Sharpening/Weight Stone", "offhand:Sharpening/Weight Stone" },
            enchantRows((buildDefaults(nil, 4)))
        )
        assert.same({ "mainhand:Mana Oil/Imbue" }, enchantRows((buildDefaults(nil, 7))))
    end)
end)
