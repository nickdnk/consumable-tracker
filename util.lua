local _, ns = ...
---@class ConsumableTrackerUtils
ns.utils = {
    ENCHANT_SLOT_MAINHAND = 16,
    ENCHANT_SLOT_OFFHAND = 17,
}

ns.settingsClosedAt = 0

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
    r = math.floor(min(r, 1) * 255 + 0.5)
    g = math.floor(min(g, 1) * 255 + 0.5)
    b = math.floor(min(b, 1) * 255 + 0.5)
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

---@param seconds integer
---@return string
function ns.utils.FormatDuration(seconds)
    if seconds <= 0 then
        return "00:00"
    end
    return string.format("%02d:%02d", math.floor(seconds / 60), seconds % 60)
end

---@param int any
---@return boolean
function ns.utils.ValidateInteger(int)
    return type(int) == "number" and int % 1 == 0
end

---@param itemId integer
---@return ResolvedItem|nil
function ns.utils.ValidateItem(itemId)
    if not ns.utils.ValidateInteger(itemId) then
        return nil
    end

    local name, _, _, _, _, _, _, _, _, icon = C_Item.GetItemInfo(itemId)
    if name then
        ---@type ResolvedItem
        local item = {
            itemID = itemId,
            name = name,
            icon = icon
        }
        return item
    end
    return nil
end

--We need this to detect rune spells. The normal APIs don't work for it.
local function IsSpellKnownByName(spellName)
    for i = 1, 200 do -- Arbitrary upper limit
        ---@diagnostic disable-next-line: undefined-global
        local name = GetSpellBookItemName(i, "spell")
        if not name then
            return false
        end
        if name == spellName then
            return true
        end
    end
    return false
end

---@param spellId integer
---@return ResolvedSpell|nil
function ns.utils.ValidateSpell(spellId)
    if not ns.utils.ValidateInteger(spellId) then
        return nil
    end

    local spellInfo = C_Spell.GetSpellInfo(spellId)
    if spellInfo then
        local isKnown = IsSpellKnown(spellInfo.spellID, false)
        ---@type ResolvedSpell
        local spell = {
            spellID = spellInfo.spellID,
            name = spellInfo.name,
            icon = spellInfo.iconID,
            knownById = isKnown,
            isUseable = isKnown or (ns.isSoD and IsSpellKnownByName(spellInfo.name))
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
    if row.enchantSlot == ns.utils.ENCHANT_SLOT_MAINHAND then
        val = val ..
            "\n" .. ns.utils.EncapsulateStringInColor("Main-hand Enchant", ns.utils.EnchantColor)
    elseif row.enchantSlot == ns.utils.ENCHANT_SLOT_OFFHAND then
        val = val .. "\n" .. ns.utils.EncapsulateStringInColor("Off-hand Enchant", ns.utils.EnchantColor)
    end

    val = val .. "\n \n"
    for _, buff in ipairs(row.buffs) do
        if buff.isMultiItem then
            for _, item in ipairs(buff.item) do
                val = val .. printForItem(item)
            end
        elseif buff.item then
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
            -- always put name first
            if a == "name" then return true end
            if b == "name" then return false end
            -- compare the rest strings A-Z
            return tostring(a) < tostring(b)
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

---@param text string
function ns.utils.PrintWarningText(text)
    print(ns.utils.EncapsulateStringInColor("[Warning] ", {
        r = ns.utils.ActiveBarWarningColor.r,
        g = ns.utils.ActiveBarWarningColor.g,
        b = ns.utils.ActiveBarWarningColor.b
    }) .. text)
end

---@type table<integer,ResolvedEnchant>
ns.mappedEnchantSpells = {

    [8234]  = { duration = 5, id = 283 },  -- Windfury Weapon 1
    [8235]  = { duration = 5, id = 284 },  -- Windfury Weapon 2
    [10486] = { duration = 5, id = 525 },  -- Windfury Weapon 3
    [16362] = { duration = 5, id = 1669 }, -- Windfury Weapon 4

    [8024]  = { duration = 5, id = 5 },    -- Flametongue Weapon 1
    [8027]  = { duration = 5, id = 4 },    -- Flametongue Weapon 2
    [8030]  = { duration = 5, id = 3 },    -- Flametongue Weapon 3
    [16339] = { duration = 5, id = 523 },  -- Flametongue Weapon 4
    [16341] = { duration = 5, id = 1665 }, -- Flametongue Weapon 5
    [16342] = { duration = 5, id = 1666 }, -- Flametongue Weapon 6

    [8017]  = { duration = 5, id = 29 },   -- Rockbiter Weapon 1
    [8018]  = { duration = 5, id = 6 },    -- Rockbiter Weapon 2
    [8019]  = { duration = 5, id = 1 },    -- Rockbiter Weapon 3
    [10399] = { duration = 5, id = 503 },  -- Rockbiter Weapon 4
    [16314] = { duration = 5, id = 1663 }, -- Rockbiter Weapon 5
    [16315] = { duration = 5, id = 683 },  -- Rockbiter Weapon 6
    [16316] = { duration = 5, id = 1664 }, -- Rockbiter Weapon 7

    [8033]  = { duration = 5, id = 2 },    -- Frostbrand Weapon 1
    [8038]  = { duration = 5, id = 12 },   -- Frostbrand Weapon 2
    [10456] = { duration = 5, id = 524 },  -- Frostbrand Weapon 3
    [16355] = { duration = 5, id = 1667 }, -- Frostbrand Weapon 4
    [16356] = { duration = 5, id = 1668 }, -- Frostbrand Weapon 5

}
---@type table<integer,ResolvedEnchant>
ns.mappedEnchantItems = {

    [5654]  = { duration = 30, id = 42 },                  -- Instant Toxin

    [6947]  = { duration = 30, charges = 40, id = 323 },   -- Instant Poison
    [6949]  = { duration = 30, charges = 55, id = 324 },   -- Instant Poison II
    [6950]  = { duration = 30, charges = 70, id = 325 },   -- Instant Poison III
    [8926]  = { duration = 30, charges = 85, id = 623 },   -- Instant Poison IV
    [8927]  = { duration = 30, charges = 100, id = 624 },  -- Instant Poison V
    [8928]  = { duration = 30, charges = 115, id = 625 },  -- Instant Poison VI

    [2892]  = { duration = 30, charges = 60, id = 7 },     -- Deadly Poison
    [2893]  = { duration = 30, charges = 75, id = 8 },     -- Deadly Poison II
    [8984]  = { duration = 30, charges = 90, id = 626 },   -- Deadly Poison III
    [8985]  = { duration = 30, charges = 105, id = 627 },  -- Deadly Poison IV
    [20844] = { duration = 30, charges = 120, id = 2630 }, -- Deadly Poison V

    [10918] = { duration = 30, charges = 60, id = 703 },   -- Wound Poison
    [10920] = { duration = 30, charges = 75, id = 704 },   -- Wound Poison II
    [10921] = { duration = 30, charges = 90, id = 705 },   -- Wound Poison III
    [10922] = { duration = 30, charges = 105, id = 706 },  -- Wound Poison IV

    [5237]  = { duration = 30, charges = 50, id = 35 },    -- Mind-numbing Poison
    [6951]  = { duration = 30, charges = 75, id = 23 },    -- Mind-numbing Poison II
    [9186]  = { duration = 30, charges = 100, id = 643 },  -- Mind-numbing Poison III

    [3775]  = { duration = 30, id = 22 },                  -- Crippling Poison
    [3776]  = { duration = 30, id = 603 },                 -- Crippling Poison II

    [2862]  = { duration = 30, id = 40 },                  -- Rough Sharpening Stone
    [2863]  = { duration = 30, id = 13 },                  -- Coarse Sharpening Stone
    [2871]  = { duration = 30, id = 14 },                  -- Heavy Sharpening Stone
    [7964]  = { duration = 30, id = 483 },                 -- Solid Sharpening Stone
    [12404] = { duration = 30, id = 1643 },                -- Dense Sharpening Stone
    [18262] = { duration = 30, id = 2506 },                -- Elemental Sharpening Stone
    [23122] = { duration = 60, id = 2684 },                -- Consecrated Sharpening Stone

    [3239]  = { duration = 30, id = 19 },                  -- Rough Weightstone
    [3240]  = { duration = 30, id = 20 },                  -- Coarse Weightstone
    [3241]  = { duration = 30, id = 21 },                  -- Heavy Weightstone
    [7965]  = { duration = 30, id = 484 },                 -- Solid Weightstone
    [12643] = { duration = 30, id = 1703 },                -- Dense Weightstone

    [20744] = { duration = 30, id = 2623 },                -- Minor Wizard Oil
    [20746] = { duration = 30, id = 2626 },                -- Lesser Wizard Oil
    [20750] = { duration = 30, id = 2627 },                -- Wizard Oil
    [20749] = { duration = 30, id = 2628 },                -- Brilliant Wizard Oil
    [23123] = { duration = 60, id = 2685 },                -- Blessed Wizard Oil

    [20745] = { duration = 30, id = 2624 },                -- Minor Mana Oil
    [20747] = { duration = 30, id = 2625 },                -- Lesser Mana Oil
    [20748] = { duration = 30, id = 2629 },                -- Brilliant Mana Oil

    [3829]  = { duration = 30, id = 26 },                  -- Frost Oil
    [3824]  = { duration = 30, id = 25 },                  -- Shadow Oil

    [6532]  = { duration = 10, id = 265 },                 -- Bright Baubles
    [6530]  = { duration = 10, id = 264 },                 -- Nightcrawlers
    [6529]  = { duration = 10, id = 263 },                 -- Shiny Bauble
    [7307]  = { duration = 10, id = 265 },                 -- Flesh Eating Worm
    [6811]  = { duration = 10, id = 264 },                 -- Aquadynamic Fish Lens
    [6533]  = { duration = 5, id = 266 },                  -- Aquadynamic Fish Attractor
}

local expansionLevel = GetExpansionLevel()
-- Only SoD has engraving
---@diagnostic disable-next-line: undefined-global
if expansionLevel == 0 and (C_Engraving and C_Engraving.IsEngravingEnabled()) then
    ns.isSoD = true
    -- These have a new item ID in SoD.
    ns.mappedEnchantItems[23122] = nil -- Consecrated Sharpening Stone
    ns.mappedEnchantItems[23123] = nil -- Blessed Wizard Oil

    for k, v in pairs({
        [226374] = { duration = 30, id = 7542 }, -- Occult Poison I
        [234444] = { duration = 30, id = 7651 }, -- Occult Poison II

        [217345] = { duration = 30, id = 7254 }, -- Sebacious Poison
        [217347] = { duration = 30, id = 7256 }, -- Atrophic Poison
        [217346] = { duration = 30, id = 7255 }, -- Numbing Poison

        [228980] = { duration = 30, id = 7602 }, -- Conductive Shield Coating
        [233996] = { duration = 30, id = 7650 }, -- Enchanted Repellent
        [232611] = { duration = 30, id = 7644 }, -- Magnificent Trollshine

        [211845] = { duration = 30, id = 7098 }, -- Blackfathom Sharpening Stone
        [238241] = { duration = 60, id = 2684 }, -- Consecrated Sharpening Stone (SoD version)
        [237810] = { duration = 60, id = 7896 }, -- Weighted Consecrated Sharpening Stone
        [238234] = { duration = 60, id = 2685 }, -- Blessed Wizard Oil (SoD version)
        [211848] = { duration = 5, id = 7099 },  -- Blackfathom Mana Oil
    }) do
        ns.mappedEnchantItems[k] = v
    end
else
    ns.isSoD = false
end
if expansionLevel >= 1 then
    for k, v in pairs({
        [22522] = { duration = 60, id = 2678 }, -- Superior Wizard Oil (TBC)
        [22521] = { duration = 60, id = 2677 }, -- Superior Mana Oil (TBC)
    }) do
        ns.mappedEnchantItems[k] = v
    end
end
if expansionLevel >= 2 then
    for k, v in pairs({
        [36900] = { duration = 60, id = 3299 }, -- Exceptional Wizard Oil (WOTLK)
        [36899] = { duration = 60, id = 3298 }, -- Exceptional Mana Oil (WOTLK)
    }) do
        ns.mappedEnchantItems[k] = v
    end
end
