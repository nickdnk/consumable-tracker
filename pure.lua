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
        local count = resolvedRow.totalItemCount
        -- 'minimum' (items-only): a stocked-up row (count >= minimum) shows green; otherwise yellow
        -- when anything is available, red when nothing is.
        if resolvedRow.minimum and count and count >= resolvedRow.minimum then
            textColor = ns.utils.ActiveBarColor
        elseif hasUseableSpell or (count ~= nil and count > 0) then
            textColor = warningColor
        else
            textColor = noItemColor
        end
    end

    if resolvedRow.enchantSlot then
        name = ns.utils.AddEnchantPrefix(resolvedRow.enchantSlot, name)
    end

    return icon, name, textColor, hasUseableSpell
end

---@class ComputedBuffState
---@field state StateUpdate
---@field shouldResetAbsorbed boolean
---@field absorbedAfter integer

---True if a wrapper's current rightAlign/showProtectionBar already match the
---requested values, so the constraint update can be skipped.
---@param wrapper BuffBarWrapper
---@param rightAlign boolean
---@param showProtectionBar boolean
---@return boolean
function ns.Pure.ShouldSkipConstraintUpdate(wrapper, rightAlign, showProtectionBar)
    if wrapper.rightAlign == nil or wrapper.showProtectionBar == nil then
        return false
    end
    return rightAlign == wrapper.rightAlign and showProtectionBar == wrapper.showProtectionBar
end

---@param resolvedRow ResolvedRow
---@param resolvedBuff ResolvedBuff
---@param auraData AuraData
---@param currentAbsorbed integer? -- existing absorbed value for this spell, nil if untracked
---@param currentTime number
---@return ComputedBuffState
function ns.Pure.ComputeBuffState(resolvedRow, resolvedBuff, auraData, currentAbsorbed, currentTime)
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
        state.icon, state.name = ns.Pure.DetermineIconForNonActiveSpell(resolvedRow)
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

    local potion = ns.protectionPots[resolvedBuff.spell.spellID]
    local shouldResetAbsorbed = false
    ---@type integer
    local absorbedAfter = 0
    if potion then
        -- Reset absorbed counter if this is a fresh application.
        -- 5ms grace covers GetTime() imprecision.
        if not currentAbsorbed or (auraData.expirationTime + 0.005) - currentTime >= auraData.duration then
            shouldResetAbsorbed = true
            absorbedAfter = 0
        else
            absorbedAfter = currentAbsorbed or 0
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

--- Recursively copy a table (numeric/string keys, no metatables/cycles — config data).
---@generic T
---@param value T
---@return T
function ns.Pure.DeepCopy(value)
    if type(value) ~= "table" then
        return value
    end
    local out = {}
    for k, v in pairs(value) do
        out[k] = ns.Pure.DeepCopy(v)
    end
    return out
end

---@alias DropPlacement
---| "duplicate"  # already tracked; config left unchanged
---| "merged"     # item appended to an existing row sharing its buff
---| "added"      # appended as a new row

--- Resolves the buff-spell an item grants: manual mapping wins, else the on-use ability.
---@alias ItemBuffResolver fun(itemID:integer):integer?
--- Resolves the protection damage-school an item absorbs (e.g. "fire"), or nil if it isn't a
--- protection consumable.
---@alias ItemSchoolResolver fun(itemID:integer):string?

--- Collect the item IDs, produced buff-spell IDs, and protection schools a config row covers.
---@param row BuffConfig
---@param resolveItemBuff ItemBuffResolver
---@param resolveItemSchool ItemSchoolResolver
---@return table<integer,boolean> itemIds
---@return table<integer,boolean> buffSpells
---@return table<string,boolean> schools
local function rowCoverage(row, resolveItemBuff, resolveItemSchool)
    ---@type table<integer,boolean>, table<integer,boolean>, table<string,boolean>
    local itemIds, buffSpells, schools = {}, {}, {}
    ---@param id integer
    local function noteItem(id)
        itemIds[id] = true
        local school = resolveItemSchool(id)
        if school then
            schools[school] = true
        end
    end
    if row.items then
        for _, entry in ipairs(row.items) do
            if type(entry) == "table" then
                ---@cast entry MultiItemBuff
                if entry.buff then
                    buffSpells[entry.buff] = true
                end
                for _, id in ipairs(entry.ids or {}) do
                    noteItem(id)
                end
            else
                ---@cast entry integer
                noteItem(entry)
                local buff = resolveItemBuff(entry)
                if buff then
                    buffSpells[buff] = true
                end
            end
        end
    end
    if row.buffs then
        for _, spellId in ipairs(row.buffs) do
            buffSpells[spellId] = true
        end
    end
    return itemIds, buffSpells, schools
end

--- Decide where a dropped item belongs and apply it to `config` in place.
---  - exact item already tracked anywhere → "duplicate"
---  - its buff already produced by an `items` row → append the bare ID (the validator
---    groups bare items sharing a buff into a multi-item entry) → "merged"
---  - its buff already tracked some other way (e.g. a spell-only row) → "duplicate"
---  - it's a protection consumable whose damage school is already on a row → append there,
---    since the validator requires one school per row → "merged"
---  - otherwise append a new single-item row → "added"
---@param config BuffConfig[]
---@param itemID integer
---@param newName string                -- row name to use when adding a new row
---@param resolveItemBuff ItemBuffResolver
---@param resolveItemSchool ItemSchoolResolver
---@return DropPlacement placement
---@return integer rowIndex
function ns.Pure.PlaceDroppedItem(config, itemID, newName, resolveItemBuff, resolveItemSchool)
    local buffSpell = resolveItemBuff(itemID)
    local school = resolveItemSchool(itemID)
    for i, row in ipairs(config) do
        local itemIds = rowCoverage(row, resolveItemBuff, resolveItemSchool)
        if itemIds[itemID] then
            return "duplicate", i
        end
    end
    if buffSpell then
        for i, row in ipairs(config) do
            local _, buffSpells = rowCoverage(row, resolveItemBuff, resolveItemSchool)
            if buffSpells[buffSpell] then
                if row.items then
                    row.items[#row.items + 1] = itemID
                    return "merged", i
                end
                -- Buff already tracked (e.g. spell-only row); don't create a conflicting row.
                return "duplicate", i
            end
        end
    end
    if school then
        for i, row in ipairs(config) do
            local _, _, schools = rowCoverage(row, resolveItemBuff, resolveItemSchool)
            if schools[school] and row.items then
                row.items[#row.items + 1] = itemID
                return "merged", i
            end
        end
    end
    config[#config + 1] = { name = newName, items = { itemID } }
    return "added", #config
end

--- Remove a single tracked id (item or spell) from a row, wherever it appears
--- (bare items, multi-item `ids`, spell-only `buffs`, or `enchants`). Drops the
--- whole row if nothing is left in it.
---@param config BuffConfig[]
---@param rowIndex integer
---@param id integer
---@return boolean removedRow
function ns.Pure.RemoveTrackedId(config, rowIndex, id)
    local row = config[rowIndex]
    if not row then
        return false
    end

    if row.items then
        for i = #row.items, 1, -1 do
            local entry = row.items[i]
            if type(entry) == "table" then
                ---@cast entry MultiItemBuff
                for j = #entry.ids, 1, -1 do
                    if entry.ids[j] == id then
                        table.remove(entry.ids, j)
                    end
                end
                if #entry.ids == 0 then
                    table.remove(row.items, i)
                elseif #entry.ids == 1 then
                    row.items[i] = entry.ids[1] -- collapse multi-item back to a bare ID
                end
            elseif entry == id then
                table.remove(row.items, i)
            end
        end
    end
    if row.buffs then
        for i = #row.buffs, 1, -1 do
            if row.buffs[i] == id then
                table.remove(row.buffs, i)
            end
        end
    end
    if row.enchants then
        for i = #row.enchants, 1, -1 do
            if row.enchants[i] == id then
                table.remove(row.enchants, i)
            end
        end
    end

    local empty = (not row.items or #row.items == 0)
        and (not row.buffs or #row.buffs == 0)
        and (not row.enchants or #row.enchants == 0)
    if empty then
        table.remove(config, rowIndex)
        return true
    end
    return false
end

--- Remove an entire row from the config.
---@param config BuffConfig[]
---@param rowIndex integer
function ns.Pure.RemoveRow(config, rowIndex)
    if config[rowIndex] ~= nil then
        table.remove(config, rowIndex)
    end
end

--- Swap a row with its neighbour in the given direction. Clamped at the ends (no wrap).
---@param config BuffConfig[]
---@param index integer
---@param delta integer   -- -1 to move up, +1 to move down
---@return integer newIndex   -- the row's index after the move (unchanged if clamped)
function ns.Pure.MoveRow(config, index, delta)
    local target = index + delta
    if config[index] == nil or target < 1 or target > #config then
        return index
    end
    config[index], config[target] = config[target], config[index]
    return target
end

--- Decide where a dropped enchant (item or imbue spell) belongs for a given weapon slot.
---  - id already present on the row for that slot → "duplicate"
---  - an enchant row already exists for that slot → append to it → "merged"
---  - otherwise append a new enchant row with that slot → "added"
---@param config BuffConfig[]
---@param id integer                   -- enchant item ID or imbue spell ID
---@param slot WeaponSlot              -- "mainhand" | "offhand"
---@param newName string
---@return DropPlacement placement
---@return integer rowIndex
function ns.Pure.PlaceDroppedEnchant(config, id, slot, newName)
    for i, row in ipairs(config) do
        if row.slot == slot and row.enchants then
            for _, existing in ipairs(row.enchants) do
                if existing == id then
                    return "duplicate", i
                end
            end
            row.enchants[#row.enchants + 1] = id
            return "merged", i
        end
    end
    config[#config + 1] = { name = newName, enchants = { id }, slot = slot }
    return "added", #config
end

--- Decide where a dropped spell belongs and apply it to `config` in place.
---  - spell already tracked (a bare-spell `buffs` entry, or the buff produced by a tracked item) → "duplicate"
---  - otherwise append a new spell-only row → "added"
---@param config BuffConfig[]
---@param spellID integer
---@param newName string
---@param resolveItemBuff ItemBuffResolver
---@param resolveItemSchool ItemSchoolResolver
---@return DropPlacement placement
---@return integer rowIndex
function ns.Pure.PlaceDroppedSpell(config, spellID, newName, resolveItemBuff, resolveItemSchool)
    for i, row in ipairs(config) do
        local _, buffSpells = rowCoverage(row, resolveItemBuff, resolveItemSchool)
        if buffSpells[spellID] then
            return "duplicate", i
        end
    end
    config[#config + 1] = { name = newName, buffs = { spellID } }
    return "added", #config
end
