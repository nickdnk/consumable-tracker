local _, ns = ...

---@alias LoadResult
---| 0  # ok
---| 1  # item-lookup pending (transient — caller may retry)
---| 2  # fatal validation error

---@class ValidatorDeps
---@field validateInteger fun(v:any):boolean
---@field validateItem fun(id:integer):ResolvedItem?
---@field validateSpell fun(id:integer):ResolvedSpell?
---@field getItemSpell fun(id:integer):string?,integer?
---@field mappedEnchantItems table<integer,ResolvedEnchant>
---@field mappedEnchantSpells table<integer,ResolvedEnchant>
---@field mappedItemBuffs table<integer,integer>
---@field mappedItemUseSlots table<integer,integer>
---@field protectionPots table<integer,{school:string}>
---@field enchantSlotMainhand integer
---@field enchantSlotOffhand integer

ns.Validator = {}

---@param deps ValidatorDeps
---@param ignoreItemError boolean
---@param config table
---@return LoadResult, ResolvedRow[]?, string?
function ns.Validator.Validate(deps, ignoreItemError, config)
    local itemError = false
    local foundMhEnchant, foundOhEnchant = 0, 0
    ---@type ResolvedRow[]
    local resolvedRows = {}

    ---@type table<integer,integer>
    local spellIdsFoundAtRow = {}
    ---@type table<integer,integer>
    local itemIdsFoundAtRow = {}
    ---@type table<string,integer>
    local spellSchoolAbsorbFoundAtRow = {}

    ---@param d any
    ---@return string
    local function asStr(d)
        return (type(d) == "table" and "<table>" or tostring(d))
    end

    local function validateRootShape()
        if type(config) ~= "table" or #config == 0 then
            return 2, "Configuration must be non-empty table."
        end
        local dictCount, dictionaryError = 0, false
        for k in pairs(config) do
            if not deps.validateInteger(k) then
                dictionaryError = true
                break
            end
            dictCount = dictCount + 1
        end
        if not dictionaryError then
            for i = 1, dictCount do
                if config[i] == nil then
                    dictionaryError = true
                    break
                end
            end
        end
        if dictionaryError then
            return 2, "Your configuration must be a LUA sequence, not a key-value object."
        end
        return 0
    end

    ---@param row integer
    ---@param rowData table
    ---@return LoadResult, string?, ('buffs'|'enchants'|'items')?
    local function validateRowShape(row, rowData)
        if type(rowData) ~= "table" then
            return 2, string.format("Buff at index %d is not a table.", row)
        end
        for k, _ in pairs(rowData) do
            if
                k ~= "buffs"
                and k ~= "enchants"
                and k ~= "name"
                and k ~= "slot"
                and k ~= "warning"
                and k ~= "hidden"
                and k ~= "clickable"
                and k ~= "items"
            then
                return 2,
                    string.format(
                        "Buff at index %d has unknown key '%s'.\nSupported keys are 'name', 'buffs', 'items', 'enchants', 'hidden', 'clickable', 'warning' and 'slot'.",
                        row,
                        k
                    )
            end
        end
        if type(rowData.name) ~= "string" or #rowData.name == 0 then
            return 2, string.format("Buff at index %d must have non-empty 'name' property of type string.", row)
        end
        if rowData.warning and (type(rowData.warning) ~= "number" or rowData.warning < 0) then
            return 2,
                string.format("Buff at index %d has invalid 'warning' property. Must be non-negative number.", row)
        end
        if rowData.clickable ~= nil and type(rowData.clickable) ~= "boolean" then
            return 2, string.format("Buff at index %d has invalid 'clickable' property. Must be boolean.", row)
        end
        if type(rowData.buffs) ~= "table" and type(rowData.enchants) ~= "table" and type(rowData.items) ~= "table" then
            return 2,
                string.format(
                    "Buff at index %d must have a 'buffs', 'enchants' or 'items' property of type table.",
                    row
                )
        end
        ---@type integer, ('buffs'|'enchants'|'items')?
        local found, iterateKey = 0, nil
        for k, _ in pairs(rowData) do
            if k == "buffs" or k == "enchants" or k == "items" then
                found = found + 1
                iterateKey = k
            end
        end
        if found > 1 then
            return 2,
                string.format(
                    "Buff at index %d has both 'buffs', 'items' and/or 'enchants' defined.\nBuffs, items and enchants are mutually exclusive.",
                    row
                )
        end
        return 0, nil, iterateKey
    end

    ---@param row integer
    ---@param rowData table
    ---@param iterateKey 'buffs'|'enchants'|'items'
    ---@param resolvedRow ResolvedRow
    ---@return LoadResult, string?
    local function validateSlot(row, rowData, iterateKey, resolvedRow)
        if rowData.slot ~= nil then
            if rowData.slot == "mainhand" then
                if foundMhEnchant > 0 then
                    return 2,
                        string.format(
                            "Enchant at index %d (%s) is set as mainhand.\nEnchant 'mainhand' was already defined at index %d.",
                            row,
                            rowData.name,
                            foundMhEnchant
                        )
                end
                foundMhEnchant = row
                resolvedRow.enchantSlot = deps.enchantSlotMainhand
            elseif rowData.slot == "offhand" then
                if foundOhEnchant > 0 then
                    return 2,
                        string.format(
                            "Enchant at index %d (%s) is set as offhand.\nEnchant 'offhand' was already defined at index %d.",
                            row,
                            rowData.name,
                            foundOhEnchant
                        )
                end
                foundOhEnchant = row
                resolvedRow.enchantSlot = deps.enchantSlotOffhand
            else
                return 2,
                    string.format(
                        "Enchant at index %d (%s) has invalid enchant slot selector '%s'.\nMust be 'mainhand' or 'offhand'.",
                        row,
                        rowData.name,
                        asStr(rowData.slot)
                    )
            end
            if iterateKey ~= "enchants" then
                return 2,
                    string.format(
                        "Enchant at index %d (%s) is defined as an enchant (via 'slot'), but does not have 'enchants' list.",
                        row,
                        rowData.name
                    )
            end
        elseif rowData.enchants then
            return 2,
                string.format(
                    "Buff at index %d (%s) is defined as an enchant (via 'enchants'), but does not have a 'slot' property.",
                    row,
                    rowData.name
                )
        end
        return 0
    end

    ---@param row integer
    ---@param rowData table
    ---@param i integer
    ---@param data any
    ---@param resolvedBuff ResolvedBuff
    ---@param dupItemCheck table<integer,boolean>
    ---@param dupSpellCheck table<integer,boolean>
    ---@return LoadResult, string?
    local function processEnchant(row, rowData, i, data, resolvedBuff, dupItemCheck, dupSpellCheck)
        if type(data) ~= "number" then
            return 2,
                string.format(
                    "Buff at index %d (%s) has invalid enchant item '%s' at index %d.",
                    row,
                    rowData.name,
                    asStr(data),
                    i
                )
        end
        ---@type ResolvedEnchant?, ResolvedEnchant?
        local enchantItem, enchantSpell = deps.mappedEnchantItems[data], deps.mappedEnchantSpells[data]
        if enchantItem then
            local foundItem = deps.validateItem(data)
            if not foundItem then
                itemError = true
                if not ignoreItemError then
                    return 1,
                        string.format(
                            "Buff at index %d (%s) has invalid item '%s' at index %d.",
                            row,
                            rowData.name,
                            asStr(data),
                            i
                        )
                end
            else
                if dupItemCheck[foundItem.itemID] then
                    return 2,
                        string.format(
                            "Buff at index %d (%s) has duplicate enchant item '%d' at index %d.",
                            row,
                            rowData.name,
                            foundItem.itemID,
                            i
                        )
                end
                dupItemCheck[foundItem.itemID] = true
                resolvedBuff.item = foundItem
            end
            resolvedBuff.enchant = enchantItem
            return 0
        elseif enchantSpell then
            local foundSpell = deps.validateSpell(data)
            if not foundSpell then
                return 2,
                    string.format(
                        "Buff at index %d (%s) has invalid spell '%s' at index %d.",
                        row,
                        rowData.name,
                        asStr(data),
                        i
                    )
            end
            if dupSpellCheck[foundSpell.spellID] then
                return 2,
                    string.format(
                        "Buff at index %d (%s) has duplicate enchant spell '%d' at index %d.",
                        row,
                        rowData.name,
                        foundSpell.spellID,
                        i
                    )
            end
            dupSpellCheck[foundSpell.spellID] = true
            resolvedBuff.spell = foundSpell
            resolvedBuff.enchant = enchantSpell
            return 0
        end
        return 2,
            string.format(
                "Buff at index %d (%s) contains item/spell '%s' at index %d which does not map to a known enchant, poison or weapon imbue.",
                row,
                rowData.name,
                asStr(data),
                i
            )
    end

    ---@param row integer
    ---@param rowData table
    ---@param i integer
    ---@param data table
    ---@param resolvedBuff ResolvedBuff
    ---@return LoadResult, string?
    local function processItemObject(row, rowData, i, data, resolvedBuff)
        resolvedBuff.item = {}
        if not data.buff then
            return 2,
                string.format(
                    "Buff at index %d (%s) is missing property 'buff' in item object at index %d.",
                    row,
                    rowData.name,
                    i
                )
        end
        local spell = deps.validateSpell(data.buff)
        if not spell then
            return 2,
                string.format(
                    "Buff at index %d (%s) has invalid spell '%s' in item object at index %d.",
                    row,
                    rowData.name,
                    asStr(data.buff),
                    i
                )
        end
        if spellIdsFoundAtRow[spell.spellID] then
            return 2,
                string.format(
                    "Buff at index %d (%s) has duplicate spell '%d' already defined at index %d.",
                    row,
                    rowData.name,
                    spell.spellID,
                    spellIdsFoundAtRow[spell.spellID]
                )
        end
        spellIdsFoundAtRow[spell.spellID] = row
        resolvedBuff.spell = spell

        if not data.ids or type(data.ids) ~= "table" or #data.ids == 0 then
            return 2,
                string.format(
                    "Buff at index %d (%s) has missing or invalid 'ids' property in item object at index %d. Must be a non-empty list of item IDs.",
                    row,
                    rowData.name,
                    i
                )
        end
        local seenIds = {}
        for idx, itemId in ipairs(data.ids) do
            if seenIds[itemId] then
                return 2,
                    string.format(
                        "Buff at index %d (%s) has duplicate item ID '%d' in item object at index %d.",
                        row,
                        rowData.name,
                        itemId,
                        i
                    )
            end
            seenIds[itemId] = true
            local item = deps.validateItem(itemId)
            if not item then
                if not ignoreItemError then
                    return 1,
                        string.format(
                            "Buff at index %d (%s) has invalid item '%s' at index %d in item object at index %d.",
                            row,
                            rowData.name,
                            asStr(itemId),
                            idx,
                            i
                        )
                end
            else
                if deps.mappedEnchantItems[item.itemID] ~= nil then
                    return 2,
                        string.format(
                            "Buff at index %d (%s) has enchant item '%d' in item object at index %d. Enchants/poisons should go in an 'enchants' object.",
                            row,
                            rowData.name,
                            item.itemID,
                            i
                        )
                end
                if itemIdsFoundAtRow[item.itemID] then
                    return 2,
                        string.format(
                            "Buff at index %d (%s) has duplicate item '%d' already defined at index %d.",
                            row,
                            rowData.name,
                            item.itemID,
                            itemIdsFoundAtRow[item.itemID]
                        )
                end
                itemIdsFoundAtRow[item.itemID] = row
                item.equipmentSlot = deps.mappedItemUseSlots[item.itemID]
                resolvedBuff.item[#resolvedBuff.item + 1] = item
            end
        end
        if #resolvedBuff.item == 1 then
            resolvedBuff.item = resolvedBuff.item[1]
        else
            resolvedBuff.isMultiItem = true
        end
        return 0
    end

    ---@param row integer
    ---@param rowData table
    ---@param i integer
    ---@param data any
    ---@param resolvedRow ResolvedRow
    ---@param resolvedBuff ResolvedBuff
    ---@param spellToBuffIdxThisRow table<integer,integer>
    ---@return LoadResult, string?, boolean?
    local function processBareItem(row, rowData, i, data, resolvedRow, resolvedBuff, spellToBuffIdxThisRow)
        if type(data) ~= "number" then
            return 2,
                string.format(
                    "Buff at index %d (%s) has invalid item '%s' at index %d.",
                    row,
                    rowData.name,
                    asStr(data),
                    i
                )
        end
        ---@cast data integer
        local foundItem = deps.validateItem(data)
        if not foundItem then
            itemError = true
            if not ignoreItemError then
                return 1,
                    string.format(
                        "Buff at index %d (%s) has invalid item '%s' at index %d.",
                        row,
                        rowData.name,
                        asStr(data),
                        i
                    )
            end
            return 0
        end
        if deps.mappedEnchantItems[foundItem.itemID] ~= nil then
            return 2,
                string.format(
                    "Buff at index %d (%s) has enchant item '%d' at index %d. Enchants/poisons should go in an 'enchants' object.",
                    row,
                    rowData.name,
                    foundItem.itemID,
                    i
                )
        end
        if itemIdsFoundAtRow[foundItem.itemID] then
            return 2,
                string.format(
                    "Buff at index %d (%s) has duplicate item '%d' already defined at index %d.",
                    row,
                    rowData.name,
                    foundItem.itemID,
                    itemIdsFoundAtRow[foundItem.itemID]
                )
        end
        itemIdsFoundAtRow[foundItem.itemID] = row
        ---@cast foundItem ResolvedItem
        foundItem.equipmentSlot = deps.mappedItemUseSlots[foundItem.itemID]

        local spellId
        if deps.mappedItemBuffs[foundItem.itemID] then
            spellId = deps.mappedItemBuffs[foundItem.itemID]
        else
            spellId = select(2, deps.getItemSpell(foundItem.itemID))
        end
        if not spellId then
            return 2,
                string.format(
                    "Buff at index %d (%s) has item ('%s') at index %d that does not have an on-use ability.",
                    row,
                    rowData.name,
                    foundItem.name,
                    i
                )
        end
        local spell = deps.validateSpell(spellId)

        if spell then
            local potion = deps.protectionPots[spell.spellID]
            if potion then
                if spellSchoolAbsorbFoundAtRow[potion.school] and spellSchoolAbsorbFoundAtRow[potion.school] ~= row then
                    return 2,
                        string.format(
                            "Buff at index %d (%s) has protection item '%s' for damage type '%s' already mapped in row %d. You must put all protection items for the same damage type on the same row.",
                            row,
                            rowData.name,
                            foundItem.name,
                            potion.school,
                            spellSchoolAbsorbFoundAtRow[potion.school]
                        )
                end
                spellSchoolAbsorbFoundAtRow[potion.school] = row
            end

            local existingBuffIdx = spellToBuffIdxThisRow[spell.spellID]
            if existingBuffIdx then
                local existing = resolvedRow.buffs[existingBuffIdx]
                if not existing.isMultiItem then
                    existing.item = { existing.item, foundItem }
                    existing.isMultiItem = true
                else
                    existing.item[#existing.item + 1] = foundItem
                end
                return 0, nil, true
            elseif spellIdsFoundAtRow[spell.spellID] then
                return 2,
                    string.format(
                        "Buff at index %d (%s) has duplicate spell '%d' already defined at index %d.",
                        row,
                        rowData.name,
                        spell.spellID,
                        spellIdsFoundAtRow[spell.spellID]
                    )
            else
                spellIdsFoundAtRow[spell.spellID] = row
                spellToBuffIdxThisRow[spell.spellID] = #resolvedRow.buffs + 1
            end
        end

        resolvedBuff.item = foundItem
        resolvedBuff.spell = spell
        return 0
    end

    ---@param row integer
    ---@param rowData table
    ---@param i integer
    ---@param data any
    ---@param resolvedBuff ResolvedBuff
    ---@return LoadResult, string?
    local function processSpellOnly(row, rowData, i, data, resolvedBuff)
        local spell = deps.validateSpell(data)
        if not spell then
            return 2,
                string.format(
                    "Buff at index %d (%s) has invalid spell '%s' at index %d.",
                    row,
                    rowData.name,
                    asStr(data),
                    i
                )
        end
        if spellIdsFoundAtRow[spell.spellID] then
            return 2,
                string.format(
                    "Buff at index %d (%s) has duplicate spell '%d' already defined at index %d.",
                    row,
                    rowData.name,
                    spell.spellID,
                    spellIdsFoundAtRow[spell.spellID]
                )
        end
        spellIdsFoundAtRow[spell.spellID] = row
        resolvedBuff.spell = spell
        return 0
    end

    local code, err = validateRootShape()
    if code > 0 then
        return code, nil, err
    end

    for row, rowData in ipairs(config) do
        local iterateKey
        code, err, iterateKey = validateRowShape(row, rowData)
        if code > 0 then
            return code, nil, err
        end

        ---@type ResolvedRow
        local resolvedRow = {
            name = rowData.name,
            buffs = {},
            enchantSlot = nil,
            warning = rowData.warning,
            isSelected = not rowData.hidden,
            isMissingOrBelowWarning = true,
            clickable = rowData.clickable ~= false,
        }

        ---@cast iterateKey 'buffs'|'enchants'|'items'
        code, err = validateSlot(row, rowData, iterateKey, resolvedRow)
        if code > 0 then
            return code, nil, err
        end

        ---@type table<integer,boolean>, table<integer,boolean>
        local dupEnchantItem, dupEnchantSpell = {}, {}
        ---@type table<integer,integer>
        local spellToBuffIdxThisRow = {}

        for i, data in ipairs(rowData[iterateKey]) do
            ---@type ResolvedBuff
            local resolvedBuff = {
                row = row,
                item = nil,
                spell = nil,
                enchant = nil,
                isMultiItem = false,
            }
            ---@type boolean?
            local merged = false
            if iterateKey == "enchants" then
                code, err = processEnchant(row, rowData, i, data, resolvedBuff, dupEnchantItem, dupEnchantSpell)
            elseif iterateKey == "items" then
                if type(data) == "table" then
                    code, err = processItemObject(row, rowData, i, data, resolvedBuff)
                else
                    code, err, merged =
                        processBareItem(row, rowData, i, data, resolvedRow, resolvedBuff, spellToBuffIdxThisRow)
                end
            else
                code, err = processSpellOnly(row, rowData, i, data, resolvedBuff)
            end
            if code > 0 then
                return code, nil, err
            end

            if not merged then
                resolvedRow.buffs[#resolvedRow.buffs + 1] = resolvedBuff
            end
        end

        if not next(resolvedRow.buffs) then
            return 2, nil, string.format("Buff at index %d (%s) has empty '%s' list.", row, rowData.name, iterateKey)
        end
        resolvedRows[row] = resolvedRow
    end

    if itemError then
        return 1, nil, nil
    end
    return 0, resolvedRows, nil
end
