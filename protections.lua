---@class ProtectionPotion
---@field school 'Fire'|'Shadow'|'Arcane'|'Frost'|'Nature'|'Holy'|'All'
---@field min_value integer
---@field max_value integer

---@type table<integer,ProtectionPotion>
ConsumableTrackerAddon.protectionPots = {
    [ns.mappedItemBuffs[ns.mappedItems.GREATER_WARD_OF_SHIELDING]] = {
        school = "All",
        min_value = 4000,
        max_value = 4000,
    },
    [ns.mappedItemBuffs[ns.mappedItems.LESSER_WARD_OF_SHIELDING]] = {
        school = "All",
        min_value = 1000,
        max_value = 1000,
    },
    [17549] = {
        -- GAPP
        school = "Arcane",
        min_value = 1950,
        max_value = 3250,
    },
    [17543] = {
        -- GFPP
        school = "Fire",
        min_value = 1950,
        max_value = 3250,
    },
    [17544] = {
        -- GFrPP
        school = "Frost",
        min_value = 1950,
        max_value = 3250,
    },
    [17546] = {
        -- GNPP
        school = "Nature",
        min_value = 1950,
        max_value = 3250,
    },
    [17548] = {
        -- GSPP
        school = "Shadow",
        min_value = 1950,
        max_value = 3250,
    },
    [17545] = {
        -- GHPP
        school = "Holy",
        min_value = 1950,
        max_value = 3250,
    },
    [7233] = {
        -- FPP
        school = "Fire",
        min_value = 975,
        max_value = 1625,
    },
    [7239] = {
        -- FrPP
        school = "Frost",
        min_value = 1350,
        max_value = 2250,
    },
    [7254] = {
        -- NPP
        school = "Nature",
        min_value = 1350,
        max_value = 2250,
    },
    [7242] = {
        -- SPP
        school = "Shadow",
        min_value = 625,
        max_value = 1125,
    },
    [7245] = {
        -- HPP
        school = "Holy",
        min_value = 300,
        max_value = 500,
    },
    [29432] = {
        -- Frozen rune fire protection
        school = "Fire",
        min_value = 1500,
        max_value = 2500,
    },
    [28537] = {
        -- Major shadow (TBC)
        school = "Shadow",
        min_value = 2800,
        max_value = 4000,
    },
    [28538] = {
        -- Major holy (TBC)
        school = "Holy",
        min_value = 2800,
        max_value = 4000,
    },
    [28536] = {
        -- Major arcane (TBC)
        school = "Arcane",
        min_value = 2800,
        max_value = 4000,
    },
    [28512] = {
        -- Major frost (TBC)
        school = "Frost",
        min_value = 2800,
        max_value = 4000,
    },
    [28513] = {
        -- Major Nature (TBC)
        school = "Nature",
        min_value = 2800,
        max_value = 4000,
    },
    [28511] = {
        -- Major Fire (TBC)
        school = "Fire",
        min_value = 2800,
        max_value = 4000,
    },
}

---@param protectionPot ProtectionPotion
---@return integer
function ConsumableTrackerAddon:getAverageForProtection(protectionPot)
    return math.floor((protectionPot.max_value + protectionPot.min_value) / 2)
end

---@param protectionPotion ProtectionState
---@return integer, integer
function ConsumableTrackerAddon:ResolveProtectionFromPotion(protectionPotion)
    local maxValue
    if ConsumableTrackerConfiguration.initialProtectionValue == "min" then
        maxValue = protectionPotion.min
    elseif ConsumableTrackerConfiguration.initialProtectionValue == "avg" then
        maxValue = protectionPotion.average
    elseif ConsumableTrackerConfiguration.initialProtectionValue == "max" then
        maxValue = protectionPotion.max
    end
    return maxValue - protectionPotion.absorbed, maxValue
end

local playerGuid = UnitGUID("player")
local function handleCombatEvent(...)
    local _, subEvent, _, _, _, _, _, targetGuid = ...
    if (subEvent ~= "SPELL_ABSORBED" or targetGuid ~= playerGuid) then
        return
    end
    ---@type integer,integer
    local spellId, amount
    if (select(21, ...)) then
        spellId = select(19, ...)
        amount = select(22, ...)
    else
        spellId = select(16, ...)
        amount = select(19, ...)
    end
    if not spellId then
        return
    end
    ---@cast spellId integer
    ---@cast amount integer
    local potion = ConsumableTrackerAddon.protectionPots[spellId]
    if not potion then
        -- Absorb was not from a potion we track. Could be any other shield.
        return
    end

    -- No state known for this potion if 0. Ideally, this shouln't happen.
    -- If it does happen, we just start from 0 instead of getting stuck.
    local oldAmount = ConsumableTrackerAddonProtections[spellId] or 0

    -- Update state with new absorbed amount
    local newAmount = oldAmount + amount
    ConsumableTrackerAddonProtections[spellId] = newAmount

    local buffData = ConsumableTrackerAddon.addonState.spellIdToResolvedBuff[spellId]
    if not buffData then
        -- User did not configure this protection potion for tracking: nothing to do.
        return
    end

    ConsumableTrackerAddon:updateState(buffData.row, {
        protection = {
            average = ConsumableTrackerAddon:getAverageForProtection(potion),
            max = potion.max_value,
            min = potion.min_value,
            absorbed = newAmount
        }
    })
end

function ConsumableTrackerAddon:COMBAT_LOG_EVENT_UNFILTERED()
    handleCombatEvent(CombatLogGetCurrentEventInfo())
end
