-- Prints the addon's hardcoded weapon enchant mappings for one game version as TSV:
--   kind  name  id  enchant  duration(min)  charges
-- kind is "item" (mappedEnchantItems) or "spell" (mappedEnchantSpells).
-- Usage (from repo root, in the test container): lua5.1 tools/dump_enchants.lua <era|sod|tbc|wotlk|forever>
-- tools/verify_enchants.py runs this for every version and checks it against client data.

local variant = arg[1] or "era"
local expansion = ({ era = 0, sod = 0, tbc = 1, wotlk = 2, forever = 0 })[variant]
assert(expansion, "unknown variant " .. tostring(variant))

local ns = {}
local function load(path)
    return assert(loadfile(path))("ConsumableTracker", ns)
end

load("stubs/wow.lua")
load("Locale/enUS.lua")
WowMockFixtures.expansionLevel = expansion
if variant == "sod" then
    C_Engraving = {
        IsEngravingEnabled = function()
            return true
        end,
    }
end
WOW_PROJECT_ID = variant == "forever" and 18 or nil
load("util.lua")

local function names(tbl)
    local out = {}
    for name, id in pairs(tbl) do
        out[id] = out[id] and (out[id] .. "|" .. name) or name
    end
    return out
end
local itemNames, imbueNames = names(ns.mappedItems), names(ns.mappedImbues)

local function dump(kind, map, nameOf)
    local ids = {}
    for id in pairs(map) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local e = map[id]
        print(table.concat({
            kind,
            nameOf[id] or "?",
            id,
            e.id,
            e.duration or "",
            e.charges or "",
        }, "\t"))
    end
end

dump("item", ns.mappedEnchantItems, itemNames)
dump("spell", ns.mappedEnchantSpells, imbueNames)
