local _, ns = ...
local L = ns.L

---@alias LoadResult
---| 0  # ok
---| 1  # item-lookup pending (transient — caller may retry)
---| 2  # fatal validation error

ns.Validator = {}

---@param ignoreItemError boolean
---@param config table
---@param missingItemIds table<integer,true> filled with every well-formed item ID not in the client cache
---@return LoadResult, ResolvedRow[]?, string?
local function validateConfig(ignoreItemError, config, missingItemIds)
    local utils = ns.utils
    local itemError = false
    -- Only positive integer IDs can be requested from the server; anything else never loads.
    ---@param itemId integer
    local function itemMissing(itemId)
        itemError = true
        if utils.ValidateInteger(itemId) and itemId > 0 then
            missingItemIds[itemId] = true
        end
    end
    ---@type ResolvedRow[]
    local resolvedRows = {}

    ---@type table<integer,integer>
    local spellIdsFoundAtRow = {}
    ---@type table<integer,integer>
    local itemIdsFoundAtRow = {}
    ---@type table<string,integer>
    local spellSchoolAbsorbFoundAtRow = {}
    -- Per-slot enchant-id dedup. Multiple rows on the same slot are allowed; the constraint
    -- is that each enchant id (item or spell) appears at most once across all rows for the
    -- same slot. Set semantics — the value side is never read, only its presence.
    ---@type table<WeaponSlot, table<integer,true>>
    local enchantItemsBySlot = { mainhand = {}, offhand = {} }
    ---@type table<WeaponSlot, table<integer,true>>
    local enchantSpellsBySlot = { mainhand = {}, offhand = {} }

    ---@param d any
    ---@return string
    local function asStr(d)
        return (type(d) == "table" and "<table>" or tostring(d))
    end

    local function validateRootShape()
        if type(config) ~= "table" then
            return 2, L.VERR_EMPTY_CONFIG
        end
        local dictCount, dictionaryError = 0, false
        for k in pairs(config) do
            if not utils.ValidateInteger(k) then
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
            return 2, L.VERR_NOT_SEQUENCE
        end
        return 0
    end

    ---@param row integer
    ---@param rowData table
    ---@return LoadResult, string?, BuffConfigKind?
    local function validateRowShape(row, rowData)
        if type(rowData) ~= "table" then
            return 2, string.format(L.VERR_NOT_TABLE, row)
        end
        local validKey = {}
        for _, v in pairs(ns.rowKey) do
            validKey[v] = true
        end
        for k, _ in pairs(rowData) do
            if not validKey[k] then
                local quoted = {}
                for _, v in pairs(ns.rowKey) do
                    quoted[#quoted + 1] = "'" .. v .. "'"
                end
                -- pairs() order isn't deterministic across runs; sort for stable error output.
                table.sort(quoted)
                return 2, string.format(L.VERR_UNKNOWN_KEY, row, k, table.concat(quoted, ", "))
            end
        end
        if type(rowData.name) ~= "string" or #rowData.name == 0 then
            return 2, string.format(L.VERR_NAME_REQUIRED, row)
        end
        if rowData.warning and (type(rowData.warning) ~= "number" or rowData.warning < 0) then
            return 2, string.format(L.VERR_WARNING_INVALID, row)
        end
        if rowData.clickable ~= nil and type(rowData.clickable) ~= "boolean" then
            return 2, string.format(L.VERR_CLICKABLE_INVALID, row)
        end
        if rowData.ingredient ~= nil then
            -- 'ingredient' is the itemID a spell consumes when cast (reagents, soul shards,
            -- etc.). Only meaningful on buffs rows; pairs with `minimum` to colour the row.
            if type(rowData.ingredient) ~= "number" or rowData.ingredient <= 0 then
                return 2, string.format(L.VERR_INGREDIENT_INVALID, row)
            end
            if type(rowData.buffs) ~= "table" then
                return 2, string.format(L.VERR_INGREDIENT_NO_BUFFS, row)
            end
        end
        if rowData.minimum ~= nil then
            -- 'minimum' is a stack-count threshold. Items rows (potions/foods) and enchants
            -- rows (oils, sharpening stones) both consume stacks, so both accept it. Buffs
            -- rows only accept it when paired with an `ingredient` item to count.
            if type(rowData.minimum) ~= "number" or rowData.minimum <= 0 then
                return 2, string.format(L.VERR_MINIMUM_INVALID, row)
            end
            local hasIngredient = rowData.ingredient ~= nil
            if
                type(rowData.items) ~= "table"
                and type(rowData.enchants) ~= "table"
                and not (type(rowData.buffs) == "table" and hasIngredient)
            then
                return 2, string.format(L.VERR_MINIMUM_NO_ITEMS, row)
            end
        end
        if type(rowData.buffs) ~= "table" and type(rowData.enchants) ~= "table" and type(rowData.items) ~= "table" then
            return 2, string.format(L.VERR_NEED_LIST, row)
        end
        ---@type integer, BuffConfigKind?
        local found, iterateKey = 0, nil
        for k, _ in pairs(rowData) do
            if k == "buffs" or k == "enchants" or k == "items" then
                found = found + 1
                iterateKey = k
            end
        end
        if found > 1 then
            return 2, string.format(L.VERR_MUTUALLY_EXCLUSIVE, row)
        end
        return 0, nil, iterateKey
    end

    ---@param row integer
    ---@param rowData table
    ---@param iterateKey BuffConfigKind
    ---@param resolvedRow ResolvedRow
    ---@return LoadResult, string?
    local function validateSlot(row, rowData, iterateKey, resolvedRow)
        if rowData.slot ~= nil then
            if rowData.slot == "mainhand" then
                resolvedRow.enchantSlot = utils.ENCHANT_SLOT_MAINHAND
            elseif rowData.slot == "offhand" then
                resolvedRow.enchantSlot = utils.ENCHANT_SLOT_OFFHAND
            else
                return 2, string.format(L.VERR_SLOT_INVALID, row, rowData.name, asStr(rowData.slot))
            end
            if iterateKey ~= ns.rowKey.ENCHANTS then
                return 2, string.format(L.VERR_SLOT_NO_ENCHANTS, row, rowData.name)
            end
        elseif rowData.enchants then
            return 2, string.format(L.VERR_ENCHANTS_NO_SLOT, row, rowData.name)
        end
        return 0
    end

    ---@param row integer
    ---@param rowData table
    ---@param i integer
    ---@param data any
    ---@param resolvedBuff ResolvedBuff
    ---@param dupItemCheck table<integer,true>
    ---@param dupSpellCheck table<integer,true>
    ---@return LoadResult, string?
    local function processEnchant(row, rowData, i, data, resolvedBuff, dupItemCheck, dupSpellCheck)
        if type(data) ~= "number" then
            return 2, string.format(L.VERR_ENCHANT_ITEM_INVALID, row, rowData.name, asStr(data), i)
        end
        ---@type ResolvedEnchant?, ResolvedEnchant?
        local enchantItem, enchantSpell = ns.mappedEnchantItems[data], ns.mappedEnchantSpells[data]
        if enchantItem then
            local foundItem = utils.ValidateItem(data)
            if not foundItem then
                itemMissing(data)
                if not ignoreItemError then
                    return 1, string.format(L.VERR_ITEM_INVALID, row, rowData.name, asStr(data), i)
                end
            else
                if dupItemCheck[foundItem.itemID] then
                    return 2, string.format(L.VERR_ENCHANT_ITEM_DUP, row, rowData.name, foundItem.itemID, i)
                end
                dupItemCheck[foundItem.itemID] = true
                resolvedBuff.item = foundItem
            end
            resolvedBuff.enchant = enchantItem
            return 0
        elseif enchantSpell then
            local foundSpell = utils.ValidateSpell(data)
            if not foundSpell then
                return 2, string.format(L.VERR_ENCHANT_SPELL_INVALID, row, rowData.name, asStr(data), i)
            end
            if dupSpellCheck[foundSpell.spellID] then
                return 2, string.format(L.VERR_ENCHANT_SPELL_DUP, row, rowData.name, foundSpell.spellID, i)
            end
            dupSpellCheck[foundSpell.spellID] = true
            resolvedBuff.spell = foundSpell
            resolvedBuff.enchant = enchantSpell
            return 0
        end
        return 2, string.format(L.VERR_NOT_ENCHANT, row, rowData.name, asStr(data), i)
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
            return 2, string.format(L.VERR_ITEMOBJ_NO_BUFF, row, rowData.name, i)
        end
        local spell = utils.ValidateSpell(data.buff)
        if not spell then
            return 2, string.format(L.VERR_ITEMOBJ_SPELL_INVALID, row, rowData.name, asStr(data.buff), i)
        end
        if spellIdsFoundAtRow[spell.spellID] then
            return 2,
                string.format(L.VERR_SPELL_DUP, row, rowData.name, spell.spellID, spellIdsFoundAtRow[spell.spellID])
        end
        spellIdsFoundAtRow[spell.spellID] = row
        resolvedBuff.spell = spell

        if not data.ids or type(data.ids) ~= "table" or #data.ids == 0 then
            return 2, string.format(L.VERR_ITEMOBJ_IDS_INVALID, row, rowData.name, i)
        end
        local seenIds = {}
        for idx, itemId in ipairs(data.ids) do
            if seenIds[itemId] then
                return 2, string.format(L.VERR_ITEMOBJ_ID_DUP, row, rowData.name, itemId, i)
            end
            seenIds[itemId] = true
            local item = utils.ValidateItem(itemId)
            if not item then
                itemMissing(itemId)
                if not ignoreItemError then
                    return 1, string.format(L.VERR_ITEMOBJ_ITEM_INVALID, row, rowData.name, asStr(itemId), idx, i)
                end
            else
                if ns.mappedEnchantItems[item.itemID] ~= nil then
                    return 2, string.format(L.VERR_ITEMOBJ_ENCHANT, row, rowData.name, item.itemID, i)
                end
                if itemIdsFoundAtRow[item.itemID] then
                    return 2,
                        string.format(L.VERR_ITEM_DUP, row, rowData.name, item.itemID, itemIdsFoundAtRow[item.itemID])
                end
                itemIdsFoundAtRow[item.itemID] = row
                item.equipmentSlot = ns.mappedItemUseSlots[item.itemID]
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
            return 2, string.format(L.VERR_ITEM_INVALID, row, rowData.name, asStr(data), i)
        end
        ---@cast data integer
        local foundItem = utils.ValidateItem(data)
        if not foundItem then
            itemMissing(data)
            if not ignoreItemError then
                return 1, string.format(L.VERR_ITEM_INVALID, row, rowData.name, asStr(data), i)
            end
            return 0
        end
        if ns.mappedEnchantItems[foundItem.itemID] ~= nil then
            return 2, string.format(L.VERR_ENCHANT_AS_ITEM, row, rowData.name, foundItem.itemID, i)
        end
        if itemIdsFoundAtRow[foundItem.itemID] then
            return 2,
                string.format(L.VERR_ITEM_DUP, row, rowData.name, foundItem.itemID, itemIdsFoundAtRow[foundItem.itemID])
        end
        itemIdsFoundAtRow[foundItem.itemID] = row
        ---@cast foundItem ResolvedItem
        foundItem.equipmentSlot = ns.mappedItemUseSlots[foundItem.itemID]

        local spellId
        if ns.mappedItemBuffs[foundItem.itemID] then
            spellId = ns.mappedItemBuffs[foundItem.itemID]
        else
            spellId = select(2, C_Item.GetItemSpell(foundItem.itemID))
        end
        -- spellId may be nil here: the item has no on-use effect we can track. That's
        -- fine — the row falls back to checklist mode (count + minimum, no aura).
        local spell = spellId and utils.ValidateSpell(spellId) or nil

        if spell then
            local potion = ns.protectionPots[spell.spellID]
            if potion then
                if spellSchoolAbsorbFoundAtRow[potion.school] and spellSchoolAbsorbFoundAtRow[potion.school] ~= row then
                    return 2,
                        string.format(
                            L.VERR_PROT_SCHOOL,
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
                    string.format(L.VERR_SPELL_DUP, row, rowData.name, spell.spellID, spellIdsFoundAtRow[spell.spellID])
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
        local spell = utils.ValidateSpell(data)
        if not spell then
            return 2, string.format(L.VERR_ENCHANT_SPELL_INVALID, row, rowData.name, asStr(data), i)
        end
        if spellIdsFoundAtRow[spell.spellID] then
            return 2,
                string.format(L.VERR_SPELL_DUP, row, rowData.name, spell.spellID, spellIdsFoundAtRow[spell.spellID])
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
        ---@type ResolvedItem?
        local ingredientItem
        if rowData.ingredient ~= nil then
            ingredientItem = utils.ValidateItem(rowData.ingredient)
            if not ingredientItem then
                itemMissing(rowData.ingredient)
                if not ignoreItemError then
                    return 1,
                        nil,
                        string.format(L.VERR_INGREDIENT_ITEM_INVALID, row, rowData.name, asStr(rowData.ingredient))
                end
            end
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
            minimum = rowData.minimum,
            ingredientItem = ingredientItem,
        }

        ---@cast iterateKey BuffConfigKind
        code, err = validateSlot(row, rowData, iterateKey, resolvedRow)
        if code > 0 then
            return code, nil, err
        end

        ---@type table<integer,integer>
        local spellToBuffIdxThisRow = {}
        -- Enchant rows share dup maps per slot across all rows of that slot, so the same
        -- enchant id can't appear twice on the same slot even if it's split across rows.
        local dupEnchantItem = rowData.slot and enchantItemsBySlot[rowData.slot] or {}
        local dupEnchantSpell = rowData.slot and enchantSpellsBySlot[rowData.slot] or {}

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
            return 2, nil, string.format(L.VERR_EMPTY_LIST, row, rowData.name, iterateKey)
        end
        resolvedRows[row] = resolvedRow
    end

    if itemError then
        return 1, nil, nil
    end
    return 0, resolvedRows, nil
end

--- Validates a config. Code 1 means some items aren't in the client cache yet; the fourth value
--- then lists their IDs so the caller can request them and validate again once they arrive.
---@param ignoreItemError boolean
---@param config table
---@return LoadResult, ResolvedRow[]?, string?, table<integer,true>?
function ns.Validator.Validate(ignoreItemError, config)
    ---@type table<integer,true>
    local missingItemIds = {}
    local code, rows, err = validateConfig(ignoreItemError, config, missingItemIds)
    if code == 1 then
        return code, rows, err, missingItemIds
    end
    return code, rows, err
end
