local _, ns = ...
---@class ConsumableTrackerUtils
ns.utils = {
    ENCHANT_SLOT_MAINHAND = 16,
    ENCHANT_SLOT_OFFHAND = 17,
}

---@type string
ns.utils.NotoSans = "Interface\\AddOns\\ConsumableTracker\\NotoSans-SemiCondensedBold.ttf"
---@type string
ns.utils.SpaceMono = "Interface\\AddOns\\ConsumableTracker\\SpaceMono-Bold.ttf"

---@type Color
ns.utils.EnchantColor = { r = 15 / 255, g = 123 / 255, b = 255 / 255 }
---@type Color
ns.utils.ActiveBarColor = { r = 12 / 255, g = 153 / 255, b = 29 / 255 }
---@type Color
ns.utils.ActiveBarWarningColor = { r = 230 / 255, g = 180 / 255, b = 11 / 255 }
---@type Color
ns.utils.NoItemColor = { r = 227 / 255, g = 7 / 255, b = 51 / 255 }

---@param r number
---@param g number
---@param b number
---@return string
function ns.utils.RgbToHex(r, g, b)
    r = math.floor(r * 255 + 0.5)
    g = math.floor(g * 255 + 0.5)
    b = math.floor(b * 255 + 0.5)
    return string.format("%02X%02X%02X", r, g, b)
end

---@class Color
---@field r number
---@field g number
---@field b number

---@param s string
---@param color Color
---@return string
function ns.utils.EncapsulateStringInColor(s, color)
    return string.format("|cff%s%s|r", ns.utils.RgbToHex(color.r, color.g, color.b), s)
end

---@param icon integer
---@param size integer
---@return string
function ns.utils.EncapsulateIconString(icon, size)
    return string.format("|T%d:%d|t", icon, size)
end

---@param seconds number
---@return string
function ns.utils.FormatDuration(seconds)
    local ceiledSeconds = math.ceil(seconds)
    return string.format("%02d:%02d", math.floor(ceiledSeconds / 60), ceiledSeconds % 60)
end

---@param int any
---@return boolean
function ns.utils.ValidateInteger(int)
    return type(int) == "number" and int % 1 == 0
end

---@param itemId integer
---@param duration integer?
---@return ResolvedItem|nil
function ns.utils.ValidateItem(itemId, duration)
    if not ns.utils.ValidateInteger(itemId) then
        return nil
    end

    local name, _, _, _, _, _, _, _, _, icon = C_Item.GetItemInfo(itemId)
    if name then
        ---@type ResolvedItem
        local item = {
            itemID = itemId,
            name = name,
            icon = icon,
            enchantDuration = duration
        }
        return item
    end
    return nil
end

---@param spellId integer
---@return ResolvedSpell|nil
function ns.utils.ValidateSpell(spellId)
    if not ns.utils.ValidateInteger(spellId) then
        return nil
    end

    local spellInfo = C_Spell.GetSpellInfo(spellId)
    if spellInfo then
        ---@type ResolvedSpell
        local spell = {
            spellID = spellInfo.spellID,
            name = spellInfo.name,
            icon = spellInfo.iconID,
            isUseable = IsSpellKnown(spellInfo.spellID, false)
        }
        return spell
    end
    return nil
end

---@param row ResolvedRow
---@return string
function ns.utils.CreateTooltipForRow(row)
    ---@param item ResolvedItem
    ---@return string
    local function printForItem(item)
        local color = item.count > 0 and ns.utils.ActiveBarColor or ns.utils.NoItemColor
        return string.format("%s %s: %s\n",
            ns.utils.EncapsulateIconString(item.icon, 14),
            item.name,
            ns.utils.EncapsulateStringInColor(tostring(item.count), color)
        )
    end

    ---@type Color
    local white = { r = 1, g = 1, b = 1 }
    local val = ns.utils.EncapsulateStringInColor(row.name, white)
    if row.enchant == ns.utils.ENCHANT_SLOT_MAINHAND then
        val = val ..
            "\n" .. ns.utils.EncapsulateStringInColor("Main-hand Enchant", ns.utils.EnchantColor)
    elseif row.enchant == ns.utils.ENCHANT_SLOT_OFFHAND then
        val = val .. "\n" .. ns.utils.EncapsulateStringInColor("Off-hand Enchant", ns.utils.EnchantColor)
    end

    val = val .. "\n \n"
    for _, buff in ipairs(row.buffs) do
        if buff.isMultiItem then
            for _, item in ipairs(buff.item) do
                val = val .. printForItem(item)
            end
        else
            val = val .. printForItem(buff.item)
        end
    end

    return val .. "\n" .. ns.utils.EncapsulateStringInColor("Total: " .. row.totalItemCount, white)
end

---@param enchantSlot 16|17
---@param name string
---@return string
function AddEnchantPrefix(enchantSlot, name)
    local prefix
    if enchantSlot == ns.utils.ENCHANT_SLOT_MAINHAND then
        prefix = ns.utils.EncapsulateStringInColor("[MH]", ns.utils.EnchantColor)
    else
        prefix = ns.utils.EncapsulateStringInColor("[OH]", ns.utils.EnchantColor)
    end
    return string.format("%s %s", prefix, name)
end

---@param tbl table
---@param indent integer?
---@return string
function ns.utils.PrettyPrintTable(tbl, indent)
    indent = indent or 0
    local pad = indent <= 2 and string.rep("  ", indent) or ""
    local str = (indent > 2 and "{ " or "{\n")

    local function formatKey(k)
        if type(k) == "string" and k:match("^[_%a][_%w]*$") then
            return k
        else
            return "[" .. string.format("%q", k) .. "]"
        end
    end

    local function formatValue(v, i)
        if type(v) == "table" then
            return ns.utils.PrettyPrintTable(v, i)
        elseif type(v) == "string" then
            return string.format("%q", v)
        else
            return tostring(v)
        end
    end

    ---@param i integer - expected integer
    ---@param k integer - actual integer/key
    ---@param v any - value to print
    ---@param maxKeys integer - maximum number of keys in dict
    ---@param ind integer - indenation
    local function printKeyValue(i, k, v, maxKeys, ind)
        str = str .. pad .. (ind <= 2 and "  " or "")
        if k == i then
            str = str .. formatValue(v, ind + 1)
        else
            str = str .. formatKey(k) .. " = " .. formatValue(v, ind + 1)
        end
        if i < maxKeys then
            str = str .. ","
        end
        str = str .. (ind > 2 and " " or "\n")
    end

    -- Plain arrays (sequences) should retain their defined order, but
    -- dictionaries should be sorted by key. This apparently is the best way
    -- to do that. We assume here that these two types are never mixed, so it's
    -- either sequence or always string keys.
    if type(next(tbl)) == "string" then
        local keys = {}
        for k in pairs(tbl) do
            table.insert(keys, k)
        end
        table.sort(keys, function(a, b)
            -- compare strings Z-A
            return tostring(a) > tostring(b)
        end)
        for i, k in ipairs(keys) do
            local v = tbl[k]
            printKeyValue(i, k, v, #keys, indent)
        end
    else
        local i = 1
        for k, v in ipairs(tbl) do
            printKeyValue(i, k, v, #tbl, indent)
            i = i + 1
        end
    end

    str = str .. pad .. "}"
    return str
end

---@param text string
---@return table?
---@return string?
function ns.utils.ParseLuaInput(text)
    local func, err = loadstring("return " .. text)
    if not func then
        return nil, "Error: " .. tostring(err)
    end

    local success, result = pcall(func)
    if not success then
        return nil, "Error: " .. tostring(result)
    end

    if type(result) ~= "table" then
        return nil, "Resulting object must be a LUA table."
    end

    return result
end
