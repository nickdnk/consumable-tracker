-- WoW UI / API stubs.
--
-- Dual purpose:
--   1) lua-language-server uses the type declarations below for static analysis
--      of production code (.toc files do NOT load this file — WoW provides the
--      real APIs at runtime).
--   2) Tests `loadfile` this file to install runtime mocks. Tests populate
--      `WowMockFixtures` to drive return values; nothing in tests redeclares
--      these globals, so LSP sees no duplicate-set-field warnings.

-- ===== UI class types (LSP-only — frames come from CreateFrame at runtime) =====
---@alias AnchorPoint 'TOP'|'BOTTOM'|'LEFT'|'RIGHT'|'CENTER'|'TOPLEFT'|'TOPRIGHT'|'BOTTOMLEFT'|'BOTTOMRIGHT'

---@class Region
---@field SetSize fun(self:Region, w:number, h:number)
---@field SetWidth fun(self:Region, w:number)
---@field SetHeight fun(self:Region, h:number)
---@field GetWidth fun(self:Region):number
---@field GetHeight fun(self:Region):number
-- Bliz `SetPoint` is overloaded. Declared as separate `---@field SetPoint` entries so
-- lua-language-server recognizes each shape; each entry corresponds to one valid call form:
--   SetPoint(anchor)
--   SetPoint(anchor, x, y)
--   SetPoint(anchor, relativeTo)
--   SetPoint(anchor, relativeTo, relativeAnchor)
--   SetPoint(anchor, relativeTo, relativeAnchor, x, y)
---@field SetPoint fun(self:Region, anchor:AnchorPoint)
---@field SetPoint fun(self:Region, anchor:AnchorPoint, x:number, y:number)
---@field SetPoint fun(self:Region, anchor:AnchorPoint, relativeTo:Region|string)
---@field SetPoint fun(self:Region, anchor:AnchorPoint, relativeTo:Region|string, relativeAnchor:AnchorPoint)
---@field SetPoint fun(self:Region, anchor:AnchorPoint, relativeTo:Region|string, relativeAnchor:AnchorPoint, x:number, y:number)
---@field SetAllPoints fun(self:Region, regionOrParent:Region|boolean|nil)
---@field ClearAllPoints fun(self:Region)
---@field GetLeft fun(self:Region):number
---@field GetRight fun(self:Region):number
---@field GetTop fun(self:Region):number
---@field GetBottom fun(self:Region):number
---@field GetCenter fun(self:Region):number, number
---@field Show fun(self:Region)
---@field Hide fun(self:Region)
---@field IsShown fun(self:Region):boolean
---@field IsVisible fun(self:Region):boolean
---@field SetParent fun(self:Region, parent:Region?)
---@field GetParent fun(self:Region):Region
---@field SetAlpha fun(self:Region, alpha:number)
---@field GetAlpha fun(self:Region):number
---@field GetEffectiveScale fun(self:Region):number
---@field GetScale fun(self:Region):number
---@field SetScale fun(self:Region, scale:number)

---@class Frame : Region
---@field CreateTexture fun(self:Frame, name:string?, layer:string?, template:string?, sublevel:integer?):Texture
---@field CreateFontString fun(self:Frame, name:string?, layer:string?, template:string?):FontString
---@field SetFrameStrata fun(self:Frame, strata:string)
---@field SetFrameLevel fun(self:Frame, level:integer)
---@field GetFrameLevel fun(self:Frame):integer
---@field SetResizeBounds fun(self:Frame, minW:number, minH:number, maxW:number?, maxH:number?)
---@field SetClipsChildren fun(self:Frame, clip:boolean)
---@field GetChildren fun(self:Frame):...
---@field EnableMouse fun(self:Frame, enable:boolean)
---@field SetScript fun(self:Frame, event:string, handler:function?)
---@field HookScript fun(self:Frame, event:string, handler:function)
---@field RegisterEvent fun(self:Frame, event:string)
---@field SetAttribute fun(self:Frame, name:string, value:any)
---@field GetAttribute fun(self:Frame, name:string):any
---@field SetFrameRef fun(self:Frame, label:string, refFrame:Frame)
---@field SetBackdrop fun(self:Frame, backdrop:table?)
---@field SetBackdropColor fun(self:Frame, r:number, g:number, b:number, a:number?)
---@field SetBackdropBorderColor fun(self:Frame, r:number, g:number, b:number, a:number?)
---@field SetShown fun(self:Frame, shown:boolean)
---@field SetHitRectInsets fun(self:Frame, left:number, right:number, top:number, bottom:number)
---@field SetMovable fun(self:Frame, movable:boolean)
---@field SetClampedToScreen fun(self:Frame, clamp:boolean)
---@field SetToplevel fun(self:Frame, top:boolean)
---@field SetPropagateKeyboardInput fun(self:Frame, propagate:boolean)
---@field EnableKeyboard fun(self:Frame, enable:boolean)
---@field RegisterForDrag fun(self:Frame, ...)
---@field StartMoving fun(self:Frame)
---@field StopMovingOrSizing fun(self:Frame)

---@class Button : Frame
---@field SetText fun(self:Button, text:string)
---@field GetText fun(self:Button):string
---@field SetHighlightTexture fun(self:Button, tex:string|Texture)
---@field ClearHighlightTexture fun(self:Button)
---@field GetHighlightTexture fun(self:Button):Texture?
---@field SetNormalTexture fun(self:Button, tex:string|Texture)
---@field GetNormalTexture fun(self:Button):Texture?
---@field SetPushedTexture fun(self:Button, tex:string|Texture)
---@field GetPushedTexture fun(self:Button):Texture?
---@field SetEnabled fun(self:Button, enabled:boolean)
---@field RegisterForClicks fun(self:Button, ...)

---@class CheckButton : Button
---@field SetChecked fun(self:CheckButton, checked:boolean)
---@field GetChecked fun(self:CheckButton):boolean
---@field text FontString  @label region added by UICheckButtonTemplate

---@class StatusBar : Frame
---@field SetMinMaxValues fun(self:StatusBar, min:number, max:number)
---@field SetValue fun(self:StatusBar, value:number)
---@field SetStatusBarTexture fun(self:StatusBar, texture:string|Texture)
---@field SetStatusBarColor fun(self:StatusBar, r:number, g:number, b:number, a:number?)

--- Slider widget. The three FontString fields (Low/High/Text) are added by OptionsSliderTemplate;
--- they are nil on a bare Slider.
---@class Slider : Frame
---@field SetMinMaxValues fun(self:Slider, min:number, max:number)
---@field GetMinMaxValues fun(self:Slider):number, number
---@field SetValue fun(self:Slider, value:number)
---@field GetValue fun(self:Slider):number
---@field SetValueStep fun(self:Slider, step:number)
---@field GetValueStep fun(self:Slider):number
---@field SetObeyStepOnDrag fun(self:Slider, obey:boolean)
---@field SetOrientation fun(self:Slider, orientation:'HORIZONTAL'|'VERTICAL')
---@field GetOrientation fun(self:Slider):'HORIZONTAL'|'VERTICAL'
---@field Low FontString?   @below-left min label (OptionsSliderTemplate)
---@field High FontString?  @below-right max label (OptionsSliderTemplate)
---@field Text FontString?  @above-center title label (OptionsSliderTemplate)

---@class EditBox : Frame
---@field SetText fun(self:EditBox, text:string)
---@field GetText fun(self:EditBox):string
---@field ClearFocus fun(self:EditBox)
---@field Insert fun(self:EditBox, text:string)

---@class ScrollFrame : Frame
---@field scrollChild Frame?
---@field scrollBar Slider?
---@field buttons Frame[]?
---@field buttonHeight number?
---@field SetScrollChild fun(self:ScrollFrame, child:Frame)
---@field GetScrollChild fun(self:ScrollFrame):Frame?
---@field SetVerticalScroll fun(self:ScrollFrame, offset:number)
---@field GetVerticalScroll fun(self:ScrollFrame):number
---@field GetVerticalScrollRange fun(self:ScrollFrame):number
---@field UpdateScrollChildRect fun(self:ScrollFrame)

---@class Cooldown : Frame
---@field SetCooldown fun(self:Cooldown, start:number, duration:number, modrate:number?)
---@field Clear fun(self:Cooldown)

---@class Texture : Region
---@field SetTexture fun(self:Texture, path:string|integer)
---@field GetTexture fun(self:Texture):string|integer|nil
---@field SetColorTexture fun(self:Texture, r:number, g:number, b:number, a:number?)
---@field SetDesaturated fun(self:Texture, on:boolean)
---@field SetShown fun(self:Texture, shown:boolean)
---@field SetTexCoord fun(self:Texture, left:number, right:number, top:number, bottom:number)
---@field SetBlendMode fun(self:Texture, mode:string)
---@field SetVertexColor fun(self:Texture, r:number, g:number, b:number, a:number?)
---@field CreateAnimationGroup fun(self:Texture, name:string?, template:string?):AnimationGroup

---@class AnimationGroup
---@field SetLooping fun(self:AnimationGroup, mode:string)
---@field CreateAnimation fun(self:AnimationGroup, type:string, name:string?, template:string?):Animation
---@field Play fun(self:AnimationGroup)
---@field Stop fun(self:AnimationGroup)

---@class Animation
---@field SetFromAlpha fun(self:Animation, a:number)
---@field SetToAlpha fun(self:Animation, a:number)
---@field SetDuration fun(self:Animation, d:number)
---@field SetSmoothing fun(self:Animation, mode:string)

---@class FontString : Region
---@field SetText fun(self:FontString, text:string)
---@field GetText fun(self:FontString):string
---@field SetTextColor fun(self:FontString, r:number, g:number, b:number, a:number?)
---@field SetFont fun(self:FontString, font:string, size:number, flags:string?)
---@field SetJustifyH fun(self:FontString, just:string)
---@field SetJustifyV fun(self:FontString, just:string)
---@field SetWordWrap fun(self:FontString, wrap:boolean)
---@field GetStringWidth fun(self:FontString):number
---@field SetShadowOffset fun(self:FontString, x:number, y:number)
---@field SetShadowColor fun(self:FontString, r:number, g:number, b:number, a:number?)

---@class FunctionContainer
---@field Cancel fun(self:FunctionContainer)

---@class AuraData
---@field name string
---@field icon integer
---@field duration number
---@field expirationTime number
---@field spellId integer
---@field auraInstanceID integer

---@class UnitAuraUpdateInfo
---@field isFullUpdate boolean
---@field addedAuras AuraData[]?
---@field updatedAuraInstanceIDs integer[]?
---@field removedAuraInstanceIDs integer[]?

---@alias UnitToken string
---@alias WeaponSlot 'mainhand'|'offhand'
---@class BackdropTemplate

---@class GameTooltipFrame : Frame
---@field SetOwner fun(self:GameTooltipFrame, owner:Frame, anchor:string, xOff:number?, yOff:number?)
---@field GetOwner fun(self:GameTooltipFrame):Frame?
---@field SetText fun(self:GameTooltipFrame, text:string, r:number?, g:number?, b:number?, a:number?, wrap:boolean?)
---@field SetItemByID fun(self:GameTooltipFrame, id:integer)
---@field SetSpellByID fun(self:GameTooltipFrame, id:integer)
---@field SetHyperlink fun(self:GameTooltipFrame, link:string)
---@field AddLine fun(self:GameTooltipFrame, text:string, r:number?, g:number?, b:number?, wrap:boolean?)
---@field GetItem fun(self:GameTooltipFrame):string, string
---@field GetSpell fun(self:GameTooltipFrame):string, integer

-- Ace3 mixins.
---@class AceAddon-3.0
---@field RegisterChatCommand fun(self:any, cmd:string, handler:string|function)
---@field Print fun(self:any, ...)
---@class AceEvent-3.0
---@field RegisterEvent fun(self:any, event:string, callback:string|function?)
---@field UnregisterEvent fun(self:any, event:string)
---@class AceConsole-3.0
---@class AceComm-3.0
---@field SendCommMessage fun(self:any, prefix:string, text:string, distribution:string, target:string?, prio:string?, callback:function?, callbackArg:any?)
---@field RegisterComm fun(self:any, prefix:string, method:string|function?)
---@class AceSerializer-3.0
---@field Serialize fun(self:any, ...:any):string
---@field Deserialize fun(self:any, str:string):boolean, any

-- ===== Runtime mocks (consumed by tests; NOT loaded by .toc) =====

-- Each fixture entry mirrors the exact return shape of the real WoW API for that id. Stubs
-- project these fields into the real-API tuple order with no hardcoded filler, so tests
-- exercise the same call sites — and same return semantics — as the production code path.

---@class WowItem  -- mirrors GetItemInfo / GetItemInfoInstant returns
---@field itemID integer
---@field name string
---@field link string
---@field quality integer        -- 0=poor, 1=common, 2=uncommon, ...
---@field itemLevel integer
---@field minLevel integer
---@field itemType string
---@field itemSubType string
---@field stackCount integer
---@field equipLoc string
---@field iconFileDataID integer
---@field sellPrice integer
---@field classID integer
---@field subClassID integer
---@field bindType integer
---@field expansionID integer

---@class WowSpell  -- mirrors GetSpellInfo / C_Spell.GetSpellInfo returns
---@field spellID integer
---@field name string
---@field rank string
---@field iconID integer
---@field castTime number
---@field minRange number
---@field maxRange number
---@field known boolean?  -- true if the character knows this spell (drives IsSpellKnown)

---@class WowMockFixtures
---@field items table<integer,WowItem>
---@field spells table<integer,WowSpell>
---@field itemSpells table<integer,integer>       -- itemId → use spellId
---@field itemCounts table<integer,integer>       -- itemId → bag count
---@field expansionLevel integer                  -- 0..n
---@field cursor {type:string, arg1:any, arg2:any, arg3:any}?  -- GetCursorInfo return
-- Pre-populated with the minimum covering set of real WoW Classic IDs the unit tests need.
-- Add an entry here only when a new test scenario requires a real id rather than fabricating
-- one. Each record carries the full real-API return shape — fields aren't faked or defaulted.
WowMockFixtures = {
    items = {
        [9206] = { -- Elixir of Giants: on-use elixir (paired with itemSpells below)
            itemID = 9206,
            name = "Elixir of Giants",
            link = "|cff1eff00|Hitem:9206::::::::1:::::|h[Elixir of Giants]|h|r",
            quality = 2,
            itemLevel = 38,
            minLevel = 38,
            itemType = "Consumable",
            itemSubType = "Elixir",
            stackCount = 5,
            equipLoc = "",
            iconFileDataID = 134820,
            sellPrice = 50,
            classID = 0,
            subClassID = 2,
            bindType = 0,
            expansionID = 0,
        },
        [12460] = { -- Juju Might: real item with no GetItemSpell + no mappedItemBuffs entry → "no_use"
            itemID = 12460,
            name = "Juju Might",
            link = "|cff1eff00|Hitem:12460::::::::1:::::|h[Juju Might]|h|r",
            quality = 2,
            itemLevel = 60,
            minLevel = 45,
            itemType = "Consumable",
            itemSubType = "Other",
            stackCount = 20,
            equipLoc = "",
            iconFileDataID = 134148,
            sellPrice = 0,
            classID = 0,
            subClassID = 8,
            bindType = 0,
            expansionID = 0,
        },
        [4457] = { -- Barbecued Buzzard Wing: food, Well-Fed via mappedItemBuffs (no GetItemSpell)
            itemID = 4457,
            name = "Barbecued Buzzard Wing",
            link = "|cffffffff|Hitem:4457::::::::1:::::|h[Barbecued Buzzard Wing]|h|r",
            quality = 1,
            itemLevel = 45,
            minLevel = 35,
            itemType = "Consumable",
            itemSubType = "Food & Drink",
            stackCount = 20,
            equipLoc = "",
            iconFileDataID = 133991,
            sellPrice = 188,
            classID = 0,
            subClassID = 5,
            bindType = 0,
            expansionID = 0,
        },
        [20750] = { -- Wizard Oil: weapon enchant item via mappedEnchantItems
            itemID = 20750,
            name = "Wizard Oil",
            link = "|cffffffff|Hitem:20750::::::::1:::::|h[Wizard Oil]|h|r",
            quality = 1,
            itemLevel = 45,
            minLevel = 40,
            itemType = "Trade Goods",
            itemSubType = "Materials",
            stackCount = 10,
            equipLoc = "",
            iconFileDataID = 134727,
            sellPrice = 750,
            classID = 7,
            subClassID = 4,
            bindType = 0,
            expansionID = 0,
        },
    },
    spells = {
        [11405] = { -- Greater Strength: effect cast by Elixir of Giants
            spellID = 11405,
            name = "Greater Strength",
            rank = "",
            iconID = 136157,
            castTime = 0,
            minRange = 0,
            maxRange = 0,
        },
        [19709] = { -- Well Fed: buff applied by Barbecued Buzzard Wing (and many other foods)
            spellID = 19709,
            name = "Well Fed",
            rank = "",
            iconID = 134062,
            castTime = 0,
            minRange = 0,
            maxRange = 0,
        },
        [8232] = { -- Windfury Weapon (rank 1): shaman imbue spell in mappedEnchantSpells
            spellID = 8232,
            name = "Windfury Weapon",
            rank = "Rank 1",
            iconID = 136114,
            castTime = 0,
            minRange = 0,
            maxRange = 0,
            known = true, -- character-castable spell (vs. buff effects like Well Fed)
        },
    },
    itemSpells = {
        [9206] = 11405, -- Elixir of Giants → Greater Strength
    },
    itemCounts = {},
    expansionLevel = 0,
}

---@type Frame
---@param classID integer
---@return string?, string?, integer?
function GetClassInfo(classID)
    return nil
end

---@type table<string,{r:number,g:number,b:number}>
RAID_CLASS_COLORS = {}

UIParent = nil
---@type GameTooltipFrame
GameTooltip = nil

---@param ftype string
---@param name string?
---@param parent Frame?
---@param template string?
---@return any
function CreateFrame(ftype, name, parent, template) end

---@return number
function GetTime()
    return 0
end
---@return integer
function GetExpansionLevel()
    return WowMockFixtures.expansionLevel
end

---@return boolean
function IsInRaid()
    return false
end
---@return boolean
function IsInGroup()
    return false
end
---@return boolean
function InCombatLockdown()
    return false
end
---@return boolean
function IsShiftKeyDown()
    return false
end
---@return boolean
function IsControlKeyDown()
    return false
end
---@return boolean
function IsAltKeyDown()
    return false
end

---@param spellId integer
---@param petSpell boolean?
---@return boolean
function IsSpellKnown(spellId, petSpell)
    local s = WowMockFixtures.spells[spellId]
    return s ~= nil and s.known == true
end

---@param spellIdOrName integer|string
---@return string?, string?, integer?, number?, number?, number?, integer?
function GetSpellInfo(spellIdOrName)
    local s = WowMockFixtures.spells[spellIdOrName]
    if not s then
        return nil
    end
    return s.name, s.rank, s.iconID, s.castTime, s.minRange, s.maxRange, s.spellID
end

---@param spellId integer
---@return string?
function GetSpellSubtext(spellId)
    local s = WowMockFixtures.spells[spellId]
    return s and s.rank or nil
end

---@param id integer|string
---@return string?, string?, integer?, integer?, integer?, string?, string?, integer?, string?, integer?, integer?, integer?, integer?, integer?, integer?
function GetItemInfo(id)
    local it = WowMockFixtures.items[id]
    if not it then
        return nil
    end
    return it.name,
        it.link,
        it.quality,
        it.itemLevel,
        it.minLevel,
        it.itemType,
        it.itemSubType,
        it.stackCount,
        it.equipLoc,
        it.iconFileDataID,
        it.sellPrice,
        it.classID,
        it.subClassID,
        it.bindType,
        it.expansionID
end

---@param id integer
---@return integer?
function GetItemIcon(id)
    local it = WowMockFixtures.items[id]
    return it and it.iconFileDataID or nil
end

---@type table<integer, {r:number, g:number, b:number, hex:string}>
ITEM_QUALITY_COLORS = setmetatable({}, {
    __index = function()
        return { r = 1, g = 1, b = 1, hex = "ffffffff" }
    end,
})

---@param id integer|string
---@return integer?, string?, string?, string?, integer?, integer?, integer?
function GetItemInfoInstant(id)
    local it = WowMockFixtures.items[id]
    if not it then
        return nil
    end
    return it.itemID, it.itemType, it.itemSubType, it.equipLoc, it.iconFileDataID, it.classID, it.subClassID
end

---@return number, number
function GetCursorPosition()
    return 0, 0
end

---@return string?, integer?, string?, integer?
function GetCursorInfo()
    local c = WowMockFixtures.cursor
    if not c then
        return nil
    end
    return c.type, c.arg1, c.arg2, c.arg3
end

function ClearCursor() end

---@param id integer
---@return string?, integer?
function GetItemSpell(id)
    local spellId = WowMockFixtures.itemSpells[id]
    if not spellId then
        return nil
    end
    local sp = WowMockFixtures.spells[spellId]
    return sp and sp.name or nil, spellId
end

---@param spellId integer
---@return number, number, integer, number?
function GetSpellCooldown(spellId)
    return 0, 0, 0, nil
end

---@return boolean, number, integer, integer, boolean, number, integer, integer, boolean, number, integer, integer
function GetWeaponEnchantInfo()
    return false, 0, 0, 0, false, 0, 0, 0, false, 0, 0, 0
end

---@param index integer
---@param bookType string
---@return string?
function GetSpellBookItemName(index, bookType)
    return nil
end

---@param unit UnitToken?
---@return string, string, integer
function UnitClass(unit)
    return "Warrior", "WARRIOR", 1
end

---@param unit UnitToken
---@return string
function UnitGUID(unit)
    return "Player-0-00000000"
end

---@param unit UnitToken
---@return string?
function UnitName(unit)
    return "Tester"
end

---@return string
function GetRealmName()
    return "TestRealm"
end

---@return integer
function GetActiveTalentGroup()
    return 1
end

---@param spec integer
function SetActiveTalentGroup(spec) end

---@param isInspect boolean?
---@param isPet boolean?
---@return integer
function GetNumTalentTabs(isInspect, isPet)
    return 3
end

---@param tab integer
---@param isInspect boolean?
---@param isPet boolean?
---@param talentGroup integer?
---@return string name, string|integer icon, integer pointsSpent, string fileName, string background
function GetTalentTabInfo(tab, isInspect, isPet, talentGroup)
    return "Tab" .. tab, "Interface\\Icons\\INV_Misc_QuestionMark", 0, "TabFile", "TabBg"
end

-- Newer API name for the same concept (Classic Era HC, Retail). 1 = primary, 2 = secondary.
---@return integer?
function GetSpecialization() end

---@param spec integer
function SetSpecialization(spec) end

---@return integer
function GetNumSpecializations()
    return 1
end

---@return integer
function GetNumTalentGroups()
    return 1
end

---@class C_SpecializationInfo
---@field GetSpecialization fun():integer?
---@field SetSpecialization fun(spec:integer)
---@field GetNumSpecializations fun():integer
---@field GetActiveSpecGroup fun():integer
---@field SetActiveSpecGroup fun(group:integer)
C_SpecializationInfo = nil

-- Blizzard global string (client-localized "Delete"); stubbed so lint/tests resolve it like ACCEPT/CANCEL.
DELETE = "Delete"

---@return integer
function GetNumBindings()
    return 0
end

---@param index integer
---@return string, ...
function GetBinding(index)
    return ""
end

---@param key string
---@param command string?
---@return boolean
function SetBinding(key, command)
    return true
end

---@param which integer?
function SaveBindings(which) end

---@return integer
function GetCurrentBindingSet()
    return 1
end

---@return ...
function CombatLogGetCurrentEventInfo()
    return nil
end

---@param path string
---@param channel string?
function PlaySoundFile(path, channel) end

---@param soundKitID integer
---@param channel string?
function PlaySound(soundKitID, channel) end

-- Sound kit id table; real values come from the client. __index keeps lint/tests happy for any key.
SOUNDKIT = setmetatable({}, {
    __index = function()
        return 0
    end,
})

function GameTooltip_Hide() end

---@return table
function UIDropDownMenu_CreateInfo()
    return {}
end

---@param info table
---@param level integer?
function UIDropDownMenu_AddButton(info, level) end

---@param frame Frame
---@param init function
---@param displayMode string?
function UIDropDownMenu_Initialize(frame, init, displayMode) end

---@param level integer
---@param value any?
---@param dropdownFrame Frame?
---@param anchorName string|Frame|nil
---@param x number?
---@param y number?
function ToggleDropDownMenu(level, value, dropdownFrame, anchorName, x, y) end

function CloseDropDownMenus() end

---@type any
UIDROPDOWNMENU_MENU_VALUE = nil
---@type Frame?
UIDROPDOWNMENU_OPEN_MENU = nil

---@param frame Frame
---@param width number
---@param padding number?
function UIDropDownMenu_SetWidth(frame, width, padding) end

---@param frame Frame
---@param text string
function UIDropDownMenu_SetText(frame, text) end

---@param frame Frame
---@param value any
function UIDropDownMenu_SetSelectedValue(frame, value) end

---@param frame Frame
function UIDropDownMenu_EnableDropDown(frame) end

---@param frame Frame
function UIDropDownMenu_DisableDropDown(frame) end

---@param frame Frame
function HideUIPanel(frame) end

-- Legacy InterfaceOptions API. Pre-dates the modern Settings.* canvas registration.
---@param frame Frame
function InterfaceOptions_AddCategory(frame) end

-- Bliz quirk: typically needs to be called twice (per warcraft.wiki.gg's well-known note) when the
-- category was added in the current session.
---@param panel Frame|string
function InterfaceOptionsFrame_OpenToCategory(panel) end

-- Modern Settings API category handle. Returned by Settings.RegisterCanvas[Sub]Category.
---@class SettingsCategory
---@field ID integer|string                  @raw category id (older versions expose it as a field)
---@field GetID fun(self:SettingsCategory):integer|string
---@field GetName fun(self:SettingsCategory):string
---@field SetParentCategory fun(self:SettingsCategory, parent:SettingsCategory)
---@field GetParentCategory fun(self:SettingsCategory):SettingsCategory?

-- Modern Settings API (Retail 10.0+, Classic Era 1.15+). Replaces the legacy InterfaceOptions panel.
---@class Settings
---@field RegisterCanvasLayoutCategory fun(frame:Frame, name:string):SettingsCategory
---@field RegisterCanvasLayoutSubcategory fun(parent:SettingsCategory, frame:Frame, name:string):SettingsCategory
---@field RegisterAddOnCategory fun(category:SettingsCategory)
---@field OpenToCategory fun(category:SettingsCategory|integer|string, scrollToElementName:string?):boolean, (integer|string)?
---@field GetCategory fun(categoryID:integer|string):SettingsCategory?
-- Sentinel SettingsCategory used as the stub return so static analysis doesn't fail on the nominal
-- non-optional return type (the stub bodies are never actually executed under busted).
---@type SettingsCategory
local _settingsCategoryStub = setmetatable({
    ID = 0,
    GetID = function()
        return 0
    end,
    GetName = function()
        return ""
    end,
    SetParentCategory = function() end,
    GetParentCategory = function()
        return nil
    end,
}, {})

Settings = {
    RegisterCanvasLayoutCategory = function(_frame, _name)
        return _settingsCategoryStub
    end,
    RegisterCanvasLayoutSubcategory = function(_parent, _frame, _name)
        return _settingsCategoryStub
    end,
    RegisterAddOnCategory = function(_category) end,
    OpenToCategory = function(_category, _scrollTo)
        return true, nil
    end,
    GetCategory = function(_id)
        return _settingsCategoryStub
    end,
}

---@type Frame
SettingsPanel = nil

---@type Frame
InterfaceOptionsFrame = nil

---@type Frame
GameMenuFrame = nil

---@type table?
ConsumableTrackerProfiles = nil

-- ElvUI exposes itself as `_G.ElvUI = { E, L, V, P, G }`; `unpack(_G.ElvUI)` yields the engine `E`.
---@type any
ElvUI = nil

-- HybridScrollFrame helpers (FrameXML/HybridScrollFrame.lua). HybridScrollFrameTemplate provides a
-- scrollFrame with a fixed pool of `buttons[]` recycled as the user scrolls. Used by Blizzard for
-- Friends list, Guild roster, Auction House search results, AddOn list, etc.

-- Create a pool of `numButtons` rows from an XML template, anchored vertically inside scrollChild.
---@param scrollFrame ScrollFrame
---@param buttonTemplate string
---@param initialPoint string?
---@param initialRelative string?
---@param initialPointX number?
---@param initialPointY number?
function HybridScrollFrame_CreateButtons(
    scrollFrame,
    buttonTemplate,
    initialPoint,
    initialRelative,
    initialPointX,
    initialPointY
)
end

-- Update the scroll bar's range + thumb size based on the total content height. Call after data
-- changes (rows added/removed/reordered) so the scrollbar reflects the new content.
---@param scrollFrame ScrollFrame
---@param totalHeight number
---@param displayedHeight number
function HybridScrollFrame_Update(scrollFrame, totalHeight, displayedHeight) end

-- Internal helper for the OnVerticalScroll script. Snaps the scroll offset to whole `buttonHeight`
-- steps + invokes `update` so the visible buttons re-fetch their data for the new offset.
---@param scrollFrame ScrollFrame
---@param offset number
---@param buttonHeight number
---@param update fun()
function HybridScrollFrame_OnVerticalScroll(scrollFrame, offset, buttonHeight, update) end

-- Current scroll offset measured in buttons (floor(scrollOffset / buttonHeight)). Use in the update
-- callback to map each visible button index to its data row.
---@param scrollFrame ScrollFrame
---@return integer offset
function HybridScrollFrame_GetOffset(scrollFrame)
    return 0
end

-- Programmatically scroll to a specific row index.
---@param scrollFrame ScrollFrame
---@param index integer
function HybridScrollFrame_ScrollToIndex(scrollFrame, index) end

-- Set the height of the scrollbar's invisible scroll area. Internal helper.
---@param scrollFrame ScrollFrame
---@param scroll number
function HybridScrollFrame_SetOffset(scrollFrame, scroll) end

-- Adjust the scrollbar's track length to leave space for top/bottom widgets (rare).
---@param scrollFrame ScrollFrame
---@param top number
---@param bottom number
function HybridScrollFrame_UpdateScrollBarPadding(scrollFrame, top, bottom) end

-- Hook used by OnLoad of the template; you generally don't call this directly.
---@param scrollFrame ScrollFrame
function HybridScrollFrame_OnLoad(scrollFrame) end

---@class StaticPopup : Frame
---@field data any  @arbitrary payload the popup handlers (OnAccept, OnAlt, ...) can read back

---@param which string
---@param text_arg1 any?
---@param text_arg2 any?
---@param data any?
---@return StaticPopup?
function StaticPopup_Show(which, text_arg1, text_arg2, data)
    return nil
end

---@param which string
function StaticPopup_Hide(which) end

---@type table<string, table>
StaticPopupDialogs = {}

-- Globally-named frames registered here get Escape-key dismissal courtesy of UIParent.
---@type string[]
UISpecialFrames = {}
---@type string
ACCEPT = "Accept"
---@type string
CANCEL = "Cancel"

-- Minimal AceLocale-3.0 + LibStub stub so the locale files + ns.L work under busted. The
-- default-locale table stores English; missing keys fall back to the key (as in-game).
local _aceLocaleStore = {}
local _aceLocale = {
    NewLocale = function(_, addon, _locale, isDefault)
        if not isDefault then
            return nil -- tests only register/use the default (enUS) locale
        end
        _aceLocaleStore[addon] = _aceLocaleStore[addon]
            or setmetatable({}, {
                __index = function(_, key)
                    return key
                end,
            })
        return _aceLocaleStore[addon]
    end,
    GetLocale = function(_, addon)
        return _aceLocaleStore[addon]
            or setmetatable({}, {
                __index = function(_, key)
                    return key
                end,
            })
    end,
}

---@param name string
---@return any
function LibStub(name)
    if name == "AceLocale-3.0" then
        return _aceLocale
    end
    return nil
end

min = math.min
max = math.max
format = string.format

-- ===== C_* namespaces (mock impls backed by WowMockFixtures) =====
---@class C_Timer
---@field After fun(seconds:number, callback:function):FunctionContainer
---@field NewTimer fun(seconds:number, callback:function):FunctionContainer
---@field NewTicker fun(seconds:number, callback:function, iterations:integer?):FunctionContainer
C_Timer = {
    After = function()
        return {}
    end,
    NewTimer = function()
        return {}
    end,
    NewTicker = function()
        return {}
    end,
}

---@class C_Item
---@field GetItemInfo fun(id:integer|string):string?, string?, integer?, integer?, integer?, string?, string?, integer?, string?, integer?
---@field GetItemSpell fun(id:integer):string?, integer?
---@field GetItemInfoInstant fun(id:integer|string):integer?, string?, string?, string?, integer?, integer?, integer?
---@field GetItemIconByID fun(id:integer):integer?
---@field GetItemCount fun(id:integer, includeBank:boolean?, includeCharges:boolean?):integer
---@field RequestLoadItemDataByID? fun(id:integer|string)
C_Item = {
    GetItemInfo = GetItemInfo,
    GetItemSpell = GetItemSpell,
    GetItemInfoInstant = GetItemInfoInstant,
    GetItemIconByID = GetItemIcon,
    GetItemCount = function(id)
        return WowMockFixtures.itemCounts[id] or 0
    end,
    RequestLoadItemDataByID = function() end,
}

---@class SpellCooldownInfo
---@field startTime number
---@field duration number
---@field isEnabled boolean
---@field modRate number

---@class C_Spell
---@field GetSpellInfo fun(id:integer):WowSpell?
---@field GetSpellSubtext fun(id:integer):string?
---@field GetSpellCooldown fun(id:integer):SpellCooldownInfo?
C_Spell = {
    -- The real C_Spell.GetSpellInfo returns a SpellInfo table; our WowSpell record carries
    -- the same field names (name, iconID, castTime, ...) so we hand it back directly.
    GetSpellInfo = function(id)
        return WowMockFixtures.spells[id]
    end,
    GetSpellSubtext = GetSpellSubtext,
    GetSpellCooldown = function()
        return { startTime = 0, duration = 0, isEnabled = true, modRate = 1 }
    end,
}

---@class C_SpellBook
---@field IsSpellKnown (fun(id:integer, bank:integer?):boolean)?
---@field IsSpellInSpellBook fun(id:integer, bank:integer?):boolean
---@field GetSpellBookItemName fun(index:integer, bank:integer):string?
C_SpellBook = {
    IsSpellInSpellBook = function(id)
        return IsSpellKnown(id)
    end,
    GetSpellBookItemName = function()
        return nil
    end,
}

Enum = {
    SpellBookSpellBank = { Player = 0, Pet = 1 },
    TooltipDataType = { Item = 0, Spell = 1 },
}

---@class TooltipData
---@field id integer?

---@class TooltipDataProcessor
---@field AddTooltipPostCall fun(dataType:integer, callback:fun(tooltip:GameTooltipFrame, data:TooltipData?))
TooltipDataProcessor = {
    AddTooltipPostCall = function() end,
}

---@class C_UnitAuras
---@field GetAuraDataByAuraInstanceID fun(unit:string, id:integer):AuraData?
---@field GetBuffDataByIndex fun(unit:string, index:integer, filter:string?):AuraData?
C_UnitAuras = {
    GetAuraDataByAuraInstanceID = function()
        return nil
    end,
    GetBuffDataByIndex = function()
        return nil
    end,
}

---@class C_Container
---@field GetItemCooldown fun(id:integer):number, number, integer?, number?
C_Container = {
    GetItemCooldown = function()
        return 0, 0, 0, nil
    end,
}

---@class C_AddOns
---@field GetAddOnMetadata fun(addon:string, field:string):string?
---@field IsAddOnLoaded fun(addon:string):boolean
C_AddOns = {
    GetAddOnMetadata = function()
        return nil
    end,
    IsAddOnLoaded = function()
        return false
    end,
}

---@type fun(addon:string):boolean
IsAddOnLoaded = function()
    return false
end

---@type fun(link:string):boolean?
function ChatEdit_InsertLink(link) end

---@type fun():EditBox?
function ChatEdit_GetActiveWindow() end

---@type fun(text:string?)
function ChatFrame_OpenChat(text) end

---@type EditBox?
ChatFrame1EditBox = nil

---@type fun(link:string, text:string?, button:string?, chatFrame:Frame?)
function SetItemRef(link, text, button, chatFrame) end

---@type fun(funcName:string, hook:function)
function hooksecurefunc(funcName, hook) end

---@type fun(event:string, filter:fun(chatFrame:Frame, event:string, msg:string, ...:any):boolean?, string?, ...)
function ChatFrame_AddMessageEventFilter(event, filter) end

---@class C_Engraving
---@field IsEngravingEnabled fun():boolean
C_Engraving = nil

---@class C_Secrets
C_Secrets = {}
---@return boolean hasSecretAuras
function C_Secrets.ShouldAurasBeSecret()
    return false
end
