-- Prints the addon's hardcoded item and spell mappings for one game version as TSV:
--   buff   name  item ID   buff spell ID   (mappedItemBuffs)
--   item   name  item ID                   (mappedItems)
--   spell  name  spell ID                  (mappedClassSpells, mappedImbues)
-- Usage (from repo root, in the test container): lua5.1 tools/dump_buffs.lua <era|tbc|wotlk|forever>
-- tools/verify_buffs.py runs this for every version and checks it against client data.

local variant = arg[1] or "era"
local expansion = ({ era = 0, tbc = 1, wotlk = 2, forever = 0 })[variant]
assert(expansion, "unknown variant " .. tostring(variant))

local ns = {}
local function load(path)
    return assert(loadfile(path))("ConsumableTracker", ns)
end

load("stubs/wow.lua")
load("Locale/enUS.lua")
WowMockFixtures.expansionLevel = expansion
WOW_PROJECT_ID = variant == "forever" and 18 or nil
load("util.lua")

local lines = {}
local function add(...)
    lines[#lines + 1] = table.concat({ ... }, "\t")
end

for name, id in pairs(ns.mappedItems) do
    add("item", name, id)
    if ns.mappedItemBuffs[id] then
        add("buff", name, id, ns.mappedItemBuffs[id])
    end
end
for _, spells in ipairs({ ns.mappedClassSpells, ns.mappedImbues }) do
    for name, id in pairs(spells) do
        add("spell", name, id)
    end
end
table.sort(lines)
print(table.concat(lines, "\n"))
