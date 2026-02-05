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

    [8232]  = { duration = 5, id = 283, level = 30 },  -- Windfury Weapon 1
    [8235]  = { duration = 5, id = 284, level = 40 },  -- Windfury Weapon 2
    [10486] = { duration = 5, id = 525, level = 50 },  -- Windfury Weapon 3
    [16362] = { duration = 5, id = 1669, level = 60 }, -- Windfury Weapon 4

    [8024]  = { duration = 5, id = 5, level = 10 },    -- Flametongue Weapon 1
    [8027]  = { duration = 5, id = 4, level = 18 },    -- Flametongue Weapon 2
    [8030]  = { duration = 5, id = 3, level = 26 },    -- Flametongue Weapon 3
    [16339] = { duration = 5, id = 523, level = 36 },  -- Flametongue Weapon 4
    [16341] = { duration = 5, id = 1665, level = 46 }, -- Flametongue Weapon 5
    [16342] = { duration = 5, id = 1666, level = 56 }, -- Flametongue Weapon 6

    [8017]  = { duration = 5, id = 29, level = nil },  -- Rockbiter Weapon 1
    [8018]  = { duration = 5, id = 6, level = 8 },     -- Rockbiter Weapon 2
    [8019]  = { duration = 5, id = 1, level = 16 },    -- Rockbiter Weapon 3
    [10399] = { duration = 5, id = 503, level = 24 },  -- Rockbiter Weapon 4
    [16314] = { duration = 5, id = 1663, level = 34 }, -- Rockbiter Weapon 5
    [16315] = { duration = 5, id = 683, level = 44 },  -- Rockbiter Weapon 6
    [16316] = { duration = 5, id = 1664, level = 54 }, -- Rockbiter Weapon 7

    [8033]  = { duration = 5, id = 2, level = 20 },    -- Frostbrand Weapon 1
    [8038]  = { duration = 5, id = 12, level = 28 },   -- Frostbrand Weapon 2
    [10456] = { duration = 5, id = 524, level = 38 },  -- Frostbrand Weapon 3
    [16355] = { duration = 5, id = 1667, level = 48 }, -- Frostbrand Weapon 4
    [16356] = { duration = 5, id = 1668, level = 58 }, -- Frostbrand Weapon 5

}
---@type table<integer,ResolvedEnchant>
ns.mappedEnchantItems = {

    [5654]  = { duration = 30, id = 42, level = 24 },                  -- Instant Toxin

    [6947]  = { duration = 30, charges = 40, id = 323, level = 20 },   -- Instant Poison
    [6949]  = { duration = 30, charges = 55, id = 324, level = 28 },   -- Instant Poison II
    [6950]  = { duration = 30, charges = 70, id = 325, level = 36 },   -- Instant Poison III
    [8926]  = { duration = 30, charges = 85, id = 623, level = 44 },   -- Instant Poison IV
    [8927]  = { duration = 30, charges = 100, id = 624, level = 52 },  -- Instant Poison V
    [8928]  = { duration = 30, charges = 115, id = 625, level = 60 },  -- Instant Poison VI

    [2892]  = { duration = 30, charges = 60, id = 7, level = 30 },     -- Deadly Poison
    [2893]  = { duration = 30, charges = 75, id = 8, level = 38 },     -- Deadly Poison II
    [8984]  = { duration = 30, charges = 90, id = 626, level = 46 },   -- Deadly Poison III
    [8985]  = { duration = 30, charges = 105, id = 627, level = 54 },  -- Deadly Poison IV
    [20844] = { duration = 30, charges = 120, id = 2630, level = 60 }, -- Deadly Poison V

    [10918] = { duration = 30, charges = 60, id = 703, level = 32 },   -- Wound Poison
    [10920] = { duration = 30, charges = 75, id = 704, level = 40 },   -- Wound Poison II
    [10921] = { duration = 30, charges = 90, id = 705, level = 48 },   -- Wound Poison III
    [10922] = { duration = 30, charges = 105, id = 706, level = 56 },  -- Wound Poison IV

    [5237]  = { duration = 30, charges = 50, id = 35, level = 24 },    -- Mind-numbing Poison
    [6951]  = { duration = 30, charges = 75, id = 23, level = 38 },    -- Mind-numbing Poison II
    [9186]  = { duration = 30, charges = 100, id = 643, level = 52 },  -- Mind-numbing Poison III

    [3775]  = { duration = 30, id = 22, level = 20 },                  -- Crippling Poison
    [3776]  = { duration = 30, id = 603, level = 50 },                 -- Crippling Poison II

    [2862]  = { duration = 30, id = 40, level = nil },                 -- Rough Sharpening Stone
    [2863]  = { duration = 30, id = 13, level = 5 },                   -- Coarse Sharpening Stone
    [2871]  = { duration = 30, id = 14, level = 15 },                  -- Heavy Sharpening Stone
    [7964]  = { duration = 30, id = 483, level = 25 },                 -- Solid Sharpening Stone
    [12404] = { duration = 30, id = 1643, level = 35 },                -- Dense Sharpening Stone
    [18262] = { duration = 30, id = 2506, level = 50 },                -- Elemental Sharpening Stone
    [23122] = { duration = 60, id = 2684, level = 50 },                -- Consecrated Sharpening Stone

    [3239]  = { duration = 30, id = 19, level = nil },                 -- Rough Weightstone
    [3240]  = { duration = 30, id = 20, level = 5 },                   -- Coarse Weightstone
    [3241]  = { duration = 30, id = 21, level = 15 },                  -- Heavy Weightstone
    [7965]  = { duration = 30, id = 484, level = 25 },                 -- Solid Weightstone
    [12643] = { duration = 30, id = 1703, level = 35 },                -- Dense Weightstone

    [20744] = { duration = 30, id = 2623, level = 5 },                 -- Minor Wizard Oil
    [20746] = { duration = 30, id = 2626, level = 30 },                -- Lesser Wizard Oil
    [20750] = { duration = 30, id = 2627, level = 40 },                -- Wizard Oil
    [20749] = { duration = 30, id = 2628, level = 45 },                -- Brilliant Wizard Oil
    [23123] = { duration = 60, id = 2685, level = 50 },                -- Blessed Wizard Oil

    [20745] = { duration = 30, id = 2624, level = 20 },                -- Minor Mana Oil
    [20747] = { duration = 30, id = 2625, level = 40 },                -- Lesser Mana Oil
    [20748] = { duration = 30, id = 2629, level = 45 },                -- Brilliant Mana Oil

    [3829]  = { duration = 30, id = 26, level = 30 },                  -- Frost Oil
    [3824]  = { duration = 30, id = 25, level = 24 },                  -- Shadow Oil

    [6532]  = { duration = 10, id = 265, skill = 100 },                -- Bright Baubles
    [6530]  = { duration = 10, id = 264, skill = 50 },                 -- Nightcrawlers
    [6529]  = { duration = 10, id = 263, skill = nil },                -- Shiny Bauble
    [7307]  = { duration = 10, id = 265, skill = 100 },                -- Flesh Eating Worm
    [6811]  = { duration = 10, id = 264, skill = 50 },                 -- Aquadynamic Fish Lens
    [6533]  = { duration = 5, id = 266, skill = 100 },                 -- Aquadynamic Fish Attractor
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
        [226374] = { duration = 30, id = 7542, level = 54 },  -- Occult Poison I
        [234444] = { duration = 30, id = 7651, level = 60 },  -- Occult Poison II

        [217345] = { duration = 30, id = 7254, level = 60 },  -- Sebacious Poison
        [217347] = { duration = 30, id = 7256, level = 60 },  -- Atrophic Poison
        [217346] = { duration = 30, id = 7255, level = 60 },  -- Numbing Poison

        [228980] = { duration = 30, id = 7602, level = 40 },  -- Conductive Shield Coating
        [233996] = { duration = 30, id = 7650, level = 60 },  -- Enchanted Repellent
        [232611] = { duration = 30, id = 7644, level = 45 },  -- Magnificent Trollshine

        [211845] = { duration = 30, id = 7098, level = nil }, -- Blackfathom Sharpening Stone
        [238241] = { duration = 60, id = 2684, level = 50 },  -- Consecrated Sharpening Stone (SoD version)
        [237810] = { duration = 60, id = 7896, level = 50 },  -- Weighted Consecrated Sharpening Stone
        [238234] = { duration = 60, id = 2685, level = 50 },  -- Blessed Wizard Oil (SoD version)
        [211848] = { duration = 5, id = 7099, level = 25 },   -- Blackfathom Mana Oil
    }) do
        ns.mappedEnchantItems[k] = v
    end
else
    ns.isSoD = false
end
if expansionLevel >= 1 then
    for k, v in pairs({
        [22522] = { duration = 60, id = 2678, level = 58 }, -- Superior Wizard Oil (TBC)
        [22521] = { duration = 60, id = 2677, level = 52 }, -- Superior Mana Oil (TBC)

        [21927] = { duration = 60, id = 2641, level = 68 }, -- Instant Poison VII
        [22053] = { duration = 60, id = 2642, level = 62 }, -- Deadly Poison VI
        [22054] = { duration = 60, id = 2643, level = 70 }, -- Deadly Poison VII
        [22055] = { duration = 60, id = 2644, level = 64 }, -- Wound Poison V

        [23529] = { duration = 60, id = 2713, level = 60 }, -- Adamantite Sharpening Stone
        [23528] = { duration = 60, id = 2712, level = 50 }, -- Fel Sharpening Stone

        [28421] = { duration = 60, id = 2955, level = 60 }, -- Adamantite Weightstone

    }) do
        ns.mappedEnchantItems[k] = v
    end

    for k, v in pairs({
        [25505] = { duration = 30, id = 2636, level = 70 },  -- Windfury Weapon 5
        [25489] = { duration = 30, id = 2634, level = 64 },  -- Flametongue Weapon 7
        [25500] = { duration = 30, id = 2635, level = 66 },  -- Frostbrand Weapon 6
    }) do
        ns.mappedEnchantSpells[k] = v
    end
end
if expansionLevel >= 2 then
    for k, v in pairs({
        [36900] = { duration = 60, id = 3299, level = 72 }, -- Exceptional Wizard Oil (WOTLK)
        [36899] = { duration = 60, id = 3298, level = 72 }, -- Exceptional Mana Oil (WOTLK)
    }) do
        ns.mappedEnchantItems[k] = v
    end
end

local ConsumableTrackerFoods = {
    { level = nil, buff = 19705, ids = { 2680, 6888, 17197, 5004, 12224, 17198, 5472, 2888 } },
    { level = 5,   buff = 19706, ids = { 5525, 2684, 2687, 2683, 3220, 724, 5476, 5477, 3662, } },
    { level = 10,  buff = 25703, ids = { 21072, } },
    { level = 10,  buff = 19708, ids = { 1082, 5479 } },
    { level = 12,  buff = 19708, ids = { 5479 } },
    { level = 15,  buff = 19708, ids = { 5479, 5527, 12209, 3665, 3727, 3664, 3663, 1017, 3726, 5480, 3666 } },
    { level = 20,  buff = 19709, ids = { 3728, 20074 } },
    { level = 25,  buff = 19709, ids = { 4457, 3729, 12210, 12213, 12214, 13851, 6038, 12212 } },
    { level = 30,  buff = 25889, ids = { 21217 } },
    { level = 35,  buff = 18194, ids = { 13931 } },
    { level = 35,  buff = 18192, ids = { 13928 } },
    { level = 35,  buff = 19710, ids = { 16971, 12215, 17222 } },
    { level = 35,  buff = 18222, ids = { 13932 } },
    { level = 35,  buff = 18193, ids = { 13929 } },
    { level = 35,  buff = 18191, ids = { 13927 } },
    { level = 40,  buff = 19710, ids = { 12218, 18045, 12216 } },
    { level = 45,  buff = 24799, ids = { 20452 } },
    { level = 45,  buff = 22730, ids = { 18254 } },
    { level = 45,  buff = 18191, ids = { 13934 } },
    { level = 55,  buff = 25661, ids = { 21023 } },
}
