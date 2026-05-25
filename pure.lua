-- Pure helpers extracted for unit testing. No WoW API calls; all inputs are
-- explicit so each function can be invoked from a vanilla Lua process.
local _, ns = ...

ns.Pure = {}

---@param isInRaid boolean
---@param isInGroup boolean
---@return 'raid'|'party'|'solo'
function ns.Pure.GetGroupType(isInRaid, isInGroup)
    if isInRaid then
        return "raid"
    end
    if isInGroup then
        return "party"
    end
    return "solo"
end

---@param mainVisibility 'always'|'raid'|'raid_party'|string
---@param groupType 'raid'|'party'|'solo'
---@return boolean
function ns.Pure.ShouldBeVisible(mainVisibility, groupType)
    if mainVisibility == "raid_party" and (groupType == "raid" or groupType == "party") then
        return true
    end
    if mainVisibility == "raid" and groupType == "raid" then
        return true
    end
    return mainVisibility == "always"
end

---@class ProtectionPotionLike
---@field min_value integer
---@field max_value integer

---@param potion ProtectionPotionLike
---@return integer
function ns.Pure.GetAverageForProtection(potion)
    return math.floor((potion.max_value + potion.min_value) / 2)
end

---@class ProtectionStateLike
---@field min integer
---@field max integer
---@field average integer
---@field absorbed integer

---@param state ProtectionStateLike
---@param initialProtectionValue 'min'|'avg'|'max'
---@return integer remaining
---@return integer maxValue
function ns.Pure.ResolveProtectionFromPotion(state, initialProtectionValue)
    local maxValue
    if initialProtectionValue == "min" then
        maxValue = state.min
    elseif initialProtectionValue == "avg" then
        maxValue = state.average
    elseif initialProtectionValue == "max" then
        maxValue = state.max
    end
    return maxValue - state.absorbed, maxValue
end

---@param resolvedRow ResolvedRow
---@return integer icon
---@return string name
---@return Color textColor
---@return boolean hasUseableSpell
function ns.Pure.DetermineIconForNonActiveSpell(resolvedRow)
    local warningColor = ns.utils.ActiveBarWarningColor
    local noItemColor = ns.utils.NoItemColor
    ---@type integer,string,integer,Color
    local icon, name, iconIfNoCount, textColor

    local hasUseableSpell, itemCount, iconOfFirstUsableSpell = false, 0, nil
    for _, v in ipairs(resolvedRow.buffs) do
        if v.item then
            itemCount = itemCount + 1
        end
        if not hasUseableSpell and v.spell and v.spell.isUseable then
            hasUseableSpell = true
            iconOfFirstUsableSpell = v.spell.icon
        end
    end

    if #resolvedRow.buffs > 1 and itemCount == 0 then
        name = resolvedRow.name
        icon = iconOfFirstUsableSpell or resolvedRow.buffs[1].spell.icon
        textColor = hasUseableSpell and warningColor or noItemColor
    else
        for i, buff in ipairs(resolvedRow.buffs) do
            if icon ~= nil then
                break
            end
            if not buff.item then
                icon = buff.spell.icon
                name = buff.spell.name
            elseif buff.isMultiItem then
                for ii, item in ipairs(buff.item) do
                    if item.count > 0 then
                        icon = item.icon
                        break
                    end
                    if i == 1 and ii == 1 then
                        iconIfNoCount = item.icon
                    end
                end
            elseif buff.item.count > 0 then
                icon = buff.item.icon
            elseif i == 1 then
                iconIfNoCount = buff.item.icon
            end
        end
    end

    if not icon then
        icon = iconIfNoCount
        name = resolvedRow.name
    end
    if not name or (itemCount > 1 or (itemCount > 0 and hasUseableSpell)) then
        name = resolvedRow.name
    end
    if not textColor then
        textColor = (hasUseableSpell or (resolvedRow.totalItemCount ~= nil and resolvedRow.totalItemCount > 0))
                and warningColor
            or noItemColor
    end

    if resolvedRow.enchantSlot then
        name = ns.utils.AddEnchantPrefix(resolvedRow.enchantSlot, name)
    end

    return icon, name, textColor, hasUseableSpell
end

---@class BuffStateDeps
---@field protectionPots table<integer,ProtectionPotion>
---@field currentAbsorbed integer? -- existing absorbed value for this spell, nil if untracked
---@field currentTime number
---@field multiItemIcon integer?  -- icon to use when resolvedBuff.isMultiItem (caller pre-computes)
---@field multiItemName string?   -- name to use when resolvedBuff.isMultiItem (caller pre-computes)

---@class ComputedBuffState
---@field state StateUpdate
---@field shouldResetAbsorbed boolean
---@field absorbedAfter integer

---True if a wrapper's current rightAlign/showProtectionBar already match the
---requested values, so the constraint update can be skipped.
---@param wrapper { rightAlign:boolean?, showProtectionBar:boolean? }
---@param rightAlign boolean
---@param showProtectionBar boolean
---@return boolean
function ns.Pure.ShouldSkipConstraintUpdate(wrapper, rightAlign, showProtectionBar)
    if wrapper.rightAlign == nil or wrapper.showProtectionBar == nil then
        return false
    end
    return rightAlign == wrapper.rightAlign and showProtectionBar == wrapper.showProtectionBar
end

---@param resolvedBuff ResolvedBuff
---@param auraData AuraData
---@param deps BuffStateDeps
---@return ComputedBuffState
function ns.Pure.ComputeBuffState(resolvedBuff, auraData, deps)
    ---@type StateUpdate
    local state = {
        textColor = { r = 1, g = 1, b = 1 },
        desaturateIcon = false,
    }

    if not resolvedBuff.item then
        state.name = auraData.name
        state.icon = auraData.icon
    elseif not resolvedBuff.isMultiItem then
        state.name = resolvedBuff.item.name
        state.icon = resolvedBuff.item.icon
    else
        state.icon = deps.multiItemIcon
        state.name = deps.multiItemName
    end

    if auraData.duration == 0 then
        state.fullBar = true
    else
        state.duration = {
            duration = auraData.duration,
            expirationTime = auraData.expirationTime,
        }
        state.charges = {
            maximum = 0,
            remaining = 0,
        }
    end

    local potion = deps.protectionPots[resolvedBuff.spell.spellID]
    local shouldResetAbsorbed = false
    ---@type integer
    local absorbedAfter = 0
    if potion then
        -- Reset absorbed counter if this is a fresh application.
        -- 5ms grace covers GetTime() imprecision.
        if not deps.currentAbsorbed or (auraData.expirationTime + 0.005) - deps.currentTime >= auraData.duration then
            shouldResetAbsorbed = true
            absorbedAfter = 0
        else
            absorbedAfter = deps.currentAbsorbed or 0
        end
        state.protection = {
            min = potion.min_value,
            max = potion.max_value,
            average = ns.Pure.GetAverageForProtection(potion),
            absorbed = absorbedAfter,
        }
    else
        state.protection = {
            min = 0,
            max = 0,
            average = 0,
            absorbed = 0,
        }
    end

    return {
        state = state,
        shouldResetAbsorbed = shouldResetAbsorbed,
        absorbedAfter = absorbedAfter,
    }
end
