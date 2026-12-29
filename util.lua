local _, ns = ...

-- Localization table (identifier -> localized string). Locale files register strings before
-- this file loads; missing keys fall back to the key / English default.
ns.L = LibStub("AceLocale-3.0"):GetLocale("ConsumableTracker")

-- WoW Forever runs the Mainline API (WOW_PROJECT_CAMELOT, 18) while reporting expansion level 0,
-- so content tables follow the vanilla path and API calls go through ns.api. Classic Era and TBC
-- keep the legacy globals.
ns.isForever = WOW_PROJECT_ID ~= nil and WOW_PROJECT_ID == (WOW_PROJECT_CAMELOT or 18)

---@class ConsumableTrackerApi
ns.api = {}

-- Mainline clients mark some values (aura fields, cooldowns) as secret while combat restrictions
-- are active; comparing, indexing with or doing arithmetic on one throws.
---@param value any
---@return boolean
function ns.api.IsSecret(value)
    return issecretvalue ~= nil and issecretvalue(value) == true
end

-- True while addon restrictions hide the player's auras.
---@return boolean
function ns.api.AurasHidden()
    return ns.isForever and C_Secrets.ShouldAurasBeSecret() == true
end

-- Look up one of the player's auras. On Forever the C_UnitAuras getters throw, rather than return
-- secret fields, when restrictions deny access to the aura.
---@param getter fun(unit:string, id:integer):AuraData?
---@param id integer index or aura instance ID, depending on the getter
---@return AuraData? auraData nil when there is no such aura or access was denied
---@return boolean denied
function ns.api.GetPlayerAura(getter, id)
    local ok, auraData = pcall(getter, "player", id)
    if not ok then
        return nil, true
    end
    return auraData, false
end

---@param spell integer
---@return string? name, string? rank, string|integer|nil icon, integer? castTime, integer? minRange, integer? maxRange, integer? spellID
function ns.api.GetSpellInfo(spell)
    if not ns.isForever then
        return GetSpellInfo(spell)
    end
    local info = C_Spell.GetSpellInfo(spell)
    if not info then
        return nil
    end
    return info.name, nil, info.iconID, info.castTime, info.minRange, info.maxRange, info.spellID
end

---@param spell integer
---@return string?
function ns.api.GetSpellSubtext(spell)
    if not ns.isForever then
        return GetSpellSubtext(spell)
    end
    return C_Spell.GetSpellSubtext(spell)
end

---@param spell integer
---@return number? start, number? duration, boolean|integer|nil enabled, number? modRate
function ns.api.GetSpellCooldown(spell)
    if not ns.isForever then
        return GetSpellCooldown(spell)
    end
    local info = C_Spell.GetSpellCooldown(spell)
    if not info then
        return nil
    end
    return info.startTime, info.duration, info.isEnabled, info.modRate
end

---@param spellId integer
---@param isPet boolean?
---@return boolean
function ns.api.IsSpellKnown(spellId, isPet)
    if not ns.isForever then
        return IsSpellKnown(spellId, isPet)
    end
    if C_SpellBook.IsSpellKnown then
        return C_SpellBook.IsSpellKnown(spellId, isPet and Enum.SpellBookSpellBank.Pet or nil) == true
    end
    local bank = isPet and Enum.SpellBookSpellBank.Pet or Enum.SpellBookSpellBank.Player
    return C_SpellBook.IsSpellInSpellBook(spellId, bank) == true
end

---@param index integer
---@return string?
function ns.api.GetPlayerSpellBookItemName(index)
    if not ns.isForever then
        return GetSpellBookItemName(index, "spell")
    end
    return C_SpellBook.GetSpellBookItemName(index, Enum.SpellBookSpellBank.Player)
end

---@param item integer
function ns.api.GetItemInfo(item)
    if not ns.isForever then
        return GetItemInfo(item)
    end
    return C_Item.GetItemInfo(item)
end

---@param item integer
function ns.api.GetItemInfoInstant(item)
    if not ns.isForever then
        return GetItemInfoInstant(item)
    end
    return C_Item.GetItemInfoInstant(item)
end

---@param item integer
---@return string? spellName, integer? spellId
function ns.api.GetItemSpell(item)
    if not ns.isForever then
        return GetItemSpell(item)
    end
    return C_Item.GetItemSpell(item)
end

---@param itemId integer
---@return integer?
function ns.api.GetItemIcon(itemId)
    if not ns.isForever then
        return GetItemIcon(itemId)
    end
    return C_Item.GetItemIconByID(itemId)
end

---@class ActiveWeaponEnchant
---@field slot 16|17
---@field id integer
---@field timeLeft number milliseconds
---@field charges integer

--- Lists every active weapon enchant. On WoW Forever a weapon can hold an imbue (shaman imbue,
--- rogue poison, mage scroll) and a temporary enchant (oil, stone) at once; GetWeaponEnchantInfo
--- only reports the imbue there, so each slot is read through C_Item.
---@return ActiveWeaponEnchant[]
function ns.api.GetWeaponEnchants()
    ---@type ActiveWeaponEnchant[]
    local active = {}
    if not ns.isForever then
        local hasMh, mhTimeLeft, mhCharges, mhId, hasOh, ohTimeLeft, ohCharges, ohId = GetWeaponEnchantInfo()
        if hasMh then
            active[#active + 1] = { slot = 16, id = mhId, timeLeft = mhTimeLeft, charges = mhCharges }
        end
        if hasOh then
            active[#active + 1] = { slot = 17, id = ohId, timeLeft = ohTimeLeft, charges = ohCharges }
        end
        return active
    end
    for _, slot in ipairs({ 16, 17 }) do
        local weaponSlot = slot == 16 and Enum.WeaponSlot.MainHand or Enum.WeaponSlot.OffHand
        for _, enchant in ipairs(C_Item.GetWeaponEnchantInfo(weaponSlot) or {}) do
            if enchant.hasEnchant then
                active[#active + 1] = {
                    slot = slot,
                    id = enchant.enchantID,
                    timeLeft = enchant.timeLeft,
                    charges = enchant.charges,
                }
            end
        end
    end
    return active
end

---@class ConsumableTrackerUtils
---@field ENCHANT_SLOT_MAINHAND 16
---@field ENCHANT_SLOT_OFFHAND 17
---@field NotoSans string
---@field SpaceMono string
---@field EnchantColor Color
---@field ActiveBarColor Color
---@field ActiveBarWarningColor Color
---@field NoItemColor Color
---@field RgbToHex fun(r:number, g:number, b:number):string
---@field EncapsulateStringInColor fun(s:string, color:Color):string
---@field EncapsulateIconString fun(icon:integer, size:integer):string
---@field FormatDuration fun(seconds:integer):string
---@field ValidateInteger fun(int:any):boolean
---@field ValidateItem fun(itemId:integer):ResolvedItem?
---@field ValidateSpell fun(spellId:integer):ResolvedSpell?
---@field CreateTooltipForRow fun(row:ResolvedRow):string
---@field AddEnchantPrefix fun(enchantSlot:16|17, name:string):string
---@field PrettyPrintTable fun(tbl:table, indent:integer?, parentKey:any?):string
---@field ParseLuaInput fun(text:string):table?, string?
---@field PrintWarningText fun(text:string)
ns.utils = {
    ENCHANT_SLOT_MAINHAND = 16,
    ENCHANT_SLOT_OFFHAND = 17,
    NotoSans = "Interface\\AddOns\\ConsumableTracker\\Fonts\\NotoSans-SemiCondensedBold.ttf",
    SpaceMono = "Interface\\AddOns\\ConsumableTracker\\Fonts\\SpaceMono-Bold.ttf",
}

ns.settingsClosedAt = 0

-- Every accepted key on a BuffConfig row. One named constant per key — call sites use these
-- instead of string literals so renaming or adding fields is a single-source change. Iterate
-- with `pairs(ns.rowKey)` when you need every value (e.g. the validator's unknown-key check).
-- The three row-kind keys (BUFFS/ITEMS/ENCHANTS) also have the `BuffConfigKind` alias for
-- type checks.
---@alias BuffConfigKind 'buffs'|'items'|'enchants'
ns.rowKey = {
    NAME = "name",
    BUFFS = "buffs",
    ITEMS = "items",
    ENCHANTS = "enchants",
    HIDDEN = "hidden",
    CLICKABLE = "clickable",
    WARNING = "warning",
    SLOT = "slot",
    MINIMUM = "minimum",
    INGREDIENT = "ingredient",
}

-- Deterministic palette used to tint groups of items that share a buff. Both the row-edit
-- modal (group halo) and the tooltip ID line read from this — keeping them in sync visually.
ns.GROUP_PALETTE = {
    { 0.20, 0.55, 1.00 }, -- blue
    { 1.00, 0.55, 0.20 }, -- orange
    { 0.30, 0.85, 0.40 }, -- green
    { 0.90, 0.40, 0.85 }, -- magenta
    { 1.00, 0.85, 0.20 }, -- yellow
    { 0.40, 0.85, 0.85 }, -- teal
    { 1.00, 0.35, 0.35 }, -- red
    { 0.60, 0.45, 1.00 }, -- purple
    { 0.95, 0.65, 0.75 }, -- pink
    { 0.55, 0.75, 0.30 }, -- olive
    { 0.40, 0.65, 1.00 }, -- sky
    { 0.85, 0.65, 0.20 }, -- amber
    { 0.30, 0.90, 0.70 }, -- mint
    { 1.00, 0.50, 0.70 }, -- rose
    { 0.65, 0.55, 0.30 }, -- bronze
    { 0.45, 0.45, 0.95 }, -- indigo
}

---@param buffKey integer? @buff spell ID; nil yields nil (no color)
---@return {[1]:number,[2]:number,[3]:number}?  @{r,g,b} in 0..1, or nil
function ns.colorForGroup(buffKey)
    local idx = ns.Pure and ns.Pure.RowEditColorIndex and ns.Pure.RowEditColorIndex(buffKey, #ns.GROUP_PALETTE)
    return idx and ns.GROUP_PALETTE[idx + 1] or nil
end

-- Single binding command exposed by Bindings.xml. Get/Set helpers below scan the binding table,
-- clear the previous mapping, then install the new one (or just clear when called with nil).
local COLLAPSE_BINDING = "CONSUMABLETRACKER_TOGGLECOLLAPSE"

---@param newKey string?
function ns.setCollapseKeybind(newKey)
    for i = 1, GetNumBindings() do
        local cmd, _, key1 = GetBinding(i)
        if cmd == COLLAPSE_BINDING and key1 then
            SetBinding(key1, nil)
        end
    end
    if newKey and newKey ~= "" then
        SetBinding(newKey, COLLAPSE_BINDING)
    end
    SaveBindings(GetCurrentBindingSet())
end

---@return string?
function ns.getCollapseKeybind()
    for i = 1, GetNumBindings() do
        local cmd, _, key1 = GetBinding(i)
        if cmd == COLLAPSE_BINDING then
            return key1
        end
    end
end

-- Lazy + cached ElvUI Skins module resolution. Fetches `E:GetModule("Skins")` once when first
-- needed; subsequent calls return the cached handle (or nil if ElvUI isn't loaded).
local cachedSkins
local skinsResolved = false
---@return any? @the ElvUI `Skins` module handle, or nil when ElvUI isn't loaded
local function resolveSkins()
    if skinsResolved then
        return cachedSkins
    end
    skinsResolved = true
    local ok, E = pcall(function()
        return _G.ElvUI and unpack(_G.ElvUI)
    end)
    if ok and E and E.GetModule then
        local ok2, mod = pcall(E.GetModule, E, "Skins")
        if ok2 then
            cachedSkins = mod
        end
    end
    return cachedSkins
end

-- Call the first available Skins handler in `methodNames` on `widget`. No-op when ElvUI isn't
-- loaded. Survives ElvUI version drift since each handler is pcall'd.
---@param widget Region
---@param methodNames string[]   @e.g. {"HandleFrame"} or {"HandleItemButton","HandleIcon"}
---@param ... any                @extra args forwarded to the handler
function ns.applySkin(widget, methodNames, ...)
    local Skins = resolveSkins()
    if not Skins then
        return
    end
    local args = { ... }
    for _, name in ipairs(methodNames) do
        local handler = Skins[name]
        if handler then
            pcall(handler, Skins, widget, unpack(args))
            return
        end
    end
end

-- Render an AceDB profile key "Name - <classID> - Realm" with the class component translated
-- back to the client's localized class name. Falls back to the raw key for non-conforming
-- profile names (e.g. AceDB's "Default").
---@param profileName string
---@return string
function ns.DisplayProfileName(profileName)
    local n, cId, r = profileName:match("^(.-) %- (%d+) %- (.+)$")
    if not n then
        return profileName
    end
    -- Class id is stored in the underlying DB key but not shown literally; we just use it to
    -- pick a class color for the character name. Realm follows uncolored to stay readable.
    local id = tonumber(cId)
    local classFile
    if id and GetClassInfo then
        _, classFile = GetClassInfo(id)
    end
    local color = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    local nameColored = color and ns.utils.EncapsulateStringInColor(n, color) or n
    return string.format("%s - %s", nameColored, r)
end

--- Wrap the current character's name in its class color. Used by the profile-list header.
---@param name string
---@return string
function ns.ColorCurrentPlayerName(name)
    local classFile
    if UnitClass then
        _, classFile = UnitClass("player")
    end
    local color = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    if not color then
        return name
    end
    return ns.utils.EncapsulateStringInColor(name, color)
end

-- Canonical Blizzard icon texture paths used by the addon. Keeps the strings in one place so
-- "the brand icon" or "the unknown-item fallback" can be changed without hunting for the
-- literal across files. Brand icon mirrors the TOC's IconTexture.
ns.icons = {
    BRAND = "Interface\\Icons\\INV_Potion_135",
    SETTINGS_BUTTON = "Interface\\Icons\\trade_engineering",
    EDIT_BUTTON = "Interface\\Icons\\INV_Misc_Note_05",
    UNKNOWN = "Interface\\Icons\\INV_Misc_QuestionMark",
}

-- Shared layout constants for native panels (options + row-edit modal). Single source so the
-- options panel and other native frames pad/space widgets identically.
---@class CTLayout
---@field PANEL_LEFT_MARGIN integer        @left inset from the panel/frame edge
---@field UIDROPDOWN_TEMPLATE_PADDING integer  @invisible chrome on UIDropDownMenuTemplate's left edge
---@field GAP_BEFORE_SECTION integer       @vertical gap before a section header
---@field GAP_BEFORE_CHECKBOX integer      @vertical gap before a checkbox (or a new field section)
---@field GAP_BEFORE_SLIDER integer        @vertical gap before a slider
---@field GAP_BEFORE_DROPDOWN integer      @vertical gap before a dropdown
---@field HELP_GAP_DEFAULT integer         @gap between a control and its muted help text
---@field HELP_GAP_SLIDER integer          @extra clearance below sliders (value text + hit box)
ns.layout = {
    WINDOW_MAX_WIDTH = 400,
    PANEL_LEFT_MARGIN = 16,
    UIDROPDOWN_TEMPLATE_PADDING = 20,
    GAP_BEFORE_SECTION = 32,
    GAP_BEFORE_CHECKBOX = 18,
    GAP_BEFORE_SLIDER = 40,
    GAP_BEFORE_DROPDOWN = 30,
    HELP_GAP_DEFAULT = 6,
    HELP_GAP_SLIDER = 16,
    -- Checkboxes sit lower in their visual box than input/dropdown widgets do, so their help
    -- text needs a tighter gap to read as "attached" rather than "below".
    HELP_GAP_CHECKBOX = 2,
}

---@type Color
ns.utils.EnchantColor = { r = 15 / 255, g = 123 / 255, b = 255 / 255 }
---@type Color
ns.utils.ActiveBarColor = { r = 12 / 255, g = 153 / 255, b = 29 / 255 }
-- Lighter green for label TEXT (stocked-up rows). The bar-fill green above is dark to fit
-- the saturated status-bar gradient; reusing it on a small font is hard to read against
-- the dark backdrop, so the label gets its own shade.
ns.utils.ActiveLabelColor = { r = 0.25, g = 1.0, b = 0.25 }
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

-- Drop-affordance border for a Frame (typically an InputBoxTemplate EditBox or the row-edit
-- icon grid). Shows a tooltip-style green edge while the user hovers the target AND the
-- cursor carries something `isValidCursor` says is OK to drop here; shows a red edge for
-- unsupported cursor contents; hides on leave plus on the drop event itself. Fully self-
-- contained — callers don't get a handle back.
--
-- `pads` lets the caller override the anchor offsets when the default InputBoxTemplate
-- chrome compensation doesn't fit (e.g. a plain backdrop frame wants flush 0/0/0).
---@param target Frame
---@param isValidCursor fun(cursorType:string?, arg1:any, arg2:any, arg3:any):boolean
---@param pads {l:number, r:number, v:number}?
function ns.utils.AttachItemDropBorder(target, isValidCursor, pads)
    local lPad, rPad, vPad
    if pads then
        lPad, rPad, vPad = pads.l, pads.r, pads.v
    else
        -- Default offsets are tuned for InputBoxTemplate. ElvUI strips InputBoxTemplate
        -- chrome and resizes the visible input tight to the EditBox region; default Bliz
        -- keeps side artwork that overhangs by ~10px.
        local elvuiLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("ElvUI"))
            or (IsAddOnLoaded and IsAddOnLoaded("ElvUI"))
            or false
        lPad = elvuiLoaded and 8 or 8
        rPad = elvuiLoaded and 8 or 3
        vPad = elvuiLoaded and 4 or 2
    end

    local border = CreateFrame("Frame", nil, target, "BackdropTemplate")
    border:SetBackdrop({
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
    })
    border:SetBackdropBorderColor(0.3, 1, 0.3, 1)
    border:Hide()
    border:SetPoint("TOPLEFT", target, "TOPLEFT", -lPad, vPad)
    border:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", rPad, -vPad)

    target:HookScript("OnEnter", function()
        local cursorType, arg1, arg2, arg3 = GetCursorInfo()
        if not cursorType then
            return
        end
        if isValidCursor(cursorType, arg1, arg2, arg3) then
            border:SetBackdropBorderColor(0.3, 1, 0.3, 1)
        else
            border:SetBackdropBorderColor(1, 0.2, 0.2, 1)
        end
        border:Show()
    end)
    target:HookScript("OnLeave", function()
        border:Hide()
    end)
    -- Drops always come through OnMouseUp (click-to-pick / click-to-place) or OnReceiveDrag
    -- (true drag-release). Either path means the cursor is about to change, so hide here
    -- and the border won't linger after the drop closure consumes the cursor.
    local function hideBorder()
        border:Hide()
    end
    target:HookScript("OnMouseUp", hideBorder)
    target:HookScript("OnReceiveDrag", hideBorder)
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
            icon = icon or 0,
        }
        return item
    end
    return nil
end

--We need this to detect rune spells. The normal APIs don't work for it.
---@param spellName string
---@return boolean
local function IsSpellKnownByName(spellName)
    for i = 1, 200 do -- Arbitrary upper limit
        local name = ns.api.GetPlayerSpellBookItemName(i)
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
        local isKnown = ns.api.IsSpellKnown(spellInfo.spellID, false)
        ---@type ResolvedSpell
        local spell = {
            spellID = spellInfo.spellID,
            name = spellInfo.name,
            icon = spellInfo.iconID,
            knownById = isKnown,
            isUseable = isKnown or (ns.isSoD and IsSpellKnownByName(spellInfo.name)),
        }
        return spell
    end
    return nil
end

---@param row ResolvedRow
---@return string
function ns.utils.CreateTooltipForRow(row)
    ---@type Color
    local white = { r = 1, g = 1, b = 1 }

    local minimum = row.minimum
    local hasMinimum = minimum and minimum > 0
    ---@param count integer
    ---@return Color
    local function colorForCount(count)
        if count == 0 then
            return ns.utils.NoItemColor
        end
        if not hasMinimum or count < minimum then
            return ns.utils.ActiveBarWarningColor
        end
        return ns.utils.ActiveLabelColor
    end
    -- Status icon for the binary cases only: red X for zero, green check when stocked.
    -- Only shown when the row defines a minimum; otherwise the tooltip is purely informational
    -- and no pass/fail judgment is meaningful.
    ---@param count integer
    ---@return string
    local function statusIcon(count)
        if not hasMinimum then
            return ""
        end
        if count == 0 then
            return "|TInterface\\RAIDFRAME\\ReadyCheck-NotReady:14|t"
        end
        if count < minimum then
            return ""
        end
        return "|TInterface\\RAIDFRAME\\ReadyCheck-Ready:14|t"
    end

    ---@param item ResolvedItem
    ---@return string
    local function printForItem(item)
        return string.format(
            "%s %s %s\n",
            ns.utils.EncapsulateIconString(item.icon, 14),
            ns.utils.EncapsulateStringInColor(item.name .. ":", white),
            ns.utils.EncapsulateStringInColor(tostring(item.count), colorForCount(item.count))
        )
    end

    local val = ns.utils.EncapsulateStringInColor(row.name, ns.utils.ActiveBarWarningColor)
    if row.enchantSlot == ns.utils.ENCHANT_SLOT_MAINHAND then
        val = val .. "\n" .. ns.utils.EncapsulateStringInColor(ns.L.ENCHANT_MH, ns.utils.EnchantColor)
    elseif row.enchantSlot == ns.utils.ENCHANT_SLOT_OFFHAND then
        val = val .. "\n" .. ns.utils.EncapsulateStringInColor(ns.L.ENCHANT_OH, ns.utils.EnchantColor)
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
    -- Buff rows backed by an `ingredient` reagent: surface the reagent's icon + name + count
    -- so the tooltip mirrors what items rows show. countItem stamps `.count` onto the
    -- ResolvedItem at scan time, so we can re-use printForItem directly.
    if row.ingredientItem then
        val = val .. printForItem(row.ingredientItem)
    end

    local total = row.totalItemCount or 0
    return val
        .. "\n"
        .. ns.utils.EncapsulateStringInColor(string.format(ns.L.TOTAL, row.totalItemCount), colorForCount(total))
        .. " "
        .. statusIcon(total)
end

---@param enchantSlot 16|17
---@param name string
---@return string
function ns.utils.AddEnchantPrefix(enchantSlot, name)
    local prefix
    if enchantSlot == ns.utils.ENCHANT_SLOT_MAINHAND then
        prefix = ns.utils.EncapsulateStringInColor("[MH]", ns.utils.EnchantColor)
    else
        prefix = ns.utils.EncapsulateStringInColor("[OH]", ns.utils.EnchantColor)
    end
    return string.format("%s %s", prefix, name)
end

---@param id integer
---@return string?
local function itemName(id)
    if type(id) ~= "number" then
        return nil
    end
    return (C_Item.GetItemInfo(id))
end

---@param id integer
---@return string?
local function spellName(id)
    if type(id) ~= "number" then
        return nil
    end
    local info = C_Spell.GetSpellInfo(id)
    return info and info.name or nil
end

---@param parentKey any
---@param v any
---@return string?
local function describeValue(parentKey, v)
    if type(v) == "table" then
        if v.item and v.spell then
            local i, s = itemName(v.item), spellName(v.spell)
            if i and s then
                return i .. " (" .. s .. ")"
            end
            return i or s
        elseif v.item then
            return itemName(v.item)
        elseif v.enchant then
            return itemName(v.enchant)
        elseif v.spell then
            return spellName(v.spell)
        end
    elseif type(v) == "number" then
        if parentKey == "items" then
            return itemName(v)
        elseif parentKey == "buffs" then
            -- bare spell ID
            return spellName(v)
        elseif parentKey == "enchants" then
            -- enchant item (oil/stone) or imbue spell ID
            return itemName(v) or spellName(v)
        end
    end
    return nil
end

---@param tbl table
---@param indent integer?
---@param parentKey any?
---@return string
function ns.utils.PrettyPrintTable(tbl, indent, parentKey)
    indent = indent or 0
    local pad = indent <= 2 and string.rep("  ", indent) or ""
    local str = (indent > 2 and "{ " or "{\n")

    ---@param k any
    ---@return string
    local function formatKey(k)
        if type(k) == "string" and k:match("^[_%a][_%w]*$") then
            return k
        else
            return "[" .. string.format("%q", k) .. "]"
        end
    end

    ---@param v any
    ---@param i integer
    ---@param pk any
    ---@return string
    local function formatValue(v, i, pk)
        if type(v) == "table" then
            return ns.utils.PrettyPrintTable(v, i, pk)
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
        local childKey
        if k == i then
            childKey = parentKey
            str = str .. formatValue(v, ind + 1, childKey)
        else
            childKey = k
            str = str .. formatKey(k) .. " = " .. formatValue(v, ind + 1, childKey)
        end
        if i < maxKeys then
            str = str .. ","
        end
        local comment = describeValue(childKey, v)
        if comment then
            str = str .. " --" .. comment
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
            if a == ns.rowKey.NAME then
                return true
            end
            if b == ns.rowKey.NAME then
                return false
            end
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
    -- Pasted text is treated as DATA, not code. We compile via loadstring then run with
    -- an empty environment so the chunk can construct tables/strings/numbers but cannot
    -- reach any global (os, _G, string, etc.) — no side effects, no infinite loops via
    -- standard libs, no addon-API calls. A malicious paste can still allocate a large
    -- table literal, but cannot escape the sandbox.
    local func, err = loadstring("return " .. text)
    if not func then
        return nil, "Error: " .. tostring(err)
    end
    setfenv(func, {})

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
    print(ns.utils.EncapsulateStringInColor(ns.L.WARN_PREFIX, {
        r = ns.utils.ActiveBarWarningColor.r,
        g = ns.utils.ActiveBarWarningColor.g,
        b = ns.utils.ActiveBarWarningColor.b,
    }) .. text)
end

ns.mappedClassSpells = {

    -- Warlock
    ["DEMON_ARMOR_5"] = 11735,
    ["DEMON_ARMOR_6"] = 27260,

    ["BLOOD_PACT_5"] = 11767,
    ["BLOOD_PACT_6"] = 27268,
    ["BURNING_WISH"] = 18789,
    ["FEL_STAMINA"] = 18790,
    ["TOUCH_OF_SHADOW_SUCCUBUS"] = 18791,
    ["TOUCH_OF_SHADOW_FELGUARD"] = 35701,
    ["FEL_ENERGY"] = 18792,
    ["SOUL_LINK"] = 19028,
    ["DEMONIC_SACRIFICE"] = 18788,
    ["MASTER_DEMONOLOGIST"] = 23825,

    -- Hunter
    ["TRUESHOT_AURA_3"] = 20906,
    ["TRUESHOT_AURA_4"] = 27066,
    ["ASPECT_HAWK_6"] = 14322,
    ["ASPECT_HAWK_7"] = 25296,
    ["ASPECT_HAWK_8"] = 27044,
    ["ASPECT_MONKEY"] = 13163,
    ["ASPECT_WILD"] = 20190,
    ["ASPECT_PACK"] = 13159,
    ["ASPECT_CHEETAH"] = 5118,

    -- Priest
    ["INNER_FIRE_6"] = 10952,
    ["INNER_FIRE_7"] = 25431,

    ["DIVINE_SPIRIT_4"] = 27841,
    ["DIVINE_SPIRIT_5"] = 25312,

    ["PRAYER_SPIRIT_1"] = 27681,
    ["PRAYER_SPIRIT_2"] = 32999,

    ["PW_FORTITUDE_6"] = 10938,
    ["PW_FORTITUDE_7"] = 25389,

    ["PRAYER_FORTITUDE_2"] = 21564,
    ["PRAYER_FORTITUDE_3"] = 25392,

    ["PRAYER_SHADOW_PROTECTION_2"] = 27683,
    ["PRAYER_SHADOW_PROTECTION_3"] = 39374,

    ["SHADOW_PROTECTION_3"] = 10958,
    ["SHADOW_PROTECTION_4"] = 25433,

    -- Paladin
    ["GREATER_SALVATION"] = 25895,
    ["SALVATION"] = 1038,

    ["AURA_SHADOW_RESISTANCE_3"] = 19896,
    ["AURA_SHADOW_RESISTANCE_4"] = 27151,

    ["AURA_RETRIBUTION_5"] = 10301,
    ["AURA_RETRIBUTION_6"] = 27150,

    ["AURA_DEVOTION_7"] = 10293,
    ["AURA_DEVOTION_8"] = 27149,

    ["AURA_FIRE_RESISTANCE_3"] = 19900,
    ["AURA_FIRE_RESISTANCE_4"] = 27153,

    ["AURA_FROST_RESISTANCE_3"] = 19898,
    ["AURA_FROST_RESISTANCE_4"] = 27152,

    ["AURA_CONCENTRATION"] = 19746,
    ["AURA_CRUSADER"] = 32223,

    -- Shaman
    ["LIGHTNING_SHIELD_9"] = 25472,
    ["LIGHTNING_SHIELD_7"] = 10432,

    -- Druid
    ["MARK_WILD_8"] = 26990,
    ["MARK_WILD_7"] = 9885,

    ["GIFT_WILD_2"] = 21850,
    ["GIFT_WILD_3"] = 26991,

    ["THORNS_7"] = 26992,
    ["THORNS_6"] = 9910,
    ["OMEN_CLARITY"] = 16864,

    -- Mage
    ["ARCANE_INTELLECT_5"] = 10157,
    ["ARCANE_INTELLECT_6"] = 27126,

    ["ARCANE_BRILLIANCE_1"] = 23028,
    ["ARCANE_BRILLIANCE_2"] = 27127,

    ["MAGE_ARMOR_3"] = 22783,
    ["MAGE_ARMOR_4"] = 27125,

    ["ICE_ARMOR_4"] = 10220,
    ["ICE_ARMOR_5"] = 27124,

    ["FROST_ARMOR_3"] = 7301,
    ["FROST_ARMOR_4"] = 31256,
}

ns.mappedItems = {

    -- ===== Battle Elixirs =====
    -- Attack Power
    ["JUJU_MIGHT"] = 12460,
    ["WINTERFALL_FIREWATER"] = 12820,
    ["ONSLAUGHT_ELIXIR"] = 28102,
    ["FEL_STRENGTH_ELIXIR"] = 31679,

    -- Strength
    ["ELIXIR_OF_GIANTS"] = 9206,
    ["JUJU_POWER"] = 12451,
    ["ELIXIR_OF_MAJOR_STRENGTH"] = 22824,
    ["ROIDS"] = 8410,
    ["ELIXIR_OF_BRUTE_FORCE"] = 13453,

    -- Haste
    ["JUJU_FLURRY"] = 12450,

    -- Agility
    ["ELIXIR_OF_THE_MONGOOSE"] = 13452,
    ["ELIXIR_OF_MAJOR_AGILITY"] = 22831,
    ["GROUND_SCORPOK_ASSAY"] = 8412,

    -- Healing
    ["ELIXIR_OF_HEALING_POWER"] = 22825,

    -- vs Demons
    ["ELIXIR_OF_DEMONSLAYING"] = 9224,

    -- Spell power
    ["ADEPTS_ELIXIR"] = 28103,
    ["GREATER_ARCANE_ELIXIR"] = 13454,
    ["ARCANE_ELIXIR"] = 9155,

    -- All stats
    ["ELIXIR_OF_MASTERY"] = 28104,
    ["BLOODBERRY_ELIXIR"] = 34537,

    -- Fire
    ["ELIXIR_OF_MAJOR_FIREPOWER"] = 22833,
    ["ELIXIR_OF_GREATER_FIREPOWER"] = 21546,

    -- Frost
    ["ELIXIR_OF_FROST_POWER"] = 17708,
    ["ELIXIR_OF_MAJOR_FROST_POWER"] = 22827,

    -- Shadow
    ["ELIXIR_OF_SHADOW_POWER"] = 9264,
    ["ELIXIR_OF_MAJOR_SHADOW_POWER"] = 22835,

    -- ===== Guardian Elixirs =====
    -- Mana regen
    ["ELIXIR_OF_DRAENIC_WISDOM"] = 32067,
    ["MAGEBLOOD_POTION"] = 20007,
    ["ELIXIR_OF_MAJOR_MAGEBLOOD"] = 22840,
    ["ELIXIR_OF_THE_SAGES"] = 13447,
    ["CEREBRAL_CORTEX_COMPOUND"] = 8423,
    ["GIZZARD_GUM"] = 8424,

    -- Health
    ["ELIXIR_OF_MAJOR_FORTITUDE"] = 32062,
    ["ELIXIR_OF_FORTITUDE"] = 3825,
    ["SPIRIT_OF_ZANZA"] = 20079,
    ["LUNG_JUICE_COCKTAIL"] = 8411,

    -- Defense
    ["ELIXIR_OF_GREATER_DEFENSE"] = 8951,
    ["ELIXIR_OF_SUPERIOR_DEFENSE"] = 13445,
    ["ELIXIR_OF_MAJOR_DEFENSE"] = 22834,
    ["EARTHEN_ELIXIR"] = 32063,
    ["ELIXIR_OF_IRONSKIN"] = 32068,

    -- HP regen
    ["MAJOR_TROLLS_BLOOD_POTION"] = 20004,
    ["MIGHTY_TROLLS_BLOOD_POTION"] = 3826,

    -- Shadow resistance
    ["GIFT_OF_ARTHAS"] = 9088,

    -- Debuff target
    ["ELIXIR_OF_EMPOWERMENT"] = 22848,

    -- Movement
    ["SWIFTNESS_OF_ZANZA"] = 20081,

    -- Spell reflect
    ["SHEEN_OF_ZANZA"] = 20080,

    -- Classic flasks
    ["FLASK_OF_SUPREME_POWER"] = 13512,
    ["FLASK_OF_THE_TITANS"] = 13510,
    ["FLASK_OF_DISTILLED_WISDOM"] = 13511,

    -- TBC flasks
    ["FLASK_OF_PURE_DEATH"] = 22866,
    ["FLASK_OF_RELENTLESS_ASSAULT"] = 22854,
    ["FLASK_OF_MIGHTY_RESTORATION"] = 22853,
    ["FLASK_OF_BLINDING_LIGHT"] = 22861,
    ["FLASK_OF_FORTIFICATION"] = 22851,

    ["SHATTRATH_FLASK_OF_PURE_DEATH"] = 35716,
    ["SHATTRATH_FLASK_OF_SUPREME_POWER"] = 32900,
    ["SHATTRATH_FLASK_OF_RELENTLESS_ASSAULT"] = 32901,
    ["SHATTRATH_FLASK_OF_MIGHTY_RESTORATION"] = 32899,
    ["SHATTRATH_FLASK_OF_BLINDING_LIGHT"] = 35717,
    ["SHATTRATH_FLASK_OF_FORTIFICATION"] = 32898,

    -- Wizard oils
    ["MINOR_WIZARD_OIL"] = 20744,
    ["WIZARD_OIL"] = 20750,
    ["BRILLIANT_WIZARD_OIL"] = 20749,
    ["LESSER_WIZARD_OIL"] = 20746,
    ["SUPERIOR_WIZARD_OIL"] = 22522,
    ["BLESSED_WIZARD_OIL"] = 23123,
    ["BLESSED_WIZARD_OIL_SOD"] = 238234,
    ["EXCEPTIONAL_WIZARD_OIL"] = 36900,

    -- Mana oils
    ["MINOR_MANA_OIL"] = 20745,
    ["BRILLIANT_MANA_OIL"] = 20748,
    ["LESSER_MANA_OIL"] = 20747,
    ["SUPERIOR_MANA_OIL"] = 22521,
    ["BLACKFATHOM_MANA_OIL"] = 211848,
    ["EXCEPTIONAL_MANA_OIL"] = 36899,

    -- Weapon oils
    ["FROST_OIL"] = 3829,
    ["SHADOW_OIL"] = 3824,

    -- Sharpening stones
    ["ADAMANTITE_SHARPENING_STONE"] = 23529,
    ["ELEMENTAL_SHARPENING_STONE"] = 18262,
    ["DENSE_SHARPENING_STONE"] = 12404,
    ["COARSE_SHARPENING_STONE"] = 2863,
    ["ROUGH_SHARPENING_STONE"] = 2862,
    ["SOLID_SHARPENING_STONE"] = 7964,
    ["HEAVY_SHARPENING_STONE"] = 2871,
    ["FEL_SHARPENING_STONE"] = 23528,
    ["CONSECRATED_SHARPENING_STONE"] = 23122,
    ["BLACKFATHOM_SHARPENING_STONE"] = 211845,
    ["CONSECRATED_SHARPENING_STONE_SOD"] = 238241,
    ["WEIGHTED_CONSECRATED_SHARPENING_STONE"] = 237810,

    -- Weightstones
    ["ADAMANTITE_WEIGHTSTONE"] = 28421,
    ["DENSE_WEIGHTSTONE"] = 12643,
    ["COARSE_WEIGHTSTONE"] = 3240,
    ["SOLID_WEIGHTSTONE"] = 7965,
    ["ROUGH_WEIGHTSTONE"] = 3239,
    ["HEAVY_WEIGHTSTONE"] = 3241,
    ["FEL_WEIGHTSTONE"] = 28420,

    -- Protection potions
    ["FROST_PROTECTION_POTION"] = 6050,
    ["FIRE_PROTECTION_POTION"] = 6049,
    ["NATURE_PROTECTION_POTION"] = 6052,
    ["SHADOW_PROTECTION_POTION"] = 6048,
    ["HOLY_PROTECTION_POTION"] = 6051,

    -- Greater protection potions
    ["GREATER_FROST_PROTECTION_POTION"] = 13456,
    ["GREATER_FIRE_PROTECTION_POTION"] = 13457,
    ["GREATER_NATURE_PROTECTION_POTION"] = 13458,
    ["GREATER_SHADOW_PROTECTION_POTION"] = 13459,
    ["GREATER_ARCANE_PROTECTION_POTION"] = 13461,
    ["GREATER_HOLY_PROTECTION_POTION"] = 13460,

    -- Major protection potions
    ["MAJOR_FROST_PROTECTION_POTION"] = 32847,
    ["MAJOR_FIRE_PROTECTION_POTION"] = 22841,
    ["MAJOR_NATURE_PROTECTION_POTION"] = 32844,
    ["MAJOR_SHADOW_PROTECTION_POTION"] = 22846,
    ["MAJOR_ARCANE_PROTECTION_POTION"] = 32840,
    ["MAJOR_HOLY_PROTECTION_POTION"] = 22847,

    -- Poisons
    ["INSTANT_TOXIN"] = 5654,
    ["INSTANT_POISON_1"] = 6947,
    ["INSTANT_POISON_2"] = 6949,
    ["INSTANT_POISON_3"] = 6950,
    ["INSTANT_POISON_4"] = 8926,
    ["INSTANT_POISON_5"] = 8927,
    ["INSTANT_POISON_6"] = 8928,
    ["INSTANT_POISON_7"] = 21927,

    ["DEADLY_POISON_1"] = 2892,
    ["DEADLY_POISON_2"] = 2893,
    ["DEADLY_POISON_3"] = 8984,
    ["DEADLY_POISON_4"] = 8985,
    ["DEADLY_POISON_5"] = 20844,
    ["DEADLY_POISON_6"] = 22053,
    ["DEADLY_POISON_7"] = 22054,

    ["WOUND_POISON_1"] = 10918,
    ["WOUND_POISON_2"] = 10920,
    ["WOUND_POISON_3"] = 10921,
    ["WOUND_POISON_4"] = 10922,
    ["WOUND_POISON_5"] = 22055,

    ["CRIPPLING_POISON"] = 3775,
    ["CRIPPLING_POISON_2"] = 3776,

    ["MIND_NUMBING_POISON"] = 5237,
    ["MIND_NUMBING_POISON_2"] = 6951,
    ["MIND_NUMBING_POISON_3"] = 9186,

    -- Sod-specific poisons
    ["OCCULT_POISON_1"] = 226374,
    ["OCCULT_POISON_2"] = 234444,
    ["SEBACIOUS_POISON"] = 217345,
    ["ATROPHIC_POISON"] = 217347,
    ["NUMBING_POISON"] = 217346,

    -- Shield coating (SOD + TBC)
    ["CONDUCTIVE_SHIELD_COATING"] = 228980,
    ["ENCHANTED_REPELLENT"] = 233996,
    ["MAGNIFICENT_TROLLSHINE"] = 232611,
    ["GREATER_WARD_OF_SHIELDING"] = 23576,
    ["LESSER_WARD_OF_SHIELDING"] = 23575,

    -- Fishing
    ["BRIGHT_BAUBLES"] = 6532,
    ["NIGHTCRAWLERS"] = 6530,
    ["SHINY_BAUBLE"] = 6529,
    ["FLESH_EATING_WORM"] = 7307,
    ["AQUADYNAMIC_FISH_LENS"] = 6811,
    ["AQUADYNAMIC_FISH_ATTRACTOR"] = 6533,
    ["SHARPENED_FISHING_HOOK"] = 34861,

    -- Beers
    ["RUMSEY_RUM"] = 17048,
    ["RUMSEY_RUM_BLACK_LABEL"] = 21151,
    ["GORDOK_GREEN_GROG"] = 18269,

    -- Foods
    ["TENDER_WOLF_STEAK"] = 18045,
    ["CLAMLETTE_SURPRISE"] = 16971,
    ["HEAVY_KODO_STEW"] = 12215,
    ["MONSTER_OMELETTE"] = 12218,
    ["SPICED_CHILI_CRAB"] = 12216,
    ["SPIDER_SAUSAGE"] = 17222,
    ["GRILLED_SQUID"] = 13928,
    ["DIRGES_CHIMERA_CHOPS"] = 21023,
    ["SMOKED_DESERT_DUMPLING"] = 20452,
    ["NIGHTFIN_SOUP"] = 13931,
    ["BLESSED_SUNFRUIT"] = 13810,
    ["BLESSED_SUNFRUIT_JUICE"] = 13813,
    ["SAGEFISH_DELIGHT"] = 21217,

    -- lowest level food
    ["SPICED_WOLF_MEAT"] = 2680,
    ["HERB_BAKED_EGG"] = 6888,
    ["GINGERBREAD_COOKIE"] = 17197,
    ["CRISPY_BAT_WING"] = 12224,
    ["EGG_NOG"] = 17198,
    ["KALDOREI_SPIDER_KABOB"] = 5472,
    ["BEER_BASTED_BOAR_RIBS"] = 2888,

    -- level 5
    ["BOILED_CLAMS"] = 5525,
    ["COYOTE_STEAK"] = 2684,
    ["DRY_PORK_RIBS"] = 2687,
    ["CRAB_CAKE"] = 2683,
    ["BLOOD_SAUSAGE"] = 3220,
    ["GORETUSK_LIVER_PIE"] = 724,
    ["FILLET_OF_FRENZY"] = 5476,
    ["STRIDER_STEW"] = 5477,
    ["CROCOLISK_STEAK"] = 3662,

    -- level 10
    ["SMOKED_SAGEFISH"] = 21072,
    ["REDRIDGE_GOULASH"] = 1082,

    -- level 12
    ["CRISPY_LIZARD_TAIL"] = 5479,

    -- level 15
    ["GOBLIN_DEVILED_CLAMS"] = 5527,
    ["LEAN_WOLF_STEAK"] = 12209,
    ["CURIOUSLY_TASTY_OMELET"] = 3665,
    ["HOT_LION_CHOPS"] = 3727,
    ["CROCOLISK_GUMBO"] = 3664,
    ["MURLOC_FIN_SOUP"] = 3663,
    ["SEASONED_WOLF_KABOB"] = 1017,
    ["BIG_BEAR_STEAK"] = 3726,
    ["LEAN_VENISON"] = 5480,
    ["GOOEY_SPIDER_CAKE"] = 3666,

    -- level 20
    ["TASTY_LION_STEAK"] = 3728,
    ["HEAVY_CROCOLISK_STEW"] = 20074,

    -- level 25
    ["BARBECUED_BUZZARD_WING"] = 4457,
    ["SOOTHING_TURTLE_BISQUE"] = 3729,
    ["ROAST_RAPTOR"] = 12210,
    ["CARRION_SURPRISE"] = 12213,
    ["MYSTERY_STEW"] = 12214,
    ["HOT_WOLF_RIBS"] = 13851,
    ["GIANT_CLAM_SCORCHO"] = 6038,
    ["JUNGLE_STEW"] = 12212,

    -- level 35
    ["POACHED_SUNSCALE_SALMON"] = 13932,
    ["HOT_SMOKED_BASS"] = 13929,
    ["COOKED_GLOSSY_MIGHTFISH"] = 13927,

    -- level 45
    ["RUNN_TUM_TUBER_SURPRISE"] = 18254,
    ["MIGHTFISH_STEAK"] = 13934,

    ["BOBBING_APPLE"] = 20516,

    -- TBC food
    ["BAT_BITES"] = 27636,
    ["BLACKENED_BASILISK"] = 27657,
    ["BLACKENED_SPOREFISH"] = 27663,
    ["BROILED_BLOODFIN"] = 33867,
    ["BUZZARD_BITES"] = 27651,
    ["CACTUS_APPLE_SURPRISE"] = 11584,
    ["CANDY_BAR"] = 7807,
    ["CHARRED_BEAR_KABOBS"] = 35563,
    ["CHOCOLATE_SQUARE"] = 7808,
    ["CLAM_BAR"] = 30155,
    ["COOKIES_JUMBO_GUMBO"] = 23756,
    ["CRUNCHY_SERPENT"] = 31673,
    ["CRUNCHY_SPIDER_SURPRISE"] = 22645,
    ["DRIED_FRUIT_RATIONS"] = 24009,
    ["DRIED_MUSHROOM_RATIONS"] = 24008,
    ["FELTAIL_DELIGHT"] = 27662,
    ["FISHERMANS_FEAST"] = 33052,
    ["GOLDEN_FISH_STICKS"] = 27666,
    ["GRILLED_MUDFISH"] = 27664,
    ["HELBOAR_BACON"] = 29292,
    ["JUICY_BEAR_BURGER"] = 35565,
    ["LOLLIPOP"] = 7806,
    ["LYNX_STEAK"] = 27635,
    ["MARSH_LICHEN"] = 24539,
    ["MOKNATHAL_SHORTRIBS"] = 31672,
    ["ORONOKS_TUBER_OF_AGILITY"] = 30358,
    ["ORONOKS_TUBER_OF_HEALING"] = 30357,
    ["ORONOKS_TUBER_OF_SPELL_POWER"] = 30361,
    ["ORONOKS_TUBER_OF_STRENGTH"] = 30359,
    ["POACHED_BLUEFISH"] = 27665,
    ["RAVAGER_DOG"] = 27655,
    ["RAVAGER_EGG_OMELET"] = 28501,
    ["ROASTED_CLEFTHOOF"] = 27658,
    ["ROASTED_KODO_MEAT"] = 5474,
    ["ROASTED_MOONGRAZE_TENDERLOIN"] = 24105,
    ["SKYGUARD_RATIONS"] = 32721,
    ["SPICY_CRAWDAD"] = 27667,
    ["SPICY_HOT_TALBUK"] = 33872,
    ["TALBUK_STEAK"] = 27660,
    ["WARP_BURGER"] = 27659,
    ["BONESTRIPPER_BUZZARD_HOTWINGS"] = 29293,
    ["CLAMLETTE_SURPRISE_2"] = 33004,
    ["DRIED_SAUSAGE"] = 34063,
    ["HONEYED_HOLIDAY_HAM"] = 34410,
    ["PICKLED_SAUSAGE"] = 33024,
    ["SAVORY_SAUSAGE"] = 33023,
    ["SPARKLING_APPLE_CIDER"] = 34412,
    ["SPICED_ONION_CHEESE"] = 34065,
    ["SPICED_WOLF_RIBS"] = 12211,
    ["SPICY_SMOKED_SAUSAGE"] = 33025,
    ["SUCCULENT_SAUSAGE"] = 34064,
    ["THE_ESSENTIAL_BREWFEST_PRETZEL"] = 33043,
    ["THE_GOLDEN_LINK"] = 33026,
    ["WINDBLOSSOM_BERRIES"] = 11950,
    ["BAD_EGG_NOG"] = 17199,
    ["WINTER_VEIL_COOKIE"] = 21254,
    -- WoW Forever food (only mapped to buffs on Forever; see ns.isForever in mappedItemBuffs).
    ["WESTFALL_STEW"] = 733,
    ["SLITHERSKIN_MACKEREL"] = 787,
    ["ROASTED_BOAR_MEAT"] = 2681,
    ["COOKED_CRAB_CLAW"] = 2682,
    ["SUCCULENT_PORK_RIBS"] = 2685,
    ["LONGJAW_MUD_SNAPPER"] = 4592,
    ["BRISTLE_WHISKER_CATFISH"] = 4593,
    ["ROCKSCALE_COD"] = 4594,
    ["RAINBOW_FIN_ALBACORE"] = 5095,
    ["CLAM_CHOWDER"] = 5526,
    ["BRILLIANT_SMALLFISH"] = 6290,
    ["LOCH_FRENZY_DELIGHT"] = 6316,
    ["SPOTTED_YELLOWTAIL"] = 6887,
    ["SMOKED_BEAR_MEAT"] = 6890,
    ["MITHRIL_HEAD_TROUT"] = 8364,
    ["SPINEFIN_HALIBUT"] = 8957,
    ["GOLDTHORN_TEA"] = 10841,
    ["FILET_OF_REDGILL"] = 13930,
    ["LOBSTER_STEW"] = 13933,
    ["BAKED_SALMON"] = 13935,
    ["UNDERMINE_CLAM_CHOWDER"] = 16766,
    ["FILET_O_FLANK"] = 238638,
    ["PEACE_TEA"] = 249865,
    ["ROYAL_TEA"] = 249866,
    ["ROOT_TEA"] = 249867,
    ["TRIAGE_TEA"] = 249868,
    ["SUNNY_TEA"] = 249869,
    ["SAGES_TEA"] = 249870,
    ["VENOMOUS_SMOOTHIE"] = 249871,
    ["SLIMY_SMOOTHIE"] = 249872,
    ["MRRGGL_SMRRTHLE"] = 249873,
    ["CALCIFIED_SMOOTHIE"] = 249874,
    ["SPICY_SMOOTHIE"] = 249875,
    ["WICKED_SMOOTHIE"] = 249876,
    ["SAVORY_STAG_SLIDERS"] = 250065,
    ["SOARING_PAMPLONA"] = 250066,
    ["BAT_HACHEE"] = 250067,
    ["SAVORY_TURTLE_STEW"] = 250068,
    ["FLANK_AU_POIVRE"] = 250069,
    ["BEAR_BRUSCITTI"] = 250070,
    ["STEAMING_STAG_STEAK"] = 250071,
    ["SWIFTSTRIKE_STEAK"] = 250072,
    ["RAGING_RAPTOR_RIBS"] = 250073,
    ["BEAR_BRISKET"] = 250074,
    ["PREHISTORIC_PULLED_RAPTOR"] = 250075,
    ["RAPTOR_ROULADEN"] = 250076,
    ["TWICE_SPICED_RAPTOR_SLICE"] = 250077,
    ["GIANT_SCRAMBLED_EGGS"] = 250078,
    ["TASTY_RAPTOR_BITES"] = 250079,
    ["BREAKFAST_OMELETTE"] = 250080,
    ["CLAM_LINGUINE"] = 250081,
    ["SKYWALL_SOUFFLE"] = 263509,
    ["PINCER_BITES"] = 263512,
    ["SWEETPAW_JAM"] = 267341,
    ["EXPIRING_CRAB_CAKE"] = 268912,
    ["EXPIRING_CROCOLISK_STEAK"] = 268913,
    ["BRINY_SEAFOOD_STEW"] = 274971,
    ["PLAIN_OL_PALETUSK"] = 274976,
    ["PLATED_ARMORFISH"] = 286152,
    ["TENDER_WOLF_STEAK_FOREVER"] = 287973,
    -- WoW Forever consumables
    ["ELEMENTAL_SHARPENING_STONE_FOREVER"] = 287980,
    ["ROUGH_SHARPENING_STONE_FOREVER"] = 287978,
    ["LESSER_WIZARD_OIL_FOREVER"] = 287979,
    ["ELIXIR_OF_FIRE_POWER"] = 6373,
    ["ELIXIR_OF_THE_GRIZZLY"] = 250351,
    ["ELIXIR_OF_FEROCITY"] = 250350,
    ["ELIXIR_OF_CUNNING"] = 250328,
    ["ELIXIR_OF_THE_OWL"] = 250337,
    ["GREATER_MAGEBLOOD_ELIXIR"] = 250341,
    ["GREATER_CLERICS_ELIXIR"] = 250333,
    ["ELIXIR_OF_FORTITUDE_FOREVER"] = 250334,
    ["ELIXIR_OF_GREATER_FORTITUDE"] = 250335,
    ["ELIXIR_OF_THE_PHALANX"] = 250329,
    -- WoW Forever mage scrolls that imbue a weapon
    ["SCROLL_OF_IMBUE_LESSER_FLAME"] = 274947,
    ["SCROLL_OF_IMBUE_CHILLKNIFE"] = 275067,
    ["SCROLL_OF_IMBUE_FROST"] = 277485,
    ["SCROLL_OF_IMBUE_STRIKING"] = 277486,
    ["SCROLL_OF_IMBUE_BALEFLAME"] = 277487,
    ["SCROLL_OF_IMBUE_ICEKNIFE"] = 277488,
    ["SCROLL_OF_IMBUE_SPARK"] = 277489,
    ["SCROLL_OF_IMBUE_ACCURACY"] = 277494,
    ["SCROLL_OF_IMBUE_QUICKENING"] = 277495,
    ["SCROLL_OF_IMBUE_BALEFROST"] = 277496,
    ["SCROLL_OF_IMBUE_FLAME"] = 277497,
    ["SCROLL_OF_IMBUE_MANABLADE"] = 277498,
    ["SCROLL_OF_IMBUE_GREATER_FLAME"] = 277500,
    ["SCROLL_OF_IMBUE_GREATER_FROST"] = 277501,
    ["SCROLL_OF_IMBUE_PRECISION"] = 277502,
    ["SCROLL_OF_IMBUE_SPELLBREAK"] = 277503,
    -- WoW Forever mage scrolls that summon a familiar and buff Intellect
    ["SCROLL_OF_RAT_FAMILIAR"] = 275069,
    ["SCROLL_OF_FROG_FAMILIAR"] = 277483,
    ["SCROLL_OF_CAT_FAMILIAR"] = 277493,
    -- Warlock stones. On WoW Forever their Use imbues the weapon.
    ["LESSER_FIRESTONE"] = 1254,
    ["FIRESTONE"] = 13699,
    ["GREATER_FIRESTONE"] = 13700,
    ["MAJOR_FIRESTONE"] = 13701,
    ["SPELLSTONE"] = 5522,
    ["GREATER_SPELLSTONE"] = 13602,
    ["MAJOR_SPELLSTONE"] = 13603,
}

-- Weapon imbue *spell* IDs (shaman). Kept separate from ns.mappedItems because
-- mappedEnchantItems is keyed by item ID and mappedEnchantSpells by spell ID;
-- the validator distinguishes them on the same input value, so the keysets must
-- not overlap.
ns.mappedImbues = {
    ["ROCKBITER_WEAPON_1"] = 8017,
    ["ROCKBITER_WEAPON_2"] = 8018,
    ["ROCKBITER_WEAPON_3"] = 8019,
    ["ROCKBITER_WEAPON_4"] = 10399,
    ["ROCKBITER_WEAPON_5"] = 16314,
    ["ROCKBITER_WEAPON_6"] = 16315,
    ["ROCKBITER_WEAPON_7"] = 16316,

    ["WINDFURY_WEAPON_1"] = 8232,
    ["WINDFURY_WEAPON_2"] = 8235,
    ["WINDFURY_WEAPON_3"] = 10486,
    ["WINDFURY_WEAPON_4"] = 16362,
    ["WINDFURY_WEAPON_5"] = 25505,

    ["FLAMETONGUE_WEAPON_1"] = 8024,
    ["FLAMETONGUE_WEAPON_2"] = 8027,
    ["FLAMETONGUE_WEAPON_3"] = 8030,
    ["FLAMETONGUE_WEAPON_4"] = 16339,
    ["FLAMETONGUE_WEAPON_5"] = 16341,
    ["FLAMETONGUE_WEAPON_6"] = 16342,
    ["FLAMETONGUE_WEAPON_7"] = 25489,

    ["FROSTBRAND_WEAPON_1"] = 8033,
    ["FROSTBRAND_WEAPON_2"] = 8038,
    ["FROSTBRAND_WEAPON_3"] = 10456,
    ["FROSTBRAND_WEAPON_4"] = 16355,
    ["FROSTBRAND_WEAPON_5"] = 16356,
    ["FROSTBRAND_WEAPON_6"] = 25500,
}

---@type table<integer,ResolvedEnchant>
ns.mappedEnchantSpells = {

    [ns.mappedImbues.WINDFURY_WEAPON_1] = { duration = 5, id = 283, level = 30 },
    [ns.mappedImbues.WINDFURY_WEAPON_2] = { duration = 5, id = 284, level = 40 },
    [ns.mappedImbues.WINDFURY_WEAPON_3] = { duration = 5, id = 525, level = 50 },
    [ns.mappedImbues.WINDFURY_WEAPON_4] = { duration = 5, id = 1669, level = 60 },

    [ns.mappedImbues.FLAMETONGUE_WEAPON_1] = { duration = 5, id = 5, level = 10 },
    [ns.mappedImbues.FLAMETONGUE_WEAPON_2] = { duration = 5, id = 4, level = 18 },
    [ns.mappedImbues.FLAMETONGUE_WEAPON_3] = { duration = 5, id = 3, level = 26 },
    [ns.mappedImbues.FLAMETONGUE_WEAPON_4] = { duration = 5, id = 523, level = 36 },
    [ns.mappedImbues.FLAMETONGUE_WEAPON_5] = { duration = 5, id = 1665, level = 46 },
    [ns.mappedImbues.FLAMETONGUE_WEAPON_6] = { duration = 5, id = 1666, level = 56 },

    [ns.mappedImbues.ROCKBITER_WEAPON_1] = { duration = 5, id = 29, level = nil },
    [ns.mappedImbues.ROCKBITER_WEAPON_2] = { duration = 5, id = 6, level = 8 },
    [ns.mappedImbues.ROCKBITER_WEAPON_3] = { duration = 5, id = 1, level = 16 },
    [ns.mappedImbues.ROCKBITER_WEAPON_4] = { duration = 5, id = 503, level = 24 },
    [ns.mappedImbues.ROCKBITER_WEAPON_5] = { duration = 5, id = 1663, level = 34 },
    [ns.mappedImbues.ROCKBITER_WEAPON_6] = { duration = 5, id = 683, level = 44 },
    [ns.mappedImbues.ROCKBITER_WEAPON_7] = { duration = 5, id = 1664, level = 54 },

    [ns.mappedImbues.FROSTBRAND_WEAPON_1] = { duration = 5, id = 2, level = 20 },
    [ns.mappedImbues.FROSTBRAND_WEAPON_2] = { duration = 5, id = 12, level = 28 },
    [ns.mappedImbues.FROSTBRAND_WEAPON_3] = { duration = 5, id = 524, level = 38 },
    [ns.mappedImbues.FROSTBRAND_WEAPON_4] = { duration = 5, id = 1667, level = 48 },
    [ns.mappedImbues.FROSTBRAND_WEAPON_5] = { duration = 5, id = 1668, level = 58 },
}
---@type table<integer,ResolvedEnchant>
ns.mappedEnchantItems = {

    [ns.mappedItems.INSTANT_TOXIN] = { duration = 30, id = 42, level = 24 },

    [ns.mappedItems.INSTANT_POISON_1] = { duration = 30, charges = 40, id = 323, level = 20 },
    [ns.mappedItems.INSTANT_POISON_2] = { duration = 30, charges = 55, id = 324, level = 28 },
    [ns.mappedItems.INSTANT_POISON_3] = { duration = 30, charges = 70, id = 325, level = 36 },
    [ns.mappedItems.INSTANT_POISON_4] = { duration = 30, charges = 85, id = 623, level = 44 },
    [ns.mappedItems.INSTANT_POISON_5] = { duration = 30, charges = 100, id = 624, level = 52 },
    [ns.mappedItems.INSTANT_POISON_6] = { duration = 30, charges = 115, id = 625, level = 60 },

    [ns.mappedItems.DEADLY_POISON_1] = { duration = 30, charges = 60, id = 7, level = 30 },
    [ns.mappedItems.DEADLY_POISON_2] = { duration = 30, charges = 75, id = 8, level = 38 },
    [ns.mappedItems.DEADLY_POISON_3] = { duration = 30, charges = 90, id = 626, level = 46 },
    [ns.mappedItems.DEADLY_POISON_4] = { duration = 30, charges = 105, id = 627, level = 54 },
    [ns.mappedItems.DEADLY_POISON_5] = { duration = 30, charges = 120, id = 2630, level = 60 },

    [ns.mappedItems.WOUND_POISON_1] = { duration = 30, charges = 60, id = 703, level = 32 },
    [ns.mappedItems.WOUND_POISON_2] = { duration = 30, charges = 75, id = 704, level = 40 },
    [ns.mappedItems.WOUND_POISON_3] = { duration = 30, charges = 90, id = 705, level = 48 },
    [ns.mappedItems.WOUND_POISON_4] = { duration = 30, charges = 105, id = 706, level = 56 },

    [ns.mappedItems.MIND_NUMBING_POISON] = { duration = 30, charges = 50, id = 35, level = 24 },
    [ns.mappedItems.MIND_NUMBING_POISON_2] = { duration = 30, charges = 75, id = 23, level = 38 },
    [ns.mappedItems.MIND_NUMBING_POISON_3] = { duration = 30, charges = 100, id = 643, level = 52 },

    [ns.mappedItems.CRIPPLING_POISON] = { duration = 30, id = 22, level = 20 },
    [ns.mappedItems.CRIPPLING_POISON_2] = { duration = 30, id = 603, level = 50 },

    [ns.mappedItems.ROUGH_SHARPENING_STONE] = { duration = 30, id = 40, level = nil },
    [ns.mappedItems.COARSE_SHARPENING_STONE] = { duration = 30, id = 13, level = 5 },
    [ns.mappedItems.HEAVY_SHARPENING_STONE] = { duration = 30, id = 14, level = 15 },
    [ns.mappedItems.SOLID_SHARPENING_STONE] = { duration = 30, id = 483, level = 25 },
    [ns.mappedItems.DENSE_SHARPENING_STONE] = { duration = 30, id = 1643, level = 35 },
    [ns.mappedItems.ELEMENTAL_SHARPENING_STONE] = { duration = 30, id = 2506, level = 50 },
    [ns.mappedItems.CONSECRATED_SHARPENING_STONE] = { duration = 60, id = 2684, level = 50 },

    [ns.mappedItems.ROUGH_WEIGHTSTONE] = { duration = 30, id = 19, level = nil },
    [ns.mappedItems.COARSE_WEIGHTSTONE] = { duration = 30, id = 20, level = 5 },
    [ns.mappedItems.HEAVY_WEIGHTSTONE] = { duration = 30, id = 21, level = 15 },
    [ns.mappedItems.SOLID_WEIGHTSTONE] = { duration = 30, id = 484, level = 25 },
    [ns.mappedItems.DENSE_WEIGHTSTONE] = { duration = 30, id = 1703, level = 35 },

    [ns.mappedItems.MINOR_WIZARD_OIL] = { duration = 30, id = 2623, level = 5 },
    [ns.mappedItems.LESSER_WIZARD_OIL] = { duration = 30, id = 2626, level = 30 },
    [ns.mappedItems.WIZARD_OIL] = { duration = 30, id = 2627, level = 40 },
    [ns.mappedItems.BRILLIANT_WIZARD_OIL] = { duration = 30, id = 2628, level = 45 },
    [ns.mappedItems.BLESSED_WIZARD_OIL] = { duration = 60, id = 2685, level = 50 },

    [ns.mappedItems.MINOR_MANA_OIL] = { duration = 30, id = 2624, level = 20 },
    [ns.mappedItems.LESSER_MANA_OIL] = { duration = 30, id = 2625, level = 40 },
    [ns.mappedItems.BRILLIANT_MANA_OIL] = { duration = 30, id = 2629, level = 45 },

    [ns.mappedItems.FROST_OIL] = { duration = 30, id = 26, level = 30 },
    [ns.mappedItems.SHADOW_OIL] = { duration = 30, id = 25, level = 24 },

    [ns.mappedItems.BRIGHT_BAUBLES] = { duration = 10, id = 265, skill = 100 },
    [ns.mappedItems.NIGHTCRAWLERS] = { duration = 10, id = 264, skill = 50 },
    [ns.mappedItems.SHINY_BAUBLE] = { duration = 10, id = 263, skill = nil },
    [ns.mappedItems.FLESH_EATING_WORM] = { duration = 10, id = 265, skill = 100 },
    [ns.mappedItems.AQUADYNAMIC_FISH_LENS] = { duration = 10, id = 264, skill = 50 },
    [ns.mappedItems.AQUADYNAMIC_FISH_ATTRACTOR] = { duration = 5, id = 266, skill = 100 },
}

local expansionLevel = GetExpansionLevel()
-- Only SoD has engraving
if expansionLevel == 0 and (C_Engraving and C_Engraving.IsEngravingEnabled()) then
    ns.isSoD = true
    -- These have a new item ID in SoD.
    ns.mappedEnchantItems[ns.mappedItems.CONSECRATED_SHARPENING_STONE] = nil
    ns.mappedEnchantItems[ns.mappedItems.BLESSED_WIZARD_OIL] = nil

    for k, v in pairs({
        [ns.mappedItems.OCCULT_POISON_1] = { duration = 30, id = 7542, level = 54 },
        [ns.mappedItems.OCCULT_POISON_2] = { duration = 30, id = 7651, level = 60 },

        [ns.mappedItems.SEBACIOUS_POISON] = { duration = 30, id = 7254, level = 60 },
        [ns.mappedItems.ATROPHIC_POISON] = { duration = 30, id = 7256, level = 60 },
        [ns.mappedItems.NUMBING_POISON] = { duration = 30, id = 7255, level = 60 },

        [ns.mappedItems.CONDUCTIVE_SHIELD_COATING] = { duration = 30, id = 7602, level = 40 },
        [ns.mappedItems.ENCHANTED_REPELLENT] = { duration = 30, id = 7650, level = 60 },
        [ns.mappedItems.MAGNIFICENT_TROLLSHINE] = { duration = 30, id = 7644, level = 45 },

        [ns.mappedItems.BLACKFATHOM_SHARPENING_STONE] = { duration = 30, id = 7098, level = nil },
        [ns.mappedItems.CONSECRATED_SHARPENING_STONE_SOD] = { duration = 60, id = 2684, level = 50 },
        [ns.mappedItems.WEIGHTED_CONSECRATED_SHARPENING_STONE] = { duration = 60, id = 7896, level = 50 },
        [ns.mappedItems.BLESSED_WIZARD_OIL_SOD] = { duration = 60, id = 2685, level = 50 },
        [ns.mappedItems.BLACKFATHOM_MANA_OIL] = { duration = 5, id = 7099, level = 25 },
    }) do
        ns.mappedEnchantItems[k] = v
    end
else
    ns.isSoD = false
end
if expansionLevel >= 1 then
    -- duration changed for all these
    ns.mappedEnchantItems[ns.mappedItems.ROUGH_SHARPENING_STONE].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.COARSE_SHARPENING_STONE].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.HEAVY_SHARPENING_STONE].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.SOLID_SHARPENING_STONE].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.DENSE_SHARPENING_STONE].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.ELEMENTAL_SHARPENING_STONE].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.CONSECRATED_SHARPENING_STONE].duration = 60

    ns.mappedEnchantItems[ns.mappedItems.ROUGH_WEIGHTSTONE].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.COARSE_WEIGHTSTONE].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.HEAVY_WEIGHTSTONE].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.SOLID_WEIGHTSTONE].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.DENSE_WEIGHTSTONE].duration = 60

    ns.mappedEnchantItems[ns.mappedItems.MINOR_WIZARD_OIL].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.LESSER_WIZARD_OIL].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.WIZARD_OIL].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.BRILLIANT_WIZARD_OIL].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.BLESSED_WIZARD_OIL].duration = 60

    ns.mappedEnchantItems[ns.mappedItems.MINOR_MANA_OIL].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.LESSER_MANA_OIL].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.BRILLIANT_MANA_OIL].duration = 60

    ns.mappedEnchantItems[ns.mappedItems.INSTANT_POISON_1].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.INSTANT_POISON_2].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.INSTANT_POISON_3].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.INSTANT_POISON_4].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.INSTANT_POISON_5].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.INSTANT_POISON_6].duration = 60

    ns.mappedEnchantItems[ns.mappedItems.DEADLY_POISON_1].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.DEADLY_POISON_2].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.DEADLY_POISON_3].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.DEADLY_POISON_4].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.DEADLY_POISON_5].duration = 60

    ns.mappedEnchantItems[ns.mappedItems.WOUND_POISON_1].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.WOUND_POISON_2].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.WOUND_POISON_3].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.WOUND_POISON_4].duration = 60

    ns.mappedEnchantItems[ns.mappedItems.CRIPPLING_POISON].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.CRIPPLING_POISON_2].duration = 60

    ns.mappedEnchantItems[ns.mappedItems.MIND_NUMBING_POISON].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.MIND_NUMBING_POISON_2].duration = 60
    ns.mappedEnchantItems[ns.mappedItems.MIND_NUMBING_POISON_3].duration = 60

    -- Poisons have no charges, shaman imbues last 30 minutes and the fish attractor 10.
    for _, enchant in pairs(ns.mappedEnchantItems) do
        enchant.charges = nil
    end
    for _, imbue in pairs(ns.mappedEnchantSpells) do
        imbue.duration = 30
    end
    ns.mappedEnchantItems[ns.mappedItems.AQUADYNAMIC_FISH_ATTRACTOR].duration = 10

    for k, v in pairs({

        [ns.mappedItems.SUPERIOR_WIZARD_OIL] = { duration = 60, id = 2678, level = 58 },
        [ns.mappedItems.SUPERIOR_MANA_OIL] = { duration = 60, id = 2677, level = 52 },

        [ns.mappedItems.INSTANT_POISON_7] = { duration = 60, id = 2641, level = 68 },
        [ns.mappedItems.DEADLY_POISON_6] = { duration = 60, id = 2642, level = 62 },
        [ns.mappedItems.DEADLY_POISON_7] = { duration = 60, id = 2643, level = 70 },
        [ns.mappedItems.WOUND_POISON_5] = { duration = 60, id = 2644, level = 64 },

        [ns.mappedItems.ADAMANTITE_SHARPENING_STONE] = { duration = 60, id = 2713, level = 60 },
        [ns.mappedItems.FEL_SHARPENING_STONE] = { duration = 60, id = 2712, level = 50 },
        [ns.mappedItems.FEL_WEIGHTSTONE] = { duration = 60, id = 2954, level = 50 },

        [ns.mappedItems.ADAMANTITE_WEIGHTSTONE] = { duration = 60, id = 2955, level = 60 },

        [ns.mappedItems.SHARPENED_FISHING_HOOK] = { duration = 10, id = 266, skill = 100 },
    }) do
        ns.mappedEnchantItems[k] = v
    end

    for k, v in pairs({
        [ns.mappedImbues.WINDFURY_WEAPON_5] = { duration = 30, id = 2636, level = 68 },
        [ns.mappedImbues.FLAMETONGUE_WEAPON_7] = { duration = 30, id = 2634, level = 64 },
        [ns.mappedImbues.FROSTBRAND_WEAPON_6] = { duration = 30, id = 2635, level = 66 },
    }) do
        ns.mappedEnchantSpells[k] = v
    end
end
if expansionLevel >= 2 then
    for k, v in pairs({
        [ns.mappedItems.EXCEPTIONAL_WIZARD_OIL] = { duration = 60, id = 3299, level = 72 },
        [ns.mappedItems.EXCEPTIONAL_MANA_OIL] = { duration = 60, id = 3298, level = 72 },
    }) do
        ns.mappedEnchantItems[k] = v
    end
    -- Consecrated stone and blessed oil apply stronger enchants.
    ns.mappedEnchantItems[ns.mappedItems.CONSECRATED_SHARPENING_STONE].id = 3593
    ns.mappedEnchantItems[ns.mappedItems.BLESSED_WIZARD_OIL].id = 3592
end
-- WoW Forever: shaman imbues last an hour, rogue poisons carry more charges, some stones and oils come in
-- a second item that applies the same enchant and mages and warlocks can imbue weapons with
-- scrolls and stones.
if ns.isForever then
    ns.mappedEnchantItems[ns.mappedItems.ELEMENTAL_SHARPENING_STONE_FOREVER] = { duration = 30, id = 2506, level = nil }
    ns.mappedEnchantItems[ns.mappedItems.ROUGH_SHARPENING_STONE_FOREVER] = { duration = 30, id = 40, level = nil }
    ns.mappedEnchantItems[ns.mappedItems.LESSER_WIZARD_OIL_FOREVER] = { duration = 30, id = 2626, level = nil }

    -- Mage imbue scrolls. Spellbreak casts the same spell as Lesser Flame, so they share an enchant.
    for item, enchant in pairs({
        [ns.mappedItems.SCROLL_OF_IMBUE_LESSER_FLAME] = { duration = 60, id = 8700, level = 5 },
        [ns.mappedItems.SCROLL_OF_IMBUE_CHILLKNIFE] = { duration = 60, id = 8698, level = 5 },
        [ns.mappedItems.SCROLL_OF_IMBUE_FROST] = { duration = 60, id = 8709, level = 16 },
        [ns.mappedItems.SCROLL_OF_IMBUE_STRIKING] = { duration = 60, id = 8708, level = 16 },
        [ns.mappedItems.SCROLL_OF_IMBUE_BALEFLAME] = { duration = 60, id = 8706, level = 16 },
        [ns.mappedItems.SCROLL_OF_IMBUE_ICEKNIFE] = { duration = 60, id = 8710, level = 16 },
        [ns.mappedItems.SCROLL_OF_IMBUE_SPARK] = { duration = 60, id = 8707, level = 16 },
        [ns.mappedItems.SCROLL_OF_IMBUE_ACCURACY] = { duration = 60, id = 8711, level = 25 },
        [ns.mappedItems.SCROLL_OF_IMBUE_QUICKENING] = { duration = 60, id = 8712, level = 25 },
        [ns.mappedItems.SCROLL_OF_IMBUE_BALEFROST] = { duration = 60, id = 8714, level = 25 },
        [ns.mappedItems.SCROLL_OF_IMBUE_FLAME] = { duration = 60, id = 8713, level = 25 },
        [ns.mappedItems.SCROLL_OF_IMBUE_MANABLADE] = { duration = 60, id = 8715, level = 25 },
        [ns.mappedItems.SCROLL_OF_IMBUE_GREATER_FLAME] = { duration = 60, id = 8716, level = 46 },
        [ns.mappedItems.SCROLL_OF_IMBUE_GREATER_FROST] = { duration = 60, id = 8717, level = 46 },
        [ns.mappedItems.SCROLL_OF_IMBUE_PRECISION] = { duration = 60, id = 8718, level = 46 },
        [ns.mappedItems.SCROLL_OF_IMBUE_SPELLBREAK] = { duration = 60, id = 8700, level = 46 },
    }) do
        enchant.imbue = true
        ns.mappedEnchantItems[item] = enchant
    end

    -- Warlock stones imbue the weapon for two hours. Levels are the stones' item levels.
    for item, enchant in pairs({
        [ns.mappedItems.LESSER_FIRESTONE] = { duration = 120, id = 1803, level = 28 },
        [ns.mappedItems.FIRESTONE] = { duration = 120, id = 1823, level = 36 },
        [ns.mappedItems.GREATER_FIRESTONE] = { duration = 120, id = 1824, level = 46 },
        [ns.mappedItems.MAJOR_FIRESTONE] = { duration = 120, id = 1825, level = 56 },
        [ns.mappedItems.SPELLSTONE] = { duration = 120, id = 8059, level = 36 },
        [ns.mappedItems.GREATER_SPELLSTONE] = { duration = 120, id = 8060, level = 48 },
        [ns.mappedItems.MAJOR_SPELLSTONE] = { duration = 120, id = 8061, level = 60 },
    }) do
        enchant.imbue = true
        ns.mappedEnchantItems[item] = enchant
    end

    for _, imbue in pairs(ns.mappedEnchantSpells) do
        imbue.duration = 60
        imbue.imbue = true
    end

    -- Poisons fill the imbue slot too; oils, stones and fishing lures are temporary enchants.
    for _, item in ipairs({
        ns.mappedItems.INSTANT_TOXIN,
        ns.mappedItems.INSTANT_POISON_1,
        ns.mappedItems.INSTANT_POISON_2,
        ns.mappedItems.INSTANT_POISON_3,
        ns.mappedItems.INSTANT_POISON_4,
        ns.mappedItems.INSTANT_POISON_5,
        ns.mappedItems.INSTANT_POISON_6,
        ns.mappedItems.DEADLY_POISON_1,
        ns.mappedItems.DEADLY_POISON_2,
        ns.mappedItems.DEADLY_POISON_3,
        ns.mappedItems.DEADLY_POISON_4,
        ns.mappedItems.DEADLY_POISON_5,
        ns.mappedItems.WOUND_POISON_1,
        ns.mappedItems.WOUND_POISON_2,
        ns.mappedItems.WOUND_POISON_3,
        ns.mappedItems.WOUND_POISON_4,
        ns.mappedItems.CRIPPLING_POISON,
        ns.mappedItems.CRIPPLING_POISON_2,
        ns.mappedItems.MIND_NUMBING_POISON,
        ns.mappedItems.MIND_NUMBING_POISON_2,
        ns.mappedItems.MIND_NUMBING_POISON_3,
    }) do
        ns.mappedEnchantItems[item].imbue = true
    end

    for item, charges in pairs({
        [ns.mappedItems.INSTANT_POISON_1] = 60,
        [ns.mappedItems.INSTANT_POISON_2] = 85,
        [ns.mappedItems.INSTANT_POISON_3] = 105,
        [ns.mappedItems.INSTANT_POISON_4] = 130,
        [ns.mappedItems.INSTANT_POISON_5] = 150,
        [ns.mappedItems.INSTANT_POISON_6] = 250,
        [ns.mappedItems.DEADLY_POISON_1] = 90,
        [ns.mappedItems.DEADLY_POISON_2] = 115,
        [ns.mappedItems.DEADLY_POISON_3] = 135,
        [ns.mappedItems.DEADLY_POISON_4] = 240,
        [ns.mappedItems.DEADLY_POISON_5] = 240,
        [ns.mappedItems.WOUND_POISON_1] = 90,
        [ns.mappedItems.WOUND_POISON_2] = 115,
        [ns.mappedItems.WOUND_POISON_3] = 135,
        [ns.mappedItems.WOUND_POISON_4] = 240,
        [ns.mappedItems.MIND_NUMBING_POISON] = 75,
        [ns.mappedItems.MIND_NUMBING_POISON_2] = 115,
        [ns.mappedItems.MIND_NUMBING_POISON_3] = 225,
    }) do
        ns.mappedEnchantItems[item].charges = charges
    end
end

-- luacheck: ignore ConsumableTrackerFoods
-- WIP: not yet wired up.
local ConsumableTrackerFoods = {
    {
        level = nil,
        buff = 19705,
        ids = {
            ns.mappedItems.SPICED_WOLF_MEAT,
            ns.mappedItems.HERB_BAKED_EGG,
            ns.mappedItems.GINGERBREAD_COOKIE,
            ns.mappedItems.CRISPY_BAT_WING,
            ns.mappedItems.EGG_NOG,
            ns.mappedItems.KALDOREI_SPIDER_KABOB,
            ns.mappedItems.BEER_BASTED_BOAR_RIBS,
        },
    },
    {
        level = 5,
        buff = 19706,
        ids = {
            ns.mappedItems.BOILED_CLAMS,
            ns.mappedItems.COYOTE_STEAK,
            ns.mappedItems.DRY_PORK_RIBS,
            ns.mappedItems.CRAB_CAKE,
            ns.mappedItems.BLOOD_SAUSAGE,
            ns.mappedItems.GORETUSK_LIVER_PIE,
            ns.mappedItems.FILLET_OF_FRENZY,
            ns.mappedItems.STRIDER_STEW,
            ns.mappedItems.CROCOLISK_STEAK,
        },
    },
    { level = 10, buff = 25703, ids = { ns.mappedItems.SMOKED_SAGEFISH } },
    { level = 10, buff = 19708, ids = { ns.mappedItems.REDRIDGE_GOULASH } },
    { level = 12, buff = 19708, ids = { ns.mappedItems.CRISPY_LIZARD_TAIL } },
    {
        level = 15,
        buff = 19708,
        ids = {
            ns.mappedItems.GOBLIN_DEVILED_CLAMS,
            ns.mappedItems.LEAN_WOLF_STEAK,
            ns.mappedItems.CURIOUSLY_TASTY_OMELET,
            ns.mappedItems.HOT_LION_CHOPS,
            ns.mappedItems.CROCOLISK_GUMBO,
            ns.mappedItems.MURLOC_FIN_SOUP,
            ns.mappedItems.SEASONED_WOLF_KABOB,
            ns.mappedItems.BIG_BEAR_STEAK,
            ns.mappedItems.LEAN_VENISON,
            ns.mappedItems.GOOEY_SPIDER_CAKE,
        },
    },
    { level = 20, buff = 19709, ids = { ns.mappedItems.TASTY_LION_STEAK, ns.mappedItems.HEAVY_CROCOLISK_STEW } },
    {
        level = 25,
        buff = 19709,
        ids = {
            ns.mappedItems.BARBECUED_BUZZARD_WING,
            ns.mappedItems.SOOTHING_TURTLE_BISQUE,
            ns.mappedItems.ROAST_RAPTOR,
            ns.mappedItems.CARRION_SURPRISE,
            ns.mappedItems.MYSTERY_STEW,
            ns.mappedItems.HOT_WOLF_RIBS,
            ns.mappedItems.GIANT_CLAM_SCORCHO,
            ns.mappedItems.JUNGLE_STEW,
        },
    },
    { level = 30, buff = 25889, ids = { ns.mappedItems.SAGEFISH_DELIGHT } },
    { level = 35, buff = 18194, ids = { ns.mappedItems.NIGHTFIN_SOUP } },
    { level = 35, buff = 18192, ids = { ns.mappedItems.GRILLED_SQUID } },
    {
        level = 35,
        buff = 19710,
        ids = { ns.mappedItems.CLAMLETTE_SURPRISE, ns.mappedItems.HEAVY_KODO_STEW, ns.mappedItems.SPIDER_SAUSAGE },
    },
    { level = 35, buff = 18222, ids = { ns.mappedItems.POACHED_SUNSCALE_SALMON } },
    { level = 35, buff = 18193, ids = { ns.mappedItems.HOT_SMOKED_BASS } },
    { level = 35, buff = 18191, ids = { ns.mappedItems.COOKED_GLOSSY_MIGHTFISH } },
    {
        level = 40,
        buff = 19710,
        ids = { ns.mappedItems.MONSTER_OMELETTE, ns.mappedItems.TENDER_WOLF_STEAK, ns.mappedItems.SPICED_CHILI_CRAB },
    },
    { level = 45, buff = 24799, ids = { ns.mappedItems.SMOKED_DESERT_DUMPLING } },
    { level = 45, buff = 22730, ids = { ns.mappedItems.RUNN_TUM_TUBER_SURPRISE } },
    { level = 45, buff = 18191, ids = { ns.mappedItems.MIGHTFISH_STEAK } },
    { level = 55, buff = 25661, ids = { ns.mappedItems.DIRGES_CHIMERA_CHOPS } },
}

ns.mappedItemUseSlots = {
    [ns.mappedItems.GREATER_WARD_OF_SHIELDING] = ns.utils.ENCHANT_SLOT_OFFHAND,
    [ns.mappedItems.LESSER_WARD_OF_SHIELDING] = ns.utils.ENCHANT_SLOT_OFFHAND,
}

-- Spells whose buff has a different ID than the cast: cast spell → buffs it can apply. A buffs row
-- tracks the cast ID (its fold-out button needs it); the buff IDs are matched to the same row.
---@type table<integer,integer[]>
ns.mappedSpellBuffs = {
    [ns.mappedClassSpells.SOUL_LINK] = { 25228 },
    -- The buff depends on the sacrificed demon.
    [ns.mappedClassSpells.DEMONIC_SACRIFICE] = {
        ns.mappedClassSpells.BURNING_WISH,
        ns.mappedClassSpells.FEL_STAMINA,
        ns.mappedClassSpells.TOUCH_OF_SHADOW_SUCCUBUS,
        ns.mappedClassSpells.TOUCH_OF_SHADOW_FELGUARD,
        ns.mappedClassSpells.FEL_ENERGY,
    },
}

ns.mappedItemBuffs = {
    [ns.mappedItems.GREATER_WARD_OF_SHIELDING] = 29719,
    [ns.mappedItems.LESSER_WARD_OF_SHIELDING] = 29674,

    -- Food well-fed buffs
    [ns.mappedItems.BARBECUED_BUZZARD_WING] = 19709,
    [ns.mappedItems.BAT_BITES] = 19706,
    [ns.mappedItems.BEER_BASTED_BOAR_RIBS] = 19705,
    [ns.mappedItems.BIG_BEAR_STEAK] = 19708,
    [ns.mappedItems.BLACKENED_BASILISK] = 33263,
    [ns.mappedItems.BLACKENED_SPOREFISH] = 33265,
    [ns.mappedItems.BLESSED_SUNFRUIT] = 18125,
    [ns.mappedItems.BLESSED_SUNFRUIT_JUICE] = 18141,
    [ns.mappedItems.BLOOD_SAUSAGE] = 19706,
    [ns.mappedItems.BOILED_CLAMS] = 19706,
    [ns.mappedItems.BROILED_BLOODFIN] = 45619,
    [ns.mappedItems.BUZZARD_BITES] = 33254,
    [ns.mappedItems.CACTUS_APPLE_SURPRISE] = 19705,
    [ns.mappedItems.CANDY_BAR] = 19705,
    [ns.mappedItems.CARRION_SURPRISE] = 19709,
    [ns.mappedItems.CHARRED_BEAR_KABOBS] = 46899,
    [ns.mappedItems.CHOCOLATE_SQUARE] = 19705,
    [ns.mappedItems.CLAMLETTE_SURPRISE] = 19710,
    [ns.mappedItems.CLAM_BAR] = 33254,
    [ns.mappedItems.COOKED_GLOSSY_MIGHTFISH] = 18191,
    [ns.mappedItems.COOKIES_JUMBO_GUMBO] = 19705,
    [ns.mappedItems.COYOTE_STEAK] = 19706,
    [ns.mappedItems.CRAB_CAKE] = 19706,
    [ns.mappedItems.CRISPY_BAT_WING] = 19705,
    [ns.mappedItems.CRISPY_LIZARD_TAIL] = 19708,
    [ns.mappedItems.CROCOLISK_GUMBO] = 19708,
    [ns.mappedItems.CROCOLISK_STEAK] = 19706,
    [ns.mappedItems.CRUNCHY_SERPENT] = 33263,
    [ns.mappedItems.CRUNCHY_SPIDER_SURPRISE] = 19706,
    [ns.mappedItems.CURIOUSLY_TASTY_OMELET] = 19708,
    [ns.mappedItems.DIRGES_CHIMERA_CHOPS] = 25661,
    [ns.mappedItems.DRIED_FRUIT_RATIONS] = 18191,
    [ns.mappedItems.DRIED_MUSHROOM_RATIONS] = 18191,
    [ns.mappedItems.DRY_PORK_RIBS] = 19706,
    [ns.mappedItems.EGG_NOG] = 19705,
    [ns.mappedItems.FELTAIL_DELIGHT] = 33254,
    [ns.mappedItems.FILLET_OF_FRENZY] = 19706,
    [ns.mappedItems.FISHERMANS_FEAST] = 33257,
    [ns.mappedItems.GIANT_CLAM_SCORCHO] = 19709,
    [ns.mappedItems.GINGERBREAD_COOKIE] = 19705,
    [ns.mappedItems.GOBLIN_DEVILED_CLAMS] = 19708,
    [ns.mappedItems.GOLDEN_FISH_STICKS] = 33268,
    [ns.mappedItems.GOOEY_SPIDER_CAKE] = 19708,
    [ns.mappedItems.GORETUSK_LIVER_PIE] = 19706,
    [ns.mappedItems.GRILLED_MUDFISH] = 33261,
    [ns.mappedItems.GRILLED_SQUID] = 18192,
    [ns.mappedItems.HEAVY_CROCOLISK_STEW] = 19709,
    [ns.mappedItems.HEAVY_KODO_STEW] = 19710,
    [ns.mappedItems.HELBOAR_BACON] = 24799,
    [ns.mappedItems.HERB_BAKED_EGG] = 19705,
    [ns.mappedItems.HOT_LION_CHOPS] = 19708,
    [ns.mappedItems.HOT_SMOKED_BASS] = 18193,
    [ns.mappedItems.HOT_WOLF_RIBS] = 19709,
    [ns.mappedItems.JUICY_BEAR_BURGER] = 46687,
    [ns.mappedItems.JUNGLE_STEW] = 19709,
    [ns.mappedItems.KALDOREI_SPIDER_KABOB] = 19705,
    [ns.mappedItems.LEAN_VENISON] = 19708,
    [ns.mappedItems.LEAN_WOLF_STEAK] = 19708,
    [ns.mappedItems.LOLLIPOP] = 19705,
    [ns.mappedItems.LYNX_STEAK] = 19705,
    [ns.mappedItems.MARSH_LICHEN] = 18193,
    [ns.mappedItems.MIGHTFISH_STEAK] = 18191,
    [ns.mappedItems.MOKNATHAL_SHORTRIBS] = 35272,
    [ns.mappedItems.MONSTER_OMELETTE] = 19710,
    [ns.mappedItems.MURLOC_FIN_SOUP] = 19708,
    [ns.mappedItems.MYSTERY_STEW] = 19709,
    [ns.mappedItems.NIGHTFIN_SOUP] = 18194,
    [ns.mappedItems.ORONOKS_TUBER_OF_AGILITY] = 33261,
    [ns.mappedItems.ORONOKS_TUBER_OF_HEALING] = 33268,
    [ns.mappedItems.ORONOKS_TUBER_OF_SPELL_POWER] = 33263,
    [ns.mappedItems.ORONOKS_TUBER_OF_STRENGTH] = 33256,
    [ns.mappedItems.POACHED_BLUEFISH] = 33263,
    [ns.mappedItems.POACHED_SUNSCALE_SALMON] = 18222,
    [ns.mappedItems.RAVAGER_DOG] = 33259,
    [ns.mappedItems.RAVAGER_EGG_OMELET] = 18191,
    [ns.mappedItems.REDRIDGE_GOULASH] = 19708,
    [ns.mappedItems.ROASTED_CLEFTHOOF] = 33256,
    [ns.mappedItems.ROASTED_KODO_MEAT] = 19705,
    [ns.mappedItems.ROASTED_MOONGRAZE_TENDERLOIN] = 19705,
    [ns.mappedItems.ROAST_RAPTOR] = 19709,
    [ns.mappedItems.RUNN_TUM_TUBER_SURPRISE] = 22730,
    [ns.mappedItems.SAGEFISH_DELIGHT] = 25889,
    [ns.mappedItems.SEASONED_WOLF_KABOB] = 19708,
    [ns.mappedItems.SKYGUARD_RATIONS] = 42293,
    [ns.mappedItems.SMOKED_DESERT_DUMPLING] = 24799,
    [ns.mappedItems.SMOKED_SAGEFISH] = 25703,
    [ns.mappedItems.SOOTHING_TURTLE_BISQUE] = 19709,
    [ns.mappedItems.SPICED_CHILI_CRAB] = 19710,
    [ns.mappedItems.SPICED_WOLF_MEAT] = 19705,
    [ns.mappedItems.SPICY_CRAWDAD] = 33257,
    [ns.mappedItems.SPICY_HOT_TALBUK] = 43764,
    [ns.mappedItems.SPIDER_SAUSAGE] = 19710,
    [ns.mappedItems.STRIDER_STEW] = 19706,
    [ns.mappedItems.TALBUK_STEAK] = 35272,
    [ns.mappedItems.TASTY_LION_STEAK] = 19709,
    [ns.mappedItems.TENDER_WOLF_STEAK] = 19710,
    [ns.mappedItems.WARP_BURGER] = 33261,
    [ns.mappedItems.BONESTRIPPER_BUZZARD_HOTWINGS] = 19711,
    [ns.mappedItems.CLAMLETTE_SURPRISE_2] = 19710,
    [ns.mappedItems.DRIED_SAUSAGE] = 19708,
    [ns.mappedItems.HONEYED_HOLIDAY_HAM] = 35272,
    [ns.mappedItems.PICKLED_SAUSAGE] = 19711,
    [ns.mappedItems.SAVORY_SAUSAGE] = 19710,
    [ns.mappedItems.SPARKLING_APPLE_CIDER] = 19710,
    [ns.mappedItems.SPICED_ONION_CHEESE] = 19706,
    [ns.mappedItems.SPICED_WOLF_RIBS] = 19709,
    [ns.mappedItems.SPICY_SMOKED_SAUSAGE] = 33254,
    [ns.mappedItems.SUCCULENT_SAUSAGE] = 19709,
    [ns.mappedItems.THE_ESSENTIAL_BREWFEST_PRETZEL] = 19705,
    [ns.mappedItems.THE_GOLDEN_LINK] = 35272,
    [ns.mappedItems.WINDBLOSSOM_BERRIES] = 18191,
    [ns.mappedItems.BAD_EGG_NOG] = 19705,
    [ns.mappedItems.BOBBING_APPLE] = 24870,
    [ns.mappedItems.WINTER_VEIL_COOKIE] = 24870,
}

if expansionLevel >= 2 then
    ns.mappedItemBuffs[ns.mappedItems.CLAMLETTE_SURPRISE_2] = 64057
end

-- WoW Forever reworked cooked food: each item's eating spell applies one per-stat Well Fed buff
-- (scaled per food) in place of the vanilla buffs above. Food unchanged on Forever keeps its entry.
if ns.isForever then
    local wellFed = {
        STAMINA = 1248406,
        AGILITY = 1248420,
        INTELLECT = 1248421,
        STRENGTH = 1248422,
        ATTACK_POWER = 1249519,
        SPELL_DAMAGE = 1249520,
        FISHING = 1249521,
        CRIT = 1249523,
        SPIRIT = 1249926,
        HEALING = 1249927,
        ARMOR = 1319310,
        AGILITY_STAMINA = 1225779,
        HERBALISM = 1249907,
        SPEED_WESTFALL = 1248688,
        SPEED_HYJAL = 1294007,
    }

    ns.mappedItemBuffs[ns.mappedItems.MURLOC_FIN_SOUP] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.CURIOUSLY_TASTY_OMELET] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.GOOEY_SPIDER_CAKE] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.SOOTHING_TURTLE_BISQUE] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.KALDOREI_SPIDER_KABOB] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.ROASTED_KODO_MEAT] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.CRISPY_LIZARD_TAIL] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.BOILED_CLAMS] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.CLAM_CHOWDER] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.GOBLIN_DEVILED_CLAMS] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.GIANT_CLAM_SCORCHO] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.HERB_BAKED_EGG] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.CARRION_SURPRISE] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.MYSTERY_STEW] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.HEAVY_KODO_STEW] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.MONSTER_OMELETTE] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.UNDERMINE_CLAM_CHOWDER] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.SPIDER_SAUSAGE] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.SAVORY_TURTLE_STEW] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.GIANT_SCRAMBLED_EGGS] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.BREAKFAST_OMELETTE] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.CLAM_LINGUINE] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.SKYWALL_SOUFFLE] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.EXPIRING_CRAB_CAKE] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.EXPIRING_CROCOLISK_STEAK] = wellFed.STAMINA
    ns.mappedItemBuffs[ns.mappedItems.SEASONED_WOLF_KABOB] = wellFed.AGILITY
    ns.mappedItemBuffs[ns.mappedItems.SPICED_WOLF_MEAT] = wellFed.AGILITY
    ns.mappedItemBuffs[ns.mappedItems.CROCOLISK_STEAK] = wellFed.AGILITY
    ns.mappedItemBuffs[ns.mappedItems.COYOTE_STEAK] = wellFed.AGILITY
    ns.mappedItemBuffs[ns.mappedItems.CROCOLISK_GUMBO] = wellFed.AGILITY
    ns.mappedItemBuffs[ns.mappedItems.HOT_LION_CHOPS] = wellFed.AGILITY
    ns.mappedItemBuffs[ns.mappedItems.TASTY_LION_STEAK] = wellFed.AGILITY
    ns.mappedItemBuffs[ns.mappedItems.LEAN_WOLF_STEAK] = wellFed.AGILITY
    ns.mappedItemBuffs[ns.mappedItems.JUNGLE_STEW] = wellFed.AGILITY
    ns.mappedItemBuffs[ns.mappedItems.HOT_WOLF_RIBS] = wellFed.AGILITY
    ns.mappedItemBuffs[ns.mappedItems.TENDER_WOLF_STEAK] = wellFed.AGILITY
    ns.mappedItemBuffs[ns.mappedItems.HEAVY_CROCOLISK_STEW] = wellFed.AGILITY
    ns.mappedItemBuffs[ns.mappedItems.FLANK_AU_POIVRE] = wellFed.AGILITY
    ns.mappedItemBuffs[ns.mappedItems.SWIFTSTRIKE_STEAK] = wellFed.AGILITY
    ns.mappedItemBuffs[ns.mappedItems.TENDER_WOLF_STEAK_FOREVER] = wellFed.AGILITY
    ns.mappedItemBuffs[ns.mappedItems.REDRIDGE_GOULASH] = wellFed.INTELLECT
    ns.mappedItemBuffs[ns.mappedItems.COOKED_CRAB_CLAW] = wellFed.INTELLECT
    ns.mappedItemBuffs[ns.mappedItems.CRAB_CAKE] = wellFed.INTELLECT
    ns.mappedItemBuffs[ns.mappedItems.BARBECUED_BUZZARD_WING] = wellFed.INTELLECT
    ns.mappedItemBuffs[ns.mappedItems.STRIDER_STEW] = wellFed.INTELLECT
    ns.mappedItemBuffs[ns.mappedItems.ROAST_RAPTOR] = wellFed.INTELLECT
    ns.mappedItemBuffs[ns.mappedItems.SPICED_CHILI_CRAB] = wellFed.INTELLECT
    ns.mappedItemBuffs[ns.mappedItems.CRISPY_BAT_WING] = wellFed.INTELLECT
    ns.mappedItemBuffs[ns.mappedItems.RUNN_TUM_TUBER_SURPRISE] = wellFed.INTELLECT
    ns.mappedItemBuffs[ns.mappedItems.SOARING_PAMPLONA] = wellFed.INTELLECT
    ns.mappedItemBuffs[ns.mappedItems.BAT_HACHEE] = wellFed.INTELLECT
    ns.mappedItemBuffs[ns.mappedItems.RAGING_RAPTOR_RIBS] = wellFed.INTELLECT
    ns.mappedItemBuffs[ns.mappedItems.PREHISTORIC_PULLED_RAPTOR] = wellFed.INTELLECT
    ns.mappedItemBuffs[ns.mappedItems.RAPTOR_ROULADEN] = wellFed.INTELLECT
    ns.mappedItemBuffs[ns.mappedItems.TWICE_SPICED_RAPTOR_SLICE] = wellFed.INTELLECT
    ns.mappedItemBuffs[ns.mappedItems.TASTY_RAPTOR_BITES] = wellFed.INTELLECT
    ns.mappedItemBuffs[ns.mappedItems.PINCER_BITES] = wellFed.INTELLECT
    ns.mappedItemBuffs[ns.mappedItems.GORETUSK_LIVER_PIE] = wellFed.STRENGTH
    ns.mappedItemBuffs[ns.mappedItems.ROASTED_BOAR_MEAT] = wellFed.STRENGTH
    ns.mappedItemBuffs[ns.mappedItems.SUCCULENT_PORK_RIBS] = wellFed.STRENGTH
    ns.mappedItemBuffs[ns.mappedItems.DRY_PORK_RIBS] = wellFed.STRENGTH
    ns.mappedItemBuffs[ns.mappedItems.BEER_BASTED_BOAR_RIBS] = wellFed.STRENGTH
    ns.mappedItemBuffs[ns.mappedItems.BLOOD_SAUSAGE] = wellFed.STRENGTH
    ns.mappedItemBuffs[ns.mappedItems.BIG_BEAR_STEAK] = wellFed.STRENGTH
    ns.mappedItemBuffs[ns.mappedItems.LEAN_VENISON] = wellFed.STRENGTH
    ns.mappedItemBuffs[ns.mappedItems.SMOKED_BEAR_MEAT] = wellFed.STRENGTH
    ns.mappedItemBuffs[ns.mappedItems.SMOKED_DESERT_DUMPLING] = wellFed.STRENGTH
    ns.mappedItemBuffs[ns.mappedItems.SAVORY_STAG_SLIDERS] = wellFed.STRENGTH
    ns.mappedItemBuffs[ns.mappedItems.BEAR_BRUSCITTI] = wellFed.STRENGTH
    ns.mappedItemBuffs[ns.mappedItems.STEAMING_STAG_STEAK] = wellFed.STRENGTH
    ns.mappedItemBuffs[ns.mappedItems.BEAR_BRISKET] = wellFed.STRENGTH
    ns.mappedItemBuffs[ns.mappedItems.PLAIN_OL_PALETUSK] = wellFed.STRENGTH
    ns.mappedItemBuffs[ns.mappedItems.SLITHERSKIN_MACKEREL] = wellFed.ATTACK_POWER
    ns.mappedItemBuffs[ns.mappedItems.LONGJAW_MUD_SNAPPER] = wellFed.ATTACK_POWER
    ns.mappedItemBuffs[ns.mappedItems.BRILLIANT_SMALLFISH] = wellFed.ATTACK_POWER
    ns.mappedItemBuffs[ns.mappedItems.MITHRIL_HEAD_TROUT] = wellFed.ATTACK_POWER
    ns.mappedItemBuffs[ns.mappedItems.COOKED_GLOSSY_MIGHTFISH] = wellFed.ATTACK_POWER
    ns.mappedItemBuffs[ns.mappedItems.POACHED_SUNSCALE_SALMON] = wellFed.ATTACK_POWER
    ns.mappedItemBuffs[ns.mappedItems.MIGHTFISH_STEAK] = wellFed.ATTACK_POWER
    ns.mappedItemBuffs[ns.mappedItems.RAINBOW_FIN_ALBACORE] = wellFed.SPELL_DAMAGE
    ns.mappedItemBuffs[ns.mappedItems.SPOTTED_YELLOWTAIL] = wellFed.SPELL_DAMAGE
    ns.mappedItemBuffs[ns.mappedItems.NIGHTFIN_SOUP] = wellFed.SPELL_DAMAGE
    ns.mappedItemBuffs[ns.mappedItems.LOBSTER_STEW] = wellFed.SPELL_DAMAGE
    ns.mappedItemBuffs[ns.mappedItems.BAKED_SALMON] = wellFed.SPELL_DAMAGE
    ns.mappedItemBuffs[ns.mappedItems.SMOKED_SAGEFISH] = wellFed.SPELL_DAMAGE
    ns.mappedItemBuffs[ns.mappedItems.SAGEFISH_DELIGHT] = wellFed.SPELL_DAMAGE
    ns.mappedItemBuffs[ns.mappedItems.BRINY_SEAFOOD_STEW] = wellFed.SPELL_DAMAGE
    ns.mappedItemBuffs[ns.mappedItems.BRISTLE_WHISKER_CATFISH] = wellFed.FISHING
    ns.mappedItemBuffs[ns.mappedItems.ROCKSCALE_COD] = wellFed.FISHING
    ns.mappedItemBuffs[ns.mappedItems.FILLET_OF_FRENZY] = wellFed.FISHING
    ns.mappedItemBuffs[ns.mappedItems.LOCH_FRENZY_DELIGHT] = wellFed.FISHING
    ns.mappedItemBuffs[ns.mappedItems.SPINEFIN_HALIBUT] = wellFed.FISHING
    ns.mappedItemBuffs[ns.mappedItems.FILET_OF_REDGILL] = wellFed.FISHING
    ns.mappedItemBuffs[ns.mappedItems.GRILLED_SQUID] = wellFed.CRIT
    ns.mappedItemBuffs[ns.mappedItems.HOT_SMOKED_BASS] = wellFed.CRIT
    ns.mappedItemBuffs[ns.mappedItems.VENOMOUS_SMOOTHIE] = wellFed.SPIRIT
    ns.mappedItemBuffs[ns.mappedItems.SLIMY_SMOOTHIE] = wellFed.SPIRIT
    ns.mappedItemBuffs[ns.mappedItems.MRRGGL_SMRRTHLE] = wellFed.SPIRIT
    ns.mappedItemBuffs[ns.mappedItems.CALCIFIED_SMOOTHIE] = wellFed.SPIRIT
    ns.mappedItemBuffs[ns.mappedItems.SPICY_SMOOTHIE] = wellFed.SPIRIT
    ns.mappedItemBuffs[ns.mappedItems.WICKED_SMOOTHIE] = wellFed.SPIRIT
    ns.mappedItemBuffs[ns.mappedItems.PEACE_TEA] = wellFed.HEALING
    ns.mappedItemBuffs[ns.mappedItems.ROYAL_TEA] = wellFed.HEALING
    ns.mappedItemBuffs[ns.mappedItems.ROOT_TEA] = wellFed.HEALING
    ns.mappedItemBuffs[ns.mappedItems.TRIAGE_TEA] = wellFed.HEALING
    ns.mappedItemBuffs[ns.mappedItems.SUNNY_TEA] = wellFed.HEALING
    ns.mappedItemBuffs[ns.mappedItems.SAGES_TEA] = wellFed.HEALING
    ns.mappedItemBuffs[ns.mappedItems.PLATED_ARMORFISH] = wellFed.ARMOR
    ns.mappedItemBuffs[ns.mappedItems.WESTFALL_STEW] = wellFed.SPEED_WESTFALL
    ns.mappedItemBuffs[ns.mappedItems.SWEETPAW_JAM] = wellFed.SPEED_HYJAL
    ns.mappedItemBuffs[ns.mappedItems.GOLDTHORN_TEA] = wellFed.HERBALISM
    ns.mappedItemBuffs[ns.mappedItems.FILET_O_FLANK] = wellFed.AGILITY_STAMINA

    -- Mage familiar scrolls
    ns.mappedItemBuffs[ns.mappedItems.SCROLL_OF_RAT_FAMILIAR] = 1296202
    ns.mappedItemBuffs[ns.mappedItems.SCROLL_OF_FROG_FAMILIAR] = 1302285
    ns.mappedItemBuffs[ns.mappedItems.SCROLL_OF_CAT_FAMILIAR] = 1302303
end

-- Reverse lookup: buff spell ID → set of item IDs that produce that buff. A non-nil
-- subtable means "we know this buff"; the subtable is a set so membership tests are O(1).
-- Built once at load time; mappedItemBuffs is static after this file finishes loading.
---@type table<integer, table<integer, true>>
ns.mappedBuffItems = {}
for itemId, buffId in pairs(ns.mappedItemBuffs) do
    local bucket = ns.mappedBuffItems[buffId]
    if not bucket then
        bucket = {}
        ns.mappedBuffItems[buffId] = bucket
    end
    bucket[itemId] = true
end

-- Spec API lives under C_SpecializationInfo as Get/SetActiveSpecGroup on the clients we target.
-- The legacy SetSpecialization / SetActiveTalentGroup globals exist as stubs that throw
-- "API unsupported"; only the C_ namespace variants actually run. Resolved lazily — the table
-- or its fields may populate after OnInitialize/OnEnable on some clients, so a cached lookup
-- would freeze a stale `false`.
ns.specGet = function()
    return C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup()
end
ns.specSet = function(group)
    if C_SpecializationInfo and C_SpecializationInfo.SetActiveSpecGroup then
        C_SpecializationInfo.SetActiveSpecGroup(group)
    end
end
---@return boolean
function ns.isDualSpecAvailable()
    return type(C_SpecializationInfo) == "table"
        and type(C_SpecializationInfo.GetActiveSpecGroup) == "function"
        and type(C_SpecializationInfo.SetActiveSpecGroup) == "function"
end

-- Return the icon (texture path or fileID) for the highest-points talent tab in the given
-- talent group. Tab with the most points is treated as the character's "spec" for that group
-- (Classic/TBC have no first-class spec ID). Returns nil when the talent API is unavailable
-- or no tab has any points spent yet.
---@param talentGroup integer  1 = primary, 2 = secondary
---@return string|integer|nil
function ns.specTabIcon(talentGroup)
    if type(GetNumTalentTabs) ~= "function" or type(GetTalentTabInfo) ~= "function" then
        return nil
    end
    local tabs = GetNumTalentTabs(false, false) or 0
    local bestPts, bestIcon = -1, nil
    for i = 1, tabs do
        -- Current Classic/TBC clients return (id, name, description, icon, pointsSpent, ...)
        -- with the first three positions often nil. Read positions 4 + 5 directly. Icon can be
        -- a numeric fileID or a string path; |T...|t accepts both.
        local rets = { GetTalentTabInfo(i, false, false, talentGroup) }
        local icon, points = rets[4], rets[5]
        if type(points) == "number" and points > bestPts then
            bestPts, bestIcon = points, icon
        end
    end
    return bestIcon
end

-- Defaults applied to the AceDB profile's `config` subtable (positions, sounds, anchors,
-- sizes, etc). Lives under `db.profile.config` so copying an AceDB profile to another
-- character carries the settings alongside the user-named CT profiles.
-- `version` is stamped at the current schema: a brand-new profile created from these
-- defaults is by definition already on the latest schema and needs no migration. The
-- migration trigger is the presence of legacy SavedVariables, not a missing version.
-- Bump `version` here when adding a step to ns.MigrateProfileConfig.
---@type ConsumableTrackerConfiguration
ns.CONFIG_DEFAULTS = {
    version = 12,
    alarmSound = "Interface\\AddOns\\ConsumableTracker\\sounds\\alarm_bell.ogg",
    playWarningAudio = true,
    alarmChannel = "SFX",
    hideInCombat = false,
    collapsed = false,
    remainingTimeWarning = 90,
    showIdOnTooltip = true,
    rightAlign = false,
    mainAnchor = "TOPLEFT",
    rowSize = 17,
    warnInChat = true,
    protectionPotionMode = "both",
    initialProtectionValue = "avg",
    protectionPortionWarning = 40,
    itemIconSize = 30,
    popoutOwnedOnly = false,
    barFontSize = 8,
    onlyShowMissingOrWarning = false,
    mainVisibility = "always",
    lockTracker = false,
    autoSwitchSpecOnProfile = false,
    minimap = { hide = false },
    windowPosition = { x = 0, y = 0 },
    windowWidth = 190,
}
