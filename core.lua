---@type string
local addonName, ns = ...
local L = ns.L

BINDING_NAME_CONSUMABLETRACKER_TOGGLECOLLAPSE = L.BINDING_TOGGLE_COLLAPSE

---@type ConsumableTrackerUtils
local utils = ns.utils

--- One named config inside a character's profile. `id` is a stable integer (assigned on creation);
--- display order is the position in the `profiles` array, not the name.
---@class CTProfileEntry
---@field id integer
---@field name string
---@field buffs BuffConfig[]

--- The AceDB profile is per-character (keyed by character+realm — users never name it). It holds an
--- ordered list of named configs and which one is active (by id). The AceDBOptions panel still lets
--- you copy a whole character's profile onto another. All other settings, the window position, and
--- protection state stay per-character (not profiled).
---@class CTProfile
---@field active integer @id of the active config
---@field nextId integer @counter for the next config id
---@field profiles CTProfileEntry[] @configs in display order
---@field specProfiles table<integer, integer> @talent group (1=primary, 2=secondary) -> config id
---@field config ConsumableTrackerConfiguration @per-profile settings: sounds, anchors, positions, etc.
---@field trackedBuffs BuffConfig[]? @deprecated legacy v1 single buff list; folded into a profile by the 1.x migration

---@class AceDBObject
---@field profile CTProfile
---@field profiles table<string, CTProfile>
---@field global table
---@field SetProfile fun(self: AceDBObject, name: string)
---@field DeleteProfile fun(self: AceDBObject, name: string, silent?: boolean)
---@field GetProfiles fun(self: AceDBObject, tbl?: string[]): string[], integer
---@field GetCurrentProfile fun(self: AceDBObject): string
---@field CopyProfile fun(self: AceDBObject, name: string, silent?: boolean)
---@field ResetProfile fun(self: AceDBObject, noChildren?: boolean, noCallbacks?: boolean)
---@field RegisterCallback fun(target: any, event: string, method: string|function)

-- The active profile entry. Falls back to the first profile if `active` doesn't match one
-- (EnsureProfileShape + migration guarantee ≥1 profile, so this is non-nil in practice).
---@return CTProfileEntry
local function getActiveProfile()
    local p = ConsumableTrackerAddon.db.profile
    for _, e in ipairs(p.profiles) do
        if e.id == p.active then
            return e
        end
    end
    return p.profiles[1]
end

-- The active profile's configured tracked-buff list (what the user set up to track), NOT the buffs
-- currently applied to the character.
---@return BuffConfig[]
local function getTrackedBuffs()
    return getActiveProfile().buffs
end

---@param buffs BuffConfig[]
local function setTrackedBuffs(buffs)
    -- All edits land here on their way back to the active profile. Normalize as the very
    -- last step so single-id MultiItemBuffs with a redundant or wrong buff override are
    -- tidied away, while ones we don't have a mapping for keep the user's override.
    ns.Pure.NormalizeConfig(buffs)
    getActiveProfile().buffs = buffs
end

---@class ConsumableTrackerAddon : AceAddon-3.0,AceEvent-3.0,AceConsole-3.0,AceComm-3.0,AceSerializer-3.0
---@field addonState ConsumableTrackerState
---@field protectionPots table<integer, ProtectionPotion>
---@field frames UIElements
---@field db AceDBObject
-- AceEvent-3.0
---@field RegisterEvent fun(self:ConsumableTrackerAddon, event:string, method?:string|function, ...:any)
---@field UnregisterEvent fun(self:ConsumableTrackerAddon, event:string)
---@field UnregisterAllEvents fun(self:ConsumableTrackerAddon)
---@field SendMessage fun(self:ConsumableTrackerAddon, message:string, ...:any)
---@field RegisterMessage fun(self:ConsumableTrackerAddon, message:string, method?:string|function, ...:any)
---@field UnregisterMessage fun(self:ConsumableTrackerAddon, message:string)
-- AceConsole-3.0
---@field Print fun(self:ConsumableTrackerAddon, ...:any)
---@field Printf fun(self:ConsumableTrackerAddon, fmt:string, ...:any)
---@field RegisterChatCommand fun(self:ConsumableTrackerAddon, command:string, method:string|function, persist?:boolean)
---@field UnregisterChatCommand fun(self:ConsumableTrackerAddon, command:string)
-- AceComm-3.0
---@field SendCommMessage fun(self:ConsumableTrackerAddon, prefix:string, text:string, distribution:string, target:string?, prio:string?, callback:function?, callbackArg:any?)
---@field RegisterComm fun(self:ConsumableTrackerAddon, prefix:string, method:string|function?)
-- AceSerializer-3.0
---@field Serialize fun(self:ConsumableTrackerAddon, ...:any):string
---@field Deserialize fun(self:ConsumableTrackerAddon, str:string):boolean, any
-- Public CT profile API (mutates / reads the active CT profile)
---@field GetActiveProfile fun(self:ConsumableTrackerAddon):CTProfileEntry
---@field SaveProfileBuffs fun(self:ConsumableTrackerAddon, buffs:BuffConfig[])
---@field SetActiveConfig fun(self:ConsumableTrackerAddon, id:integer)
---@field CreateConfig fun(self:ConsumableTrackerAddon, name:string, seed:ProfileSeed)
---@field RenameConfig fun(self:ConsumableTrackerAddon, id:integer, newName:string)
---@field DeleteConfig fun(self:ConsumableTrackerAddon, id:integer)
---@field MoveConfig fun(self:ConsumableTrackerAddon, id:integer, delta:integer)
---@field AssignSpecProfile fun(self:ConsumableTrackerAddon, spec:integer, configId:integer?)
---@field EnsureProfileShape fun(self:ConsumableTrackerAddon)
---@field BuildDefaultConfig fun(self:ConsumableTrackerAddon):BuffConfig[]
-- Bar / row mutation API (operates on the active CT profile's buff list)
---@field AddRowFromCursor fun(self:ConsumableTrackerAddon)
---@field AddEnchantFromCursor fun(self:ConsumableTrackerAddon, slot:WeaponSlot)
---@field AddCursorToRow fun(self:ConsumableTrackerAddon, rowIndex:integer)
---@field AddIdToRow fun(self:ConsumableTrackerAddon, rowIndex:integer, key:string, id:integer, label:string?)
---@field RemoveTrackedEntry fun(self:ConsumableTrackerAddon, rowIndex:integer, id:integer)
---@field RemoveTrackedRow fun(self:ConsumableTrackerAddon, rowIndex:integer)
---@field MoveRow fun(self:ConsumableTrackerAddon, src:integer, dst:integer)
---@field ToggleRowHidden fun(self:ConsumableTrackerAddon, rowIndex:integer)
-- Profile sharing (AceComm payloads)
---@field ImportSharedProfile fun(self:ConsumableTrackerAddon, importName:string, buffs:BuffConfig[])
---@field ShareProfileToChat fun(self:ConsumableTrackerAddon, entry:CTProfileEntry)
-- UI surfaces (modal / panel toggles)
---@field ShowRowEditDialog fun(self:ConsumableTrackerAddon, rowIndex:integer)
---@field CloseRowEditDialog fun(self:ConsumableTrackerAddon)
---@field OpenSettings fun(self:ConsumableTrackerAddon)
---@field OpenBlizzardSettings fun(self:ConsumableTrackerAddon)
---@field CloseConfigForCombat fun(self:ConsumableTrackerAddon)
---@field IsConfigOpen fun(self:ConsumableTrackerAddon):boolean
---@field IsEditModeActive fun(self:ConsumableTrackerAddon):boolean
---@field ToggleEditMode fun(self:ConsumableTrackerAddon)
---@field ToggleCollapse fun(self:ConsumableTrackerAddon)
-- Cross-AceDB-profile lifecycle
---@field ReloadActiveProfile fun(self:ConsumableTrackerAddon)
---@field OnProfileListChanged fun(self:ConsumableTrackerAddon)
-- State + updates
---@field updateState fun(self:ConsumableTrackerAddon, row:integer, state:StateUpdate)
---@field statusBrokerTicker FunctionContainer?
---@field refreshEditMode fun()
---@field refreshProfileLabel fun()
-- Lifecycle (Ace + slash)
---@field OnInitialize fun(self:ConsumableTrackerAddon)
---@field OnEnable fun(self:ConsumableTrackerAddon)
---@field SlashCommand fun(self:ConsumableTrackerAddon, msg:string)
---@field PrintHelp fun(self:ConsumableTrackerAddon)
-- Event handlers (Ace event dispatch)
---@field PLAYER_ENTERING_WORLD fun(self:ConsumableTrackerAddon)
---@field PLAYER_REGEN_DISABLED fun(self:ConsumableTrackerAddon)
---@field PLAYER_REGEN_ENABLED fun(self:ConsumableTrackerAddon)
---@field BAG_UPDATE_DELAYED fun(self:ConsumableTrackerAddon)
---@field BAG_UPDATE_COOLDOWN fun(self:ConsumableTrackerAddon)
---@field GROUP_ROSTER_UPDATE fun(self:ConsumableTrackerAddon)
---@field PLAYER_EQUIPMENT_CHANGED fun(self:ConsumableTrackerAddon, _:string, slot:integer, hasCurrent:boolean)
---@field UNIT_AURA fun(self:ConsumableTrackerAddon, _:string, target:string, data:any)
---@field ADDON_RESTRICTION_STATE_CHANGED fun(self:ConsumableTrackerAddon, _:string, restrictionType:integer, state:integer)
---@field WEAPON_ENCHANT_CHANGED fun(self:ConsumableTrackerAddon)
---@field GET_ITEM_INFO_RECEIVED fun(self:ConsumableTrackerAddon, event:string, itemID:integer, success:boolean?)
---@field ACTIVE_TALENT_GROUP_CHANGED fun(self:ConsumableTrackerAddon)
---@field COMBAT_LOG_EVENT_UNFILTERED fun(self:ConsumableTrackerAddon)
---@field OnCursorChanged fun(self:ConsumableTrackerAddon)
-- Protections (defined in protections.lua)
---@field getAverageForProtection fun(self:ConsumableTrackerAddon, protectionPot:any):integer
---@field ResolveProtectionFromPotion fun(self:ConsumableTrackerAddon, protectionPotion:any):integer, integer

---@type ConsumableTrackerAddon
ConsumableTrackerAddon = LibStub("AceAddon-3.0"):NewAddon(
    "ConsumableTracker",
    "AceEvent-3.0",
    "AceConsole-3.0",
    "AceComm-3.0",
    "AceSerializer-3.0"
)

local spacing = 1 -- space between rows
-- Container width for the bar's time-remaining text. Measured against a sample timer
-- string at the configured font size so the container always fits its widest payload.
-- Reference is "00:00:00" so hour-scale formats (h:mm:ss) fit without truncation.
local durationMeasureFS
local function getDurationWidth()
    if not durationMeasureFS then
        durationMeasureFS = UIParent:CreateFontString(nil, "BACKGROUND")
        durationMeasureFS:Hide()
    end
    durationMeasureFS:SetFont(utils.NotoSans, ConsumableTrackerAddon.db.profile.config.barFontSize)
    durationMeasureFS:SetText("00:00:00")
    return math.ceil(durationMeasureFS:GetStringWidth()) + 2
end

--- This keeps track of the current state of the loaded configuration.
---@class ConsumableTrackerState
---@field didLoad boolean
---@field loadTimer FunctionContainer?
---@field pendingItems table<integer,true>?  @item IDs requested from the server that the config reload waits for
---@field itemWaitTimer FunctionContainer?  @gives up waiting on pendingItems after ITEM_WAIT_TIMEOUT
---@field itemWaitRetriesLeft integer?  @retriesLeft for the reload that follows the current wait
---@field countDebounce FunctionContainer?
---@field lastSoundPlayed number
---@field initAfterCombatEnds boolean
---@field auraInstances table<integer, integer>
---@field unknownRows table<integer, true> @buff rows built while auras were hidden, so the buff may or may not be active
---@field bars table<integer, BuffBarWrapper>
---@field spellIdToResolvedBuff table<integer, ResolvedBuff>
---@field enchantIdIdToResolvedBuff table<16|17, table<integer, ResolvedBuff>>
---@field resolvedConfiguration ResolvedRow[]
---@field requiresFrameUpdates boolean
---@field groupType 'solo'|'party'|'raid'
---@field windowDragActive boolean? @true while a drag/resize is in progress; nil otherwise

---@return 'raid'|'party'|'solo'
local function getGroupType()
    return ns.Pure.GetGroupType(IsInRaid(), IsInGroup())
end

-- Row wrappers are pooled by index across the entire session. Each pool slot is created
-- once and reused for whichever resolvedRow ends up at that index after a config reload.
-- The pool survives resetState; the addonState.bars field aliases this table so existing
-- iteration code keeps working unchanged. WoW Frames can't be freed, so reusing them is
-- the only way to avoid leaking on every config edit.
---@type BuffBarWrapper[]
local rowPool = {}

-- Stops waiting for item data (awaitItems): cancels the timeout and the event.
local function cancelItemWait()
    local s = ConsumableTrackerAddon.addonState
    if s.itemWaitTimer then
        s.itemWaitTimer:Cancel()
        s.itemWaitTimer = nil
    end
    if s.pendingItems then
        s.pendingItems = nil
        ConsumableTrackerAddon:UnregisterEvent("GET_ITEM_INFO_RECEIVED")
    end
end

local function resetState()
    if ConsumableTrackerAddon.addonState then
        local s = ConsumableTrackerAddon.addonState
        -- Stop per-bar tickers + pulse animation but keep the frames alive in the pool.
        -- Also clear the cached display state. updateState gates redraws (icon, name,
        -- tooltip, duration, ...) by comparing incoming values against the cache, so a
        -- pool slot reused for a different row at the same index would otherwise keep
        -- stale data (e.g. the previous row's tooltip text or charges count) until
        -- something happens to overwrite each field individually.
        for _, b in pairs(s.bars) do
            b.bar:SetScript("OnUpdate", nil)
            b.state.duration = nil
            b.state.lastWholeSecond = 0
            b.state.belowThreshold = nil
            b.state.tooltipText = nil
            b.state.itemCount = nil
            b.state.charges = nil
            b.state.protection = nil
            b.state.name = ""
            b.state.icon = nil
            b.state.value = 0
            if b.iconGlowAnim then
                b.iconGlowAnim:Stop()
            end
            b:Hide()
        end

        if s.countDebounce then
            s.countDebounce:Cancel()
            s.countDebounce = nil
        end
        cancelItemWait()
        if s.loadTimer then
            s.loadTimer:Cancel()
            s.loadTimer = nil
        end
    end
    ---@type ConsumableTrackerState
    ConsumableTrackerAddon.addonState = {
        didLoad = false,
        lastSoundPlayed = 0,
        initAfterCombatEnds = false,
        requiresFrameUpdates = false,
        auraInstances = {},
        unknownRows = {},
        bars = rowPool,
        spellIdToResolvedBuff = {},
        enchantIdIdToResolvedBuff = {
            [utils.ENCHANT_SLOT_MAINHAND] = {},
            [utils.ENCHANT_SLOT_OFFHAND] = {},
        },
        resolvedConfiguration = {},
        groupType = getGroupType(),
    }
end

--- The per-row edit modal. Fields needed by code outside its build closure are typed here so
--- callers don't have to inline-cast. Internal widgets the closure stamps onto the frame are
--- accessed only inside that scope and stay untyped.
---@class RowEditDialog : Frame
---@field activeRow BuffConfig?
---@field hideBox CheckButton

--- The manual-add (item/spell by ID) dialog. The submit closure + type-dropdown both touch
--- `selectedType` and `resolveState`, and the OnMouseDown handler reads `idBox`/`status`, so
--- typing them here keeps those accesses lint-clean without inline casts.
---@class AddManualSpellDialog : Frame
---@field selectedType 'spell'|'item'|'enchant'
---@field selectedSlot WeaponSlot?
---@field resolveState ResolveState
---@field idBox EditBox
---@field status FontString
---@field typeDd Frame
---@field mhBox CheckButton
---@field ohBox CheckButton
---@field mergeBox CheckButton

---@class UIElements
---@field mainConsumablesContainer Frame
---@field buffContainer Frame
---@field emptyMessage FontString
---@field dropZone Frame
---@field enchantDropZone Frame
---@field editButtonTexture Texture
---@field editGlow Texture
---@field editGlowAnim AnimationGroup
---@field minimizeButtonTexture Texture
---@field resizeButton Button
---@field headerRow Frame
---@field rowEditDialog RowEditDialog?  @per-row edit modal (created lazily on first open; reused after)
---@field profileLabel ProfileLabel

-- The per-character config state that gets persisted.
---@class ConsumableTrackerWindowPosition
---@field x number
---@field y number
---@field width number? @deprecated migrated to config.windowWidth
---@field anchor string?

---@class ConsumableTrackerConfiguration
---@field alarmSound string
---@field alarmChannel string
---@field playWarningAudio boolean
---@field hideInCombat boolean
---@field remainingTimeWarning integer
---@field warnInChat boolean
---@field rowSize integer
---@field rightAlign boolean
---@field mainAnchor 'TOPLEFT'|'BOTTOMLEFT'
---@field showIdOnTooltip boolean
---@field initialProtectionValue 'min'|'avg'|'max'
---@field protectionPotionMode 'auto'|'amount'|'both'
---@field protectionPortionWarning number
---@field itemIconSize integer
---@field popoutOwnedOnly boolean
---@field barFontSize integer
---@field onlyShowMissingOrWarning boolean
---@field mainVisibility 'always'|'raid_party'|'raid'|'databar'
---@field lockTracker boolean
---@field autoSwitchSpecOnProfile boolean @per-char: when picking a profile bound to another spec, auto-swap the active talent group
---@field collapsed boolean
---@field trackedBuffs BuffConfig[]? @deprecated legacy single-config buffs; migrated into the active profile
---@field version integer?
---@field minimap any
---@field windowPosition ConsumableTrackerWindowPosition
---@field windowWidth integer @wanted width; windowMinWidth can make the window wider

---@class ResolvedEnchant
---@field id integer
---@field duration integer
---@field charges integer?
---@field imbue boolean? @WoW Forever: occupies the imbue slot, so it stacks with oils and stones

---@class ResolvedSpell
---@field spellID integer
---@field name string
---@field icon integer
---@field isUseable boolean
---@field knownById boolean

---@class ResolvedItem
---@field itemID integer
---@field name string
---@field icon integer
---@field count integer|nil
---@field equipmentSlot integer|nil

---@class ResolvedBuff
---@field row integer
---@field spell ResolvedSpell|nil
---@field enchant ResolvedEnchant|nil
---@field item ResolvedItem|ResolvedItem[]|nil
---@field isMultiItem boolean

---@class ResolvedRow
---@field name string
---@field warning number?
---@field enchantSlot 16|17|nil
---@field buffs ResolvedBuff[]
---@field totalItemCount integer|nil
---@field isSelected boolean
---@field isMissingOrBelowWarning boolean
---@field clickable boolean
---@field minimum number? @items/enchants/buffs+ingredient: count >= this colors the inactive row green
---@field ingredientItem ResolvedItem? @buffs rows only: reagent consumed by the spell, resolved from the raw `ingredient` config field at validation time

---- Types for raw config to persist, i.e. user input.
---@class BuffEnchant
---@field item integer
---@field id integer
---@field duration integer|nil

---@class MultiItemBuff
---@field ids integer[]
---@field buff integer

---@class BuffConfig
---@field name string
---@field warning number?
---@field buffs integer[]|nil
---@field items (integer|MultiItemBuff)[]|nil  -- ordered array of itemIDs (bare) or multi-item bags
---@field enchants integer[]|nil  -- bare enchant-item IDs or imbue-spell IDs
---@field slot WeaponSlot|nil
---@field hidden boolean|nil
---@field clickable boolean|nil  -- defaults to true; when false, clicking an item prints an error instead of using it
---@field minimum number|nil  -- items/enchants: when the row's count >= this, the inactive row is colored green. On buffs rows it pairs with `ingredient`.
---@field ingredient integer|nil  -- buffs rows only: itemID consumed when the spell is cast (e.g. reagents); count drives `minimum` and the row's `(count)` label
---@field enchant WeaponSlot|nil @deprecated  legacy field (config version < 2), migrated to `slot`
---- End user input

---@class BarDuration
---@field duration integer
---@field expirationTime number

---@class PoisonCharges
---@field remaining integer
---@field maximum integer

--- State can is retained for each bar; a subset of the update entry.
--- Some of these are required when passing partial updates to the bar.
---@class BarState
---@field icon integer|nil
---@field name string
---@field itemCount integer?
---@field duration BarDuration?
---@field charges PoisonCharges?
---@field protection ProtectionState|nil
---@field value number
---@field lastWholeSecond integer
---@field belowThreshold boolean|nil
---@field tooltipText string?

---@class ProtectionState : ProtectionStateLike

--- State we pass as an update to modify BarState
---@class StateUpdate : BarState
---@field spellId integer|nil
---@field name string|nil
---@field itemId number|nil
---@field fullBar boolean|nil
---@field tooltip string|nil
---@field textColor Color|nil
---@field desaturateIcon boolean|nil
---@field value nil -- cannot be passed as update
---@field lastWholeSecond nil -- cannot be passed as update
---@field belowThreshold nil -- cannot be passed as update

--- Per-input async-resolve state used by the row-edit modal's resolveWithRetry helper.
--- Both the ID input and the ingredient input keep their own instance so retries don't
--- collide across fields.
---@class ResolveState
---@field lastAttempt integer?      @id of the last attempt; set after first failed sync resolve
---@field retryTimer FunctionContainer?  @scheduled retry, cleared when fired or aborted

--- Opts bag for resolveWithRetry.
---@class ResolveOpts
---@field id integer
---@field state ResolveState
---@field tryFn fun(id:integer):any, string?  @returns (value, errKind?); both nil = retry signal
---@field onResolved fun(value:any)
---@field onError fun(err:string?)            @nil err = "exhausted retries / invalid", non-nil = specific kind
---@field onLooking fun()
---@field stillRelevant fun():boolean?        @optional: if returns false at retry time, the retry is aborted

---@class BuffBarWrapper : Frame
---@field bar BuffStatusBar
---@field absorbBar BuffStatusBar
---@field itemContainer ItemContainer
---@field state BarState
---@field index integer
---@field hoverFrame Frame
---@field selectionToggle SelectionToggle
---@field iconGlow Texture           @edit-mode only: pulsing border on the row icon
---@field iconGlowAnim AnimationGroup
---@field iconHolder Frame
---@field textFrame Frame             @holds bar.text; resized with rowSize so the label stays vertically centered
---@field durationFrame Frame         @holds bar.durationText; resized with rowSize for the same reason
---@field hoverTint Texture           @edit-mode only: white wash on the bar to signal "clickable row"
---@field activeRow ResolvedRow       @live row data set by updateBar; used by button closures
---@field lastBarCount integer?       @last barCount we baked into the secure _onenter/_onleave snippets
---@field lastClickable boolean?      @last clickable state baked into the secure hover snippets; gates foldout

---@class SelectionToggle : Button
---@field slash Texture               @"off" overlay; visibility flipped by SetSlashShown
---@field isOn boolean                @latest value handed in by updateBar; read by the tooltip handler
---@field setSlashShown fun(self:SelectionToggle, on:boolean)

---@class BuffStatusBar : StatusBar
---@field text FontString
---@field durationText FontString
---@field texture Texture

---@class BarButton : Button
---@field countString FontString?
---@field icon Texture
---@field cooldown Cooldown
---@field EnableHighlight fun(self:BarButton)

---@class RowEditCellButton : Frame
---@field iconInfo RowEditCell?
---@field tex Texture
---@field hover Texture
---@field border Texture
---@field groupBg Texture
---@field groupTint Texture
---@field deleteX Button

---@class ItemContainer : Frame
---@field buttons table<string, BarButton>  @current-load lookup keyed "item:<itemID>" / "spell:<spellID>" (an item and a spell can share an ID); rebuilt per updateBar
---@field btnPool BarButton[]                @sub-pool of buttons indexed by slot; reused across loads

local function determineVisibility()
    local visible = ns.Pure.ShouldBeVisible(
        ConsumableTrackerAddon.db.profile.config.mainVisibility,
        ConsumableTrackerAddon.addonState.groupType
    )
    if ConsumableTrackerAddon.frames.mainConsumablesContainer:IsShown() and not visible then
        ConsumableTrackerAddon.frames.mainConsumablesContainer:Hide()
    elseif not ConsumableTrackerAddon.frames.mainConsumablesContainer:IsShown() and visible then
        ConsumableTrackerAddon.frames.mainConsumablesContainer:Show()
    end
end

---@param wrapper BuffBarWrapper
---@param rightAlign boolean
---@param showProtectionBar boolean
local function setConstraintsForProtectionBar(wrapper, rightAlign, showProtectionBar)
    wrapper.bar:ClearAllPoints()
    wrapper.absorbBar:ClearAllPoints()

    local protectionHeight = showProtectionBar and 6 or 0
    if rightAlign then
        wrapper.bar:SetPoint(
            "TOPRIGHT",
            wrapper,
            "TOPRIGHT",
            -(ConsumableTrackerAddon.db.profile.config.rowSize + 1),
            -spacing
        )
        wrapper.bar:SetPoint("BOTTOMLEFT", wrapper, "BOTTOMLEFT", 0, protectionHeight or 0)
    else
        wrapper.bar:SetPoint(
            "TOPLEFT",
            wrapper,
            "TOPLEFT",
            ConsumableTrackerAddon.db.profile.config.rowSize + 1,
            -spacing
        )
        wrapper.bar:SetPoint("BOTTOMRIGHT", wrapper, "BOTTOMRIGHT", 0, protectionHeight or 0)
    end

    wrapper.absorbBar:SetPoint("RIGHT", wrapper.bar, "RIGHT", 0, 0)
    wrapper.absorbBar:SetPoint("BOTTOM", wrapper, "BOTTOM", 0, 0)

    if showProtectionBar then
        wrapper.absorbBar:SetPoint("TOPLEFT", wrapper.bar, "BOTTOMLEFT", 0, 0)
        wrapper.absorbBar:Show()
    else
        wrapper.absorbBar:SetHeight(0)
        wrapper.absorbBar:Hide()
    end
end

-- Edit mode: master switch for the add/remove/reorder UI. Session-only (not persisted),
-- module-local so it survives addonState resets across config reloads and is reachable by
-- the combat handler that auto-exits it.
local editModeActive = false

---@type fun(buffs: BuffConfig[])
local removeMisplacedEnchants

-- Forward declarations for cursor-anchored dropdowns + the manual-spell dialog. Bodies
-- live further down the file (they need resolveItemBuff/School + commitDrop), but the
-- header-bar widgets and the gear-menu init capture these in closures up here.
---@type fun()
local showProfilesDropdown
---@type fun()
local showSettingsDropdown
---@type fun()
local showAddManualSpellDialog
-- Lazy singleton for the manual-add dialog. Declared up here so close-on-exit code paths
-- (combat entry, edit-mode toggle off) can hide it without needing later-defined locals.
---@type AddManualSpellDialog?
local addManualSpellFrame

-- Edit-mode per-row toggle icons: stock game textures (reliable) with a red slash overlaid
-- when the toggle is off.
local ICON_VISIBILITY = "Interface\\Common\\UI-Searchbox-Icon" -- looking glass
local ICON_SLASH = "Interface\\Buttons\\UI-GroupLoot-Pass-Up" -- red slash (off state)

local TOGGLE_GREY = { r = 0.6, g = 0.6, b = 0.6 }

--- Apply the shared drop-zone look (tinted backdrop + border + centered label) and a
--- hover highlight. Frame must be created with the "BackdropTemplate". Defaults to a green
--- "add" tint; pass a Color (e.g. the enchant blue) to override. If `hoverText` is given,
--- the label swaps to it while hovered.
---@param frame Frame
---@param labelText string
---@param color Color?
---@param hoverText string?
local function styleDropZone(frame, labelText, color, hoverText)
    color = color or { r = 0, g = 1, b = 0 }
    frame:SetBackdrop({
        bgFile = "Interface/Tooltips/UI-Tooltip-Background",
        edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    frame:SetBackdropColor(color.r * 0.4, color.g * 0.4, color.b * 0.4, 0.6)
    frame:SetBackdropBorderColor(color.r, color.g, color.b, 0.8)
    frame:EnableMouse(true)
    frame:Hide()

    local label = frame:CreateFontString(nil, "OVERLAY")
    label:SetFont(utils.NotoSans, 9)
    -- Constrain to the frame width so long labels truncate with an ellipsis instead of
    -- overflowing the container. CENTER justification keeps text centered when it fits.
    label:SetPoint("LEFT", frame, "LEFT", 6, 0)
    label:SetPoint("RIGHT", frame, "RIGHT", -6, 0)
    label:SetTextColor(1, 1, 1)
    label:SetJustifyH("CENTER")
    label:SetWordWrap(false)
    label:SetText(labelText)

    -- Always light up the backdrop on hover so the zone reads as clickable. The label-swap
    -- ("Drop here to add") only fires when the cursor is carrying a droppable item/spell;
    -- otherwise the default label sticks around.
    frame:HookScript("OnEnter", function(self)
        self:SetBackdropColor(color.r * 0.75, color.g * 0.75, color.b * 0.75, 0.9)
        self:SetBackdropBorderColor(color.r, color.g, color.b, 1)
        local cursorType = GetCursorInfo()
        if hoverText and (cursorType == "item" or cursorType == "spell") then
            label:SetText(hoverText)
        end
    end)
    frame:HookScript("OnLeave", function(self)
        self:SetBackdropColor(color.r * 0.4, color.g * 0.4, color.b * 0.4, 0.6)
        self:SetBackdropBorderColor(color.r, color.g, color.b, 0.8)
        label:SetText(labelText)
    end)
end

-- Drag-to-reorder state. The source index is the row currently being dragged (nil between
-- drags). The ghost frame is lazy-created on first drag and reused; we only hide/show + swap
-- the icon texture between drags so we don't churn frames on every reorder.
---@type integer?
local rowDragSrcIndex
---@type Frame?
local rowDragGhost
---@type Texture?
local rowDragGhostTex

local function hideRowDragGhost()
    if rowDragGhost then
        rowDragGhost:Hide()
    end
end

local function showRowDragGhost(iconTex)
    if not rowDragGhost then
        local ghost = CreateFrame("Frame", nil, UIParent)
        ghost:SetFrameStrata("TOOLTIP")
        ghost:SetSize(32, 32)
        local tex = ghost:CreateTexture(nil, "ARTWORK")
        tex:SetAllPoints(true)
        tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        tex:SetVertexColor(0.8, 0.8, 0.8, 0.75)
        ghost:SetScript("OnUpdate", function(self)
            local x, y = GetCursorPosition()
            local scale = UIParent:GetEffectiveScale()
            self:ClearAllPoints()
            self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
        end)
        rowDragGhost = ghost
        rowDragGhostTex = tex
    end
    if iconTex and rowDragGhostTex then
        rowDragGhostTex:SetTexture(iconTex)
    end
    rowDragGhost:Show()
end

-- Module-scope button helpers. These take `wrapper` as a leading param and read live
-- per-load state from `wrapper.activeRow` (the ResolvedRow set by updateBar). The wrapper
-- + pool slot index are stable across config reloads, so any closure that captures the
-- wrapper or its index keeps working when the pool reuses a slot for a different row.

---@param wrapper BuffBarWrapper
---@param idx integer
---@return BarButton
local function createBtnPoolSlot(wrapper, idx)
    ---@class BarButton
    ---@field editBlocker Frame
    ---@field wrapper BuffBarWrapper
    local parent = wrapper.iconHolder
    local btn = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate,SecureHandlerEnterLeaveTemplate")
    btn.wrapper = wrapper
    local itemSize = ConsumableTrackerAddon.db.profile.config.itemIconSize
    btn:SetSize(itemSize, itemSize)
    local yOffset = math.floor((idx - 1) / 3) * itemSize
    local xOffset = ((idx - 1) % 3) * itemSize
    btn:SetPoint("TOPLEFT", parent, "TOPLEFT", xOffset, -yOffset)
    btn:EnableMouse(true)
    -- Left uses the item/spell (secure type1); right-up has no action (no type2). Both left down
    -- and up are registered: SecureActionButton_OnClick acts on the one ActionButtonUseKeyDown
    -- selects (down when 1, up when 0) and ignores the other, like Blizzard's action buttons.
    btn:RegisterForClicks("LeftButtonDown", "LeftButtonUp", "RightButtonUp")
    btn:SetFrameStrata("HIGH")

    btn.cooldown = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
    btn.cooldown:SetAllPoints()

    function btn:EnableHighlight()
        btn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
    end

    local i = btn:CreateTexture(nil, "ARTWORK")
    i:SetAllPoints()
    btn.icon = i

    local countText = btn:CreateFontString(nil, "OVERLAY")
    countText:SetFont(utils.NotoSans, 11, "OUTLINE")
    countText:SetPoint("BOTTOMRIGHT", -3, 2)
    countText:SetJustifyH("RIGHT")
    countText:SetShadowOffset(-1, -1)
    countText:SetShadowColor(0, 0, 0, 1)
    countText:Hide()
    btn.countString = countText

    -- Edit-mode click blocker: a mouse-grabbing overlay shown in edit mode so the secure
    -- button underneath can't be triggered while editing. Non-secure, so it's safe to
    -- show/hide in combat (unlike changing the button's secure attributes). Left-click on
    -- the blocker opens the row's edit modal — gives the foldout icons the same edit
    -- affordance as the row icon itself. Wrapper's pool index is stable across loads.
    local blocker = CreateFrame("Frame", nil, btn)
    blocker:SetAllPoints(btn)
    blocker:SetFrameStrata("HIGH")
    blocker:EnableMouse(true)
    blocker:Hide()
    blocker:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" and editModeActive then
            ConsumableTrackerAddon:ShowRowEditDialog(wrapper.index)
        end
    end)
    -- Drag-to-reorder also has to work when the user grabs a foldout icon instead of the
    -- row's main bar. Without this, OnDragStart never fires here and the gesture is
    -- treated as a plain click, which opens the row-edit modal of the source row.
    blocker:RegisterForDrag("LeftButton")
    blocker:SetScript("OnDragStart", function()
        if not editModeActive then
            return
        end
        rowDragSrcIndex = wrapper.index
        local iconTex = wrapper.bar.texture and wrapper.bar.texture:GetTexture()
        showRowDragGhost(iconTex)
    end)
    blocker:SetScript("OnDragStop", hideRowDragGhost)
    blocker:SetScript("OnReceiveDrag", function()
        local src = rowDragSrcIndex
        rowDragSrcIndex = nil
        hideRowDragGhost()
        if not editModeActive or not src or src == wrapper.index then
            return
        end
        ConsumableTrackerAddon:MoveRow(src, wrapper.index)
    end)
    btn.editBlocker = blocker

    return btn
end

---@param btn BarButton
---@param idx integer
---@param item ResolvedItem
---@param enchantSlot 16|17|nil
---@param clickable boolean
local function applyItemBtn(btn, idx, item, enchantSlot, clickable)
    -- Reposition for this slot (idx may shift between loads even for the same pool entry).
    local itemSize = ConsumableTrackerAddon.db.profile.config.itemIconSize
    btn:SetSize(itemSize, itemSize)
    btn:ClearAllPoints()
    local yOffset = math.floor((idx - 1) / 3) * itemSize
    local xOffset = ((idx - 1) % 3) * itemSize
    btn:SetPoint("TOPLEFT", btn.wrapper.iconHolder, "TOPLEFT", xOffset, -yOffset)

    -- Wipe secure attrs from any previous use of this pool slot, then re-apply.
    btn:SetAttribute("type1", nil)
    btn:SetAttribute("macrotext", nil)
    btn:SetAttribute("spell", nil)
    btn:SetAttribute("item", nil)

    if clickable then
        btn:SetAttribute("type1", "macro")
        local macro = "/use item:" .. item.itemID
        if enchantSlot ~= nil then
            macro = macro .. "\n/use " .. enchantSlot
        end
        btn:SetAttribute("macrotext", macro)
    end
    btn:SetAttribute("item", item.itemID) -- used to fetch cooldown for item, not for using it!

    btn.icon:SetTexture(item.icon)
    btn.icon:SetDesaturated(false)
    btn.countString:SetText(tostring(item.count or 0))
    btn.countString:Show()

    btn:ClearHighlightTexture()

    local itemID = item.itemID
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        GameTooltip:SetItemByID(itemID)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

---@param btn BarButton
---@param idx integer
---@param spell ResolvedSpell
---@param clickable boolean
local function applySpellBtn(btn, idx, spell, clickable)
    local itemSize = ConsumableTrackerAddon.db.profile.config.itemIconSize
    btn:SetSize(itemSize, itemSize)
    btn:ClearAllPoints()
    local yOffset = math.floor((idx - 1) / 3) * itemSize
    local xOffset = ((idx - 1) % 3) * itemSize
    btn:SetPoint("TOPLEFT", btn.wrapper.iconHolder, "TOPLEFT", xOffset, -yOffset)

    btn:SetAttribute("type1", nil)
    btn:SetAttribute("macrotext", nil)
    btn:SetAttribute("spell", nil)
    btn:SetAttribute("item", nil)

    if clickable then
        btn:SetAttribute("type1", "spell")
        btn:SetAttribute("spell", spell.knownById and spell.spellID or spell.name)
    end

    btn.icon:SetTexture(spell.icon)
    btn.icon:SetDesaturated(false)
    btn.countString:Hide()
    btn:EnableHighlight()

    local spellID = spell.spellID
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        GameTooltip:SetSpellByID(spellID)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

-- Per-load button rebuild. Walks the row's buffs in the same order as before, reusing
-- pool slots from wrapper.itemContainer.btnPool and creating new ones lazily.
---@param wrapper BuffBarWrapper
---@param resolvedRow ResolvedRow
---@return integer btnCount  @number of slots actually populated
local function applyBarButtons(wrapper, resolvedRow)
    local itemContainer = wrapper.itemContainer
    local btnPool = itemContainer.btnPool
    -- Per-load lookup is rebuilt from scratch; reuse the existing table so any held
    -- references stay valid (e.g. inside refreshEditMode iteration).
    local buttonsLookup = itemContainer.buttons
    for k in pairs(buttonsLookup) do
        buttonsLookup[k] = nil
    end

    local k = 0
    for _, buff in ipairs(resolvedRow.buffs) do
        -- Items without an on-use spell are valid checklist entries (count + minimum) but
        -- nothing in the foldout would do anything on click, so skip rendering them.
        -- Enchant rows carry the use-trigger on buff.enchant instead of buff.spell, so
        -- accept either signal.
        if buff.item ~= nil and (buff.spell ~= nil or buff.enchant ~= nil) then
            if buff.isMultiItem then
                ---@cast buff ResolvedBuff
                for _, item in ipairs(buff.item) do
                    k = k + 1
                    local btn = btnPool[k]
                    if not btn then
                        btn = createBtnPoolSlot(wrapper, k)
                        btnPool[k] = btn
                    end
                    applyItemBtn(btn, k, item, resolvedRow.enchantSlot or item.equipmentSlot, resolvedRow.clickable)
                    buttonsLookup["item:" .. item.itemID] = btn
                    btn:Show()
                end
            else
                k = k + 1
                local btn = btnPool[k]
                if not btn then
                    btn = createBtnPoolSlot(wrapper, k)
                    btnPool[k] = btn
                end
                ---@cast buff ResolvedBuff
                local item = buff.item
                ---@cast item ResolvedItem
                applyItemBtn(btn, k, item, resolvedRow.enchantSlot or item.equipmentSlot, resolvedRow.clickable)
                buttonsLookup["item:" .. item.itemID] = btn
                btn:Show()
            end
        elseif buff.spell and buff.spell.isUseable then
            k = k + 1
            local btn = btnPool[k]
            if not btn then
                btn = createBtnPoolSlot(wrapper, k)
                btnPool[k] = btn
            end
            applySpellBtn(btn, k, buff.spell, resolvedRow.clickable)
            buttonsLookup["spell:" .. buff.spell.spellID] = btn
            btn:Show()
        end
    end

    -- Hide leftover pool slots from larger previous loads. They keep their frames + secure
    -- attrs (wiped on next reuse), so future loads don't leak.
    for i = k + 1, #btnPool do
        local btn = btnPool[i]
        btn:Hide()
        btn:ClearHighlightTexture()
        btn:SetScript("OnEnter", nil)
        btn:SetScript("OnLeave", nil)
    end

    return k
end

-- Lays out a row's fold-out in config order and sizes it to the buttons shown; popoutOwnedOnly
-- hides items the player has none of. Edit mode always shows every button, so drag-to-reorder
-- maps to slots. Moving and hiding secure buttons is blocked in combat; PLAYER_REGEN_ENABLED
-- lays them out again. An open fold-out is left alone so buttons don't move under the cursor;
-- it's laid out on hide, including when a parent hides it (IsVisible, not IsShown, so that hide
-- isn't skipped).
---@param wrapper BuffBarWrapper
local function layoutFoldout(wrapper)
    if InCombatLockdown() or (not editModeActive and wrapper.itemContainer:IsVisible()) then
        return
    end
    local config = ConsumableTrackerAddon.db.profile.config
    local iconSize = config.itemIconSize
    local itemContainer = wrapper.itemContainer

    -- In-use buttons are the pool slots in the lookup; pool order is config order.
    ---@type table<BarButton,true>
    local inUse = {}
    for _, btn in pairs(itemContainer.buttons) do
        inUse[btn] = true
    end
    local showAll = editModeActive or not config.popoutOwnedOnly
    local shown = 0
    for _, btn in ipairs(itemContainer.btnPool) do
        if inUse[btn] then
            local itemID = btn:GetAttribute("item") -- nil on spell buttons, which are always shown
            local show = showAll or not itemID or C_Item.GetItemCount(itemID, false, true) > 0
            if show then
                btn:ClearAllPoints()
                btn:SetPoint(
                    "TOPLEFT",
                    wrapper.iconHolder,
                    "TOPLEFT",
                    (shown % 3) * iconSize,
                    -math.floor(shown / 3) * iconSize
                )
                shown = shown + 1
            end
            btn:SetShown(show)
        end
    end

    -- popoutOwnedOnly with nothing owned: the hover snippet skips opening an empty fold-out.
    wrapper.hoverFrame:SetAttribute("ctEmpty", shown == 0 and "true" or "false")

    local gridWidth = math.min(shown, 3) * iconSize
    local gridHeight = math.ceil(shown / 3) * iconSize
    wrapper.iconHolder:SetSize(gridWidth, gridHeight)
    if not editModeActive then
        itemContainer:SetSize(gridWidth, gridHeight) -- refreshEditMode sizes it in edit mode
    end
end

local function layoutAllFoldouts()
    for _, wrapper in pairs(ConsumableTrackerAddon.addonState.bars) do
        layoutFoldout(wrapper)
    end
end

---One-time creation of a pool slot wrapper. Builds every persistent frame + texture that
---a row uses; per-load mutation lives in updateBar. Initial right-align-dependent anchors
---use the current config as a default, and updateBar re-anchors when rightAlign flips.
---@param index integer The pool slot index (also the row index it's used for at any load)
---@return BuffBarWrapper
local function createBar(index)
    local rightAlign = ConsumableTrackerAddon.db.profile.config.rightAlign
    ---@type BuffBarWrapper
    local wrapper = CreateFrame("Frame", nil, ConsumableTrackerAddon.frames.buffContainer)
    wrapper.index = index

    ---@type BuffStatusBar
    wrapper.bar = CreateFrame("StatusBar", nil, wrapper)

    wrapper.bar.texture = wrapper.bar:CreateTexture(nil, "ARTWORK")
    wrapper.bar.texture:SetSize(
        ConsumableTrackerAddon.db.profile.config.rowSize - (spacing / 2),
        ConsumableTrackerAddon.db.profile.config.rowSize - (spacing / 2)
    )

    if rightAlign then
        wrapper.bar.texture:SetPoint("RIGHT", wrapper, "RIGHT")
    else
        wrapper.bar.texture:SetPoint("LEFT", wrapper, "LEFT")
    end

    wrapper.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
    wrapper.bar:SetMinMaxValues(0, 1)
    wrapper.bar:SetValue(0)
    wrapper.bar:SetStatusBarColor(utils.ActiveBarColor.r, utils.ActiveBarColor.g, utils.ActiveBarColor.b)

    -- Hover tint shown only in edit mode: a white wash over the bar that signals "clickable
    -- row" without changing the underlying status color.
    local hoverTint = wrapper.bar:CreateTexture(nil, "OVERLAY")
    hoverTint:SetAllPoints(wrapper.bar)
    hoverTint:SetColorTexture(1, 1, 1, 0.18)
    hoverTint:Hide()
    wrapper.hoverTint = hoverTint

    -- textFrame mirrors durationFrame's setup (no SetClipsChildren) so a parent Hide()/Show()
    -- cycle from hideInCombat doesn't leave a stale clip rect with bar.text rendering blank.
    -- The FontString below is bound LEFT+RIGHT to textFrame and SetWordWrap(false), which
    -- gives self-truncation for long names without needing the parent to clip.
    local textFrame = CreateFrame("Frame", nil, wrapper.bar)
    textFrame:SetHeight(ConsumableTrackerAddon.db.profile.config.rowSize)
    textFrame:SetPoint("LEFT", wrapper.bar, "LEFT", 0, 0)
    wrapper.textFrame = textFrame

    wrapper.bar.text = textFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    wrapper.bar.text:SetFont(utils.NotoSans, ConsumableTrackerAddon.db.profile.config.barFontSize)
    wrapper.bar.text:SetPoint("LEFT", textFrame, "LEFT", 4, 0)
    wrapper.bar.text:SetPoint("RIGHT", textFrame, "RIGHT", 0, 0)
    wrapper.bar.text:SetWordWrap(false)
    wrapper.bar.text:SetJustifyH("LEFT")
    wrapper.bar.text:SetTextColor(1, 1, 1, 1)

    -- When the bar gets compact enough that only the ellipsis would render, just hide the
    -- FontString — a lone "." is uglier than no text. Threshold is roughly the width needed
    -- for two characters of NotoSans 8, which covers "..." plus the 4px LEFT inset.
    textFrame:SetScript("OnSizeChanged", function(_, width)
        if width >= 14 then
            wrapper.bar.text:Show()
        else
            wrapper.bar.text:Hide()
        end
    end)

    -- duration frame is used to cover the title when collapsing the columns
    local durationFrame = CreateFrame("Frame", nil, wrapper.bar)
    durationFrame:SetSize(getDurationWidth(), ConsumableTrackerAddon.db.profile.config.rowSize)
    durationFrame:SetPoint("RIGHT", wrapper.bar, "RIGHT", -6, 0)
    wrapper.durationFrame = durationFrame

    wrapper.bar.durationText = durationFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    wrapper.bar.durationText:SetFont(utils.NotoSans, ConsumableTrackerAddon.db.profile.config.barFontSize)
    wrapper.bar.durationText:SetPoint("RIGHT", 0, 0)
    wrapper.bar.durationText:SetJustifyH("RIGHT")
    wrapper.bar.durationText:SetTextColor(1, 1, 1, 1)

    textFrame:SetPoint("RIGHT", durationFrame, "LEFT", 4, 0)

    wrapper.absorbBar = CreateFrame("StatusBar", nil, wrapper)
    wrapper.absorbBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
    wrapper.absorbBar:SetMinMaxValues(0, 1)
    wrapper.absorbBar:SetValue(0)
    wrapper.absorbBar:SetStatusBarColor(157 / 255, 77 / 255, 225 / 255, 1)
    wrapper.absorbBar.durationText = wrapper.absorbBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    wrapper.absorbBar.durationText:SetFont(
        utils.NotoSans,
        math.max(6, ConsumableTrackerAddon.db.profile.config.barFontSize - 2)
    )
    wrapper.absorbBar.durationText:SetPoint("RIGHT", -6, 0)
    wrapper.absorbBar.durationText:SetJustifyH("RIGHT")
    wrapper.absorbBar.durationText:SetTextColor(1, 1, 1, 1)

    -- Edit-mode visibility toggle. Created once with the slash overlay always present (Hide
    -- when on, Show when off). updateBar flips the visual + tooltip state via setSlashShown
    -- + isOn. The OnClick captures the stable pool-slot index.
    local toggleOffset = 3
    ---@type SelectionToggle
    local toggle = CreateFrame("Button", nil, wrapper)
    toggle:SetSize(
        ConsumableTrackerAddon.db.profile.config.rowSize - 1,
        ConsumableTrackerAddon.db.profile.config.rowSize - 1
    )
    if rightAlign then
        toggle:SetPoint("LEFT", wrapper, "RIGHT", toggleOffset, 0)
    else
        toggle:SetPoint("RIGHT", wrapper, "LEFT", -toggleOffset, 0)
    end
    local toggleBaseTex = toggle:CreateTexture(nil, "ARTWORK")
    toggleBaseTex:SetAllPoints()
    toggleBaseTex:SetTexture(ICON_VISIBILITY)
    local toggleSlash = toggle:CreateTexture(nil, "OVERLAY")
    toggleSlash:SetAllPoints()
    toggleSlash:SetTexture(ICON_SLASH)
    toggleSlash:Hide()
    toggle.slash = toggleSlash
    toggle.isOn = true
    function toggle:setSlashShown(on)
        if on then
            self.slash:Show()
        else
            self.slash:Hide()
        end
    end
    toggle:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
    toggle:SetScript("OnClick", function()
        ConsumableTrackerAddon:ToggleRowHidden(wrapper.index)
    end)
    toggle:SetScript("OnEnter", function()
        GameTooltip:SetOwner(toggle, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.VISIBILITY_TOGGLE_DESC, 1, 1, 1, 1, true)
        local label = toggle.isOn and utils.EncapsulateStringInColor(L.STATE_VISIBLE, utils.ActiveLabelColor)
            or utils.EncapsulateStringInColor(L.STATE_HIDDEN, TOGGLE_GREY)
        GameTooltip:AddLine(label)
        GameTooltip:Show()
    end)
    toggle:SetScript("OnLeave", GameTooltip_Hide)
    toggle:Hide()
    wrapper.selectionToggle = toggle

    -- Per-row edit affordance: a pulsing glow texture (same SpellActivationOverlay style as the
    -- global edit-mode button) shown only in edit mode. The click handler lives on hoverFrame
    -- (see below) so it doesn't compete with the foldout hover/secure-template handling.
    do
        -- Bigger outset + brighter pulse range to make the edit-mode glow read clearly even
        -- on small row sizes / dimmed UI scales.
        local outset = math.max(3, math.floor(ConsumableTrackerAddon.db.profile.config.rowSize * 0.22))
        -- OVERLAY sub-level 7 (max) keeps the glow above other OVERLAY layers from nearby rows.
        local glow = wrapper:CreateTexture(nil, "OVERLAY", nil, 7)
        glow:SetTexture("Interface\\SpellActivationOverlay\\IconAlert")
        glow:SetTexCoord(0.00781250, 0.50781250, 0.27734375, 0.52734375)
        glow:SetBlendMode("ADD")
        glow:SetVertexColor(1, 0.95, 0.55)
        glow:SetPoint("TOPLEFT", wrapper.bar.texture, "TOPLEFT", -outset, outset)
        glow:SetPoint("BOTTOMRIGHT", wrapper.bar.texture, "BOTTOMRIGHT", outset, -outset)
        glow:Hide()
        wrapper.iconGlow = glow

        local anim = glow:CreateAnimationGroup()
        anim:SetLooping("BOUNCE")
        local pulse = anim:CreateAnimation("Alpha")
        pulse:SetFromAlpha(1.0)
        pulse:SetToAlpha(0.65)
        pulse:SetDuration(0.6)
        pulse:SetSmoothing("IN_OUT")
        wrapper.iconGlowAnim = anim
    end

    -- Fold-out: a transparent secure frame that drives show/hide + auto-hide. It is sized to
    -- span BOTH the icon holder and the per-row drop zone, so its own rect (and thus the
    -- secure 0.3s auto-hide) covers the drop zone — hovering the zone no longer collapses it.
    ---@type ItemContainer
    local itemContainer =
        CreateFrame("Frame", nil, wrapper, "SecureHandlerAttributeTemplate,SecureHandlerEnterLeaveTemplate")
    if rightAlign then
        itemContainer:SetPoint("LEFT", wrapper, "RIGHT", 3, 0)
    else
        itemContainer:SetPoint("RIGHT", wrapper, "LEFT", -3, 0)
    end
    itemContainer:SetAttribute("foldout", false)
    itemContainer.buttons = {}
    itemContainer.btnPool = {}
    -- Mouse-enable so RegisterAutoHide + _onleave both treat cursor-over-empty-cell as
    -- "still inside foldout". Without this, buttons (HIGH strata) capture mouse but the
    -- gaps between them don't, so cursor on an empty cell falls through and autohide fires.
    itemContainer:EnableMouse(true)
    itemContainer:Hide()
    itemContainer:SetAttribute(
        "_onattributechanged",
        [[
        if name == "foldout" then
            if value then
                self:Show()
                self:RegisterAutoHide(0.3)
                local hf = self:GetFrameRef('hover')
                if hf then self:AddToAutoHide(hf) end
            else
                self:Hide()
                self:UnregisterAutoHide()
            end
        end
    ]]
    )
    -- Keep the foldout attribute in sync with visible state. RegisterAutoHide and external
    -- Hide() calls bypass _onattributechanged, leaving the attribute stale at true; the next
    -- hover then sets true onto true and no-ops. Re-clear the attribute on every Hide so the
    -- next show always fires the handler.
    itemContainer:SetAttribute(
        "_onhide",
        [[
        self:SetAttribute('foldout', false)
    ]]
    )
    -- layoutFoldout skips an open fold-out; catch up once it closes.
    itemContainer:HookScript("OnHide", function()
        layoutFoldout(wrapper)
    end)
    wrapper.itemContainer = itemContainer

    -- Inner holder for the icon buttons: the visible, semi-transparent part. Anchored to the
    -- container's bar-side top corner so the icons stay adjacent to the row. Its width is the
    -- fold-out's base (icon-only) width; refreshEditMode derives the container width from it.
    local iconHolder = CreateFrame("Frame", nil, itemContainer)
    wrapper.iconHolder = iconHolder
    if rightAlign then
        iconHolder:SetPoint("TOPLEFT", itemContainer, "TOPLEFT")
    else
        iconHolder:SetPoint("TOPRIGHT", itemContainer, "TOPRIGHT")
    end
    local containerBg = iconHolder:CreateTexture(nil, "BACKGROUND")
    containerBg:SetAllPoints()
    containerBg:SetColorTexture(0, 0, 0, 0.5)

    local hoverFrame = CreateFrame("Frame", nil, wrapper, "SecureHandlerEnterLeaveTemplate")
    if rightAlign then
        hoverFrame:SetPoint("RIGHT", wrapper, "RIGHT", 0, 0)
    else
        hoverFrame:SetPoint("LEFT", wrapper, "LEFT", 0, 0)
    end
    hoverFrame:SetSize(
        ConsumableTrackerAddon.db.profile.config.rowSize,
        ConsumableTrackerAddon.db.profile.config.rowSize
    )
    hoverFrame:EnableMouse(true)
    wrapper.hoverFrame = hoverFrame

    -- Close is driven entirely by RegisterAutoHide(0.3) + _onhide (clears the attribute
    -- after autohide's Hide() so the next show fires the handler). hoverFrame is added
    -- to the autohide set inside _onattributechanged so cursor over the row icon counts
    -- as "still over the foldout" — without it, a quick hover that never enters the
    -- foldout itself wouldn't trigger autohide's leave-detection.
    itemContainer:SetFrameRef("hover", hoverFrame)

    local function rowClick(_, button)
        if editModeActive and (button == "LeftButton" or button == "RightButton") then
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            ConsumableTrackerAddon:ShowRowEditDialog(wrapper.index)
        end
    end
    wrapper.bar:SetScript("OnMouseUp", rowClick)
    hoverFrame:SetScript("OnMouseUp", rowClick)
    hoverFrame:HookScript("OnEnter", function()
        if editModeActive then
            wrapper.hoverTint:Show()
        end
    end)
    hoverFrame:HookScript("OnLeave", function()
        wrapper.hoverTint:Hide()
    end)

    -- Drag-to-reorder: while edit mode is on, the user can grab a row's bar and drop it on
    -- another row's bar to swap them. Outside edit mode the drag start is gated off so
    -- regular clicks aren't intercepted by latent drag pickup.
    --
    -- hoverFrame overlaps the row's icon and grabs mouse events first; it has to carry the
    -- same drag scripts as wrapper.bar so dragging the icon doesn't get treated as a click
    -- and open the row-edit modal of the source row.
    local function startRowDrag()
        if not editModeActive then
            return
        end
        rowDragSrcIndex = wrapper.index
        local iconTex = wrapper.bar.texture and wrapper.bar.texture:GetTexture()
        showRowDragGhost(iconTex)
    end
    local function receiveRowDrag()
        local src = rowDragSrcIndex
        rowDragSrcIndex = nil
        hideRowDragGhost()
        if not editModeActive or not src or src == wrapper.index then
            return
        end
        ConsumableTrackerAddon:MoveRow(src, wrapper.index)
    end
    wrapper.bar:RegisterForDrag("LeftButton")
    wrapper.bar:SetScript("OnDragStart", startRowDrag)
    wrapper.bar:SetScript("OnDragStop", hideRowDragGhost)
    wrapper.bar:SetScript("OnReceiveDrag", receiveRowDrag)
    hoverFrame:RegisterForDrag("LeftButton")
    hoverFrame:SetScript("OnDragStart", startRowDrag)
    hoverFrame:SetScript("OnDragStop", hideRowDragGhost)
    hoverFrame:SetScript("OnReceiveDrag", receiveRowDrag)

    -- init bar state
    wrapper.state = {
        name = "",
        value = 0,
        lastWholeSecond = 0,
        belowThreshold = nil,
    }

    -- One-time OnEnter/OnLeave so the hover tint + tooltip behavior survives the many
    -- updateState calls.
    wrapper.bar:SetScript("OnEnter", function(s)
        if editModeActive then
            wrapper.hoverTint:Show()
        end
        local text = wrapper.state.tooltipText
        if text then
            GameTooltip:SetOwner(s, "ANCHOR_CURSOR_RIGHT")
            GameTooltip:SetText(text)
            GameTooltip:Show()
        end
    end)
    wrapper.bar:SetScript("OnLeave", function()
        wrapper.hoverTint:Hide()
        GameTooltip:Hide()
    end)

    setConstraintsForProtectionBar(wrapper, rightAlign, false)

    return wrapper
end

-- Re-anchor every frame whose position depends on rightAlign. Cheap idempotent ClearAllPoints
-- + SetPoint; called from updateBar on every load.
---@param wrapper BuffBarWrapper
---@param rightAlign boolean
local function reanchorForRightAlign(wrapper, rightAlign)
    wrapper.bar.texture:ClearAllPoints()
    if rightAlign then
        wrapper.bar.texture:SetPoint("RIGHT", wrapper, "RIGHT")
    else
        wrapper.bar.texture:SetPoint("LEFT", wrapper, "LEFT")
    end

    local toggleOffset = 3
    wrapper.selectionToggle:ClearAllPoints()
    if rightAlign then
        wrapper.selectionToggle:SetPoint("LEFT", wrapper, "RIGHT", toggleOffset, 0)
    else
        wrapper.selectionToggle:SetPoint("RIGHT", wrapper, "LEFT", -toggleOffset, 0)
    end

    wrapper.itemContainer:ClearAllPoints()
    if rightAlign then
        wrapper.itemContainer:SetPoint("LEFT", wrapper, "RIGHT", 3, 0)
    else
        wrapper.itemContainer:SetPoint("RIGHT", wrapper, "LEFT", -3, 0)
    end

    wrapper.iconHolder:ClearAllPoints()
    if rightAlign then
        wrapper.iconHolder:SetPoint("TOPLEFT", wrapper.itemContainer, "TOPLEFT")
    else
        wrapper.iconHolder:SetPoint("TOPRIGHT", wrapper.itemContainer, "TOPRIGHT")
    end

    wrapper.hoverFrame:ClearAllPoints()
    if rightAlign then
        wrapper.hoverFrame:SetPoint("RIGHT", wrapper, "RIGHT", 0, 0)
    else
        wrapper.hoverFrame:SetPoint("LEFT", wrapper, "LEFT", 0, 0)
    end
end

---Apply per-load row state to a pooled wrapper. Rebuilds buttons, re-anchors when
---rightAlign flipped, re-emits the hoverFrame secure snippets when barCount changed,
---and updates the visibility toggle's slash + tooltip state. Assumed to run out of
---combat (the bar rebuild defers when in lockdown).
---@param wrapper BuffBarWrapper
---@param resolvedRow ResolvedRow
---@param barCount integer
---@param rightAlign boolean
local function updateBar(wrapper, resolvedRow, barCount, rightAlign)
    wrapper.activeRow = resolvedRow

    -- Always re-anchor: SetPoint/ClearAllPoints are cheap and setConstraintsForProtectionBar
    -- re-anchors bar/absorbBar unconditionally too, so the two sides stay in sync.
    reanchorForRightAlign(wrapper, rightAlign)

    -- Rescale row chrome from current rowSize (createBar's sizes are frozen at creation).
    local rowSize = ConsumableTrackerAddon.db.profile.config.rowSize
    wrapper.bar.texture:SetSize(rowSize - (spacing / 2), rowSize - (spacing / 2))
    wrapper.selectionToggle:SetSize(rowSize - 1, rowSize - 1)
    wrapper.textFrame:SetHeight(rowSize)
    wrapper.durationFrame:SetSize(getDurationWidth(), rowSize)
    local barFontSize = ConsumableTrackerAddon.db.profile.config.barFontSize
    wrapper.bar.text:SetFont(utils.NotoSans, barFontSize)
    wrapper.bar.durationText:SetFont(utils.NotoSans, barFontSize)
    wrapper.absorbBar.durationText:SetFont(utils.NotoSans, math.max(6, barFontSize - 2))

    local k = applyBarButtons(wrapper, resolvedRow)

    -- Icon grid size. Zero when the row has no usable buttons (e.g. spells you can't cast); in
    -- edit mode such a row still gets a fold-out holding just the drop zone (see refreshEditMode),
    -- so you can still drop more onto it.
    local iconSize = ConsumableTrackerAddon.db.profile.config.itemIconSize
    local gridWidth = math.min(k, 3) * iconSize
    local gridHeight = math.ceil(k / 3) * iconSize
    wrapper.iconHolder:SetSize(gridWidth, gridHeight)
    wrapper.itemContainer:SetSize(gridWidth, gridHeight) -- base (icon-only) size; refreshEditMode adjusts

    -- Re-emit the secure hover snippets when barCount or this row's clickable state changes.
    -- Non-clickable rows skip the show-foldout snippet entirely: there is nothing to click in
    -- the foldout, so opening it just adds visual noise.
    -- Treat a row with no usable buttons (k == 0) as non-clickable: there is nothing to
    -- click inside the foldout, so opening it would only show an empty container.
    local clickable = resolvedRow.clickable ~= false and k > 0
    if wrapper.lastBarCount ~= barCount or wrapper.lastClickable ~= clickable then
        local index = wrapper.index
        local enterSnippet = ""
        if clickable then
            local showActions = "if self:GetAttribute('ctEditMode') == 'true' then return end;"
            -- Own fold-out opens unless layoutFoldout flagged it empty; peers always close.
            for i = 1, barCount do
                showActions = showActions
                    .. string.format(
                        "self:GetFrameRef('row_%d'):SetAttribute('foldout', %s);",
                        i,
                        i == index and "self:GetAttribute('ctEmpty') ~= 'true'" or "false"
                    )
            end
            enterSnippet = showActions
        end
        wrapper.hoverFrame:SetAttribute("_onenter", enterSnippet)
        wrapper.lastBarCount = barCount
        wrapper.lastClickable = clickable
    end

    -- Visibility toggle: slash visible when the row is NOT selected (hidden state).
    wrapper.selectionToggle.isOn = resolvedRow.isSelected
    wrapper.selectionToggle:setSlashShown(not resolvedRow.isSelected)

    setConstraintsForProtectionBar(wrapper, rightAlign, false)
end

-- Drop zones sit on the edge opposite the header so they extend the row stack rather than
-- overlap the title bar. If that edge is too close to the screen edge for a zone to show, they
-- go on the header side instead. Runs after the container's height or position changes.
local function placeDropZones()
    local frames = ConsumableTrackerAddon.frames
    local container = frames.mainConsumablesContainer
    local above = ConsumableTrackerAddon.db.profile.config.mainAnchor == "BOTTOMLEFT"
    local top, bottom = container:GetTop(), container:GetBottom()
    if top and bottom then
        local needed = frames.dropZone:GetHeight() + 2
        if above and top + needed > UIParent:GetHeight() then
            above = false
        elseif not above and bottom - needed < 0 then
            above = true
        end
    end
    for _, zone in ipairs({ frames.dropZone, frames.enchantDropZone }) do
        zone:ClearAllPoints()
        if above then
            zone:SetPoint("BOTTOMLEFT", container, "TOPLEFT", 0, 2)
            zone:SetPoint("BOTTOMRIGHT", container, "TOPRIGHT", 0, 2)
        else
            zone:SetPoint("TOPLEFT", container, "BOTTOMLEFT", 0, -2)
            zone:SetPoint("TOPRIGHT", container, "BOTTOMRIGHT", 0, -2)
        end
    end
end

-- Narrowest window that still fits the row icon and the timer text.
---@return integer
local function windowMinWidth()
    return getDurationWidth() + 1 + ConsumableTrackerAddon.db.profile.config.rowSize
end

-- The width the window is shown at: the configured width, widened if the content needs it.
---@return integer
local function effectiveWindowWidth()
    return math.max(ConsumableTrackerAddon.db.profile.config.windowWidth, windowMinWidth())
end

local function setBuffContainerSize()
    local frames = ConsumableTrackerAddon.frames
    frames.mainConsumablesContainer:SetResizeBounds(
        windowMinWidth(),
        100,
        ns.layout.WINDOW_MAX_WIDTH,
        UIParent:GetHeight()
    )
    -- While the user drags the window, stopWindowDrag stores the new width when they let go.
    if not ConsumableTrackerAddon.addonState.windowDragActive then
        frames.mainConsumablesContainer:SetWidth(effectiveWindowWidth())
    end

    -- Header sits on the anchor edge so it stays in place across collapse/expand: top of the
    -- frame when mainAnchor is TOPLEFT, bottom when BOTTOMLEFT.
    local bottomAnchor = ConsumableTrackerAddon.db.profile.config.mainAnchor == "BOTTOMLEFT"
    frames.headerRow:ClearAllPoints()
    if bottomAnchor then
        frames.headerRow:SetPoint("BOTTOMLEFT", frames.mainConsumablesContainer, "BOTTOMLEFT", 0, 0)
        frames.headerRow:SetPoint("BOTTOMRIGHT", frames.mainConsumablesContainer, "BOTTOMRIGHT", 0, 0)
    else
        frames.headerRow:SetPoint("TOPLEFT", frames.mainConsumablesContainer, "TOPLEFT", 0, 0)
        frames.headerRow:SetPoint("TOPRIGHT", frames.mainConsumablesContainer, "TOPRIGHT", 0, 0)
    end

    -- Resize grabber goes on the corner opposite the header so it doesn't overlap the header
    -- buttons (settings / minimize / edit). The grabber texture points bottom-right by
    -- default; flip it vertically via SetTexCoord when it lives in the top corner so the
    -- arrow visually points the right way.
    frames.resizeButton:ClearAllPoints()
    local resizeNormal = frames.resizeButton:GetNormalTexture()
    local resizeHighlight = frames.resizeButton:GetHighlightTexture()
    local resizePushed = frames.resizeButton:GetPushedTexture()
    if bottomAnchor then
        frames.resizeButton:SetPoint("TOPRIGHT", frames.mainConsumablesContainer, "TOPRIGHT", 2, 2)
        if resizeNormal then
            resizeNormal:SetTexCoord(0, 1, 1, 0)
        end
        if resizeHighlight then
            resizeHighlight:SetTexCoord(0, 1, 1, 0)
        end
        if resizePushed then
            resizePushed:SetTexCoord(0, 1, 1, 0)
        end
    else
        frames.resizeButton:SetPoint("BOTTOMRIGHT", frames.mainConsumablesContainer, "BOTTOMRIGHT", 2, -2)
        if resizeNormal then
            resizeNormal:SetTexCoord(0, 1, 0, 1)
        end
        if resizeHighlight then
            resizeHighlight:SetTexCoord(0, 1, 0, 1)
        end
        if resizePushed then
            resizePushed:SetTexCoord(0, 1, 0, 1)
        end
    end

    -- In edit mode every row is shown (with its selection checkbox) so visibility can be toggled.
    frames.minimizeButtonTexture:SetDesaturated(editModeActive)

    -- Chevron flips with the anchor so it always points toward the row stack relative to the
    -- header. Top-anchored: collapsed shows ^ (rows hidden above), expanded shows v. Bottom-
    -- anchored: collapsed shows v (rows hidden below), expanded shows ^.
    local arrowCollapsed = bottomAnchor and "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up"
        or "Interface\\ChatFrame\\UI-ChatIcon-ScrollUp-Up"
    local arrowExpanded = bottomAnchor and "Interface\\ChatFrame\\UI-ChatIcon-ScrollUp-Up"
        or "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up"
    if ConsumableTrackerAddon.db.profile.config.collapsed then
        frames.minimizeButtonTexture:SetTexture(arrowCollapsed)
        frames.emptyMessage:Hide()
        frames.buffContainer:ClearAllPoints()
        frames.buffContainer:SetHeight(0)
        frames.mainConsumablesContainer:SetHeight(frames.headerRow:GetHeight())
        frames.buffContainer:SetClipsChildren(true)
        frames.resizeButton:Hide()
    else
        frames.minimizeButtonTexture:SetTexture(arrowExpanded)

        if #ConsumableTrackerAddon.addonState.resolvedConfiguration > 0 then
            frames.emptyMessage:Hide()
            local height, hideActive = 0, ConsumableTrackerAddon.db.profile.config.onlyShowMissingOrWarning
            for index, v in ipairs(ConsumableTrackerAddon.addonState.resolvedConfiguration) do
                local wrapper = ConsumableTrackerAddon.addonState.bars[index]

                if editModeActive and not wrapper.selectionToggle:IsShown() then
                    wrapper.selectionToggle:Show()
                    if wrapper.iconGlow then
                        wrapper.iconGlow:Show()
                        wrapper.iconGlowAnim:Play()
                    end
                elseif not editModeActive and wrapper.selectionToggle:IsShown() then
                    wrapper.selectionToggle:Hide()
                    if wrapper.iconGlow then
                        wrapper.iconGlowAnim:Stop()
                        wrapper.iconGlow:Hide()
                    end
                end

                -- Edit mode raises each item's click-blocker so an item can't be used while the
                -- modal is open for editing.
                for _, btn in pairs(wrapper.itemContainer.buttons) do
                    btn.editBlocker:SetShown(editModeActive)
                end

                wrapper:ClearAllPoints()
                wrapper:SetPoint("TOPLEFT", frames.buffContainer, "TOPLEFT", 0, -height)
                wrapper:SetPoint("RIGHT", frames.buffContainer, "RIGHT")
                local enableMouse = true

                if editModeActive or (v.isSelected and (not hideActive or v.isMissingOrBelowWarning)) then
                    wrapper:SetHeight(ConsumableTrackerAddon.db.profile.config.rowSize)
                    wrapper:SetAlpha(1)
                    height = height + ConsumableTrackerAddon.db.profile.config.rowSize
                else
                    wrapper:SetHeight(1) -- height 0 does not behave well
                    wrapper:SetAlpha(0) -- we use alpha 0 over hide as we need OnUpdate to still fire!
                    enableMouse = false
                    wrapper.itemContainer:Hide() -- hide item container if shown while getting the buff
                end
                wrapper.itemContainer:EnableMouse(enableMouse)
                wrapper.hoverFrame:EnableMouse(enableMouse)
                -- The hover-driven fold-out is suppressed in edit mode (reorder arrows + hidden
                -- toggle share that side now). hoverFrame still owns left-click → edit modal;
                -- the _onenter snippet honors this attribute to skip showing the fold-out.
                wrapper.hoverFrame:SetAttribute("ctEditMode", editModeActive and "true" or "false")
                if editModeActive then
                    -- Force any open fold-out closed so the on-screen state matches edit mode.
                    wrapper.itemContainer:SetAttribute("foldout", false)
                end
                wrapper.absorbBar:EnableMouse(enableMouse)
                wrapper.bar:EnableMouse(enableMouse)
                wrapper:EnableMouse(enableMouse)
            end
            frames.mainConsumablesContainer:SetHeight(frames.headerRow:GetHeight() + height)
            frames.buffContainer:SetHeight(height)
            frames.buffContainer:ClearAllPoints()
            if bottomAnchor then
                frames.buffContainer:SetPoint("BOTTOMLEFT", frames.headerRow, "TOPLEFT")
                frames.buffContainer:SetPoint("TOPRIGHT", frames.mainConsumablesContainer, "TOPRIGHT")
            else
                frames.buffContainer:SetPoint("TOPLEFT", frames.headerRow, "BOTTOMLEFT")
                frames.buffContainer:SetPoint("BOTTOMRIGHT", frames.mainConsumablesContainer, "BOTTOMRIGHT")
            end
        elseif ConsumableTrackerAddon.addonState.didLoad then
            -- Settled on an empty config: show the centered hint at a fixed, message-friendly height.
            -- Gated on didLoad so it doesn't flash during the initial item-fetch/retry window, where
            -- the config is transiently empty before the first successful load.
            local emptyHeight = 56
            frames.emptyMessage:Show()
            frames.buffContainer:ClearAllPoints()
            if bottomAnchor then
                frames.buffContainer:SetPoint("BOTTOMLEFT", frames.headerRow, "TOPLEFT")
                frames.buffContainer:SetPoint("RIGHT", frames.mainConsumablesContainer, "RIGHT")
            else
                frames.buffContainer:SetPoint("TOPLEFT", frames.headerRow, "BOTTOMLEFT")
                frames.buffContainer:SetPoint("RIGHT", frames.mainConsumablesContainer, "RIGHT")
            end
            frames.buffContainer:SetHeight(emptyHeight)
            frames.mainConsumablesContainer:SetHeight(frames.headerRow:GetHeight() + emptyHeight)
        else
            -- Not loaded yet: header only, no hint.
            frames.emptyMessage:Hide()
            frames.mainConsumablesContainer:SetHeight(frames.headerRow:GetHeight())
        end
        frames.buffContainer:SetClipsChildren(false)
        if ConsumableTrackerAddon.db.profile.config.lockTracker then
            frames.resizeButton:Hide()
        else
            frames.resizeButton:Show()
        end
    end
    placeDropZones()
    ConsumableTrackerAddon.addonState.requiresFrameUpdates = false
end

local function attemptToUpdateVisibleRows()
    if not ConsumableTrackerAddon.addonState.requiresFrameUpdates then
        return
    end
    -- Visibility filter off → no rendering work needed; safe to clear the flag.
    if not ConsumableTrackerAddon.db.profile.config.onlyShowMissingOrWarning then
        ConsumableTrackerAddon.addonState.requiresFrameUpdates = false
        return
    end
    -- In combat → defer; keep the flag set so a later call (post-combat) still runs.
    if InCombatLockdown() then
        return
    end
    setBuffContainerSize()
end

---@param row integer
---@param state StateUpdate
function ConsumableTrackerAddon:updateState(row, state)
    local wrapper = ConsumableTrackerAddon.addonState.bars[row]
    local bar = wrapper.bar

    if
        (state.name ~= nil and state.name ~= wrapper.state.name)
        or (state.itemCount ~= nil and state.itemCount ~= wrapper.state.itemCount)
    then
        local count, name = state.itemCount or wrapper.state.itemCount, state.name or wrapper.state.name
        if count then
            bar.text:SetText(string.format("%s (%d)", name, count))
        else
            bar.text:SetText(name)
        end
        if state.name then
            wrapper.state.name = state.name
        end
    end

    if state.icon ~= nil and state.icon ~= wrapper.state.icon then
        bar.texture:SetTexture(state.icon)
        wrapper.state.icon = state.icon
    end

    if state.desaturateIcon ~= nil then
        bar.texture:SetDesaturated(state.desaturateIcon)
    end

    if state.charges ~= nil then
        wrapper.state.charges = state.charges.maximum > 0 and state.charges or nil
        wrapper.state.lastWholeSecond = 0 -- trigger update of charges on next frame
    end

    if state.itemCount ~= nil then
        ---@param count integer
        ---@param barButton BarButton
        local function updateItemCount(count, barButton)
            barButton.icon:SetDesaturated(count == 0)
            barButton.countString:SetText(tostring(count))
            if count > 0 then
                barButton:EnableHighlight()
                barButton.countString:SetTextColor(0, 1, 0)
            else
                barButton:ClearHighlightTexture()
                barButton.countString:SetTextColor(utils.NoItemColor.r, utils.NoItemColor.g, utils.NoItemColor.b)
            end
        end

        for _, buff in ipairs(ConsumableTrackerAddon.addonState.resolvedConfiguration[row].buffs) do
            if buff.item then
                -- No-on-use items aren't rendered into the foldout (applyBarButtons skips
                -- them) so their button lookup is nil — skip in that case.
                if buff.isMultiItem then
                    for _, item in ipairs(buff.item) do
                        local btn = wrapper.itemContainer.buttons["item:" .. item.itemID]
                        if btn then
                            updateItemCount(item.count, btn)
                        end
                    end
                else
                    local btn = wrapper.itemContainer.buttons["item:" .. buff.item.itemID]
                    if btn then
                        updateItemCount(buff.item.count, btn)
                    end
                end
            end
        end
        wrapper.state.itemCount = state.itemCount
    end

    if state.tooltip ~= nil then
        -- Persist on the wrapper; the bar's OnEnter (set once in createBar) reads it.
        wrapper.state.tooltipText = state.tooltip
    end

    if state.protection then
        wrapper.state.protection = state.protection.max > 0 and state.protection or nil
        if wrapper.state.protection then
            local value, maxValue = ConsumableTrackerAddon:ResolveProtectionFromPotion(state.protection)
            wrapper.absorbBar:SetMinMaxValues(0, maxValue)
            wrapper.absorbBar:SetValue(max(0, value))
            wrapper.absorbBar.durationText:SetText(tostring(value))
            wrapper.absorbBar:SetScript("OnEnter", function(s)
                GameTooltip:SetOwner(s, "ANCHOR_CURSOR_RIGHT")
                GameTooltip:SetText(
                    string.format(
                        "%s %s\n\n%s %d\n%s ~%d\n%s %d",
                        utils.EncapsulateIconString(wrapper.state.icon, 14),
                        wrapper.state.name,
                        utils.EncapsulateStringInColor("Absorbed:", { r = 1, g = 1, b = 1 }),
                        max(0, wrapper.state.protection.absorbed),
                        utils.EncapsulateStringInColor("Remaining:", { r = 1, g = 1, b = 1 }),
                        value,
                        utils.EncapsulateStringInColor("Max:", { r = 1, g = 1, b = 1 }),
                        wrapper.state.protection.max
                    )
                )
                GameTooltip:Show()
            end)
            wrapper.absorbBar:SetScript("OnLeave", function()
                GameTooltip:Hide()
            end)
            wrapper.state.lastWholeSecond = 0 -- triggers immediate update in the duration OnUpdate if only protection was updated.
            setConstraintsForProtectionBar(
                wrapper,
                ConsumableTrackerAddon.db.profile.config.rightAlign,
                ConsumableTrackerAddon.db.profile.config.protectionPotionMode == "both"
            )
        else
            wrapper.absorbBar:SetMinMaxValues(0, 0)
            wrapper.absorbBar:SetValue(0)
            wrapper.absorbBar.durationText:SetText("")
            wrapper.absorbBar:SetScript("OnEnter", nil)
            wrapper.absorbBar:SetScript("OnLeave", nil)
            setConstraintsForProtectionBar(wrapper, ConsumableTrackerAddon.db.profile.config.rightAlign, false)
        end
    end

    if
        state.duration ~= nil
        and (
            wrapper.state.duration == nil
            or (
                state.duration.duration ~= wrapper.state.duration.duration
                or state.duration.expirationTime ~= wrapper.state.duration.expirationTime
            )
        )
    then
        wrapper.state.duration = state.duration
        ---@param b BuffStatusBar
        ---@param remainingWholeSeconds integer
        ---@param updateFrames boolean
        local function onUpdate(b, remainingWholeSeconds, updateFrames)
            local t = GetTime()

            local duration, expirationTime = wrapper.state.duration.duration, wrapper.state.duration.expirationTime
            local remaining = expirationTime - t

            -- sub a little so the OnUpdate function is removed before it actually expires.
            if remaining < 0.1 then
                b:SetScript("OnUpdate", nil)
                -- While auras are hidden the buff may have been refreshed unseen, so its state is
                -- unknown until the next rescan. Enchants are never hidden.
                if
                    ns.api.AurasHidden()
                    and not ConsumableTrackerAddon.addonState.resolvedConfiguration[row].enchantSlot
                then
                    b.durationText:SetText("??")
                end
                return
            end

            -- Assume that charges and protection starts at 0 percent on evert iteration.
            local durationPercentage, chargesPercentage, protectionPercentage = remaining / duration * 100, 0, 0
            local dmgRemaining, warnRemainingCharges, haveProtectionPotion = 0, false, false
            local dmgMax, warnRemainingDamage

            -- Check if we have charges in the state.
            if wrapper.state.charges and wrapper.state.charges.maximum > 0 then
                chargesPercentage = wrapper.state.charges.remaining / wrapper.state.charges.maximum * 100
            end

            -- Check if we have protection potion status in the state.
            if wrapper.state.protection and wrapper.state.protection.max > 0 then
                dmgRemaining, dmgMax = ConsumableTrackerAddon:ResolveProtectionFromPotion(wrapper.state.protection)
                protectionPercentage = max(0, dmgRemaining) / dmgMax * 100
                haveProtectionPotion = true
            end

            local resolvedRow = ConsumableTrackerAddon.addonState.resolvedConfiguration[row]

            -- Determine warning level, either explicit per row or option default.
            local configuredWarningLevel = resolvedRow.warning
                or ConsumableTrackerAddon.db.profile.config.remainingTimeWarning

            local value, warningLevel
            if chargesPercentage > 0 and chargesPercentage < durationPercentage then
                b.durationText:SetText(
                    string.format("%d/%d", wrapper.state.charges.remaining, wrapper.state.charges.maximum)
                )
                value, warningLevel =
                    chargesPercentage, (configuredWarningLevel / duration) * wrapper.state.charges.maximum
                warnRemainingCharges = true
            elseif
                haveProtectionPotion
                and (
                    (
                        protectionPercentage < durationPercentage
                        and ConsumableTrackerAddon.db.profile.config.protectionPotionMode == "auto"
                    )
                    or ConsumableTrackerAddon.db.profile.config.protectionPotionMode == "amount"
                )
            then
                b.durationText:SetText(tostring(dmgRemaining))
                value, warningLevel =
                    protectionPercentage, ConsumableTrackerAddon.db.profile.config.protectionPortionWarning
            else
                b.durationText:SetText(utils.FormatDuration(remainingWholeSeconds))
                value, warningLevel = durationPercentage, ((configuredWarningLevel / duration) * 100)
            end
            b:SetValue(value)

            --We have this out here as we want to do this for all protection potion modes, not just (auto + lower percentage) and amount.
            warnRemainingDamage = haveProtectionPotion
                and protectionPercentage <= ConsumableTrackerAddon.db.profile.config.protectionPortionWarning
            local belowThreshold = value <= warningLevel or warnRemainingDamage
            if belowThreshold and not wrapper.state.belowThreshold then
                -- For buffs that are shorter or equalto the warning level at full duration, we don't emit a warning or sound,
                -- but we still want to show it if required, so we check this in here!
                if duration > configuredWarningLevel then
                    -- Suppress warnings while the user is configuring the addon: advanced
                    -- config editor, Bliz Settings panel, or the row-edit modal. Without
                    -- this, opening these surfaces while a real buff is expiring spams the
                    -- chat / sound right while the user is reading the config.
                    local blizSettingsOpen = (SettingsPanel and SettingsPanel:IsShown())
                        or (InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown())
                    local rowEditOpen = ConsumableTrackerAddon.frames
                        and ConsumableTrackerAddon.frames.rowEditDialog
                        and ConsumableTrackerAddon.frames.rowEditDialog:IsShown()
                    if
                        ns.settingsClosedAt < t - 0.1
                        and not ConsumableTrackerAddon:IsConfigOpen()
                        and not blizSettingsOpen
                        and not rowEditOpen
                        and ConsumableTrackerAddon.addonState.resolvedConfiguration[row].isSelected
                    then
                        if
                            ConsumableTrackerAddon.frames.mainConsumablesContainer:IsShown()
                            and ConsumableTrackerAddon.db.profile.config.playWarningAudio
                            and ConsumableTrackerAddon.db.profile.config.alarmSound
                            and #ConsumableTrackerAddon.db.profile.config.alarmSound > 0
                        then
                            -- Global 0.3s cooldown across all rows: any second row crossing its
                            -- warning threshold within that window is intentionally silenced to
                            -- avoid stacked alerts.
                            if
                                ConsumableTrackerAddon.addonState.lastSoundPlayed == 0
                                or t - ConsumableTrackerAddon.addonState.lastSoundPlayed > 0.3
                            then
                                PlaySoundFile(
                                    ConsumableTrackerAddon.db.profile.config.alarmSound,
                                    ConsumableTrackerAddon.db.profile.config.alarmChannel
                                )
                                ConsumableTrackerAddon.addonState.lastSoundPlayed = t
                            end
                        end
                        if ConsumableTrackerAddon.db.profile.config.warnInChat then
                            local colorRed, colorSpell =
                                { r = 1, g = 0.4, b = 0.4 }, { r = 50 / 255, g = 177 / 255, b = 212 / 255 }

                            if warnRemainingCharges then
                                utils.PrintWarningText(
                                    string.format(
                                        L.WARN_CHARGES,
                                        utils.EncapsulateIconString(wrapper.state.icon, 12),
                                        utils.EncapsulateStringInColor(wrapper.state.name, colorSpell),
                                        utils.EncapsulateStringInColor(
                                            tostring(wrapper.state.charges.remaining),
                                            colorRed
                                        )
                                    )
                                )
                            elseif warnRemainingDamage then
                                utils.PrintWarningText(
                                    string.format(
                                        L.WARN_DAMAGE,
                                        utils.EncapsulateIconString(wrapper.state.icon, 12),
                                        utils.EncapsulateStringInColor(wrapper.state.name, colorSpell),
                                        utils.EncapsulateStringInColor(tostring(dmgRemaining), colorRed)
                                    )
                                )
                            else
                                utils.PrintWarningText(
                                    string.format(
                                        L.WARN_EXPIRING,
                                        utils.EncapsulateIconString(wrapper.state.icon, 12),
                                        utils.EncapsulateStringInColor(wrapper.state.name, colorSpell),
                                        utils.EncapsulateStringInColor(
                                            utils.FormatDuration(remainingWholeSeconds),
                                            colorRed
                                        )
                                    )
                                )
                            end
                        end
                    end
                end
                bar:SetStatusBarColor(
                    utils.ActiveBarWarningColor.r,
                    utils.ActiveBarWarningColor.g,
                    utils.ActiveBarWarningColor.b
                )
                resolvedRow.isMissingOrBelowWarning = true
                ConsumableTrackerAddon.addonState.requiresFrameUpdates = true
                if updateFrames then
                    attemptToUpdateVisibleRows()
                end
            elseif not belowThreshold and wrapper.state.belowThreshold ~= false then
                -- change back to green if we were in the yellow on previous value
                bar:SetStatusBarColor(utils.ActiveBarColor.r, utils.ActiveBarColor.g, utils.ActiveBarColor.b)
                resolvedRow.isMissingOrBelowWarning = false
                ConsumableTrackerAddon.addonState.requiresFrameUpdates = true
                if updateFrames then
                    -- This probably never happens since we pass false here on first load?
                    -- Unless somehow the duration went up.
                    attemptToUpdateVisibleRows()
                end
            end
            -- Update state for comparison on next iteration
            wrapper.state.value = value
            wrapper.state.belowThreshold = belowThreshold
        end
        -- Set min/max must go before SetValue, or it doesn't render right.
        bar:SetMinMaxValues(0, 100)
        -- Remaining time cannot exceed total duration. This happens sometimes with ceil.
        wrapper.state.lastWholeSecond =
            min(wrapper.state.duration.duration, math.ceil(wrapper.state.duration.expirationTime - GetTime()))
        onUpdate(bar, wrapper.state.lastWholeSecond, false) -- run script immediately
        bar:SetScript("OnUpdate", function(s)
            local timeLeft = math.ceil(wrapper.state.duration.expirationTime - GetTime())
            -- state.lastWholeSecond gets set back to 0 on prot pot/charges change, causing immediate update on next frame.
            if wrapper.state.lastWholeSecond == 0 or wrapper.state.lastWholeSecond > timeLeft then
                wrapper.state.lastWholeSecond = timeLeft
                onUpdate(s, timeLeft, true)
            end
        end)
        bar.durationText:Show()
    elseif state.fullBar ~= nil then
        bar:SetScript("OnUpdate", nil)
        bar:SetStatusBarColor(utils.ActiveBarColor.r, utils.ActiveBarColor.g, utils.ActiveBarColor.b)
        bar:SetMinMaxValues(0, 1)
        bar:SetValue(state.fullBar and 1 or 0)
        if not state.fullBar and ConsumableTrackerAddon.addonState.unknownRows[row] then
            bar.durationText:SetText("??")
            bar.durationText:Show()
        else
            bar.durationText:Hide()
        end
        wrapper.state.duration = nil
        wrapper.state.value = 0
        wrapper.state.protection = nil
        wrapper.state.belowThreshold = nil

        local resolvedRow = ConsumableTrackerAddon.addonState.resolvedConfiguration[row]
        if state.fullBar and resolvedRow.isMissingOrBelowWarning then
            resolvedRow.isMissingOrBelowWarning = false
            ConsumableTrackerAddon.addonState.requiresFrameUpdates = true
        elseif not state.fullBar and not resolvedRow.isMissingOrBelowWarning then
            resolvedRow.isMissingOrBelowWarning = true
            ConsumableTrackerAddon.addonState.requiresFrameUpdates = true
        end
    end

    if state.textColor then
        bar.text:SetTextColor(state.textColor.r, state.textColor.g, state.textColor.b)
        bar.durationText:SetTextColor(state.textColor.r, state.textColor.g, state.textColor.b)
    end
end

-- Profile label ticker state: when edit mode is active, the header label alternates between
-- the profile name and the localized "EDIT MODE" string so users can't forget edit mode is on.
---@type FunctionContainer?
local profileLabelTicker
local profileLabelShowEdit = false

-- Update the header profile button label to the active profile name, or to "EDIT MODE" while
-- the ticker is mid-swap. Called both from the ticker tick and from anywhere the profile name
-- might have changed (profile switch, reset, etc.).
local function refreshProfileLabel()
    local btn = ConsumableTrackerAddon.frames and ConsumableTrackerAddon.frames.profileLabel
    if not btn then
        return
    end
    if editModeActive and profileLabelShowEdit then
        btn.text:SetText(L.EDIT_TITLE)
    else
        btn.text:SetText(getActiveProfile().name)
    end
end

local function startProfileLabelTicker()
    if profileLabelTicker then
        return
    end
    profileLabelShowEdit = true
    refreshProfileLabel()
    profileLabelTicker = C_Timer.NewTicker(1.5, function()
        profileLabelShowEdit = not profileLabelShowEdit
        refreshProfileLabel()
    end)
end

local function stopProfileLabelTicker()
    if profileLabelTicker then
        profileLabelTicker:Cancel()
        profileLabelTicker = nil
    end
    profileLabelShowEdit = false
    refreshProfileLabel()
end

local function reanchorMainContainer()
    local mainConsumablesContainer = ConsumableTrackerAddon.frames.mainConsumablesContainer
    local parentCenterX, parentCenterY = mainConsumablesContainer:GetParent():GetCenter()
    local x, y
    if ConsumableTrackerAddon.db.profile.config.mainAnchor == "TOPLEFT" then
        x, y = mainConsumablesContainer:GetLeft() - parentCenterX, mainConsumablesContainer:GetTop() - parentCenterY
    else
        x, y = mainConsumablesContainer:GetLeft() - parentCenterX, mainConsumablesContainer:GetBottom() - parentCenterY
    end
    mainConsumablesContainer:ClearAllPoints()
    mainConsumablesContainer:SetPoint(ConsumableTrackerAddon.db.profile.config.mainAnchor, UIParent, "CENTER", x, y)
    ConsumableTrackerAddon.db.profile.config.windowPosition.x = x
    ConsumableTrackerAddon.db.profile.config.windowPosition.y = y
end

-- Idempotent drag teardown. Called by OnDragStop on every drag-handle frame and by
-- PLAYER_REGEN_DISABLED to force-stop before combat lockdown engages. The combat guard
-- is defensive: PLAYER_REGEN_DISABLED is expected to fire just ahead of lockdown, but
-- bail if we somehow reach this with lockdown active so we never trip ADDON_ACTION_BLOCKED.
local function stopWindowDrag()
    if not ConsumableTrackerAddon.addonState.windowDragActive or InCombatLockdown() then
        return
    end
    local container = ConsumableTrackerAddon.frames.mainConsumablesContainer
    -- Only a resize changes the width: a plain move must not replace the configured width with
    -- the wider one the content forced.
    local width = math.floor(container:GetWidth() + 0.5)
    if width ~= effectiveWindowWidth() then
        ConsumableTrackerAddon.db.profile.config.windowWidth = width
        if ns.RefreshOptions then
            ns.RefreshOptions()
        end
    end
    container:StopMovingOrSizing()
    reanchorMainContainer()
    placeDropZones()
    ConsumableTrackerAddon.addonState.windowDragActive = nil
end

--- This function is run only once; it creates the UI elements we only create one time.
---@return UIElements
local function buildMainContainers()
    local mainConsumablesContainer = CreateFrame("Frame", nil, UIParent)
    mainConsumablesContainer:SetSize(ConsumableTrackerAddon.db.profile.config.windowWidth, 100)
    mainConsumablesContainer:SetResizable(true)
    mainConsumablesContainer:SetMovable(true)
    mainConsumablesContainer:SetClampedToScreen(true)
    mainConsumablesContainer:Hide()

    local resizeButton = CreateFrame("Button", nil, mainConsumablesContainer)
    resizeButton:SetSize(11, 11)
    -- Anchor is set by setBuffContainerSize per bottomAnchor (header-on-top puts the grabber
    -- at BOTTOMRIGHT, header-on-bottom puts it at TOPRIGHT so it doesn't clash with the
    -- header's options button).
    resizeButton:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    resizeButton:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    resizeButton:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    resizeButton:RegisterForDrag("LeftButton")

    resizeButton:SetScript("OnDragStart", function()
        if ConsumableTrackerAddon.db.profile.config.lockTracker or InCombatLockdown() then
            return
        end
        mainConsumablesContainer:StartSizing("RIGHT")
        ConsumableTrackerAddon.addonState.windowDragActive = true
    end)

    resizeButton:SetScript("OnDragStop", function()
        stopWindowDrag()
    end)

    local headerRow = CreateFrame("Frame", nil, mainConsumablesContainer)
    headerRow:SetPoint("TOPLEFT", mainConsumablesContainer, "TOPLEFT", 0, 0)
    headerRow:SetPoint("RIGHT", mainConsumablesContainer, "RIGHT")
    headerRow:SetHeight(18)
    local bg = headerRow:CreateTexture(nil, "BACKGROUND")
    bg:SetColorTexture(0, 0, 0, 1)
    bg:SetAllPoints()

    headerRow:EnableMouse(true)
    headerRow:SetClampedToScreen(true)
    headerRow:SetMovable(true)
    headerRow:RegisterForDrag("LeftButton")
    headerRow:SetScript("OnDragStart", function()
        if ConsumableTrackerAddon.db.profile.config.lockTracker or InCombatLockdown() then
            return
        end
        mainConsumablesContainer:StartMoving()
        ConsumableTrackerAddon.addonState.windowDragActive = true
    end)
    headerRow:SetScript("OnDragStop", function()
        stopWindowDrag()
    end)

    local buttonFrame = CreateFrame("Frame", nil, headerRow)
    buttonFrame:SetWidth(48)
    -- settings, minimize, edit
    buttonFrame:SetPoint("TOPRIGHT", -1, 0)
    buttonFrame:SetPoint("BOTTOM", 0, 0)
    local buttonFrameTexture = buttonFrame:CreateTexture(nil, "BACKGROUND")
    buttonFrameTexture:SetAllPoints()
    buttonFrameTexture:SetColorTexture(0, 0, 0, 1)

    -- Active-profile label on the left, where the addon title used to be (dropped to save width).
    -- Display only; switching lives in the config dropdown's Profiles submenu. Bounded by the button
    -- cluster and clipped, with word-wrap off so a long profile name truncates with an ellipsis —
    -- the buttons keep their space when the container is narrowed.
    ---@class ProfileLabel : Button
    ---@field text FontString
    -- No SetClipsChildren here: across mainConsumablesContainer Hide()/Show() (hideInCombat)
    -- the clip rect goes stale and profileText renders blank. SetWordWrap(false) handles
    -- truncation, and the OnSizeChanged below hides the FontString entirely when the label
    -- is too narrow for anything but a lone "...".
    local profileLabel = CreateFrame("Button", nil, headerRow)
    profileLabel:SetPoint("LEFT", 4, 0)
    profileLabel:SetPoint("TOP")
    profileLabel:SetPoint("BOTTOM")
    profileLabel:SetPoint("RIGHT", buttonFrame, "LEFT", -4, 0)
    profileLabel:SetScript("OnClick", function()
        showProfilesDropdown()
    end)
    -- The profile label sits on top of the header drag region. Forward drag-to-move so users
    -- can grab the container by the label as well; OnClick still fires when there's no drag.
    profileLabel:RegisterForDrag("LeftButton")
    profileLabel:SetScript("OnDragStart", function()
        if ConsumableTrackerAddon.db.profile.config.lockTracker or InCombatLockdown() then
            return
        end
        mainConsumablesContainer:StartMoving()
        ConsumableTrackerAddon.addonState.windowDragActive = true
    end)
    profileLabel:SetScript("OnDragStop", function()
        stopWindowDrag()
    end)
    local profileText = profileLabel:CreateFontString(nil, "OVERLAY")
    profileText:SetPoint("LEFT", 0, 0)
    profileText:SetPoint("RIGHT", 0, 0)
    profileText:SetFont(utils.NotoSans, ConsumableTrackerAddon.db.profile.config.barFontSize)
    profileText:SetTextColor(0.6, 0.8, 1)
    profileText:SetJustifyH("LEFT")
    profileText:SetWordWrap(false)
    profileLabel.text = profileText

    profileLabel:SetScript("OnSizeChanged", function(_, width)
        if width >= 14 then
            profileText:Show()
        else
            profileText:Hide()
        end
    end)

    local settingsBtn = CreateFrame("Button", nil, buttonFrame)
    settingsBtn:SetSize(15, 15)
    settingsBtn:SetPoint("RIGHT")
    settingsBtn:SetScript("OnClick", function()
        showSettingsDropdown()
    end)
    settingsBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
    settingsBtn:SetScript("OnEnter", function()
        GameTooltip:SetOwner(settingsBtn, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.CONFIG_TITLE, 1, 0.82, 0)
        GameTooltip:AddLine(L.CONFIG_DESC, 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    settingsBtn:SetScript("OnLeave", GameTooltip_Hide)

    local buttonTexture = settingsBtn:CreateTexture()
    buttonTexture:SetAllPoints(settingsBtn)
    buttonTexture:SetTexture(ns.icons.SETTINGS_BUTTON)

    local minimizeButton = CreateFrame("Button", nil, buttonFrame)
    minimizeButton:SetSize(15, 15)
    minimizeButton:SetPoint("RIGHT", settingsBtn, "LEFT", -1, 0)
    minimizeButton:SetScript("OnClick", function()
        ConsumableTrackerAddon:ToggleCollapse()
    end)
    minimizeButton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
    minimizeButton:SetScript("OnEnter", function()
        GameTooltip:SetOwner(minimizeButton, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.COLLAPSE_TITLE, 1, 0.82, 0)
        GameTooltip:AddLine(L.COLLAPSE_DESC, 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    minimizeButton:SetScript("OnLeave", GameTooltip_Hide)

    local minimizeTexture = minimizeButton:CreateTexture()
    minimizeTexture:SetAllPoints(minimizeButton)

    local editButton = CreateFrame("Button", nil, buttonFrame)
    editButton:SetSize(15, 15)
    editButton:SetPoint("RIGHT", minimizeButton, "LEFT", -1, 0)
    editButton:SetScript("OnClick", function()
        ConsumableTrackerAddon:ToggleEditMode()
    end)
    editButton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
    editButton:SetScript("OnEnter", function()
        GameTooltip:SetOwner(editButton, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.EDIT_TITLE, 1, 0.82, 0)
        GameTooltip:AddLine(L.EDIT_ENTER_HINT, 1, 1, 1, true)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L.EDIT_BULLET_DRAG, 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine(L.EDIT_BULLET_CONFIGURE, 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine(L.EDIT_BULLET_REORDER, 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    editButton:SetScript("OnLeave", GameTooltip_Hide)

    local editTexture = editButton:CreateTexture()
    editTexture:SetTexture(ns.icons.EDIT_BUTTON)
    editTexture:SetAllPoints(editButton)

    -- "Active spell" style glowing border, shown only in edit mode (see refreshEditMode).
    local editGlow = editButton:CreateTexture(nil, "OVERLAY")
    editGlow:SetTexture("Interface\\SpellActivationOverlay\\IconAlert")
    editGlow:SetTexCoord(0.00781250, 0.50781250, 0.27734375, 0.52734375)
    editGlow:SetBlendMode("ADD")
    editGlow:SetPoint("TOPLEFT", editButton, "TOPLEFT", -4, 4)
    editGlow:SetPoint("BOTTOMRIGHT", editButton, "BOTTOMRIGHT", 4, -4)
    editGlow:Hide()

    local editGlowAnim = editGlow:CreateAnimationGroup()
    editGlowAnim:SetLooping("BOUNCE")
    local editGlowPulse = editGlowAnim:CreateAnimation("Alpha")
    editGlowPulse:SetFromAlpha(1)
    editGlowPulse:SetToAlpha(0.3)
    editGlowPulse:SetDuration(0.6)
    editGlowPulse:SetSmoothing("IN_OUT")

    local buffContainer = CreateFrame("Frame", nil, mainConsumablesContainer, "BackdropTemplate")
    buffContainer:SetBackdrop({ bgFile = "Interface/Tooltips/UI-Tooltip-Background" })
    buffContainer:SetBackdropColor(0, 0, 0, 0.8)
    resizeButton:SetFrameLevel(buffContainer:GetFrameLevel() + 3)

    -- Centered hint shown when the profile has no rows (see setBuffContainerSize's empty branch).
    local emptyMessage = buffContainer:CreateFontString(nil, "OVERLAY")
    emptyMessage:SetFont(utils.NotoSans, 10)
    emptyMessage:SetTextColor(0.8, 0.8, 0.8)
    emptyMessage:SetJustifyH("CENTER")
    emptyMessage:SetJustifyV("MIDDLE")
    emptyMessage:SetPoint("TOPLEFT", buffContainer, "TOPLEFT", 8, -6)
    emptyMessage:SetPoint("BOTTOMRIGHT", buffContainer, "BOTTOMRIGHT", -8, 6)
    emptyMessage:SetText(L.EMPTY_CONFIG_HINT)
    emptyMessage:Hide()

    -- Drop target shown only while the cursor holds an item/spell (see OnCursorChanged).
    -- Anchored below the container so it never disturbs the normal sized layout.
    local dropZone = CreateFrame("Frame", nil, mainConsumablesContainer, "BackdropTemplate")
    dropZone:SetPoint("TOPLEFT", mainConsumablesContainer, "BOTTOMLEFT", 0, -2)
    dropZone:SetPoint("TOPRIGHT", mainConsumablesContainer, "BOTTOMRIGHT", 0, -2)
    dropZone:SetHeight(28)
    styleDropZone(dropZone, L.DROPZONE_LABEL, nil, L.DROPZONE_HOVER)

    dropZone:SetScript("OnReceiveDrag", function()
        ConsumableTrackerAddon:AddRowFromCursor()
    end)
    -- Mouse-up handles both "released drag onto the zone" and "plain click on empty cursor".
    -- With a cursor: same as receiving the drop. Without: open the manual-add dialog so users
    -- can type an item/spell ID directly when they can't drag the source (cross-faction, etc.).
    dropZone:SetScript("OnMouseUp", function()
        if GetCursorInfo() then
            ConsumableTrackerAddon:AddRowFromCursor()
        else
            showAddManualSpellDialog()
        end
    end)

    -- Enchant variant of the bottom zone: split into mainhand / offhand halves, tinted the
    -- enchant blue. Shown in place of the plain zone while the cursor holds an enchant/imbue.
    local enchantDropZone = CreateFrame("Frame", nil, mainConsumablesContainer)
    enchantDropZone:SetPoint("TOPLEFT", mainConsumablesContainer, "BOTTOMLEFT", 0, -2)
    enchantDropZone:SetPoint("TOPRIGHT", mainConsumablesContainer, "BOTTOMRIGHT", 0, -2)
    enchantDropZone:SetHeight(28)
    enchantDropZone:Hide()

    ---@param labelText string
    ---@param slot WeaponSlot
    ---@param isLeft boolean
    local function createEnchantHalf(labelText, slot, isLeft)
        local half = CreateFrame("Frame", nil, enchantDropZone, "BackdropTemplate")
        half:SetPoint("TOP")
        half:SetPoint("BOTTOM")
        if isLeft then
            half:SetPoint("LEFT", enchantDropZone, "LEFT")
            half:SetPoint("RIGHT", enchantDropZone, "CENTER", -1, 0)
        else
            half:SetPoint("LEFT", enchantDropZone, "CENTER", 1, 0)
            half:SetPoint("RIGHT", enchantDropZone, "RIGHT")
        end
        styleDropZone(half, labelText, utils.EnchantColor, L.DROPZONE_HOVER)
        half:Show() -- parent governs visibility
        half:SetScript("OnReceiveDrag", function()
            ConsumableTrackerAddon:AddEnchantFromCursor(slot)
        end)
        half:SetScript("OnMouseUp", function()
            ConsumableTrackerAddon:AddEnchantFromCursor(slot)
        end)
    end
    -- Main-hand on the left half, off-hand on the right half (matches the character sheet).
    createEnchantHalf(L.MAINHAND, "mainhand", true)
    createEnchantHalf(L.OFFHAND, "offhand", false)

    return {
        mainConsumablesContainer = mainConsumablesContainer,
        buffContainer = buffContainer,
        emptyMessage = emptyMessage,
        dropZone = dropZone,
        enchantDropZone = enchantDropZone,
        headerRow = headerRow,
        minimizeButtonTexture = minimizeTexture,
        resizeButton = resizeButton,
        editButtonTexture = editTexture,
        editGlow = editGlow,
        editGlowAnim = editGlowAnim,
        profileLabel = profileLabel,
    }
end

-- Assign (or toggle off) a config to a talent spec, by config id. One config per spec AND one spec
-- per config: setting a spec overwrites its previous config, and the config is dropped from any other.
---@param spec integer  -- 1 = primary, 2 = secondary talent group
---@param configId integer
function ConsumableTrackerAddon:AssignSpecProfile(spec, configId)
    local map = self.db.profile.specProfiles
    if map[spec] == configId then
        map[spec] = nil -- clicking the assigned spec again clears it
        return
    end
    -- A config binds to one spec only: drop it from any other spec it currently holds. Setting
    -- map[spec] then overwrites whatever config previously held this spec (one config per spec).
    for s, id in pairs(map) do
        if id == configId then
            map[s] = nil
        end
    end
    map[spec] = configId
end

-- ===== Profile sharing via chat link + AceComm =====
--   1. Sender posts PLAIN TEXT "[ConsumableTracker: <sender> - <profile>]" into chat.
--      Plain text survives server-side sanitization unconditionally.
--   2. Both sender and receiver run a CHAT_MSG_* message filter that rewrites the plain
--      text into a clickable |Hgarrmission:consumabletracker|h...|h|r link. The
--      "garrmission:" link type is on Bliz's whitelist; the trailing "consumabletracker"
--      is an opaque ID, so the rewrite is purely client-side decoration.
--   3. SetItemRef hook catches the click on "garrmission:consumabletracker", parses
--      sender+profile out of the visible link text, then WHISPER-requests the serialized
--      profile via AceComm ("CTReq" prefix). The sender's addon replies with "CTDat".
--   4. Receiver validates + prompts; on accept stores WITHOUT activating.
local SHARE_COMM_REQ = "CTReq"
local SHARE_COMM_DAT = "CTDat"
local SHARE_LINK_TAG = "garrmission:consumabletracker"
-- Plain-text marker pattern used in chat. Receiver-side filter rewrites this into a link.
local SHARE_PLAIN_PATTERN = "%[ConsumableTracker: ([^%s]+) %- (.-)%]"
local SHARE_PAYLOAD_LIMIT = 32768

-- Session-only state. Lost on /reload.
---@type table<string, true>  @senderName -> true; ignore further shares from sender this session
local sharedIgnoreList = {}
---@type table<string, integer>  @lastReceived timestamp keyed by sender+payload, rate-limits popups
local sharedRecentTs = {}

---Locate one of this character's profile entries by name (case-sensitive).
---@param profileName string
---@return CTProfileEntry?
local function findOwnProfileByName(profileName)
    if not ConsumableTrackerAddon.db then
        return nil
    end
    for _, entry in ipairs(ConsumableTrackerAddon.db.profile.profiles) do
        if entry.name == profileName then
            return entry
        end
    end
    return nil
end

---Sender side: another player clicked our share link and is asking for the serialized
---profile. Look up by name; if we own one, serialize + reply via WHISPER. Silently drop
---requests for profiles we don't have (stale or fake).
---@param prefix string
---@param payload string
---@param distribution string
---@param sender string
local function onShareRequestReceived(prefix, payload, distribution, sender)
    if prefix ~= SHARE_COMM_REQ then
        return
    end
    local profileName = payload
    local entry = findOwnProfileByName(profileName)
    if not entry then
        return
    end
    local serialized = ConsumableTrackerAddon:Serialize({
        v = 1,
        name = entry.name,
        buffs = entry.buffs,
    })
    ConsumableTrackerAddon:SendCommMessage(SHARE_COMM_DAT, serialized, "WHISPER", sender, "NORMAL")
end

---Receiver: deserialize the sender's response, validate, prompt to accept.
---@param prefix string
---@param payload string
---@param distribution string
---@param sender string
local function onShareDataReceived(prefix, payload, distribution, sender)
    if prefix ~= SHARE_COMM_DAT then
        return
    end
    if sharedIgnoreList[sender] then
        return
    end
    if #payload > SHARE_PAYLOAD_LIMIT then
        return -- guard against oversize garbage from a misbehaving / malicious peer
    end
    -- Throttle: ignore a duplicate payload from same sender within 5s.
    local key = sender .. "|" .. payload:sub(1, 64)
    local now = GetTime()
    if sharedRecentTs[key] and now - sharedRecentTs[key] < 5 then
        return
    end
    sharedRecentTs[key] = now

    local ok, obj = ConsumableTrackerAddon:Deserialize(payload)
    if not ok or type(obj) ~= "table" or type(obj.name) ~= "string" or type(obj.buffs) ~= "table" then
        return
    end
    -- Strip to the known BuffConfig shape; don't trust extra keys from the wire.
    local cleanBuffs = {}
    for _, row in ipairs(obj.buffs) do
        if type(row) == "table" then
            cleanBuffs[#cleanBuffs + 1] = row
        end
    end
    removeMisplacedEnchants(cleanBuffs)
    -- Validate before prompting. result == 2 is a hard schema failure (likely a version
    -- skew between sender and receiver); surface it so the user knows to upgrade.
    -- result == 1 (item cache miss) is non-fatal and resolves later — pass through.
    local result = ns.Validator.Validate(true, cleanBuffs)
    if result == 2 then
        ConsumableTrackerAddon:Print(string.format(L.MSG_SHARE_VERSION_MISMATCH, sender))
        return
    end
    local importName = string.format(L.PROFILE_FROM_FORMAT, obj.name, sender)
    -- StaticPopup_Show only forwards two text args; pre-format the body since we have three
    -- substitutions (sender, profile name, row count).
    StaticPopupDialogs["CONSUMABLE_TRACKER_RECEIVE_PROFILE"].text =
        string.format(L.OPT_RECEIVE_PROFILE_CONFIRM, sender, obj.name, #cleanBuffs)
    local dialog = StaticPopup_Show("CONSUMABLE_TRACKER_RECEIVE_PROFILE")
    if dialog then
        dialog.data = {
            importName = importName,
            buffs = cleanBuffs,
            sender = sender,
        }
    end
end

-- Idempotent register; called from OnEnable so receivers are listening even if they
-- never personally trigger the share UI this session.
local shareCommRegistered = false
local function ensureShareCommRegistered()
    if shareCommRegistered then
        return
    end
    shareCommRegistered = true
    ConsumableTrackerAddon:RegisterComm(SHARE_COMM_REQ, onShareRequestReceived)
    ConsumableTrackerAddon:RegisterComm(SHARE_COMM_DAT, onShareDataReceived)
end

---Receiver-side click on a CT share link. Asks the sender for the serialized profile.
---@param sender string
---@param profileName string
local function onShareLinkClicked(sender, profileName)
    if not sender or sender == "" or not profileName or profileName == "" then
        return
    end
    if sender == (UnitName("player") or "") then
        -- Clicked own link: just show what would be shared, no network round-trip needed.
        local entry = findOwnProfileByName(profileName)
        if not entry then
            return
        end
        local importName = string.format(L.PROFILE_FROM_FORMAT, entry.name, sender)
        StaticPopupDialogs["CONSUMABLE_TRACKER_RECEIVE_PROFILE"].text =
            string.format(L.OPT_RECEIVE_PROFILE_CONFIRM, sender, entry.name, #entry.buffs)
        local dialog = StaticPopup_Show("CONSUMABLE_TRACKER_RECEIVE_PROFILE")
        if dialog then
            dialog.data = { importName = importName, buffs = entry.buffs, sender = sender }
        end
        return
    end
    ConsumableTrackerAddon:SendCommMessage(SHARE_COMM_REQ, profileName, "WHISPER", sender, "NORMAL")
end

-- Intercept clicks on the rewritten link. hooksecurefunc is additive, so the original
-- SetItemRef still runs — we only react when the link is our marker tag.
hooksecurefunc("SetItemRef", function(link, text)
    if link ~= SHARE_LINK_TAG then
        return
    end
    local sender, profileName, err = ns.Pure.ParseShareLinkText(text)
    if err then
        ConsumableTrackerAddon:Print(string.format(L.SHARE_LINK_INVALID, err))
        return
    end
    onShareLinkClicked(sender, profileName)
end)

-- Rewrite plain-text share markers in incoming chat to clickable links. Same filter
-- used by WeakAuras: matches "[ConsumableTracker: <player> - <profile>]" in the chat
-- message body and replaces it with a "garrmission:consumabletracker" hyperlink whose
-- VISIBLE LABEL still carries the parsed sender + profile name. The garrmission link
-- type is on Bliz's chat whitelist; the trailing "consumabletracker" is treated as an
-- opaque ID, so this is purely client-side decoration.
local function chatLinkFilter(_, _, msg, ...)
    local newMsg = ""
    local remaining = msg
    local rewrote = false
    repeat
        local start, finish, characterName, displayName = remaining:find(SHARE_PLAIN_PATTERN)
        if characterName and displayName then
            characterName = characterName:gsub("|c[Ff][Ff]......", ""):gsub("|r", "")
            displayName = displayName:gsub("|c[Ff][Ff]......", ""):gsub("|r", "")
            newMsg = newMsg
                .. remaining:sub(1, start - 1)
                .. string.format(
                    "|H%s|h|cffffff00[ConsumableTracker: %s - %s]|h|r",
                    SHARE_LINK_TAG,
                    characterName,
                    displayName
                )
            remaining = remaining:sub(finish + 1)
            rewrote = true
        else
            newMsg = newMsg .. remaining
            break
        end
    until false
    if rewrote then
        return false, newMsg, ...
    end
end

for _, ev in ipairs({
    "CHAT_MSG_CHANNEL",
    "CHAT_MSG_YELL",
    "CHAT_MSG_GUILD",
    "CHAT_MSG_OFFICER",
    "CHAT_MSG_PARTY",
    "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID",
    "CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_SAY",
    "CHAT_MSG_WHISPER",
    "CHAT_MSG_WHISPER_INFORM",
    "CHAT_MSG_BN_WHISPER",
    "CHAT_MSG_BN_WHISPER_INFORM",
    "CHAT_MSG_INSTANCE_CHAT",
    "CHAT_MSG_INSTANCE_CHAT_LEADER",
}) do
    ChatFrame_AddMessageEventFilter(ev, chatLinkFilter)
end

-- Confirmation popup for the modal's "Delete row" button. CloseRowEditDialog hides this
-- popup so OnAccept can't fire after the modal goes away. Store the rowConfig table by
-- identity so a reorder between click and accept still deletes the row the user picked.
StaticPopupDialogs["CONSUMABLE_TRACKER_DELETE_ROW"] = StaticPopupDialogs["CONSUMABLE_TRACKER_DELETE_ROW"]
    or {
        text = L.OPT_DELETE_ROW_CONFIRM,
        button1 = ACCEPT,
        button2 = CANCEL,
        OnAccept = function(_, data)
            for i, c in ipairs(getTrackedBuffs()) do
                if c == data.rowConfig then
                    ConsumableTrackerAddon:CloseRowEditDialog()
                    ConsumableTrackerAddon:RemoveTrackedRow(i)
                    return
                end
            end
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
    }

StaticPopupDialogs["CONSUMABLE_TRACKER_RECEIVE_PROFILE"] = StaticPopupDialogs["CONSUMABLE_TRACKER_RECEIVE_PROFILE"]
    or {
        text = L.OPT_RECEIVE_PROFILE_CONFIRM,
        button1 = ACCEPT,
        button2 = CANCEL,
        button3 = L.OPT_IGNORE_SENDER,
        OnAccept = function(_, data)
            if not data then
                return
            end
            ConsumableTrackerAddon:ImportSharedProfile(data.importName, data.buffs)
        end,
        OnAlt = function(_, data)
            if data and data.sender then
                sharedIgnoreList[data.sender] = true
            end
        end,
        timeout = 60,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
    }

---Drop the share marker into the user's current chat editbox as plain text. They pick
---the channel and hit Enter. Our incoming-chat filter on the receiving end (and on the
---sender's own CHAT_MSG_*_INFORM echo) converts the marker into a clickable link.
---@param entry CTProfileEntry
local function insertProfileShareLink(entry)
    local senderName = UnitName("player") or "?"
    local marker = string.format("[ConsumableTracker: %s - %s]", senderName, entry.name)
    -- Defer one tick so the dropdown close doesn't steal focus from the editbox we're
    -- about to populate.
    C_Timer.After(0, function()
        local edit = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
        if edit and edit:IsShown() then
            edit:Insert(marker)
            return
        end
        if ChatFrame_OpenChat then
            ChatFrame_OpenChat(marker)
        end
    end)
end

---Append an imported profile to the receiver's profile list. Does NOT activate it.
---@param importName string  @display name to use (already suffixed with "<from sender>")
---@param buffs BuffConfig[]  @already wire-cleaned BuffConfig array
function ConsumableTrackerAddon:ImportSharedProfile(importName, buffs)
    local result, _, err = ns.Validator.Validate(true, buffs)
    if result == 2 then
        self:Print(string.format(L.MSG_PROFILE_IMPORT_FAILED, importName, err or L.MSG_INVALID_CONFIG))
        return
    end
    local db = self.db
    local p = db.profile
    local finalName = importName
    local n = 2
    while findOwnProfileByName(finalName) do
        finalName = string.format("%s (%d)", importName, n)
        n = n + 1
    end
    -- Shared profiles arrive opaque (could be a 1.x config, could carry custom `buff`
    -- overrides for items the sender knows but we don't). Run the same tidy pass we
    -- apply on save so the imported config plays by our normalized shape from the start.
    ns.Pure.NormalizeConfig(buffs)
    local newEntry = {
        id = p.nextId or 1,
        name = finalName,
        buffs = buffs,
    }
    p.nextId = (p.nextId or 1) + 1
    p.profiles[#p.profiles + 1] = newEntry
    self:Print(string.format(L.MSG_PROFILE_IMPORTED, finalName))
end

---Sender entry point: posts a sharing hyperlink for the given profile into the chat
---editbox. The receiver clicks the link to fetch.
---@param entry CTProfileEntry
function ConsumableTrackerAddon:ShareProfileToChat(entry)
    ensureShareCommRegistered()
    if InCombatLockdown() then
        self:Print(L.ERR_SWITCH_PROFILE_COMBAT)
        return
    end
    insertProfileShareLink(entry)
end

-- List this character's configs in display order (active checked) + the manage entry. Clicking a
-- config sets it active. Spec bindings live in the manage dialog now, not nested in this menu.
---@param level integer
local function addProfileMenuButtons(level)
    local p = ConsumableTrackerAddon.db.profile
    local specMap = p.specProfiles or {}
    local dualSpec = ns.isDualSpecAvailable()
    for _, entry in ipairs(p.profiles) do
        local info = UIDropDownMenu_CreateInfo()
        -- Append a muted (P)/(S) tag for the profile bound to primary/secondary spec, so users can
        -- see at a glance which profile auto-loads on each spec swap. Skip when dual spec isn't
        -- available on this character (Classic Era pre-Hardcore, or dual spec not yet purchased).
        local suffix = ""
        if dualSpec then
            local talentGroup
            if specMap[1] == entry.id then
                talentGroup = 1
                suffix = " " .. utils.EncapsulateStringInColor("(P)", TOGGLE_GREY)
            elseif specMap[2] == entry.id then
                talentGroup = 2
                suffix = " " .. utils.EncapsulateStringInColor("(S)", TOGGLE_GREY)
            end
            if talentGroup then
                local icon = ns.specTabIcon(talentGroup)
                if icon then
                    suffix = " |T" .. tostring(icon) .. ":14|t" .. suffix
                end
            end
        end
        info.text = entry.name .. suffix
        info.checked = entry.id == p.active
        info.func = function()
            -- Submenu items only close their own level by default; force the whole dropdown
            -- chain down so picking a profile doesn't leave the parent menu hovering open.
            CloseDropDownMenus()
            -- Shift-click shares the profile to chat as a clickable hyperlink instead of
            -- activating it. Plain click activates as before.
            if IsShiftKeyDown() then
                ConsumableTrackerAddon:ShareProfileToChat(entry)
                return
            end
            ConsumableTrackerAddon:SetActiveConfig(entry.id)
        end
        UIDropDownMenu_AddButton(info, level)
    end

    -- Manage window: create / rename / delete profiles. Cross-character copying lives in the
    -- AceDBOptions profiles tab under Addon Settings.
    local manage = UIDropDownMenu_CreateInfo()
    -- Cog icon prefix + green label so it stands apart from the profile list.
    manage.text = "|TInterface\\Buttons\\UI-OptionsButton:14|t "
        .. utils.EncapsulateStringInColor(L.MANAGE_PROFILES, { r = 0.25, g = 1, b = 0.25 })
    manage.notCheckable = true
    manage.func = function()
        CloseDropDownMenus()
        ns.OpenProfilesPanel()
    end
    UIDropDownMenu_AddButton(manage, level)

    -- Greyed-out footer hint below the manage button.
    local hint = UIDropDownMenu_CreateInfo()
    hint.text = utils.EncapsulateStringInColor(L.PROFILES_DROPDOWN_HINT, TOGGLE_GREY)
    hint.notCheckable = true
    hint.disabled = true
    UIDropDownMenu_AddButton(hint, level)
end

---@type Frame?
local profilesMenuFrame

-- Profiles-only dropdown, anchored at the cursor. Reused by both the gear submenu and the
-- profile-label click. Keeps a singleton frame (Bliz frames can't be freed) and re-binds the
-- init handler on each open so the live profile list is rebuilt every time.
showProfilesDropdown = function()
    if not profilesMenuFrame then
        profilesMenuFrame = CreateFrame("Frame", nil, UIParent, "UIDropDownMenuTemplate")
    end
    if UIDROPDOWNMENU_OPEN_MENU == profilesMenuFrame then
        CloseDropDownMenus()
        return
    end
    UIDropDownMenu_Initialize(profilesMenuFrame, function(_, level)
        if level == 1 then
            addProfileMenuButtons(level)
        end
    end, "MENU")
    ToggleDropDownMenu(1, nil, profilesMenuFrame, "cursor", 0, 0)
end

---@type Frame?
local settingsMenuFrame

showSettingsDropdown = function()
    -- Lazy singleton: keep one UIDropDownMenuTemplate frame around for the session. Bliz
    -- Frames can't be freed, and the user clicks this dropdown repeatedly — recreating per
    -- click would leak a frame each time.
    if not settingsMenuFrame then
        settingsMenuFrame = CreateFrame("Frame", nil, UIParent, "UIDropDownMenuTemplate")
    end
    local menuFrame = settingsMenuFrame
    -- Clicking the gear icon while our dropdown is already open dismisses it instead of
    -- re-opening on top of itself.
    if UIDROPDOWNMENU_OPEN_MENU == menuFrame then
        CloseDropDownMenus()
        return
    end

    ---@param _ any
    ---@param level integer
    local function InitMenu(_, level)
        if level == 2 and UIDROPDOWNMENU_MENU_VALUE == "profiles" then
            addProfileMenuButtons(level)
            return
        end
        if level ~= 1 then
            return
        end

        local title = UIDropDownMenu_CreateInfo()
        title.text = "ConsumableTracker"
        title.isTitle = true
        title.notCheckable = true
        UIDropDownMenu_AddButton(title, level)

        -- Profiles submenu: expands to this character's profile list (see addProfileMenuButtons).
        local profiles = UIDropDownMenu_CreateInfo()
        profiles.text = L.PROFILES
        profiles.value = "profiles"
        profiles.hasArrow = true
        profiles.notCheckable = true
        UIDropDownMenu_AddButton(profiles, level)

        local settings = UIDropDownMenu_CreateInfo()
        settings.text = L.MENU_SETTINGS
        settings.func = function()
            ConsumableTrackerAddon:OpenBlizzardSettings()
        end
        settings.notCheckable = true
        UIDropDownMenu_AddButton(settings, level)

        -- Quick lock toggle — mirrors the options-panel `lockTracker` checkbox so users can
        -- flip it without opening the settings panel. Hides the resize grabber too.
        local lock = UIDropDownMenu_CreateInfo()
        lock.text = L.OPT_LOCK_NAME
        lock.checked = ConsumableTrackerAddon.db.profile.config.lockTracker == true
        lock.isNotRadio = true
        lock.func = function()
            local locked = not ConsumableTrackerAddon.db.profile.config.lockTracker
            ConsumableTrackerAddon.db.profile.config.lockTracker = locked
            -- Direct grabber toggle: avoids setBuffContainerSize's SetPoint chain on
            -- mainConsumablesContainer, which would trip ADDON_ACTION_BLOCKED in combat
            -- because the container has secure descendants. The drag-start guards read
            -- lockTracker at event time, so no further setup is needed.
            ConsumableTrackerAddon.frames.resizeButton:SetShown(not locked)
            -- Keep the options panel's lock checkbox in sync if it's open.
            if ns.RefreshOptions then
                ns.RefreshOptions()
            end
        end
        UIDropDownMenu_AddButton(lock, level)

        local conf = UIDropDownMenu_CreateInfo()
        conf.text = L.MENU_ADVANCED
        conf.func = function()
            ConsumableTrackerAddon:OpenSettings()
        end
        conf.notCheckable = true
        UIDropDownMenu_AddButton(conf, level)
    end
    UIDropDownMenu_Initialize(menuFrame, InitMenu, "MENU")
    ToggleDropDownMenu(1, nil, menuFrame, "cursor", 0, 0)
end

function ConsumableTrackerAddon:ToggleCollapse()
    -- We don't allow minimizing the container while in edit mode (all rows are shown then).
    if InCombatLockdown() then
        ConsumableTrackerAddon:Print(L.ERR_COLLAPSE_COMBAT)
        return
    end
    if not editModeActive then
        ConsumableTrackerAddon.db.profile.config.collapsed = not ConsumableTrackerAddon.db.profile.config.collapsed
        setBuffContainerSize()
    end
end

local determineIconForNonActiveSpell = ns.Pure.DetermineIconForNonActiveSpell

---@param row integer
---@return nil
local function resetBuff(row)
    local removedBuff = ConsumableTrackerAddon.addonState.resolvedConfiguration[row]

    local icon, name, textColor, hasUseableSpell = determineIconForNonActiveSpell(removedBuff)

    ---@type StateUpdate
    local state = {
        fullBar = false, -- charges and duration ignored if fullbar is non-nil
        name = name,
        icon = icon,
        textColor = textColor,
        protection = { average = 0, min = 0, max = 0, absorbed = 0 },
        desaturateIcon = false,
    }

    -- Only update itemCount if we have one for the key, otherwise nil
    if removedBuff.totalItemCount ~= nil then
        state.itemCount = removedBuff.totalItemCount
        state.desaturateIcon = not hasUseableSpell and removedBuff.totalItemCount == 0
    end

    ConsumableTrackerAddon:updateState(row, state)
end

--- Checks for enchants and returns row numbers with an active enchant as row -> bool
---@param chargesOnly boolean
---@return table<integer,true>
local function checkEnchants(chargesOnly)
    if
        next(ConsumableTrackerAddon.addonState.enchantIdIdToResolvedBuff[utils.ENCHANT_SLOT_MAINHAND]) == nil
        and next(ConsumableTrackerAddon.addonState.enchantIdIdToResolvedBuff[utils.ENCHANT_SLOT_OFFHAND]) == nil
    then
        -- No enchants mapped, nothing to do.
        return {}
    end

    ---@type table<integer,true>
    local foundEnchantsAtRows = {}

    for _, active in ipairs(ns.api.GetWeaponEnchants()) do
        local slot = active.slot
        local data = ConsumableTrackerAddon.addonState.enchantIdIdToResolvedBuff[slot][active.id]
        -- A row shows one enchant; when two on the same weapon share a row, the first one wins.
        if data and not foundEnchantsAtRows[data.row] then
            -- used to prevent resetting updated rows after this function.
            foundEnchantsAtRows[data.row] = true

            ---@type PoisonCharges
            local charges = {
                remaining = active.charges,
                maximum = (data.enchant and data.enchant.charges) or 0,
            }

            if chargesOnly then
                if active.charges > 0 then
                    ConsumableTrackerAddon:updateState(data.row, {
                        charges = charges,
                    })
                end
            else
                ---@type StateUpdate
                local update = {
                    charges = charges,
                    duration = {
                        duration = data.enchant.duration * 60, -- provided in minutes
                        expirationTime = GetTime() + (active.timeLeft / 1000),
                    },
                    textColor = { r = 1, g = 1, b = 1 },
                    desaturateIcon = false,
                }
                if data.item then
                    -- Use the name and icon of the applied item
                    update.name = utils.AddEnchantPrefix(slot, data.item.name)
                    update.icon = data.item.icon
                end
                if data.spell then
                    -- Use the name and icon of the spell
                    update.name = utils.AddEnchantPrefix(slot, data.spell.name)
                    update.icon = data.spell.icon
                end
                ConsumableTrackerAddon:updateState(data.row, update)
            end
        end
    end

    return foundEnchantsAtRows
end

-- called when inventory changes and only modifies that part
---@return nil
local function countItems()
    -- prevent counting items twice
    ---@type table<integer,integer>
    local countedItems = {}

    ---@param resolvedItem ResolvedItem
    ---@return integer
    local function countItem(resolvedItem)
        local count = countedItems[resolvedItem.itemID]
        -- only ever count an item once per iteration.
        if count == nil then
            count = C_Item.GetItemCount(resolvedItem.itemID, false, true)
            countedItems[resolvedItem.itemID] = count
        end

        resolvedItem.count = count
        return count
    end

    ---@param row ResolvedRow
    ---@param count integer
    local function countRow(row, count)
        -- All items init total count to nil, see below. Spells want this to remain at nil.
        if row.totalItemCount == nil then
            row.totalItemCount = 0
        end

        row.totalItemCount = row.totalItemCount + count
    end

    -- first, we need to count all items.
    for _, data in ipairs(ConsumableTrackerAddon.addonState.resolvedConfiguration) do
        -- reset count
        data.totalItemCount = nil

        for _, buffInfo in ipairs(data.buffs) do
            if buffInfo.isMultiItem then
                for _, item in ipairs(buffInfo.item) do
                    countRow(data, countItem(item))
                end
            elseif buffInfo.item then
                countRow(data, countItem(buffInfo.item))
            end
        end

        -- Spell rows with an `ingredient` reagent: count it so the row behaves like an
        -- items row for count display + minimum coloring.
        if data.ingredientItem then
            countRow(data, countItem(data.ingredientItem))
        end
    end

    -- find rows with an active buff
    ---@type table<integer,true>
    local rowsWithActiveBuffs = {}
    for _, d in pairs(ConsumableTrackerAddon.addonState.auraInstances) do
        rowsWithActiveBuffs[ConsumableTrackerAddon.addonState.spellIdToResolvedBuff[d].row] = true
    end

    -- Now we can resolve icons and enchant status.
    for row, _ in pairs(checkEnchants(false)) do
        rowsWithActiveBuffs[row] = true
    end

    for row, data in ipairs(ConsumableTrackerAddon.addonState.resolvedConfiguration) do
        -- only update rows with a count, i.e. not spells, or enchant rows, since they can be only spells (shaman imbues)
        if data.totalItemCount or data.enchantSlot then
            ---@type StateUpdate
            local state = {
                tooltip = data.totalItemCount and utils.CreateTooltipForRow(data),
                itemCount = data.totalItemCount,
            }

            -- Skip rows with active buffs/enchants — those keep the active path's white
            -- label (set by ComputeBuffState). Only inactive rows route through the
            -- count/minimum color rules.
            if not rowsWithActiveBuffs[row] then
                local icon, name, textColor, hasUseableSpell =
                    determineIconForNonActiveSpell(ConsumableTrackerAddon.addonState.resolvedConfiguration[row])
                state.name = name
                state.icon = icon
                state.textColor = textColor
                state.desaturateIcon = not hasUseableSpell and data.totalItemCount == 0
                state.fullBar = false
            end

            -- This might be an empty state object if it's a weapon imbue that is currenctly active.
            if next(state) then
                ConsumableTrackerAddon:updateState(row, state)
            end
        end
    end

    layoutAllFoldouts() -- owned items may have changed
end

-- Last readable data of each active tracked aura, by aura instance ID. Outlives resetState so a
-- rebuild while auras are hidden can put the running timers back.
---@type table<integer, AuraData>
local knownAuras = {}

---@param resolvedBuff ResolvedBuff
---@param auraData AuraData
local function setBuffTimer(resolvedBuff, auraData)
    knownAuras[auraData.auraInstanceID] = auraData
    ConsumableTrackerAddon.addonState.unknownRows[resolvedBuff.row] = nil
    local spellId = resolvedBuff.spell.spellID
    local resolvedRow = ConsumableTrackerAddon.addonState.resolvedConfiguration[resolvedBuff.row]
    local computed = ns.Pure.ComputeBuffState(
        resolvedRow,
        resolvedBuff,
        auraData,
        ConsumableTrackerAddonProtections[spellId],
        GetTime()
    )

    if ns.protectionPots[spellId] then
        ConsumableTrackerAddonProtections[spellId] = computed.absorbedAfter
    end

    ConsumableTrackerAddon:updateState(resolvedBuff.row, computed.state)
end

-- Set when an aura update could not be read because addon restrictions hid it; the next readable
-- UNIT_AURA or a lifted restriction (ADDON_RESTRICTION_STATE_CHANGED) runs a full rescan.
local auraRefreshPending = false

-- Broker readers preserve unknown status when an aura rescan was denied.
---@return boolean
function ns.BrokerAurasPending()
    return auraRefreshPending or ns.api.AurasHidden()
end

-- False while combat restrictions hide the aura's fields as secret values.
---@param auraData AuraData
---@return boolean
local function isAuraReadable(auraData)
    local api = ns.api
    return not (
        api.IsSecret(auraData.spellId)
        or api.IsSecret(auraData.auraInstanceID)
        or api.IsSecret(auraData.expirationTime)
        or api.IsSecret(auraData.duration)
    )
end

---@param auraIds integer[]
local function updateBuffsFromAuras(auraIds)
    for _, auraId in pairs(auraIds) do
        if ns.api.IsSecret(auraId) then
            auraRefreshPending = true
        -- check if the buff is one we're tracking
        elseif ConsumableTrackerAddon.addonState.auraInstances[auraId] then
            local auraData = C_UnitAuras.GetAuraDataByAuraInstanceID("player", auraId)

            if auraData and isAuraReadable(auraData) then
                setBuffTimer(ConsumableTrackerAddon.addonState.spellIdToResolvedBuff[auraData.spellId], auraData)
            elseif auraData then
                auraRefreshPending = true
            end
        end
    end
end

---@param auraIds integer[]
local function removeBuffsFromAuras(auraIds)
    ---@type table<integer,true>
    local rowsToReset = {}
    for _, auraId in pairs(auraIds) do
        -- check if the buff is one we're tracking
        local spellId = not ns.api.IsSecret(auraId) and ConsumableTrackerAddon.addonState.auraInstances[auraId]
        if ns.api.IsSecret(auraId) then
            auraRefreshPending = true
        else
            knownAuras[auraId] = nil
        end
        if spellId then
            local removedBuff = ConsumableTrackerAddon.addonState.spellIdToResolvedBuff[spellId]
            -- Make sure we don't try this again before it's added back
            ConsumableTrackerAddon.addonState.auraInstances[auraId] = nil
            -- Get rid of global state for this protection potion, if it is one.
            ConsumableTrackerAddonProtections[removedBuff.spell] = nil
            rowsToReset[removedBuff.row] = true
        end
    end

    -- Find any other active auras that map to the same row and reapply that row.
    -- If we don't find this, we reset the buff row.
    for row, _ in pairs(rowsToReset) do
        local replaced = false
        for auraInstanceId, spellId in pairs(ConsumableTrackerAddon.addonState.auraInstances) do
            local otherBuff = ConsumableTrackerAddon.addonState.spellIdToResolvedBuff[spellId]
            if otherBuff.row == row then
                -- In all cases, this aura should exist on the player at this point.
                local replacingAura = C_UnitAuras.GetAuraDataByAuraInstanceID("player", auraInstanceId)
                if replacingAura then
                    -- An unreadable aura is still present: keep the row instead of resetting it.
                    if isAuraReadable(replacingAura) then
                        setBuffTimer(otherBuff, replacingAura)
                    else
                        auraRefreshPending = true
                    end
                    replaced = true
                    break
                end
            end
        end
        if not replaced then
            resetBuff(row)
        end
    end
end

---@param auraData AuraData
---@return ResolvedBuff|nil
local function addBuffFromAuraData(auraData)
    if not isAuraReadable(auraData) then
        auraRefreshPending = true
        return nil
    end
    -- filters to only the buffs we are monitoring
    local buff = ConsumableTrackerAddon.addonState.spellIdToResolvedBuff[auraData.spellId]
    if buff then
        setBuffTimer(buff, auraData)
        ConsumableTrackerAddon.addonState.auraInstances[auraData.auraInstanceID] = auraData.spellId
        -- return the buff data of the matched buff, used to filter out resets
        return buff
    end

    return nil
end

---@return nil
local function checkBuffs()
    -- A full rescan with hidden auras would reset rows that are still active; keep the current
    -- state until the auras are readable again.
    if ns.api.AurasHidden() then
        auraRefreshPending = true
        return
    end
    ---@type AuraData[]
    local auras = {}
    for i = 1, 40 do
        local auraData, denied = ns.api.GetPlayerAura(C_UnitAuras.GetBuffDataByIndex, i)
        -- Single auras can be hidden, or access denied, even when AurasHidden says otherwise.
        if denied or (auraData and not isAuraReadable(auraData)) then
            auraRefreshPending = true
            return
        end
        if not auraData then
            break
        end
        auras[#auras + 1] = auraData
    end
    auraRefreshPending = false

    -- reset aura mappings
    ConsumableTrackerAddon.addonState.auraInstances = {}
    ConsumableTrackerAddon.addonState.unknownRows = {}
    knownAuras = {}

    ---@type table<integer, boolean>
    local rowsToNotReset = {}

    for _, auraData in ipairs(auras) do
        -- returns nil if the aura is not tracked
        local addedBuffData = addBuffFromAuraData(auraData)
        if addedBuffData then
            rowsToNotReset[addedBuffData.row] = true
        end
    end

    -- init all the spells we didn't just update to 0 / default.
    for row, resolvedRow in ipairs(ConsumableTrackerAddon.addonState.resolvedConfiguration) do
        -- skip the rows we just updated or enchants; echants are checked in countItems as they are not buffs.
        if not rowsToNotReset[row] and not resolvedRow.enchantSlot then
            resetBuff(row)
        end
    end
end

-- Fill freshly built rows when hidden auras blocked the scan: put back the timers that were running,
-- and mark every other buff row unknown until the pending rescan. Enchants are never hidden.
local function restoreKnownAuras()
    local state = ConsumableTrackerAddon.addonState
    for row, resolvedRow in ipairs(state.resolvedConfiguration) do
        if not resolvedRow.enchantSlot then
            state.unknownRows[row] = true
        end
    end
    for _, auraData in ipairs(ns.Pure.GetRunningAuras(knownAuras, GetTime())) do
        addBuffFromAuraData(auraData)
    end
    for row in pairs(state.unknownRows) do
        resetBuff(row)
    end
end

---@param cd Cooldown
---@param start number
---@param duration number
---@param enable integer?
---@param modrate number?
local function applyCooldown(cd, start, duration, enable, modrate)
    -- Secret cooldown values can't be compared; keep the current swipe until they're readable.
    if ns.api.IsSecret(duration) or ns.api.IsSecret(enable) then
        return
    end
    if enable and duration > 0 then
        cd:SetCooldown(start, duration, modrate)
    else
        cd:Clear()
    end
end

---@param btn BarButton
local function refreshButtonCooldown(btn)
    if not btn.cooldown then
        return
    end

    local item = btn:GetAttribute("item")
    if item then
        local itemAsNumber = tonumber(item)
        if not itemAsNumber then
            return
        end
        applyCooldown(btn.cooldown, C_Container.GetItemCooldown(itemAsNumber))
        return
    end

    local spell = btn:GetAttribute("spell")
    if not spell then
        return
    end
    applyCooldown(btn.cooldown, ns.api.GetSpellCooldown(spell))
end

local function checkItemCooldowns()
    for _, bar in pairs(ConsumableTrackerAddon.addonState.bars) do
        for _, btn in pairs(bar.itemContainer.buttons) do
            refreshButtonCooldown(btn)
        end
    end
end

---@type FunctionContainer?
local enchantPoller = nil
local function pollEnchants()
    if enchantPoller then
        enchantPoller:Cancel()
        enchantPoller = nil
    end
    -- Skip the 1Hz ticker entirely when no row tracks a weapon enchant.
    local maps = ConsumableTrackerAddon.addonState.enchantIdIdToResolvedBuff
    if not (next(maps[utils.ENCHANT_SLOT_MAINHAND]) or next(maps[utils.ENCHANT_SLOT_OFFHAND])) then
        return
    end
    enchantPoller = C_Timer.NewTicker(1, function()
        checkEnchants(true)
        attemptToUpdateVisibleRows()
    end)
end

local function stopEnchantPoller()
    if enchantPoller then
        enchantPoller:Cancel()
        enchantPoller = nil
    end
end

-- Bar-rebuild API:
--
--   reloadActiveConfig (private) — validate the active profile's buffs, defer in combat,
--                                  retry on transient item-cache misses, rebuild bars on
--                                  success + refresh label/edit/options + determineVisibility.
--                                  In-file callers use this directly.
--   SaveProfileBuffs(buffs)      — public: write a new buff list to the active profile and
--                                  trigger a reload. Used by external surfaces (advanced
--                                  editor) that hand back a fresh BuffConfig list.
--   ReloadActiveProfile          — EnsureProfileShape + MigrateProfileConfig + bar reload
--                                  + container re-anchor. Call when the AceDB profile
--                                  changes (cross-character copy, AceDBOptions switch).

local MAX_INIT_RETRIES = 3
-- Seconds to wait for requested item data before reloading anyway (which uses up a retry).
local ITEM_WAIT_TIMEOUT = 10

-- Forward decl so call sites earlier in the file (event handlers, drop commits, etc.)
-- can reference the bar reload helper that's only defined further down.
---@type fun(retriesLeft: integer?)
local reloadActiveConfig

-- Requests the uncached items and reloads once all are answered, or after ITEM_WAIT_TIMEOUT,
-- with one retry fewer. An item the server says doesn't exist reloads with none left.
---@param missingItemIds table<integer,true>
---@param retriesLeft integer
local function awaitItems(missingItemIds, retriesLeft)
    cancelItemWait()
    local s = ConsumableTrackerAddon.addonState
    s.pendingItems = {}
    for itemId in pairs(missingItemIds) do
        s.pendingItems[itemId] = true
    end
    s.itemWaitRetriesLeft = retriesLeft - 1
    s.itemWaitTimer = C_Timer.NewTimer(ITEM_WAIT_TIMEOUT, function()
        s.itemWaitTimer = nil
        cancelItemWait()
        reloadActiveConfig(retriesLeft - 1)
    end)
    ConsumableTrackerAddon:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    -- Requested only once the wait is fully set up: GET_ITEM_INFO_RECEIVED can fire inside the
    -- request, and may end this wait (and start the next) before the loop finishes.
    for itemId in pairs(missingItemIds) do
        C_Item.RequestLoadItemDataByID(itemId)
    end
end

---@param itemID integer
---@param success boolean?
function ConsumableTrackerAddon:GET_ITEM_INFO_RECEIVED(_, itemID, success)
    local s = ConsumableTrackerAddon.addonState
    if not s.pendingItems then
        return
    end
    local status = ns.Pure.ItemWaitReceive(s.pendingItems, itemID, success)
    if status == "done" or status == "failed" then
        -- A nonexistent item will never load: skip the remaining retries and report it.
        local retriesLeft = status == "failed" and 0 or s.itemWaitRetriesLeft
        cancelItemWait()
        reloadActiveConfig(retriesLeft)
    end
end

function ConsumableTrackerAddon:PLAYER_ENTERING_WORLD()
    if ConsumableTrackerAddon.addonState.didLoad then
        return
    end

    if ConsumableTrackerAddon.addonState.loadTimer then
        ConsumableTrackerAddon.addonState.loadTimer:Cancel()
        ConsumableTrackerAddon.addonState.loadTimer = nil
    end

    cancelItemWait()

    -- Debounce loading in case we get a lot of these at the same time.
    ConsumableTrackerAddon.addonState.loadTimer = C_Timer.NewTimer(0.5, function()
        ConsumableTrackerAddon.addonState.loadTimer = nil
        reloadActiveConfig()
    end)
end

function ConsumableTrackerAddon:PLAYER_REGEN_DISABLED()
    if not ConsumableTrackerAddon.addonState.didLoad then
        return
    end

    -- Force-stop any active window drag/resize BEFORE combat lockdown engages.
    -- PLAYER_REGEN_DISABLED fires just ahead of lockdown, so secure-frame ops still work here.
    -- Without this, a drag that crosses into combat would leave the cursor stuck moving the
    -- frame until combat ends, with StopMovingOrSizing blocked the entire time.
    stopWindowDrag()

    -- Editing isn't allowed in combat; auto-exit edit mode.
    if editModeActive then
        editModeActive = false
        stopProfileLabelTicker()
        if addManualSpellFrame then
            addManualSpellFrame:Hide()
        end
        setBuffContainerSize()
        ConsumableTrackerAddon.refreshEditMode()
    end

    -- Profiles can't be switched in combat, so close the Settings panel + advanced config editor
    -- (loading a profile in combat rebuilds secure frames and breaks things). Both are cheap
    -- no-ops if closed; CloseConfigForCombat handles both surfaces.
    self:CloseConfigForCombat()

    pollEnchants()

    if not InCombatLockdown() then
        if ConsumableTrackerAddon.db.profile.config.hideInCombat then
            ConsumableTrackerAddon.frames.mainConsumablesContainer:Hide()
        end
    end
end

function ConsumableTrackerAddon:PLAYER_REGEN_ENABLED()
    if not ConsumableTrackerAddon.addonState.didLoad then
        -- Retry loading if the addon loaded during combat.
        C_Timer.After(0, function()
            if not InCombatLockdown() and ConsumableTrackerAddon.addonState.initAfterCombatEnds then
                ConsumableTrackerAddon.addonState.initAfterCombatEnds = false
                reloadActiveConfig()
            end
        end)
        return
    elseif not InCombatLockdown() then
        -- A reload requested in combat (profile switch, item data arriving) runs now, for
        -- whichever profile is selected.
        if ConsumableTrackerAddon.addonState.initAfterCombatEnds then
            ConsumableTrackerAddon.addonState.initAfterCombatEnds = false
            reloadActiveConfig()
        end
        determineVisibility() -- always call this because of "hide in combat" feature.
        if ConsumableTrackerAddon.addonState.requiresFrameUpdates then
            setBuffContainerSize()
        end
        layoutAllFoldouts() -- item counts may have changed in combat
    end

    stopEnchantPoller()
end

-- Bag and equipment events fire very frequently and overlap; coalesce them onto a single
-- 1s debounce so a burst of either kind only triggers one countItems pass.
local function debouncedRecount()
    if not ConsumableTrackerAddon.addonState.didLoad then
        return
    end
    if ConsumableTrackerAddon.addonState.countDebounce then
        ConsumableTrackerAddon.addonState.countDebounce:Cancel()
    end
    ConsumableTrackerAddon.addonState.countDebounce = C_Timer.NewTimer(1, function()
        if ConsumableTrackerAddon.addonState.didLoad then
            countItems()
            attemptToUpdateVisibleRows()
        end
        ConsumableTrackerAddon.addonState.countDebounce = nil
    end)
end

function ConsumableTrackerAddon:BAG_UPDATE_DELAYED()
    debouncedRecount()
end

function ConsumableTrackerAddon:GROUP_ROSTER_UPDATE()
    local groupType = getGroupType()
    if ConsumableTrackerAddon.addonState.groupType == groupType then
        -- No changes
        return
    end
    ConsumableTrackerAddon.addonState.groupType = groupType
    if not InCombatLockdown() then
        determineVisibility()
    end
end

function ConsumableTrackerAddon:BAG_UPDATE_COOLDOWN()
    if not ConsumableTrackerAddon.addonState.didLoad then
        return
    end

    checkItemCooldowns()
end

-- Covers imbue spells, which change a weapon enchant without touching bags or equipment.
function ConsumableTrackerAddon:WEAPON_ENCHANT_CHANGED()
    debouncedRecount()
end

-- Swapping mainhand and offhand directly does not trigger an inventory update, so we
-- watch this event to cover that edge case.
---@param _ string event name (unused)
---@param slot integer equipment slot id (16 = mainhand, 17 = offhand, etc.)
---@param hasCurrent boolean unused; semantics are inverted on Classic anyway. We recount on
---any equipment change regardless of which direction the swap went.
function ConsumableTrackerAddon:PLAYER_EQUIPMENT_CHANGED(_, slot, hasCurrent)
    debouncedRecount()
end

--- True if the cursor's item/spell is a known weapon enchant (item) or imbue (spell).
---@param cursorType string?
---@param itemID any
---@param spellID any
---@return boolean
local function cursorIsEnchant(cursorType, itemID, spellID)
    if cursorType == "item" then
        return type(itemID) == "number" and ns.mappedEnchantItems[itemID] ~= nil
    elseif cursorType == "spell" then
        return type(spellID) == "number" and ns.mappedEnchantSpells[spellID] ~= nil
    end
    return false
end

--- Apply the current edit-mode state to all UI: per-row drop zones + reorder arrows on
--- visible rows, the bottom (plain) drop zone, and the fold-out width (extended to cover the
--- drop zone only in edit mode). The fold-out resize touches a secure frame, so it is skipped
--- in combat; everything else is non-secure (safe for the combat auto-exit).
local function refreshEditMode()
    local frames = ConsumableTrackerAddon.frames
    local edit = editModeActive
    local iconSize = ConsumableTrackerAddon.db.profile.config.itemIconSize
    local inCombat = InCombatLockdown()

    if frames.editButtonTexture then
        frames.editButtonTexture:SetDesaturated(not edit)
    end
    if frames.editGlow then
        frames.editGlow:SetShown(edit)
        if edit then
            frames.editGlowAnim:Play()
        else
            frames.editGlowAnim:Stop()
        end
    end

    -- Bottom zone visible throughout edit mode; if an enchant/imbue is already on the cursor when
    -- edit mode opens, show the split enchant zone instead (OnCursorChanged keeps it in sync after).
    if edit and not inCombat then
        ConsumableTrackerAddon:OnCursorChanged()
    else
        frames.dropZone:SetShown(edit)
        frames.enchantDropZone:Hide()
    end

    -- Edit mode shows every button; leaving it applies popoutOwnedOnly again.
    layoutAllFoldouts()

    for _, wrapper in pairs(ConsumableTrackerAddon.addonState.bars) do
        -- Size the fold-out. Outside edit mode it matches the icons (drop zone hidden). In edit
        -- mode it also spans the drop zone: width += zone (+3px gap only when there are icons),
        -- and height is at least one icon so a button-less row can still show just the zone.
        if not inCombat then
            local base, baseH = wrapper.iconHolder:GetWidth(), wrapper.iconHolder:GetHeight()
            if edit then
                wrapper.itemContainer:SetSize(base + iconSize + (base > 0 and 3 or 0), math.max(baseH, iconSize))
            else
                wrapper.itemContainer:SetSize(base, baseH)
            end
        end
    end
end

ConsumableTrackerAddon.refreshEditMode = refreshEditMode

---@return boolean
function ConsumableTrackerAddon:IsEditModeActive()
    return editModeActive
end

-- Toggle edit mode (header button). Edit mode also drives the show/hide selection: all rows
-- are shown with their checkboxes while active. Selection changes persist immediately (see
-- the checkbox OnClick), as do add/remove/reorder, so there is nothing to flush on exit.
function ConsumableTrackerAddon:ToggleEditMode()
    if InCombatLockdown() then
        self:Print(L.ERR_EDIT_COMBAT)
        return
    end
    if not editModeActive and self:IsConfigOpen() then
        self:Print(L.ERR_CONFIG_OPEN_EDIT)
        return
    end
    -- The foldout/right-click options dropdown overlaps the tracker UI; leaving it open across
    -- an edit-mode transition lets stale clicks land on widgets that no longer make sense for
    -- the new mode.
    CloseDropDownMenus()
    editModeActive = not editModeActive
    if editModeActive then
        -- Showing every row needs the container expanded.
        ConsumableTrackerAddon.db.profile.config.collapsed = false
        startProfileLabelTicker()
    else
        -- Leaving edit mode tears down any open row-edit modal so it doesn't dangle outside its
        -- intended context. The manual-add dialog is also edit-mode-only.
        self:CloseRowEditDialog()
        if addManualSpellFrame then
            addManualSpellFrame:Hide()
        end
        stopProfileLabelTicker()
    end
    setBuffContainerSize()
    refreshEditMode()
end

-- Toggle a row's `hidden` flag (edit-mode visibility checkbox). Only the non-default value
-- (true) is stored; visible is the default, so it's removed. Reloads like the other edits so
-- the rebuilt toggle reflects the new state.
---@param rowIndex integer
function ConsumableTrackerAddon:ToggleRowHidden(rowIndex)
    -- No combat guard needed: edit-mode-only path (auto-exits on combat) and the bar
    -- rebuild defers in combat anyway.
    local rowConfig = getTrackedBuffs()[rowIndex]
    if not rowConfig then
        return
    end
    if rowConfig.hidden then
        rowConfig.hidden = nil
    else
        rowConfig.hidden = true
    end
    -- Keep the row-edit modal's hidden checkbox in sync when it's open on the same row, so the
    -- per-row icon toggle and the modal checkbox don't drift out of agreement.
    local dialog = self.frames and self.frames.rowEditDialog
    if dialog and dialog.activeRow == rowConfig then
        dialog.hideBox:SetChecked(rowConfig.hidden == true)
    end
    reloadActiveConfig()
end

-- Tear the row-edit modal down: hide it, detach from UIParent, and drop the singleton ref so
-- the next ShowRowEditDialog rebuilds fresh. All close paths (ESC, Close button, last-icon
-- delete, exit-edit-mode, profile panel open, combat) route through here.
function ConsumableTrackerAddon:CloseRowEditDialog()
    local dialog = self.frames and self.frames.rowEditDialog
    if not dialog then
        return
    end
    -- Tear down any pending delete-row confirmation so its OnAccept can't fire against a
    -- row that no longer matches what the user was looking at when they hit Delete.
    StaticPopup_Hide("CONSUMABLE_TRACKER_DELETE_ROW")
    dialog:Hide()
    dialog:ClearAllPoints()
    dialog:SetParent(nil)
    self.frames.rowEditDialog = nil
end

-- Shared async ID-lookup pattern: try → on cache miss, retry once after 0.3s → resolve
-- or error. Each call site supplies its own resolve fn + callbacks; the helper owns the
-- retry-once timing and an optional stillRelevant gate that lets callers abort the retry
-- when their owning UI has gone away.
--
-- `tryFn(id) → (resolved, errKind)`:
--   resolved non-nil → success.
--   resolved nil + errKind nil → cache miss (retry).
--   resolved nil + errKind non-nil → definitive error (no retry).
---@param opts ResolveOpts
local function resolveWithRetry(opts)
    if opts.state.retryTimer then
        return
    end
    local function attempt(isRetry)
        local resolved, errKind = opts.tryFn(opts.id)
        if errKind then
            opts.onError(errKind)
            return true
        end
        if resolved ~= nil then
            opts.onResolved(resolved)
            return true
        end
        if isRetry then
            opts.onError(nil)
            return true
        end
        return false
    end
    if attempt(false) then
        return
    end
    if opts.state.lastAttempt == opts.id then
        opts.onError(nil)
        return
    end
    opts.state.lastAttempt = opts.id
    opts.onLooking()
    opts.state.retryTimer = C_Timer.NewTimer(0.4, function()
        opts.state.retryTimer = nil
        if opts.stillRelevant and not opts.stillRelevant() then
            return
        end
        attempt(true)
    end)
end

-- Per-row edit modal. Lets the user rename the row + set a `minimum` count for item rows
-- (highlights the row green when carried count >= minimum). Combat-guarded since saving rebuilds
-- secure frames. Recreates the singleton frame each open — closing detaches + drops the ref.
---@param rowIndex integer
function ConsumableTrackerAddon:ShowRowEditDialog(rowIndex)
    if InCombatLockdown() then
        self:Print(L.ERR_EDIT_COMBAT)
        return
    end
    local rowConfig = getTrackedBuffs()[rowIndex]
    if not rowConfig then
        return
    end
    -- Mutual exclusion with the manual-add dialog: only one modal at a time.
    if addManualSpellFrame and addManualSpellFrame:IsShown() then
        addManualSpellFrame:Hide()
    end
    -- Clicking the icon overlay for the row whose modal is already open toggles it closed.
    -- Compare table identity (not index) so a reorder mid-edit doesn't make the toggle target
    -- the wrong row.
    local existing = self.frames and self.frames.rowEditDialog
    if existing and existing.activeRow == rowConfig then
        self:CloseRowEditDialog()
        return
    end
    -- Retargeting to a different row: any pending delete-row confirmation belongs to the
    -- row we're leaving and would otherwise hover above the new row's modal with stale text.
    if existing and existing.activeRow ~= rowConfig then
        StaticPopup_Hide("CONSUMABLE_TRACKER_DELETE_ROW")
    end
    -- items/enchants count their stacks directly; buffs rows count via the `ingredient` reagent
    -- itemID (e.g. candle).
    local isBuffRow = type(rowConfig.buffs) == "table" and #rowConfig.buffs > 0

    local applySkin = ns.applySkin
    local frame = ConsumableTrackerAddon.frames.rowEditDialog
    if not frame then
        frame = CreateFrame("Frame", "ConsumableTrackerRowEditDialog", UIParent, "BasicFrameTemplateWithInset")
        applySkin(frame, { "HandleFrame" })
        frame:SetSize(400, 220)
        frame:SetPoint("CENTER")
        frame:SetFrameStrata("DIALOG")
        frame:SetMovable(true)
        frame:EnableMouse(true)
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", frame.StartMoving)
        frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
        -- Mouse-down on the modal background clears focus from any input so typing-anywhere
        -- doesn't keep going into a stale editbox. The input fields capture clicks themselves
        -- so this only fires when the click lands on empty modal space.
        frame:SetScript("OnMouseDown", function(self)
            if self.nameBox then
                self.nameBox:ClearFocus()
            end
            if self.minBox then
                self.minBox:ClearFocus()
            end
            if self.idBox then
                self.idBox:ClearFocus()
            end
            if self.ingBox then
                self.ingBox:ClearFocus()
            end
        end)
        frame:SetClampedToScreen(true)
        frame:EnableKeyboard(true)
        frame:SetScript("OnKeyDown", function(self, key)
            if key == "ESCAPE" then
                self:SetPropagateKeyboardInput(false)
                ConsumableTrackerAddon:CloseRowEditDialog()
            else
                self:SetPropagateKeyboardInput(true)
            end
        end)

        local nameLabel = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        nameLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", ns.layout.PANEL_LEFT_MARGIN, -40)
        nameLabel:SetText(L.EDIT_ROW_NAME)
        nameLabel:SetTextColor(1, 0.82, 0)
        frame.nameLabel = nameLabel

        -- Row type indicator centered below the modal's title strip. Tells the user at a glance
        -- whether this row tracks buffs (spells), items, or a slot-specific enchant. Enchant
        -- variants render in the enchant color for visual emphasis.
        local typeLabel = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        typeLabel:SetPoint("TOP", frame, "TOP", 0, -28)
        frame.typeLabel = typeLabel

        local nameBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
        nameBox:SetPoint("TOPLEFT", nameLabel, "BOTTOMLEFT", 6, -ns.layout.HELP_GAP_DEFAULT)
        nameBox:SetSize(310, 22)
        nameBox:SetAutoFocus(false)
        nameBox:SetMaxLetters(64)
        nameBox:SetScript("OnEscapePressed", nameBox.ClearFocus)
        -- InputBoxTemplate selects all text on focus by default; suppress so clicking the field
        -- just drops the cursor at end (matches platform-typical text-field behavior).
        nameBox:SetScript("OnEditFocusGained", function(self)
            self:HighlightText(0, 0)
            self:SetCursorPosition(#(self:GetText() or ""))
        end)
        applySkin(nameBox, { "HandleEditBox" })
        frame.nameBox = nameBox

        local nameDesc = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        nameDesc:SetPoint("TOPLEFT", nameBox, "BOTTOMLEFT", -6, -ns.layout.HELP_GAP_DEFAULT)
        nameDesc:SetPoint("RIGHT", frame, "RIGHT", -ns.layout.PANEL_LEFT_MARGIN, 0)
        nameDesc:SetJustifyH("LEFT")
        nameDesc:SetJustifyV("TOP")
        nameDesc:SetText(L.EDIT_ROW_NAME_DESC)
        frame.nameDesc = nameDesc

        local minLabel = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        minLabel:SetPoint("TOPLEFT", nameDesc, "BOTTOMLEFT", 0, -ns.layout.GAP_BEFORE_CHECKBOX)
        minLabel:SetText(L.EDIT_ROW_MINIMUM)
        minLabel:SetTextColor(1, 0.82, 0)
        frame.minLabel = minLabel

        local minBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
        minBox:SetPoint("TOPLEFT", minLabel, "BOTTOMLEFT", 6, -ns.layout.HELP_GAP_DEFAULT)
        minBox:SetSize(60, 22)
        minBox:SetAutoFocus(false)
        minBox:SetNumeric(true)
        minBox:SetMaxLetters(6)
        minBox:SetScript("OnEscapePressed", minBox.ClearFocus)
        minBox:SetScript("OnEditFocusGained", function(self)
            self:HighlightText(0, 0)
            self:SetCursorPosition(#(self:GetText() or ""))
        end)
        applySkin(minBox, { "HandleEditBox" })
        frame.minBox = minBox

        -- Muted help text under each control (matches the options.lua section style: label above,
        -- control, then a GameFontDisableSmall description wrapping to the right edge).
        local minDesc = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        minDesc:SetPoint("TOPLEFT", minBox, "BOTTOMLEFT", -6, -ns.layout.HELP_GAP_DEFAULT)
        minDesc:SetPoint("RIGHT", frame, "RIGHT", -ns.layout.PANEL_LEFT_MARGIN, 0)
        minDesc:SetJustifyH("LEFT")
        minDesc:SetJustifyV("TOP")
        minDesc:SetText(L.EDIT_ROW_MINIMUM_DESC)
        frame.minDesc = minDesc

        -- Clickable checkbox: rows are clickable by default; storing false marks the row as
        -- "not clickable" (the secure attributes block use). Same semantics as the old toggle
        -- button, now consolidated into this modal.
        local clickBox = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
        local clickLbl = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        clickLbl:SetPoint("LEFT", clickBox, "RIGHT", 2, 1)
        clickLbl:SetText(L.EDIT_ROW_CLICKABLE)
        clickBox:SetHitRectInsets(0, -math.floor(clickLbl:GetStringWidth() + 4), 0, 0)
        applySkin(clickBox, { "HandleCheckBox" })
        frame.clickBox = clickBox
        frame.clickLbl = clickLbl

        local clickDesc = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        clickDesc:SetJustifyH("LEFT")
        clickDesc:SetJustifyV("TOP")
        clickDesc:SetText(L.EDIT_ROW_CLICKABLE_DESC)
        frame.clickDesc = clickDesc

        -- Hidden checkbox: mirrors the visible-toggle shortcut on the row itself. Included here
        -- mainly for symmetry with the other row-level toggles so users editing a row don't have
        -- to leave the modal to flip visibility.
        local hideBox = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
        local hideLbl = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        hideLbl:SetPoint("LEFT", hideBox, "RIGHT", 2, 1)
        hideLbl:SetText(L.EDIT_ROW_HIDDEN)
        hideBox:SetHitRectInsets(0, -math.floor(hideLbl:GetStringWidth() + 4), 0, 0)
        applySkin(hideBox, { "HandleCheckBox" })
        frame.hideBox = hideBox
        frame.hideLbl = hideLbl

        local hideDesc = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        hideDesc:SetJustifyH("LEFT")
        hideDesc:SetJustifyV("TOP")
        hideDesc:SetText(L.EDIT_ROW_HIDDEN_DESC)
        frame.hideDesc = hideDesc

        -- Custom warning row: checkbox toggles rowConfig.warning (nil ↔ value). Slider on the
        -- right of the same row sets the seconds threshold; disabled when checkbox is off.
        local warnBox = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
        local warnLbl = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        warnLbl:SetPoint("LEFT", warnBox, "RIGHT", 2, 1)
        warnLbl:SetText(L.EDIT_ROW_WARNING)
        warnBox:SetHitRectInsets(0, -math.floor(warnLbl:GetStringWidth() + 4), 0, 0)
        ns.applySkin(warnBox, { "HandleCheckBox" })
        frame.warnBox = warnBox
        frame.warnLbl = warnLbl

        local warnSlider = CreateFrame("Slider", "ConsumableTrackerRowEditWarnSlider", frame, "OptionsSliderTemplate")
        warnSlider:SetMinMaxValues(0, 600)
        warnSlider:SetValueStep(1)
        warnSlider:SetObeyStepOnDrag(true)
        warnSlider:SetWidth(140)
        if warnSlider.Low then
            warnSlider.Low:SetText(utils.FormatDuration(0))
        end
        if warnSlider.High then
            warnSlider.High:SetText(utils.FormatDuration(600))
        end
        ns.applySkin(warnSlider, { "HandleSliderFrame" })
        frame.warnSlider = warnSlider

        local warnDesc = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        warnDesc:SetJustifyH("LEFT")
        warnDesc:SetJustifyV("TOP")
        warnDesc:SetText(L.EDIT_ROW_WARNING_DESC)
        frame.warnDesc = warnDesc

        -- Scrollable grid of every spell/item/enchant icon that belongs to this row. Max 6 per
        -- row; for multi-item buffs (same effect, different food/etc), each underlying item gets
        -- its own cell. Buttons are recycled across opens via frame.iconGrid.buttons.
        -- 3 cols mirrors the row foldout layout in the tracker so the grouping reads the same.
        local ICON_GRID_COLS = 3
        local ICON_GRID_SIZE = 36
        local ICON_GRID_GAP = 6
        local ICON_GRID_STRIDE = ICON_GRID_SIZE + ICON_GRID_GAP
        local gridCellsW = ICON_GRID_COLS * ICON_GRID_STRIDE - ICON_GRID_GAP
        -- Inset cells inside the scroll content so each cell's border (Bliz Quickslot2 texture)
        -- has room to render its outset edges without being clipped by the scroll viewport.
        local CELL_INSET = 4
        local gridContentW = gridCellsW + CELL_INSET * 2
        local WRAP_INSET = 4
        local SCROLLBAR_W = 20
        local gridViewportW = gridContentW

        local iconLabel = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        iconLabel:SetText(L.EDIT_ROW_ICONS_HEADER)
        iconLabel:SetTextColor(1, 0.82, 0)
        frame.iconLabel = iconLabel

        -- ID input field below the icon strip. User types a spell or item ID and hits Enter;
        -- the kind is resolved from the row (or auto-detected for empty rows) and the same
        -- pickup→AddCursorToRow path runs.
        local idLabel = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        idLabel:SetText(L.EDIT_ROW_ADD_BY_ID)
        idLabel:SetTextColor(1, 0.82, 0)
        frame.idLabel = idLabel

        local idBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
        idBox:SetSize(60, 22)
        idBox:SetPoint("TOPLEFT", idLabel, "BOTTOMLEFT", 6, -ns.layout.HELP_GAP_DEFAULT)
        idBox:SetAutoFocus(false)
        idBox:SetNumeric(true)
        idBox:SetMaxLetters(10)
        idBox:SetScript("OnEscapePressed", idBox.ClearFocus)
        idBox:SetScript("OnEditFocusGained", function(self)
            self:HighlightText(0, 0)
            self:SetCursorPosition(#(self:GetText() or ""))
        end)
        applySkin(idBox, { "HandleEditBox" })
        frame.idBox = idBox

        -- Shared cursor-type validator used by both the ID input and the icon grid drop
        -- borders. Mirrors what tryAcceptCursor's strict path will accept: buffs rows take
        -- spells only, items rows take items only, enchants rows take either, and empty
        -- (kind-less) rows pre-row-creation accept either.
        local function validCursorForActiveRow(c)
            if c ~= "item" and c ~= "spell" then
                return false
            end
            local row = frame.activeRow
            if not row then
                return true
            end
            local rk = ns.Pure.RowKind(row)
            if rk == ns.rowKey.BUFFS then
                return c == "spell"
            end
            if rk == ns.rowKey.ITEMS or rk == ns.rowKey.ENCHANTS then
                return c == "item"
            end
            return false
        end

        -- One-shot drop-affordance + drag plumbing for the Add-by-ID input. Same kind of
        -- thing as the modal dropzone — drop validates kind/duplicate then forwards to
        -- AddCursorToRow. The accept closure is per-open (captures rowIndex/rowConfig).
        -- IMPORTANT: AttachItemDropBorder HookScripts must run AFTER any SetScript on the
        -- same handler — HookScript before SetScript installs the hook as the primary, and
        -- SetScript then wipes it.
        idBox:RegisterForDrag("LeftButton")
        local function dispatchIdAccept()
            if frame.idAcceptCursor then
                frame.idAcceptCursor()
            end
        end
        idBox:SetScript("OnReceiveDrag", dispatchIdAccept)
        idBox:HookScript("OnMouseUp", dispatchIdAccept)
        ns.utils.AttachItemDropBorder(idBox, validCursorForActiveRow)

        -- Help text in the space the dropzone used to occupy. Tells the user that drag/drop
        -- onto the input works in addition to typing an ID. Text is applied per-open based
        -- on row kind (buffs vs items/enchants).
        local idDesc = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        idDesc:SetPoint("TOPLEFT", idBox, "BOTTOMLEFT", -6, -ns.layout.HELP_GAP_DEFAULT)
        idDesc:SetPoint("RIGHT", frame, "RIGHT", -ns.layout.PANEL_LEFT_MARGIN, 0)
        idDesc:SetJustifyH("LEFT")
        idDesc:SetJustifyV("TOP")
        frame.idDesc = idDesc

        -- Feedback label under the help text. Shows "Looking up..." while the client caches
        -- the item/spell, then either clears on success or flips to an error message.
        local idStatus = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        idStatus:SetPoint("TOPLEFT", idDesc, "BOTTOMLEFT", 0, -ns.layout.HELP_GAP_CHECKBOX)
        idStatus:SetPoint("RIGHT", frame, "RIGHT", -ns.layout.PANEL_LEFT_MARGIN, 0)
        idStatus:SetJustifyH("LEFT")
        idStatus:SetText("")
        frame.idStatus = idStatus

        local iconDesc = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        iconDesc:SetJustifyH("LEFT")
        iconDesc:SetJustifyV("TOP")
        iconDesc:SetText(L.EDIT_ROW_ICONS_DESC)
        frame.iconDesc = iconDesc

        local gridWrap = CreateFrame("Frame", nil, frame, "BackdropTemplate")
        gridWrap:SetBackdrop({
            bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
            insets = { left = 0, right = 0, top = 0, bottom = 0 },
        })
        gridWrap:SetBackdropColor(0, 0, 0, 0.3)
        gridWrap:SetBackdropBorderColor(0.4, 0.4, 0.4, 0.7)
        -- Fixed width (3 cols + scrollbar). Height is derived per-open from anchors to the
        -- frame bottom so UI scale / addon font sizes don't push content off-screen.
        gridWrap:SetWidth(gridViewportW + WRAP_INSET * 2 + SCROLLBAR_W)
        applySkin(gridWrap, { "HandleFrame" })
        -- idLabel sits in the right column, top-aligned with the grid.
        idLabel:SetPoint("TOPLEFT", gridWrap, "TOPRIGHT", 8, 0)

        -- Grid wrap also accepts cursor drops — same validation pipeline as the ID input.
        -- Click events on icon buttons (children of the scroll's content) are consumed by
        -- those buttons; only clicks landing on empty grid area reach gridWrap.
        gridWrap:EnableMouse(true)
        gridWrap:RegisterForDrag("LeftButton")
        local function dispatchGridAccept()
            if frame.idAcceptCursor then
                frame.idAcceptCursor()
            end
        end
        gridWrap:SetScript("OnReceiveDrag", dispatchGridAccept)
        gridWrap:HookScript("OnMouseUp", dispatchGridAccept)
        ns.utils.AttachItemDropBorder(gridWrap, validCursorForActiveRow, { l = 4, r = 4, v = 4 })

        local gridScroll =
            CreateFrame("ScrollFrame", "ConsumableTrackerRowEditGrid", gridWrap, "UIPanelScrollFrameTemplate")
        gridScroll:SetPoint("TOPLEFT", gridWrap, "TOPLEFT", WRAP_INSET, -WRAP_INSET)
        gridScroll:SetPoint("BOTTOMRIGHT", gridWrap, "BOTTOMRIGHT", -WRAP_INSET - SCROLLBAR_W, WRAP_INSET)
        applySkin(gridScroll, { "HandleScrollBar" })
        local gridContent = CreateFrame("Frame", nil, gridScroll)
        gridContent:SetSize(gridViewportW, 1)
        gridScroll:SetScrollChild(gridContent)
        -- Mouse-following drag preview: a small, muted copy of the cell's texture pinned to the
        -- cursor while a drag is in progress. Parented to the modal so hiding the modal (combat,
        -- ESC, Save) cascades and there's no lingering ghost. Strata is TOOLTIP so it draws above
        -- the modal's DIALOG strata.
        local dragGhost = CreateFrame("Frame", nil, frame)
        dragGhost:SetFrameStrata("TOOLTIP")
        dragGhost:SetSize(ICON_GRID_SIZE * 0.7, ICON_GRID_SIZE * 0.7)
        dragGhost:Hide()
        dragGhost.tex = dragGhost:CreateTexture(nil, "ARTWORK")
        dragGhost.tex:SetAllPoints(true)
        dragGhost.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        dragGhost.tex:SetVertexColor(0.7, 0.7, 0.7, 0.75)
        dragGhost:SetScript("OnUpdate", function(self)
            local x, y = GetCursorPosition()
            local scale = UIParent:GetEffectiveScale()
            self:ClearAllPoints()
            self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
        end)

        frame.iconGrid = {
            wrap = gridWrap,
            scroll = gridScroll,
            content = gridContent,
            buttons = {},
            dragGhost = dragGhost,
            COLS = ICON_GRID_COLS,
            SIZE = ICON_GRID_SIZE,
            GAP = ICON_GRID_GAP,
            STRIDE = ICON_GRID_STRIDE,
            VIEWPORT_W = gridViewportW,
            WRAP_INSET = WRAP_INSET,
            CELL_INSET = CELL_INSET,
        }

        local saveBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        saveBtn:SetSize(100, 22)
        saveBtn:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -ns.layout.PANEL_LEFT_MARGIN, 14)
        saveBtn:SetText(L.BTN_SAVE)
        applySkin(saveBtn, { "HandleButton" })
        frame.saveBtn = saveBtn

        local deleteRowBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        deleteRowBtn:SetSize(120, 22)
        deleteRowBtn:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", ns.layout.PANEL_LEFT_MARGIN, 14)
        deleteRowBtn:SetText(L.BTN_DELETE_ROW)
        applySkin(deleteRowBtn, { "HandleButton" })
        frame.deleteRowBtn = deleteRowBtn

        ConsumableTrackerAddon.frames.rowEditDialog = frame
    end

    -- Drop focus from any input field so reopening on a different row doesn't keep a previous
    -- field "active" (which would also keep its highlight visible).
    frame.nameBox:ClearFocus()
    frame.minBox:ClearFocus()
    frame.idBox:ClearFocus()
    frame.TitleText:SetText(L.EDIT_ROW_TITLE)
    -- Compute the row-type indicator from the live row data. Enchant rows use the enchant blue
    -- and surface the slot they're bound to; buff/item rows use yellow.
    local typeText, typeColor
    if type(rowConfig.enchants) == "table" and #rowConfig.enchants > 0 then
        if rowConfig.slot == "mainhand" then
            typeText = L.ENCHANT_MH
        elseif rowConfig.slot == "offhand" then
            typeText = L.ENCHANT_OH
        else
            typeText = L.ROW_TYPE_ENCHANT
        end
        typeColor = utils.EnchantColor
    elseif type(rowConfig.buffs) == "table" and #rowConfig.buffs > 0 then
        typeText = L.ROW_TYPE_BUFF
    else
        typeText = L.ROW_TYPE_ITEM
    end
    frame.typeLabel:SetText(typeText)
    if typeColor then
        frame.typeLabel:SetTextColor(typeColor.r, typeColor.g, typeColor.b)
    else
        frame.typeLabel:SetTextColor(1, 0.82, 0)
    end
    frame.nameBox:SetText(rowConfig.name or "")
    frame.minBox:SetText(rowConfig.minimum and tostring(rowConfig.minimum) or "")
    -- Clear the ID input so a typed entry from the previous open doesn't carry into a new row.
    -- The modal is reused (Hide on close, not destroyed) so input state survives by default.
    frame.idBox:SetText("")
    frame.clickBox:SetChecked(rowConfig.clickable ~= false)
    frame.hideBox:SetChecked(rowConfig.hidden == true)
    local hasCustomWarn = rowConfig.warning ~= nil
    frame.warnBox:SetChecked(hasCustomWarn)
    frame.warnSlider:SetValue(rowConfig.warning or ConsumableTrackerAddon.db.profile.config.remainingTimeWarning)
    local function setWarnEnabled(on)
        frame.warnSlider:SetEnabled(on)
        -- Alpha-dim the slider when disabled so the disabled state reads visibly. The native
        -- SetEnabled(false) alone leaves it nearly indistinguishable on ElvUI/Bliz both.
        frame.warnSlider:SetAlpha(on and 1 or 0.6)
    end
    setWarnEnabled(hasCustomWarn)
    if frame.warnSlider.Text then
        frame.warnSlider.Text:SetText(utils.FormatDuration(math.floor(frame.warnSlider:GetValue())))
    end

    -- Decorate the pure cell list with WoW-side display info (icon, name, spell rank).
    local function collectCells()
        local cells = ns.Pure.RowEditCells(rowConfig, ns.mappedItemBuffs)
        for _, cell in ipairs(cells) do
            local id = ns.Pure.RowEditCellId(cell)
            if cell.sourceArray == rowConfig.buffs then
                local name, _, icon = ns.api.GetSpellInfo(id)
                cell.icon = icon or ns.icons.UNKNOWN
                cell.name = name or tostring(id)
                cell.rank = ns.api.GetSpellSubtext(id)
            elseif cell.sourceArray == rowConfig.enchants then
                -- Enchant entries hold either enchant-item ids or imbue-spell ids. The
                -- numeric ranges overlap, so we can't blindly try GetItemInfo first — a
                -- spell id like Windfury 8232 happens to also resolve as some item, which
                -- would render the wrong icon/name. Use the mapping tables to disambiguate.
                ---@type string?, string|integer|nil
                local displayName, icon
                if ns.mappedEnchantSpells[id] then
                    local spellName, _, spellIcon = ns.api.GetSpellInfo(id)
                    displayName, icon = spellName, spellIcon
                    cell.rank = ns.api.GetSpellSubtext(id)
                else
                    local itemName, _, itemQuality = ns.api.GetItemInfo(id)
                    displayName, icon = itemName, ns.api.GetItemIcon(id)
                    cell.quality = itemQuality
                end
                cell.icon = icon or ns.icons.UNKNOWN
                cell.name = displayName or tostring(id)
            else
                local name, _, quality = ns.api.GetItemInfo(id)
                cell.icon = ns.api.GetItemIcon(id) or ns.icons.UNKNOWN
                cell.name = name or tostring(id)
                cell.quality = quality
            end
        end
        return cells
    end

    local function swapCells(a, b)
        return ns.Pure.RowEditSwap(a, b, ns.mappedItemBuffs)
    end

    local grid = frame.iconGrid
    -- "Currently dragging from" — the source cell descriptor itself. Cleared on drop / cancel.
    -- Local so a stale drag from a previous open can't leak in.
    local dragSrcCell

    -- Group color derived deterministically from the groupKey via util.lua's shared helper.
    -- Same buff → same color every time, regardless of order or coexisting groups.
    local colorForGroup = ns.colorForGroup

    local rebuildIconGrid
    rebuildIconGrid = function()
        local cells = collectCells()
        -- Only tint groups that actually have ≥2 members — a singleton "group" carries no
        -- belongs-together signal, so coloring it just adds noise.
        local groupSizes = ns.Pure.RowEditGroupSizes(cells)

        for i, info in ipairs(cells) do
            ---@type RowEditCellButton
            local btn = grid.buttons[i]
            if not btn then
                ---@type RowEditCellButton
                btn = CreateFrame("Frame", nil, grid.content)
                btn:SetSize(grid.SIZE, grid.SIZE)
                btn:EnableMouse(true)
                btn:RegisterForDrag("LeftButton")
                -- Two-layer tint per group: a fuller-opacity BACKGROUND halo outside the icon
                -- makes the group visible at a glance, and an OVERLAY at alpha 0.18 over the icon
                -- keeps the cell unmistakably part of the group even when the halo is small.
                btn.groupBg = btn:CreateTexture(nil, "BACKGROUND")
                btn.groupBg:SetPoint("TOPLEFT", btn, "TOPLEFT", -3, 3)
                btn.groupBg:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 3, -3)
                btn.groupBg:Hide()
                btn.groupTint = btn:CreateTexture(nil, "OVERLAY")
                btn.groupTint:SetAllPoints(true)
                btn.groupTint:Hide()
                -- Bliz's standard item-button border. Draws the thin gold/colored frame around
                -- the icon, matching how inventory and action bars present items. When ElvUI is
                -- loaded, hand the cell to its Skins module so its dark border replaces the
                -- Bliz one (HandleItemButton expects an ItemButton-shaped frame; HandleIcon is
                -- the texture-level fallback that styles whatever's at the icon layer).
                btn.border = btn:CreateTexture(nil, "OVERLAY", nil, 1)
                btn.border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
                btn.border:SetTexCoord(0.2, 0.8, 0.2, 0.8)
                btn.border:SetPoint("TOPLEFT", btn, "TOPLEFT", -3, 3)
                btn.border:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 3, -3)
                applySkin(btn, { "HandleItemButton", "HandleIcon" }, true)
                btn.tex = btn:CreateTexture(nil, "ARTWORK")
                btn.tex:SetAllPoints(true)
                btn.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                btn.hover = btn:CreateTexture(nil, "HIGHLIGHT")
                btn.hover:SetAllPoints(true)
                btn.hover:SetColorTexture(1, 1, 1, 0.18)
                btn:SetScript("OnEnter", function(self)
                    if self.iconInfo and self.iconInfo.name then
                        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                        -- Tint the title by item quality (white/green/blue/purple/orange...) so
                        -- the cell reads like a Bliz item tooltip. Spells/enchants without a
                        -- quality fall through to the default white.
                        local q = self.iconInfo.quality
                        local qc = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
                        if qc then
                            GameTooltip:SetText(self.iconInfo.name, qc.r, qc.g, qc.b)
                        else
                            GameTooltip:SetText(self.iconInfo.name)
                        end
                        if self.iconInfo.rank and self.iconInfo.rank ~= "" then
                            GameTooltip:AddLine(self.iconInfo.rank, 0.7, 0.7, 0.7)
                        end
                        -- Buff ID line: shown whenever the cell maps to a buff. Tinted to
                        -- match the halo when the cell is part of a multi-member group;
                        -- white for singletons.
                        local key = self.iconInfo.groupKey
                        if key then
                            local color = self.iconInfo.color
                            local r, g, b = 1, 1, 1
                            if color then
                                r, g, b = color[1], color[2], color[3]
                            end
                            GameTooltip:AddLine(string.format(L.TOOLTIP_SPELL_ID, key), r, g, b)
                        elseif ns.Pure.RowKind(rowConfig) == ns.rowKey.ITEMS then
                            -- Items row cell with no groupKey = no known buff mapping. If the
                            -- item also has no on-use spell, the row tracks it as a pure
                            -- checklist entry; surface that so the user knows the icon won't
                            -- fire anything.
                            local id = ns.Pure.RowEditCellId(self.iconInfo)
                            if ns.api.GetItemSpell(id) == nil and ns.mappedItemBuffs[id] == nil then
                                GameTooltip:AddLine(L.TOOLTIP_ITEM_NO_ONUSE, 0.7, 0.7, 0.7, true)
                            end
                        end
                        GameTooltip:Show()
                    end
                end)
                btn:SetScript("OnLeave", function()
                    GameTooltip:Hide()
                end)
                -- Small X in the top-right that removes this cell's id from the row. Disabled
                -- (dimmed) when there's only one cell left so users can't empty the row from
                -- here — full row deletion is a separate explicit button.
                local deleteX = CreateFrame("Button", nil, btn, "UIPanelCloseButton")
                deleteX:SetSize(18, 18)
                deleteX:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 6, 6)
                deleteX:SetFrameLevel(btn:GetFrameLevel() + 5)
                deleteX:SetScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:SetText(DELETE)
                    GameTooltip:Show()
                end)
                deleteX:SetScript("OnLeave", GameTooltip_Hide)
                deleteX:SetScript("OnClick", function()
                    if not btn.iconInfo or not btn:IsShown() then
                        return
                    end
                    ConsumableTrackerAddon:RemoveTrackedEntry(rowIndex, ns.Pure.RowEditCellId(btn.iconInfo))
                    if getTrackedBuffs()[rowIndex] ~= rowConfig then
                        ConsumableTrackerAddon:CloseRowEditDialog()
                        return
                    end
                    frame.idStatus:SetText("")
                    rebuildIconGrid()
                end)
                btn.deleteX = deleteX
                grid.buttons[i] = btn
            end
            -- Re-attach drag scripts every rebuild so their closures capture this open's
            -- dragSrcCell + swapCells + rebuildIconGrid (the previous open's locals would still
            -- be in scope of stale closures otherwise, causing swaps to mutate the wrong row).
            btn:SetScript("OnDragStart", function(self)
                dragSrcCell = self.iconInfo
                self.tex:SetAlpha(0.35)
                if self.iconInfo and grid.dragGhost then
                    grid.dragGhost.tex:SetTexture(self.iconInfo.icon)
                    grid.dragGhost:Show()
                end
            end)
            btn:SetScript("OnDragStop", function(self)
                self.tex:SetAlpha(1)
                if grid.dragGhost then
                    grid.dragGhost:Hide()
                end
            end)
            btn:SetScript("OnReceiveDrag", function(self)
                local src = dragSrcCell
                dragSrcCell = nil
                if grid.dragGhost then
                    grid.dragGhost:Hide()
                end
                for _, b in ipairs(grid.buttons) do
                    if b.tex then
                        b.tex:SetAlpha(1)
                    end
                end
                if src and swapCells(src, self.iconInfo) then
                    reloadActiveConfig()
                    rebuildIconGrid()
                end
            end)
            btn.iconInfo = info
            btn.tex:SetTexture(info.icon)
            btn.tex:SetAlpha(1)
            local color = info.groupKey and (groupSizes[info.groupKey] or 0) >= 2 and colorForGroup(info.groupKey)
            -- Stash on the cell so the tooltip can tint the buff-ID line in the same color
            -- — only when the halo is actually painted (singleton groups get neither).
            info.color = color or nil
            if color then
                btn.groupTint:SetColorTexture(color[1], color[2], color[3], 0.18)
                btn.groupTint:Show()
                btn.groupBg:SetColorTexture(color[1], color[2], color[3], 0.55)
                btn.groupBg:Show()
            else
                btn.groupTint:Hide()
                btn.groupBg:Hide()
            end
            local row = math.floor((i - 1) / grid.COLS)
            local col = (i - 1) % grid.COLS
            btn:ClearAllPoints()
            btn:SetPoint(
                "TOPLEFT",
                grid.content,
                "TOPLEFT",
                grid.CELL_INSET + col * grid.STRIDE,
                -grid.CELL_INSET - row * grid.STRIDE
            )
            -- Disable the delete X when this is the only cell. Full-row deletion lives on the
            -- modal's bottom-left button; the X is for "remove one of many". The Bliz
            -- UIPanelCloseButton template renders its own greyed-out state on disable.
            if btn.deleteX then
                btn.deleteX:SetEnabled(#cells > 1)
            end
            btn:Show()
        end
        for i = #cells + 1, #grid.buttons do
            grid.buttons[i]:Hide()
        end

        local rowCount = #cells == 0 and 0 or math.ceil(#cells / grid.COLS)
        local cellsH = rowCount == 0 and 1 or (rowCount * grid.STRIDE - grid.GAP)
        grid.content:SetHeight(cellsH + grid.CELL_INSET * 2)
        grid.wrap:Show()
    end
    rebuildIconGrid()
    -- Reset scroll on a fresh modal open so a previous row's scrolled-down state doesn't
    -- carry over (modal is reused across row-switches). Subsequent in-modal rebuilds (e.g.
    -- after a drag-reorder) keep the user's current scroll position.
    grid.scroll:SetVerticalScroll(0)

    -- Re-flow the modal each open. Minimum is always shown (anchor set once at creation);
    -- ingredient widgets only exist when we've opened at least one buff row.
    if isBuffRow then
        -- Lazy-build ingredient widgets the first time we open a buff row. Persist on frame
        -- so subsequent buff-row opens just refresh them. Non-buff rows never enter this
        -- branch; nil-check `frame.ingBox` is the only signal of "widgets exist".
        if not frame.ingBox then
            local ingLabel = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
            ingLabel:SetText(L.EDIT_ROW_INGREDIENT)
            ingLabel:SetTextColor(1, 0.82, 0)
            frame.ingLabel = ingLabel

            local ingBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
            ingBox:SetSize(60, 22)
            ingBox:SetAutoFocus(false)
            ingBox:SetNumeric(true)
            ingBox:SetMaxLetters(10)
            ingBox:SetScript("OnEscapePressed", ingBox.ClearFocus)
            ingBox:SetScript("OnEditFocusGained", function(self)
                self:HighlightText(0, 0)
                self:SetCursorPosition(#(self:GetText() or ""))
            end)
            applySkin(ingBox, { "HandleEditBox" })
            frame.ingBox = ingBox

            local ingIcon = frame:CreateTexture(nil, "ARTWORK")
            ingIcon:SetSize(18, 18)
            ingIcon:Hide()
            frame.ingIcon = ingIcon

            -- ingName doubles as the status surface: item name when resolved, "Looking up..."
            -- / error text otherwise. Bound LEFT+RIGHT + SetWordWrap(false) truncates with
            -- ellipsis for long names.
            local ingName = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
            ingName:SetJustifyH("LEFT")
            ingName:SetWordWrap(false)
            frame.ingName = ingName

            local ingDesc = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
            ingDesc:SetJustifyH("LEFT")
            ingDesc:SetJustifyV("TOP")
            ingDesc:SetText(L.EDIT_ROW_INGREDIENT_DESC)
            frame.ingDesc = ingDesc

            -- One-shot drop-affordance + drag plumbing for the ingredient input. The actual
            -- accept-cursor closure varies per open (it captures the current rowConfig), so
            -- we route through `frame.ingAcceptCursor` set by each open. AttachItemDropBorder
            -- runs LAST so its HookScripts append after the dispatcher SetScript (otherwise
            -- the SetScript wipes them).
            ingBox:RegisterForDrag("LeftButton")
            local function dispatchIngAccept()
                if frame.ingAcceptCursor then
                    frame.ingAcceptCursor()
                end
            end
            ingBox:SetScript("OnReceiveDrag", dispatchIngAccept)
            ingBox:HookScript("OnMouseUp", dispatchIngAccept)
            ns.utils.AttachItemDropBorder(ingBox, function(c, itemID)
                -- Items already tracked as a buff/enchant source can never legitimately
                -- double as an ingredient — show red so the user knows not to drop them.
                if c ~= "item" or type(itemID) ~= "number" then
                    return false
                end
                return not (ns.mappedItemBuffs[itemID] or ns.mappedEnchantItems[itemID])
            end)
        end

        -- Layout: minLabel ◽ minBox  ingLabel ◽ ingBox  [icon] [name].
        frame.ingLabel:ClearAllPoints()
        frame.ingLabel:SetPoint("TOPLEFT", frame.minLabel, "TOPLEFT", 160, 0)
        frame.ingBox:ClearAllPoints()
        frame.ingBox:SetPoint("TOPLEFT", frame.minBox, "TOPLEFT", 160, 0)
        frame.ingIcon:ClearAllPoints()
        frame.ingIcon:SetPoint("LEFT", frame.ingBox, "RIGHT", 8, 0)
        frame.ingName:ClearAllPoints()
        frame.ingName:SetPoint("LEFT", frame.ingIcon, "RIGHT", 4, 0)
        frame.ingName:SetPoint("RIGHT", frame, "RIGHT", -ns.layout.PANEL_LEFT_MARGIN, 0)

        -- Constrain minDesc so it doesn't run under the ingredient column.
        frame.minDesc:ClearAllPoints()
        frame.minDesc:SetPoint("TOPLEFT", frame.minBox, "BOTTOMLEFT", -6, -ns.layout.HELP_GAP_DEFAULT)
        frame.minDesc:SetPoint("RIGHT", frame.ingBox, "LEFT", -16, 0)

        frame.ingDesc:ClearAllPoints()
        frame.ingDesc:SetPoint("TOPLEFT", frame.ingBox, "BOTTOMLEFT", -6, -ns.layout.HELP_GAP_DEFAULT)
        frame.ingDesc:SetPoint("RIGHT", frame, "RIGHT", -ns.layout.PANEL_LEFT_MARGIN, 0)
        frame.ingDesc:Show()

        frame.ingLabel:Show()
        frame.ingBox:Show()
        frame.ingBox:ClearFocus()
        frame.ingBox:SetText(tostring(rowConfig.ingredient or ""))
        if rowConfig.ingredient then
            local item = ns.utils.ValidateItem(rowConfig.ingredient)
            if item then
                frame.ingIcon:SetTexture(item.icon)
                frame.ingIcon:Show()
                frame.ingName:SetText(item.name)
                frame.ingName:SetTextColor(1, 1, 1)
            else
                frame.ingIcon:Hide()
                frame.ingName:SetText(L.EDIT_ROW_ID_LOOKING)
                frame.ingName:SetTextColor(1, 0.82, 0)
            end
        else
            frame.ingIcon:Hide()
            frame.ingName:SetText("")
        end
    elseif frame.ingBox then
        frame.ingLabel:Hide()
        frame.ingBox:Hide()
        frame.ingIcon:Hide()
        frame.ingName:SetText("")
        frame.ingDesc:Hide()
    end
    -- Non-buff rows (or when ingredient widgets never existed) need minDesc spanning the
    -- full remaining width. Re-apply each open so a switch from buff→non-buff resets it.
    if not isBuffRow then
        frame.minDesc:ClearAllPoints()
        frame.minDesc:SetPoint("TOPLEFT", frame.minBox, "BOTTOMLEFT", -6, -ns.layout.HELP_GAP_DEFAULT)
        frame.minDesc:SetPoint("RIGHT", frame, "RIGHT", -ns.layout.PANEL_LEFT_MARGIN, 0)
    end
    local lastBottomAnchor = frame.minDesc
    -- Clickable + Hidden share one row: clickable on the left half, hidden on the right half.
    -- Each desc occupies its own half-width column directly below its checkbox.
    frame.clickBox:ClearAllPoints()
    frame.clickBox:SetPoint("TOP", lastBottomAnchor, "BOTTOM", 0, -ns.layout.GAP_BEFORE_CHECKBOX)
    frame.clickBox:SetPoint("LEFT", frame, "LEFT", ns.layout.PANEL_LEFT_MARGIN, 0)
    frame.clickDesc:ClearAllPoints()
    frame.clickDesc:SetPoint("TOPLEFT", frame.clickBox, "BOTTOMLEFT", 0, -ns.layout.HELP_GAP_CHECKBOX)
    frame.clickDesc:SetPoint("RIGHT", frame, "CENTER", -8, 0)
    frame.hideBox:ClearAllPoints()
    frame.hideBox:SetPoint("TOP", frame.clickBox, "TOP", 0, 0)
    frame.hideBox:SetPoint("LEFT", frame, "CENTER", 0, 0)
    frame.hideDesc:ClearAllPoints()
    frame.hideDesc:SetPoint("TOPLEFT", frame.hideBox, "BOTTOMLEFT", 0, -ns.layout.HELP_GAP_CHECKBOX)
    frame.hideDesc:SetPoint("RIGHT", frame, "RIGHT", -ns.layout.PANEL_LEFT_MARGIN, 0)
    frame.warnBox:ClearAllPoints()
    frame.warnBox:SetPoint("TOPLEFT", frame.clickDesc, "BOTTOMLEFT", 0, -ns.layout.GAP_BEFORE_CHECKBOX)
    frame.warnSlider:ClearAllPoints()
    frame.warnSlider:SetPoint("LEFT", frame, "CENTER", 0, 0)
    frame.warnSlider:SetPoint("TOP", frame.warnBox, "TOP", 0, -4)
    frame.warnDesc:ClearAllPoints()
    frame.warnDesc:SetPoint("TOPLEFT", frame.warnBox, "BOTTOMLEFT", 0, -ns.layout.HELP_GAP_CHECKBOX)
    frame.warnDesc:SetPoint("RIGHT", frame, "RIGHT", -ns.layout.PANEL_LEFT_MARGIN, 0)

    -- Icon strip is always present so the ID input remains reachable even on empty rows.
    -- The grid wrapper just renders as an empty bordered box when there are no cells.
    -- Right of the grid we stack: ID label + input, status, help text, delete hint.
    frame.iconLabel:Show()
    frame.iconDesc:Show()
    grid.wrap:ClearAllPoints()
    frame.iconLabel:ClearAllPoints()
    -- TOP follows the warning row's desc (deepest section above the icon strip); LEFT goes back
    -- to the frame's left margin.
    frame.iconLabel:SetPoint("TOP", frame.warnDesc, "BOTTOM", 0, -ns.layout.GAP_BEFORE_CHECKBOX)
    frame.iconLabel:SetPoint("LEFT", frame, "LEFT", ns.layout.PANEL_LEFT_MARGIN, 0)
    frame.iconDesc:ClearAllPoints()
    frame.iconDesc:SetPoint("TOP", frame.iconLabel, "BOTTOM", 0, -ns.layout.HELP_GAP_DEFAULT)
    frame.iconDesc:SetPoint("LEFT", frame, "LEFT", ns.layout.PANEL_LEFT_MARGIN, 0)
    frame.iconDesc:SetPoint("RIGHT", frame, "RIGHT", -ns.layout.PANEL_LEFT_MARGIN, 0)
    grid.wrap:SetPoint("TOPLEFT", frame.iconDesc, "BOTTOMLEFT", 0, -ns.layout.HELP_GAP_DEFAULT)
    -- Anchor the bottom edge directly above the save button so the scroll viewport fills
    -- whatever's left between the icon header and the close row. Independent of fixed
    -- icon-row counts; resilient to UI-scale and font-size changes.
    grid.wrap:SetPoint("BOTTOM", frame.saveBtn, "TOP", 0, ns.layout.GAP_BEFORE_CHECKBOX)

    -- Forward declaration so tryAcceptCursor can surface mismatch errors through the same
    -- id-status label used by the Add-by-ID flow. Assigned below where the closure has
    -- access to frame.idStatus.
    ---@type fun(textKey:string?)
    local setIdError
    -- Re-built each open so it closes over this open's rowConfig + rowIndex. Rejects
    -- mismatched cursor kinds (e.g. spell dropped onto an items row) and dup-ids.
    local function tryAcceptCursor()
        local cursorType, arg1, _, arg3 = GetCursorInfo()
        if cursorType ~= "item" and cursorType ~= "spell" then
            return
        end
        ---@type BuffConfigKind
        local cursorKind
        if cursorIsEnchant(cursorType, arg1, arg3) then
            cursorKind = ns.rowKey.ENCHANTS
        elseif cursorType == "item" then
            cursorKind = ns.rowKey.ITEMS
        else
            cursorKind = ns.rowKey.BUFFS
        end
        ---@type BuffConfigKind?
        local rowKind
        if type(rowConfig.buffs) == "table" and #rowConfig.buffs > 0 then
            rowKind = ns.rowKey.BUFFS
        elseif type(rowConfig.enchants) == "table" and #rowConfig.enchants > 0 then
            rowKind = ns.rowKey.ENCHANTS
        elseif type(rowConfig.items) == "table" and #rowConfig.items > 0 then
            rowKind = ns.rowKey.ITEMS
        end
        if rowKind and rowKind ~= cursorKind then
            ClearCursor()
            setIdError(L.MSG_DROP_TYPE_MISMATCH)
            return
        end
        ---@type integer?
        local cursorId
        if cursorType == "item" then
            cursorId = type(arg1) == "number" and arg1 or nil
        elseif cursorType == "spell" then
            cursorId = type(arg3) == "number" and arg3 or nil
        end
        if cursorId then
            local foundIndex, foundName = ns.Pure.FindRowContainingId(getTrackedBuffs(), cursorId, rowConfig)
            if foundIndex then
                ClearCursor()
                if foundIndex == rowIndex then
                    setIdError(L.EDIT_ROW_ID_DUPLICATE)
                else
                    setIdError(string.format(L.EDIT_ROW_ID_DUPLICATE_OTHER, foundName))
                end
                return
            end
        end
        frame.idStatus:SetText("")
        ConsumableTrackerAddon:AddCursorToRow(rowIndex)
        rowConfig = getTrackedBuffs()[rowIndex] or rowConfig
        rebuildIconGrid()
    end
    -- Right column anchors are static (set once in the lazy block); only the help-text
    -- string and status text vary per open.
    frame.idDesc:SetText(isBuffRow and L.EDIT_ROW_ADD_BY_ID_DESC_BUFFS or L.EDIT_ROW_ADD_BY_ID_DESC_ITEMS)
    frame.idStatus:SetText("")

    -- State for the shared resolveWithRetry helper. Mutable table so the helper can update
    -- lastAttempt/retryTimer and have those updates persist across calls.
    ---@type ResolveState
    local idResolveState = { lastAttempt = nil, retryTimer = nil }

    ---@param id integer
    ---@param key BuffConfigKind
    ---@param label string
    local function commitIdResolution(id, key, label)
        ConsumableTrackerAddon:AddIdToRow(rowIndex, key, id, label)
        rowConfig = getTrackedBuffs()[rowIndex] or rowConfig
        frame.activeRow = rowConfig
        frame.idBox:SetText("")
        frame.idBox:ClearFocus()
        frame.idStatus:SetText("")
        idResolveState.lastAttempt = nil
        rebuildIconGrid()
    end

    ---@param textKey string?  @localized error string; nil falls back to L.EDIT_ROW_ID_INVALID
    setIdError = function(textKey)
        frame.idStatus:SetText(textKey or L.EDIT_ROW_ID_INVALID)
        frame.idStatus:SetTextColor(1, 0.3, 0.3)
    end

    ---@param id integer?
    local function addById(id)
        if not id or id <= 0 then
            return
        end
        local foundIndex, foundName = ns.Pure.FindRowContainingId(getTrackedBuffs(), id, rowConfig)
        if foundIndex then
            if foundIndex == rowIndex then
                setIdError(L.EDIT_ROW_ID_DUPLICATE)
            else
                setIdError(string.format(L.EDIT_ROW_ID_DUPLICATE_OTHER, foundName))
            end
            return
        end
        resolveWithRetry({
            id = id,
            state = idResolveState,
            tryFn = function(i)
                return ns.Pure.ResolveIdLookup(rowConfig, i)
            end,
            onResolved = function(label)
                commitIdResolution(id, ns.Pure.RowKind(rowConfig), label)
            end,
            onError = function(typeMismatch)
                if typeMismatch then
                    setIdError(L.MSG_DROP_TYPE_MISMATCH)
                else
                    setIdError()
                end
            end,
            onLooking = function()
                frame.idStatus:SetText(L.EDIT_ROW_ID_LOOKING)
                frame.idStatus:SetTextColor(1, 0.82, 0)
            end,
            -- Modal closed or reopened on a different row → drop the pending commit.
            stillRelevant = function()
                return frame:IsShown() and frame.activeRow == rowConfig
            end,
        })
    end
    frame.idBox:SetScript("OnEnterPressed", function(self)
        addById(tonumber(self:GetText()))
        self:ClearFocus()
    end)
    -- Any keystroke in the ID box clears stale error / "looking up" text. The isUserInput
    -- flag distinguishes user edits from programmatic SetText (which we use to reset the
    -- field between opens and shouldn't clobber the status pipeline).
    frame.idBox:SetScript("OnTextChanged", function(_, isUserInput)
        if isUserInput then
            frame.idStatus:SetText("")
        end
    end)
    -- Per-open accept closure for the ID input: runs the same dropzone validation pipeline.
    -- The drop border auto-hides via CURSOR_UPDATE inside AttachItemDropBorder.
    frame.idAcceptCursor = tryAcceptCursor

    -- Fixed modal height: title strip + each form section (~60) + a minimum icon-strip
    -- height + save row. The icon grid itself anchors to the bottom (see grid.wrap layout
    -- above) so it scales with whatever space is left.
    local saveStripH = 50
    -- name, the always-present minimum/ingredient row, then the shared clickable/hidden +
    -- custom-warning rows.
    local sections = 4
    local gridStripH = ns.layout.GAP_BEFORE_CHECKBOX
        + 20
        + ns.layout.HELP_GAP_DEFAULT
        + 18
        + ns.layout.HELP_GAP_DEFAULT
        + 160 -- target icon viewport; bottom-anchor takes over from here
    frame:SetHeight(60 + sections * 60 + gridStripH + saveStripH)

    -- Commit row state from the live widgets. Auto-saves: there's no manual Save step — every
    -- field change (text focus loss, Enter, checkbox click) fires this. The close button just
    -- hides the modal.
    -- Resolve the display name of the first item/spell/enchant on the row. Used as a
    -- fallback when the user submits an empty name field — every row must have a name
    -- (validator enforces this), so we synthesise one rather than reject the save.
    local function firstEntryName()
        local cells = collectCells()
        if cells[1] and cells[1].name and cells[1].name ~= "" then
            return cells[1].name
        end
        return nil
    end

    local function commit()
        if InCombatLockdown() then
            ConsumableTrackerAddon:Print(L.ERR_EDIT_COMBAT)
            return
        end
        local newName = frame.nameBox:GetText()
        newName = newName and newName:gsub("^%s+", ""):gsub("%s+$", "") or ""
        if newName == "" then
            local fallback = firstEntryName()
            if fallback then
                newName = fallback
                frame.nameBox:SetText(fallback)
            end
        end
        if newName ~= "" then
            rowConfig.name = newName
        end
        local n = tonumber(frame.minBox:GetText()) or 0
        rowConfig.minimum = (n > 0) and n or nil
        -- A `minimum` only makes sense if the row has something to count: items/enchants
        -- counts directly, buffs row only when paired with `ingredient`. Drop minimum if
        -- there's nothing to count so the validator doesn't reject the leftover number.
        local hasCountable = type(rowConfig.items) == "table"
            or type(rowConfig.enchants) == "table"
            or rowConfig.ingredient ~= nil
        if not hasCountable then
            rowConfig.minimum = nil
        end
        -- Default is "clickable" (= nil); only store the non-default false to keep configs lean.
        -- The `a and b or c` idiom is broken when b is nil — collapses to c — so spell it out.
        if frame.clickBox:GetChecked() then
            rowConfig.clickable = nil
        else
            rowConfig.clickable = false
        end
        if frame.hideBox:GetChecked() then
            rowConfig.hidden = true
        else
            rowConfig.hidden = nil
        end
        if frame.warnBox:GetChecked() then
            rowConfig.warning = math.floor(frame.warnSlider:GetValue())
        else
            rowConfig.warning = nil
        end
        reloadActiveConfig()
    end
    frame.saveBtn:SetText(L.BTN_CLOSE)
    frame.saveBtn:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_CLOSE)
        commit()
        ConsumableTrackerAddon:CloseRowEditDialog()
    end)
    frame.deleteRowBtn:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        StaticPopupDialogs["CONSUMABLE_TRACKER_DELETE_ROW"].text =
            string.format(L.OPT_DELETE_ROW_CONFIRM, rowConfig.name)
        local dialog = StaticPopup_Show("CONSUMABLE_TRACKER_DELETE_ROW")
        if dialog then
            dialog.data = { rowConfig = rowConfig }
        end
    end)
    local function commitAndClearFocus(self)
        commit()
        self:ClearFocus()
    end
    frame.nameBox:SetScript("OnEnterPressed", commitAndClearFocus)
    frame.minBox:SetScript("OnEnterPressed", commitAndClearFocus)
    frame.nameBox:SetScript("OnEditFocusLost", commit)
    frame.minBox:SetScript("OnEditFocusLost", commit)

    -- Ingredient resolution. Only meaningful when the widgets exist (buff row + opened at
    -- least once). Mirrors addById's async pattern: try once, if the item isn't in the
    -- local cache yet, retry after 0.3s. Empty input clears the binding.
    if frame.ingBox then
        ---@type ResolveState
        local ingResolveState = { lastAttempt = nil, retryTimer = nil }
        local function setIngredientName(text, r, g, b)
            frame.ingName:SetText(text or "")
            frame.ingName:SetTextColor(r or 1, g or 1, b or 1)
        end
        local function showResolved(item)
            frame.ingIcon:SetTexture(item.icon)
            frame.ingIcon:Show()
            setIngredientName(item.name, 1, 1, 1)
        end
        local function clearPreview()
            frame.ingIcon:Hide()
            setIngredientName("")
        end
        ---@param textKey string?  @localized error string; nil falls back to L.EDIT_ROW_ID_INVALID
        local function setIngredientError(textKey)
            frame.ingIcon:Hide()
            setIngredientName(textKey or L.EDIT_ROW_ID_INVALID, 1, 0.3, 0.3)
        end
        ---@param item ResolvedItem
        local function commitIngredient(item)
            -- Items mapped as a tracked buff/enchant source can never legitimately serve as
            -- an ingredient too. Silently clear the input + preview; the red drop-border
            -- already telegraphed why this won't stick.
            if ns.mappedItemBuffs[item.itemID] or ns.mappedEnchantItems[item.itemID] then
                rowConfig.ingredient = nil
                frame.ingBox:SetText("")
                clearPreview()
                ingResolveState.lastAttempt = nil
                reloadActiveConfig()
                return
            end
            rowConfig.ingredient = item.itemID
            showResolved(item)
            ingResolveState.lastAttempt = nil
            reloadActiveConfig()
        end
        local function resolveIngredient()
            local text = frame.ingBox:GetText() or ""
            if text == "" then
                -- Empty input clears the binding.
                if rowConfig.ingredient ~= nil then
                    rowConfig.ingredient = nil
                    clearPreview()
                    ingResolveState.lastAttempt = nil
                    reloadActiveConfig()
                end
                return
            end
            local id = tonumber(text)
            if not id or id <= 0 then
                setIngredientError()
                return
            end
            resolveWithRetry({
                id = id,
                state = ingResolveState,
                tryFn = function(i)
                    return ns.utils.ValidateItem(i)
                end,
                onResolved = function(item)
                    commitIngredient(item)
                end,
                onError = function()
                    setIngredientError()
                end,
                onLooking = function()
                    frame.ingIcon:Hide()
                    setIngredientName(L.EDIT_ROW_ID_LOOKING, 1, 0.82, 0)
                end,
                stillRelevant = function()
                    return frame:IsShown() and frame.activeRow == rowConfig
                end,
            })
        end
        frame.ingBox:SetScript("OnEnterPressed", function(self)
            resolveIngredient()
            self:ClearFocus()
        end)
        frame.ingBox:SetScript("OnEditFocusLost", resolveIngredient)

        -- Per-open accept closure for the ingredient input. References this open's
        -- rowConfig/commitIngredient/setIngredientError via upvalues; lazy-block drag scripts
        -- (registered once) dispatch to it via `frame.ingAcceptCursor`.
        frame.ingAcceptCursor = function()
            local cursorType, itemID = GetCursorInfo()
            if not cursorType then
                return
            end
            if cursorType ~= "item" or not itemID then
                ClearCursor()
                return
            end
            local item = ns.utils.ValidateItem(itemID)
            ClearCursor()
            if not item then
                setIngredientError()
                return
            end
            frame.ingBox:SetText(tostring(item.itemID))
            frame.ingBox:ClearFocus()
            commitIngredient(item)
        end
    end
    frame.clickBox:SetScript("OnClick", commit)
    frame.hideBox:SetScript("OnClick", commit)
    frame.warnBox:SetScript("OnClick", function()
        setWarnEnabled(frame.warnBox:GetChecked())
        commit()
    end)
    -- Debounce slider commits: dragging fires OnValueChanged per pixel; each commit triggers
    -- a full bar rebuild that flashes the rows. Coalesce updates into a single commit ~0.15s
    -- after the user stops moving the slider.
    local warnCommitTimer
    frame.warnSlider:SetScript("OnValueChanged", function(self, value)
        local rounded = math.floor(value + 0.5)
        if self.Text then
            self.Text:SetText(utils.FormatDuration(rounded))
        end
        if not frame.warnBox:GetChecked() then
            return
        end
        if warnCommitTimer then
            warnCommitTimer:Cancel()
        end
        warnCommitTimer = C_Timer.NewTimer(0.15, function()
            warnCommitTimer = nil
            commit()
        end)
    end)

    frame.activeRow = rowConfig
    frame:Show()
end

-- Swap the bottom plain zone for the split MH/OH enchant zone when the cursor holds a known
-- enchant/imbue (edit mode only).
function ConsumableTrackerAddon:OnCursorChanged()
    if not ConsumableTrackerAddon.addonState.didLoad or not editModeActive or InCombatLockdown() then
        return
    end
    local cursorType, arg1, _, arg3 = GetCursorInfo()
    local enchant = (cursorType == "item" or cursorType == "spell") and cursorIsEnchant(cursorType, arg1, arg3)
    ConsumableTrackerAddon.frames.dropZone:SetShown(not enchant)
    ConsumableTrackerAddon.frames.enchantDropZone:SetShown(enchant)
end

---@type ItemBuffResolver
local function resolveItemBuff(itemId)
    return ns.mappedItemBuffs[itemId] or select(2, C_Item.GetItemSpell(itemId))
end

---@type ItemSchoolResolver
local function resolveItemSchool(itemId)
    local buff = resolveItemBuff(itemId)
    local potion = buff and ns.protectionPots[buff]
    return potion and potion.school
end

--- Read the cursor's tracked id + display label for item/spell drags.
---@return integer? id
---@return string? label
local function cursorIdAndLabel()
    local cursorType, arg1, arg2, arg3 = GetCursorInfo()
    if cursorType == "item" then
        if type(arg1) ~= "number" then
            return nil, nil
        end
        -- arg2 is the itemLink; resolving by link works even when the item isn't cached.
        return arg1, C_Item.GetItemInfo(arg2 or arg1) or ("Item " .. arg1)
    elseif cursorType == "spell" then
        -- GetCursorInfo: "spell", spellIndex, bookType, spellID
        if type(arg3) ~= "number" then
            return nil, nil
        end
        local info = C_Spell.GetSpellInfo(arg3)
        return arg3, (info and info.name) or ("Spell " .. arg3)
    end
    return nil, nil
end

--- Validate a mutated config copy from a drop; commit + reload on success, report otherwise.
--- The saved config is untouched on failure.
---@param config BuffConfig[]
---@param placement DropPlacement
---@param rowIndex integer
---@param label string
local function commitDrop(config, placement, rowIndex, label)
    if placement == "duplicate" then
        ConsumableTrackerAddon:Print(string.format(L.MSG_ALREADY_TRACKED, label, rowIndex))
        return
    end
    local result, _, errorDescription = ns.Validator.Validate(true, config)
    if result == 2 then
        ConsumableTrackerAddon:Print(
            string.format(L.MSG_COULD_NOT_ADD, label, errorDescription or L.MSG_INVALID_CONFIG)
        )
        return
    end
    setTrackedBuffs(config)
    reloadActiveConfig()
end

-- Manual-add dialog body. Opens via the drop-zone click. Accepts an item or spell ID,
-- validates via resolveWithRetry, and on success appends a new row using the same
-- PlaceDroppedItem/Spell + commitDrop path the drop-zone uses.
showAddManualSpellDialog = function()
    if InCombatLockdown() then
        ConsumableTrackerAddon:Print(L.ERR_EDIT_COMBAT)
        return
    end
    -- Mutual exclusion with the row-edit modal: only one modal at a time.
    ConsumableTrackerAddon:CloseRowEditDialog()
    local applySkin = ns.applySkin
    local frame = addManualSpellFrame
    if not frame then
        frame = CreateFrame("Frame", "ConsumableTrackerAddManualSpellDialog", UIParent, "BasicFrameTemplateWithInset")
        applySkin(frame, { "HandleFrame" })
        frame:SetSize(400, 230)
        frame:SetPoint("CENTER")
        frame:SetFrameStrata("DIALOG")
        frame:SetMovable(true)
        frame:EnableMouse(true)
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", frame.StartMoving)
        frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
        -- Clicking the frame background (outside the input) clears focus so the cursor isn't
        -- still trapped in the ID box. Fires before drag detection, which is fine.
        frame:SetScript("OnMouseDown", function()
            if frame.idBox then
                frame.idBox:ClearFocus()
            end
        end)
        -- Esc closes the dialog. UISpecialFrames does this in stock UI; registering by global
        -- name means Esc unwinds the dialog before passing on to the game menu.
        table.insert(UISpecialFrames, "ConsumableTrackerAddManualSpellDialog")
        frame.TitleText:SetText(L.ADD_MANUAL_SPELL_TITLE)

        local desc = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        desc:SetPoint("TOPLEFT", frame, "TOPLEFT", ns.layout.PANEL_LEFT_MARGIN, -34)
        desc:SetPoint("RIGHT", frame, "RIGHT", -ns.layout.PANEL_LEFT_MARGIN, 0)
        desc:SetJustifyH("LEFT")
        desc:SetText(L.ADD_MANUAL_SPELL_DESC)

        -- Two-column form: type dropdown on the left, ID input on the right. Both columns
        -- share the same top Y so the labels read in a single header row across the modal.
        local typeLabel = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        typeLabel:SetText(L.TYPE)
        typeLabel:SetTextColor(1, 0.82, 0)
        typeLabel:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -12)

        local typeDd = CreateFrame("Frame", "ConsumableTrackerAddManualTypeDD", frame, "UIDropDownMenuTemplate")
        -- Offset frame left by the chrome pad so the visible box's left edge sits under
        -- typeLabel. ElvUI's HandleDropDownBox(frame, width, template, old=true) keeps the
        -- legacy +20 backdrop chrome — matches the offset we use here.
        typeDd:SetPoint("TOPLEFT", typeLabel, "BOTTOMLEFT", -ns.layout.UIDROPDOWN_TEMPLATE_PADDING, -2)
        UIDropDownMenu_SetWidth(typeDd, 130)
        applySkin(typeDd, { "HandleDropDownBox" }, 130, nil, true)
        frame.selectedType = "spell"
        frame.selectedSlot = nil
        local TYPE_TEXT = {
            spell = L.ADD_MANUAL_TYPE_SPELL,
            item = L.ADD_MANUAL_TYPE_ITEM,
            enchant = L.ADD_MANUAL_TYPE_ENCHANT,
        }
        local ID_LABEL = {
            spell = L.SPELL_ID,
            item = L.ITEM_ID,
            enchant = L.ENCHANT_ID,
        }

        -- Cancel any in-flight retry and wipe the status label. Used by both the type
        -- switch and the OnHide cleanup so a stale "looking up..." or error doesn't sit
        -- there after the user moved on.
        local function resetResolveState()
            if frame.resolveState.retryTimer then
                frame.resolveState.retryTimer:Cancel()
                frame.resolveState.retryTimer = nil
            end
            frame.resolveState.lastAttempt = nil
            frame.status:SetText("")
        end

        local idLabel = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        idLabel:SetText(ID_LABEL[frame.selectedType])
        idLabel:SetTextColor(1, 0.82, 0)
        idLabel:SetPoint("TOPLEFT", typeLabel, "TOPLEFT", 150, 0)

        local idBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
        idBox:SetSize(100, 22)
        idBox:SetPoint("TOPLEFT", idLabel, "BOTTOMLEFT", 6, -2)
        idBox:SetAutoFocus(false)
        idBox:SetNumeric(true)
        idBox:SetMaxLetters(10)
        idBox:SetScript("OnEscapePressed", idBox.ClearFocus)
        applySkin(idBox, { "HandleEditBox" })
        frame.idBox = idBox

        -- Enchant-only controls. Slot picker (MH/OH) lives in a bordered card; merge toggle
        -- sits beside the card, all on a single horizontal row. Hidden unless type=Enchant.
        local enchantGroup = CreateFrame("Frame", nil, frame)
        enchantGroup:SetPoint("TOPLEFT", typeDd, "BOTTOMLEFT", ns.layout.UIDROPDOWN_TEMPLATE_PADDING, -8)
        enchantGroup:SetSize(320, 30)
        enchantGroup:Hide()

        local slotCard = CreateFrame("Frame", nil, enchantGroup, "BackdropTemplate")
        slotCard:SetPoint("TOPLEFT", enchantGroup, "TOPLEFT", 0, 0)
        slotCard:SetSize(150, 28)
        if slotCard.SetBackdrop then
            slotCard:SetBackdrop({
                bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                tile = true,
                tileSize = 16,
                edgeSize = 12,
                insets = { left = 3, right = 3, top = 3, bottom = 3 },
            })
            slotCard:SetBackdropColor(0, 0, 0, 0.25)
        end
        applySkin(slotCard, { "HandleFrame" })

        local mhBox = CreateFrame("CheckButton", nil, slotCard, "UICheckButtonTemplate")
        mhBox:SetSize(20, 20)
        mhBox:SetPoint("LEFT", slotCard, "LEFT", 4, 0)
        applySkin(mhBox, { "HandleCheckBox" })
        local mhLabel = mhBox:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        mhLabel:SetPoint("LEFT", mhBox, "RIGHT", 2, 1)
        mhLabel:SetText(L.MAINHAND)

        local ohBox = CreateFrame("CheckButton", nil, slotCard, "UICheckButtonTemplate")
        ohBox:SetSize(20, 20)
        ohBox:SetPoint("LEFT", mhLabel, "RIGHT", 10, -1)
        applySkin(ohBox, { "HandleCheckBox" })
        local ohLabel = ohBox:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        ohLabel:SetPoint("LEFT", ohBox, "RIGHT", 2, 1)
        ohLabel:SetText(L.OFFHAND)

        mhBox:SetScript("OnClick", function(self)
            if self:GetChecked() then
                ohBox:SetChecked(false)
                frame.selectedSlot = "mainhand"
            else
                frame.selectedSlot = nil
            end
            frame.status:SetText("")
        end)
        ohBox:SetScript("OnClick", function(self)
            if self:GetChecked() then
                mhBox:SetChecked(false)
                frame.selectedSlot = "offhand"
            else
                frame.selectedSlot = nil
            end
            frame.status:SetText("")
        end)
        frame.mhBox = mhBox
        frame.ohBox = ohBox

        -- Merge-with-existing toggle: outside the slot card, on the same row. When checked
        -- (default), the enchant submits into an existing same-slot row if one exists; when
        -- unchecked, always append a new row.
        local mergeBox = CreateFrame("CheckButton", nil, enchantGroup, "UICheckButtonTemplate")
        mergeBox:SetSize(20, 20)
        mergeBox:SetPoint("LEFT", slotCard, "RIGHT", 8, 0)
        mergeBox:SetChecked(true)
        applySkin(mergeBox, { "HandleCheckBox" })
        local mergeLabel = mergeBox:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        mergeLabel:SetPoint("LEFT", mergeBox, "RIGHT", 2, 1)
        mergeLabel:SetText(L.ADD_MANUAL_MERGE)
        mergeBox:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L.ADD_MANUAL_MERGE, 1, 0.82, 0)
            GameTooltip:AddLine(L.ADD_MANUAL_MERGE_TOOLTIP, 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end)
        mergeBox:SetScript("OnLeave", GameTooltip_Hide)
        frame.mergeBox = mergeBox

        -- Size the slot card + enchant group to fit the localized labels. Long FR/ES strings
        -- like "Mano izquierda" / "Main gauche" would otherwise overflow the fixed widths.
        -- Run after labels have been SetText'd so GetStringWidth returns the real width.
        local function sizeEnchantGroup()
            local cardW = 4 + 20 + 2 + mhLabel:GetStringWidth() + 14 + 20 + 2 + ohLabel:GetStringWidth() + 4
            slotCard:SetWidth(cardW)
            local groupW = cardW + 8 + 20 + 2 + mergeLabel:GetStringWidth() + 4
            enchantGroup:SetWidth(groupW)
            -- Grow the modal if the content is wider than the current frame.
            local needed = groupW + ns.layout.UIDROPDOWN_TEMPLATE_PADDING + ns.layout.PANEL_LEFT_MARGIN + 8
            if needed > frame:GetWidth() then
                frame:SetWidth(needed)
            end
        end
        sizeEnchantGroup()

        UIDropDownMenu_Initialize(typeDd, function(_, level)
            for _, v in ipairs({ "spell", "item", "enchant" }) do
                local info = UIDropDownMenu_CreateInfo()
                info.text = TYPE_TEXT[v]
                info.checked = frame.selectedType == v
                info.func = function()
                    frame.selectedType = v
                    UIDropDownMenu_SetText(typeDd, TYPE_TEXT[v])
                    idLabel:SetText(ID_LABEL[v])
                    enchantGroup:SetShown(v == "enchant")
                    if v ~= "enchant" then
                        mhBox:SetChecked(false)
                        ohBox:SetChecked(false)
                        frame.selectedSlot = nil
                    end
                    if frame.reanchorStatus then
                        frame.reanchorStatus()
                    end
                    resetResolveState()
                end
                UIDropDownMenu_AddButton(info, level)
            end
        end)
        UIDropDownMenu_SetText(typeDd, TYPE_TEXT[frame.selectedType])
        frame.typeDd = typeDd

        local status = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        status:SetPoint("RIGHT", frame, "RIGHT", -ns.layout.PANEL_LEFT_MARGIN, 0)
        status:SetJustifyH("LEFT")
        -- Constrain long messages to wrap inside the modal instead of running off the side.
        status:SetWordWrap(true)
        status:SetNonSpaceWrap(true)
        status:SetText("")
        frame.status = status

        -- Re-anchor the status below the enchant group when it's shown, otherwise tuck it
        -- directly under the dropdown so the form collapses cleanly for spell/item types.
        -- Also resize the frame so the save/cancel buttons (anchored to BOTTOM) push down
        -- to accommodate the extra checkbox row.
        local function reanchorStatus()
            status:ClearAllPoints()
            status:SetPoint("RIGHT", frame, "RIGHT", -ns.layout.PANEL_LEFT_MARGIN, 0)
            if enchantGroup:IsShown() then
                status:SetPoint("TOPLEFT", enchantGroup, "BOTTOMLEFT", 4, -4)
                frame:SetHeight(205)
            else
                status:SetPoint("TOPLEFT", typeDd, "BOTTOMLEFT", ns.layout.UIDROPDOWN_TEMPLATE_PADDING, -4)
                frame:SetHeight(180)
            end
        end
        reanchorStatus()
        frame.reanchorStatus = reanchorStatus

        local okBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        okBtn:SetSize(100, 22)
        okBtn:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -ns.layout.PANEL_LEFT_MARGIN, 14)
        okBtn:SetText(L.BTN_SAVE)
        applySkin(okBtn, { "HandleButton" })

        local cancelBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        cancelBtn:SetSize(100, 22)
        cancelBtn:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", ns.layout.PANEL_LEFT_MARGIN, 14)
        cancelBtn:SetText(L.BTN_CLOSE)
        applySkin(cancelBtn, { "HandleButton" })

        ---@type ResolveState
        frame.resolveState = { lastAttempt = nil, retryTimer = nil }

        local function setError(textKey)
            status:SetText(textKey or L.EDIT_ROW_ID_INVALID)
            status:SetTextColor(1, 0.3, 0.3)
        end

        -- Resolves the ID asynchronously, validates against the type/slot selection, and on
        -- success appends a new row via the same DeepCopy + commitDrop path the drop-zone
        -- uses. Validation rules:
        --   - ID already on another row → reject immediately (no async lookup needed).
        --   - ID maps to an enchant/imbue but no slot picked → "needs_slot" error.
        --   - Slot picked but ID isn't an enchant/imbue → "not_enchant" error.
        --   - Item type with no slot → must also have a usable on-use or buff mapping.
        local function submit()
            local id = tonumber(idBox:GetText())
            if not id or id <= 0 then
                setError()
                return
            end
            local kind = frame.selectedType
            local enchantItem = ns.mappedEnchantItems[id]
            local enchantSpell = ns.mappedEnchantSpells[id]
            local isEnchant = enchantItem ~= nil or enchantSpell ~= nil
            local slot = frame.selectedSlot

            if kind == "enchant" then
                if not slot then
                    setError(L.ADD_MANUAL_NEEDS_SLOT)
                    return
                end
                if not isEnchant then
                    setError(L.ADD_MANUAL_NOT_ENCHANT)
                    return
                end
                -- Same-slot duplicate. Cross-slot is allowed (e.g. sharpening stones on both
                -- MH and OH), so we scan slot-aware here instead of using FindRowContainingId.
                for _, row in ipairs(getTrackedBuffs()) do
                    if row.slot == slot and row.enchants then
                        for _, existing in ipairs(row.enchants) do
                            if existing == id then
                                setError(L.EDIT_ROW_ID_DUPLICATE)
                                return
                            end
                        end
                    end
                end
            else
                -- Spell/Item type but the id is a known enchant → user should pick Enchant.
                if isEnchant then
                    setError(L.ADD_MANUAL_IS_ENCHANT)
                    return
                end
                local foundIndex, foundName = ns.Pure.FindRowContainingId(getTrackedBuffs(), id)
                if foundIndex then
                    setError(string.format(L.EDIT_ROW_ID_DUPLICATE_OTHER, foundName))
                    return
                end
            end

            -- For enchant mode, the mapping namespace pins which validator to use; for
            -- spell/item mode, the dropdown selection picks the validator directly.
            local validateKind = kind
            if kind == "enchant" then
                validateKind = enchantItem and "item" or "spell"
            end

            resolveWithRetry({
                id = id,
                state = frame.resolveState,
                tryFn = function(i)
                    -- Spell out the branch: the `(cond) and A or B` shortcut collapses to B
                    -- when A is nil (cache miss), which silently switches us to the wrong
                    -- validator and can resolve as an item with the same numeric id.
                    local resolved
                    if validateKind == "spell" then
                        resolved = ns.utils.ValidateSpell(i)
                    else
                        resolved = ns.utils.ValidateItem(i)
                    end
                    if not resolved then
                        return nil
                    end
                    return resolved
                end,
                onResolved = function(resolved)
                    local config = ns.Pure.DeepCopy(getTrackedBuffs())
                    -- Bottom-anchored trackers grow upward, so a "new" row landing at the end
                    -- of the array would visually appear at the very top of an already-tall
                    -- list.
                    local insertAtTop = ConsumableTrackerAddon.db.profile.config.mainAnchor == "BOTTOMLEFT"
                    local placement, rowIndex
                    if kind == "enchant" then
                        placement, rowIndex = ns.Pure.PlaceDroppedEnchant(
                            config,
                            resolved.spellID or resolved.itemID,
                            slot,
                            resolved.name,
                            insertAtTop,
                            frame.mergeBox:GetChecked()
                        )
                    elseif kind == "spell" then
                        placement, rowIndex = ns.Pure.PlaceDroppedSpell(
                            config,
                            resolved.spellID,
                            resolved.name,
                            resolveItemBuff,
                            resolveItemSchool,
                            insertAtTop
                        )
                    else
                        placement, rowIndex = ns.Pure.PlaceDroppedItem(
                            config,
                            resolved.itemID,
                            resolved.name,
                            resolveItemBuff,
                            resolveItemSchool,
                            insertAtTop
                        )
                    end
                    commitDrop(config, placement, rowIndex, resolved.name)
                    frame:Hide()
                end,
                onError = function()
                    setError()
                end,
                onLooking = function()
                    status:SetText(L.EDIT_ROW_ID_LOOKING)
                    status:SetTextColor(1, 0.82, 0)
                end,
                stillRelevant = function()
                    return frame:IsShown()
                end,
            })
        end

        idBox:SetScript("OnEnterPressed", function(self)
            submit()
            self:ClearFocus()
        end)
        idBox:SetScript("OnTextChanged", function(_, isUserInput)
            if isUserInput then
                status:SetText("")
            end
        end)
        okBtn:SetScript("OnClick", submit)
        cancelBtn:SetScript("OnClick", function()
            frame:Hide()
        end)
        -- Reset transient state when the dialog hides so the next open starts clean.
        frame:SetScript("OnHide", function()
            idBox:SetText("")
            idBox:ClearFocus()
            status:SetText("")
            mhBox:SetChecked(false)
            ohBox:SetChecked(false)
            mergeBox:SetChecked(true)
            frame.selectedSlot = nil
            frame.resolveState.lastAttempt = nil
            if frame.resolveState.retryTimer then
                frame.resolveState.retryTimer:Cancel()
                frame.resolveState.retryTimer = nil
            end
        end)

        -- CreateFrame defaults to shown; hide before the toggle so the first open doesn't
        -- get interpreted as "already open → close" by the IsShown check below.
        frame:Hide()
        addManualSpellFrame = frame
    end

    if frame:IsShown() then
        frame:Hide()
        return
    end
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    frame:Show()
end

-- Bottom zone: add (or merge) a tracked entry from the cursor's item/spell.
function ConsumableTrackerAddon:AddRowFromCursor()
    -- No combat guard needed: edit-mode-only path (auto-exits on combat) and the bar
    -- rebuild defers in combat anyway.
    local cursorType = GetCursorInfo()
    if cursorType ~= "item" and cursorType ~= "spell" then
        return
    end
    local id, label = cursorIdAndLabel()
    if not id or not label then
        return
    end

    local config = ns.Pure.DeepCopy(getTrackedBuffs())
    local insertAtTop = ConsumableTrackerAddon.db.profile.config.mainAnchor == "BOTTOMLEFT"
    local placement, rowIndex
    if cursorType == "item" then
        placement, rowIndex =
            ns.Pure.PlaceDroppedItem(config, id, label, resolveItemBuff, resolveItemSchool, insertAtTop)
    else
        placement, rowIndex =
            ns.Pure.PlaceDroppedSpell(config, id, label, resolveItemBuff, resolveItemSchool, insertAtTop)
    end

    ClearCursor()
    refreshEditMode()
    commitDrop(config, placement, rowIndex, label)
end

-- Split bottom zone: add an enchant/imbue to the row for the chosen weapon slot.
---@param slot WeaponSlot
function ConsumableTrackerAddon:AddEnchantFromCursor(slot)
    -- No combat guard needed: the enchant drop zone only shows in edit mode (which auto-exits
    -- on combat), and commitDrop's bar rebuild defers in combat anyway.
    local cursorType = GetCursorInfo()
    if cursorType ~= "item" and cursorType ~= "spell" then
        return
    end
    local id, label = cursorIdAndLabel()
    if not id or not label then
        return
    end

    local config = ns.Pure.DeepCopy(getTrackedBuffs())
    local insertAtTop = ConsumableTrackerAddon.db.profile.config.mainAnchor == "BOTTOMLEFT"
    -- Drop-zone always merges into an existing same-slot row of the same enchant type;
    -- the manual-add dialog is the only path that opts out via the merge checkbox.
    local placement, rowIndex = ns.Pure.PlaceDroppedEnchant(config, id, slot, label, insertAtTop, true)

    ClearCursor()
    refreshEditMode()
    commitDrop(config, placement, rowIndex, label)
end

-- Per-row zone: add the cursor's item/spell/enchant to a specific (already-slotted) row.
-- Shared mutation path: deep-copy the config, append `id` to row[key], commit through the
-- validator. Used by the cursor-drop path and by the modal's "Add by ID" input — both have a
-- known (key, id, label) tuple by the time they call in.
---@param rowIndex integer
---@param key BuffConfigKind
---@param id integer
---@param label string
function ConsumableTrackerAddon:AddIdToRow(rowIndex, key, id, label)
    local config = ns.Pure.DeepCopy(getTrackedBuffs())
    local row = config[rowIndex]
    if not row then
        return
    end
    row[key] = row[key] or {}
    -- Items go next to any existing entry that maps to the same buff, so the new icon lands
    -- inside the visual group it belongs to instead of being parked at the end of the row.
    -- Buffs and enchants always append (no buff-grouping concept there).
    if key == ns.rowKey.ITEMS then
        local pos = ns.Pure.RowEditInsertPosition(row.items, id, ns.mappedItemBuffs or {})
        table.insert(row.items, pos, id)
    else
        row[key][#row[key] + 1] = id
    end
    refreshEditMode()
    commitDrop(config, "merged", rowIndex, label)
end

---@param rowIndex integer
function ConsumableTrackerAddon:AddCursorToRow(rowIndex)
    -- No combat guard needed: the per-row drop zone is only shown in edit mode (which auto-exits
    -- on combat), and commitDrop's bar rebuild defers in combat anyway.
    local cursorType, arg1, _, arg3 = GetCursorInfo()
    if cursorType ~= "item" and cursorType ~= "spell" then
        return
    end
    local id, label = cursorIdAndLabel()
    if not id or not label then
        return
    end

    -- Enchants/imbues go in `enchants`; everything else in `items`/`buffs`. Mixing kinds on
    -- one row is rejected by validation below (and rolled back), which is the right feedback.
    ---@type BuffConfigKind
    local key
    if cursorIsEnchant(cursorType, arg1, arg3) then
        key = ns.rowKey.ENCHANTS
    elseif cursorType == "item" then
        key = ns.rowKey.ITEMS
    else
        key = ns.rowKey.BUFFS
    end

    ClearCursor()
    self:AddIdToRow(rowIndex, key, id, label)
end

-- Edit-mode delete button on a fold-out icon: stop tracking that single item/spell.
---@param rowIndex integer
---@param id integer
function ConsumableTrackerAddon:RemoveTrackedEntry(rowIndex, id)
    -- Edit mode only (auto-exits on combat), so no combat guard is needed. Removal can't fail and
    -- runs synchronously, so we mutate the live config directly (no defensive copy).
    if not editModeActive then
        return
    end
    local config = getTrackedBuffs()
    ns.Pure.RemoveTrackedId(config, rowIndex, id)
    ConsumableTrackerAddon:SaveProfileBuffs(config)
end

-- Shift+right-click on a row's icon: stop tracking that whole row.
---@param rowIndex integer
function ConsumableTrackerAddon:RemoveTrackedRow(rowIndex)
    -- Edit mode only (auto-exits on combat), so no combat guard is needed. Removal can't fail and
    -- runs synchronously, so we mutate the live config directly (no defensive copy).
    if not editModeActive then
        return
    end
    local config = getTrackedBuffs()
    ns.Pure.RemoveRow(config, rowIndex)
    ConsumableTrackerAddon:SaveProfileBuffs(config)
end

-- Move a row from `src` to `dst` (drag-to-reorder in edit mode). Rows between the two
-- positions shift to fill the gap so the dragged row lands at the drop target and the rest
-- of the list keeps its relative order. Reordering can't invalidate config, so no validation.
-- Edit mode only (auto-exits on combat), so no combat guard is needed.
---@param src integer
---@param dst integer
function ConsumableTrackerAddon:MoveRow(src, dst)
    -- Mutate the live config directly: MoveRow is a pure in-place op with bounds checks,
    -- can't fail, and runs synchronously, so no defensive copy is needed.
    local config = getTrackedBuffs()
    if not ns.Pure.MoveRow(config, src, dst) then
        return
    end
    ConsumableTrackerAddon:SaveProfileBuffs(config) -- same commit path: assign + rebuild (no validation needed)
end

---@param _ string event name (unused)
---@param target UnitToken
---@param data UnitAuraUpdateInfo
function ConsumableTrackerAddon:UNIT_AURA(_, target, data)
    if not ConsumableTrackerAddon.addonState.didLoad or target ~= "player" then
        return
    end
    -- Whenever an aura affects the player, we obviously update buffs.
    -- Enchants don't trigger this event.

    -- Addon restrictions can hide the update itself; testing a hidden value throws, so wait for
    -- the next readable update or a lifted restriction and rescan then.
    local api = ns.api
    if
        api.IsSecret(data.isFullUpdate)
        or api.IsSecret(data.addedAuras)
        or api.IsSecret(data.updatedAuraInstanceIDs)
        or api.IsSecret(data.removedAuraInstanceIDs)
    then
        auraRefreshPending = true
        return
    end

    local needsScan = data.isFullUpdate or auraRefreshPending
    if needsScan then
        checkBuffs()
    end
    -- Some auras stay readable under restrictions: when the scan was blocked, still apply what this
    -- update says about them.
    if not data.isFullUpdate and (not needsScan or auraRefreshPending) then
        if data.removedAuraInstanceIDs then
            removeBuffsFromAuras(data.removedAuraInstanceIDs)
        end

        if data.updatedAuraInstanceIDs then
            updateBuffsFromAuras(data.updatedAuraInstanceIDs)
        end

        if data.addedAuras then
            for _, auraData in pairs(data.addedAuras) do
                addBuffFromAuraData(auraData)
            end
        end
    end
    attemptToUpdateVisibleRows()
end

-- Restrictions cover more than combat (boss encounters, PvP matches, restricted maps), so auras can
-- still be hidden when combat ends. This fires after a restriction is lifted; if another one still
-- hides auras, checkBuffs keeps the scan pending for the next event.
---@param _ string event name (unused)
---@param _restrictionType integer
---@param state integer
function ConsumableTrackerAddon:ADDON_RESTRICTION_STATE_CHANGED(_, _restrictionType, state)
    if
        state ~= Enum.AddOnRestrictionState.Inactive
        or not auraRefreshPending
        or not ConsumableTrackerAddon.addonState.didLoad
    then
        return
    end
    checkBuffs()
    attemptToUpdateVisibleRows()
end

-- Initialize a freshly-created AceDB profile to a valid shape: one default profile, selected, with an
-- empty spec map.
function ConsumableTrackerAddon:EnsureProfileShape()
    local p = self.db.profile
    if type(p.profiles) == "table" and #p.profiles > 0 then
        return
    end
    p.profiles = { { id = 1, name = L.DEFAULT_PROFILE, buffs = self:BuildDefaultConfig() } }
    p.nextId = 2
    p.active = 1
    p.specProfiles = {}
end

-- Find a config entry / its array index by id.
---@param id integer
---@return CTProfileEntry?, integer?
local function entryById(id)
    for i, e in ipairs(ConsumableTrackerAddon.db.profile.profiles) do
        if e.id == id then
            return e, i
        end
    end
end

-- Rebuild bars from an already-validated configuration. No Validator pass — caller owns
-- correctness. Shared between reloadActiveConfig (post-validate path) and applySettings
-- (replays cached resolvedConfiguration so slider drags skip the validate + retry latency).
---@param configuration ResolvedRow[]
local function applyConfig(configuration)
    -- resetState wipes each bar's belowThreshold, so checkBuffs below re-detects
    -- already-warned buffs as fresh threshold crossings. Suppress the alert sound/chat
    -- for this rebuild; the state write still records the crossing so nothing re-fires.
    ns.settingsClosedAt = GetTime()
    resetState() -- clears state.bars + cancels timers; bars rebuilt below.
    local state = ConsumableTrackerAddon.addonState
    state.resolvedConfiguration = configuration
    local rowCount = #configuration
    for row, rowData in ipairs(configuration) do
        local wrapper = rowPool[row]
        if not wrapper then
            wrapper = createBar(row)
            rowPool[row] = wrapper
        end
        updateBar(wrapper, rowData, rowCount, ConsumableTrackerAddon.db.profile.config.rightAlign)
        wrapper:Show()
        -- state.bars aliases rowPool, but keep the assignment explicit for clarity.
        state.bars[row] = wrapper
        for _, v in ipairs(rowData.buffs) do
            if rowData.enchantSlot then
                state.enchantIdIdToResolvedBuff[rowData.enchantSlot][v.enchant.id] = v
            elseif v.spell then
                -- Keyed by the ID the aura has, which for some spells isn't the cast's.
                local spellId = v.spell.spellID
                for _, buffId in ipairs(ns.mappedSpellBuffs[spellId] or { spellId }) do
                    state.spellIdToResolvedBuff[buffId] = v
                end
            end
        end
    end

    -- Hide any leftover pool slots from larger previous loads. Wipe their buttons lookup
    -- so iteration code (cooldown polling, edit-mode blocker toggling) doesn't operate on
    -- stale buttons that belonged to a different row at a previous load.
    for i = rowCount + 1, #rowPool do
        local orphan = rowPool[i]
        orphan:Hide()
        for k in pairs(orphan.itemContainer.buttons) do
            orphan.itemContainer.buttons[k] = nil
        end
    end

    -- Cross-row frame refs: each bar's hoverFrame needs handles to every other row's
    -- itemContainer so the secure _onenter snippet can close peers' foldouts.
    for i = 1, rowCount do
        local parentBar = rowPool[i]
        for j = 1, rowCount do
            local barToMap = rowPool[j]
            parentBar.hoverFrame:SetFrameRef("row_" .. barToMap.index, barToMap.itemContainer)
        end
    end

    state.didLoad = true

    countItems() -- also checks enchants
    checkBuffs()
    if auraRefreshPending then
        restoreKnownAuras()
    end
    checkItemCooldowns()

    -- Sets height + row visibility based on the freshly populated state.
    setBuffContainerSize()

    -- Re-apply edit-mode visibility to the freshly built rows (persists across reloads).
    ConsumableTrackerAddon.refreshEditMode()

    -- Label font + text refresh now that bars match.
    if ConsumableTrackerAddon.frames and ConsumableTrackerAddon.frames.profileLabel then
        ConsumableTrackerAddon.frames.profileLabel.text:SetFont(
            utils.NotoSans,
            ConsumableTrackerAddon.db.profile.config.barFontSize
        )
    end
    refreshProfileLabel()
end

-- Drop weapon enchants tracked as plain items so the rest of the config still loads, and tell the
-- user how to add them back.
---@param buffs BuffConfig[]
removeMisplacedEnchants = function(buffs)
    for _, removed in ipairs(ns.Pure.RemoveMisplacedEnchants(buffs)) do
        local _, link = ns.api.GetItemInfo(removed.id)
        ConsumableTrackerAddon:Print(
            string.format(L.MSG_REMOVED_ENCHANT, link or ("item:" .. removed.id), removed.rowName)
        )
    end
end

-- Rebuild the UI for the active config + refresh chrome. Defers in combat, waits for items
-- missing from the client cache (awaitItems), then on success runs the full bar rebuild + label
-- refresh + open-panel refresh. Always finishes with determineVisibility.
---@param retriesLeft integer? defaults to MAX_INIT_RETRIES on the first call
function reloadActiveConfig(retriesLeft)
    retriesLeft = retriesLeft or MAX_INIT_RETRIES

    if InCombatLockdown() then
        ConsumableTrackerAddon.addonState.initAfterCombatEnds = true
        return
    end

    -- Settings panels (Profiles list, spec bindings, etc.) refresh eagerly so a
    -- cross-character copy renders the new profile list immediately, even if the bar
    -- rebuild has to wait on a transient item-cache miss. The header label stays in
    -- sync with the bars (refreshed inside applyConfig) so name/bars don't desync
    -- during retry.
    if ns.RefreshOptions then
        ns.RefreshOptions()
    end

    cancelItemWait()
    removeMisplacedEnchants(getTrackedBuffs())
    local loadResult, configuration, errorDescription, missingItemIds = ns.Validator.Validate(true, getTrackedBuffs())
    if loadResult ~= 0 then
        -- Items missing from the client cache need a server round-trip: request them and
        -- reload when they arrive. With nothing to request (only malformed IDs) or retries used
        -- up, print the error.
        if loadResult == 1 and missingItemIds and next(missingItemIds) and retriesLeft > 0 then
            awaitItems(missingItemIds, retriesLeft)
            return
        end
        if loadResult == 1 then
            -- The lenient pass carries no message; the strict pass names the first missing item.
            errorDescription = select(3, ns.Validator.Validate(false, getTrackedBuffs()))
        end
        ConsumableTrackerAddon:Print(errorDescription or L.MSG_INVALID_CONFIG)
        -- Keep the last good config, but redraw it: applySettings skips its redraw while items
        -- are awaited, so settings changed during the wait show up here.
        if ConsumableTrackerAddon.addonState.didLoad then
            applyConfig(ConsumableTrackerAddon.addonState.resolvedConfiguration)
        end
    else
        applyConfig(configuration)
    end
    determineVisibility()
end

-- Public commit: stash a fresh buff list into the active CT profile and reload bars.
-- External surfaces (the advanced JSON editor) call this after the user clicks save.
---@param buffs BuffConfig[]
function ConsumableTrackerAddon:SaveProfileBuffs(buffs)
    setTrackedBuffs(buffs)
    reloadActiveConfig()
end

-- Public read: hands out the currently-active CT profile entry. External surfaces use it
-- to read the buff list or the profile's display name.
---@return CTProfileEntry
function ConsumableTrackerAddon:GetActiveProfile()
    return getActiveProfile()
end

-- AceDB callback when the (per-character) profile changes / is copied / reset via the AceDBOptions
-- panel. Ensure the new profile is shaped, then reload its active config.
function ConsumableTrackerAddon:ReloadActiveProfile()
    self:EnsureProfileShape()
    ns.MigrateProfileConfig(self.db.profile.config, ns.CONFIG_DEFAULTS.version)
    reloadActiveConfig()
    -- Re-anchor the container from config — reloadActiveConfig doesn't move the frame,
    -- so a profile switch with different windowPosition/mainAnchor/width needs this.
    if self.frames and self.frames.mainConsumablesContainer then
        local conf = self.db.profile.config
        local container = self.frames.mainConsumablesContainer
        container:ClearAllPoints()
        container:SetPoint(conf.mainAnchor, UIParent, "CENTER", conf.windowPosition.x, conf.windowPosition.y)
        container:SetWidth(effectiveWindowWidth())
    end
    self:Print(string.format(L.MSG_ACTIVE_PROFILE, getActiveProfile().name))
end

-- Switch the active config by id (in-addon dropdown). Profiles can't switch in combat (secure rebuild).
---@param id integer
function ConsumableTrackerAddon:SetActiveConfig(id)
    local p = self.db.profile
    if p.active == id or not entryById(id) then
        return
    end
    if InCombatLockdown() then
        self:Print(L.ERR_SWITCH_PROFILE_COMBAT)
        return
    end

    -- If this profile is bound to a spec other than the player's current one, defer the actual
    -- profile switch: just trigger the spec swap. ACTIVE_TALENT_GROUP_CHANGED fires when the
    -- client finishes swapping and calls us back with the spec's bound profile (which lands
    -- here with currentSpec matching, skipping this branch and committing the switch). Avoids
    -- the double-rebuild of switching the profile, then immediately switching again on spec
    -- change. Gated on the per-character auto-switch toggle (nil = default-on).
    if ConsumableTrackerAddon.db.profile.config.autoSwitchSpecOnProfile == true and ns.isDualSpecAvailable() then
        local currentSpec = ns.specGet()
        for spec, configId in pairs(p.specProfiles or {}) do
            if configId == id and spec ~= currentSpec then
                pcall(ns.specSet, spec)
                return
            end
        end
    end

    p.active = id
    reloadActiveConfig()
    self:Print(string.format(L.MSG_ACTIVE_PROFILE, getActiveProfile().name))
end

-- Create a config and switch to it. seed: "copy" = current config's buffs, "blank" = empty, anything
-- else = class defaults. Errors on a duplicate name.
---@param name string
---@param seed ProfileSeed
function ConsumableTrackerAddon:CreateConfig(name, seed)
    local p = self.db.profile
    for _, e in ipairs(p.profiles) do
        if e.name == name then
            self:Print(string.format(L.ERR_PROFILE_EXISTS, name))
            return
        end
    end
    local buffs
    if seed == "copy" then
        buffs = ns.Pure.DeepCopy(getTrackedBuffs())
    elseif seed == "blank" then
        buffs = {}
    else
        buffs = self:BuildDefaultConfig()
    end
    local entry = { id = p.nextId, name = name, buffs = buffs }
    p.nextId = p.nextId + 1
    p.profiles[#p.profiles + 1] = entry
    p.active = entry.id
    reloadActiveConfig()
    self:Print(string.format(L.MSG_ACTIVE_PROFILE, name))
end

-- Rename a config (by id). Errors if another config already has the new name (no duplicate names).
---@param id integer
---@param newName string
function ConsumableTrackerAddon:RenameConfig(id, newName)
    if newName == "" then
        return
    end
    local target = entryById(id)
    if not target or target.name == newName then
        return
    end
    for _, e in ipairs(self.db.profile.profiles) do
        if e.name == newName then
            self:Print(string.format(L.ERR_PROFILE_EXISTS, newName))
            return
        end
    end
    target.name = newName
    -- Only refresh the header label when the active profile itself was renamed; non-active
    -- renames don't change what the label displays.
    if target.id == self.db.profile.active and self.frames and self.frames.profileLabel then
        refreshProfileLabel()
    end
end

-- Delete a config (by id), clearing its spec assignments. Refuses to delete the last config. If the
-- deleted config was active, switches to the first remaining and reloads.
---@param id integer
function ConsumableTrackerAddon:DeleteConfig(id)
    local p = self.db.profile
    if #p.profiles <= 1 then
        return -- always keep at least one config
    end
    local _, idx = entryById(id)
    if not idx then
        return
    end
    table.remove(p.profiles, idx)
    for spec, sid in pairs(p.specProfiles) do
        if sid == id then
            p.specProfiles[spec] = nil
        end
    end
    if p.active == id then
        p.active = p.profiles[1].id
        reloadActiveConfig()
    end
end

-- Move a config up (-1) or down (+1) in display order, by id. Clamped at the ends.
---@param id integer
---@param delta integer
function ConsumableTrackerAddon:MoveConfig(id, delta)
    local p = self.db.profile
    local _, idx = entryById(id)
    if not idx then
        return
    end
    local target = idx + delta
    if target < 1 or target > #p.profiles then
        return
    end
    p.profiles[idx], p.profiles[target] = p.profiles[target], p.profiles[idx]
end

-- A profile was deleted from outside our manage dialog (no active-config change here): refresh chrome.
function ConsumableTrackerAddon:OnProfileListChanged()
    if self.frames and self.frames.profileLabel then
        refreshProfileLabel()
    end
    if ns.RefreshOptions then
        ns.RefreshOptions()
    end
end

-- Forward-declared so the options setters (closures built in OnInitialize) can call it; defined below.
local scheduleSettingsApply

function ConsumableTrackerAddon:OnInitialize()
    -- Global state of damage absorbed by potion since it was applied. Stored as a per-character SavedVariable to retain value between reloads.
    ---@type table<integer,integer>
    if not ConsumableTrackerAddonProtections then
        ConsumableTrackerAddonProtections = {}
    end

    resetState()

    -- Profile key "Name - <classID> - Realm". Numeric classID stays locale-stable; the UI
    -- maps it back to a localized name at render time. Passed as defaultProfile so fresh
    -- characters resolve directly here without an orphan "Name - Realm" via SetProfile.
    local _, _, classId = UnitClass("player")
    local charKey = (UnitName("player") or "?") .. " - " .. tostring(classId or 0) .. " - " .. (GetRealmName() or "?")

    ---@type AceDBObject
    self.db = LibStub("AceDB-3.0"):New("ConsumableTrackerProfiles", {
        profile = {
            config = ns.CONFIG_DEFAULTS,
        },
    }, charKey)

    -- Returning chars whose stored profileKey differs (e.g. legacy token format) switch here.
    if self.db:GetCurrentProfile() ~= charKey then
        self.db:SetProfile(charKey)
    end

    -- Fold any legacy key for THIS char ("Name - Realm" or "Name - <classToken> - Realm")
    -- into the id-format key. Empty legacy → just delete. Legacy with profiles → append
    -- each one under the active key with a " (legacy)" suffix; idKey's existing profiles
    -- are preserved. Runs before callback registration.
    do
        local playerName = UnitName("player") or "?"
        local realm = GetRealmName() or "?"
        local nameDashRealm = playerName .. " - " .. realm
        for _, profileKey in ipairs(self.db:GetProfiles()) do
            local isLegacyKey = false
            if profileKey ~= charKey then
                if profileKey == nameDashRealm then
                    isLegacyKey = true
                else
                    local keyName, keyMid, keyRealm = profileKey:match("^(.-) %- (.-) %- (.+)$")
                    isLegacyKey = keyName == playerName and keyRealm == realm and keyMid and not keyMid:match("^%d+$")
                end
            end
            if isLegacyKey then
                local legacyProfile = rawget(self.db.profiles, profileKey)
                local legacyEntries = (legacyProfile and type(legacyProfile.profiles) == "table")
                        and legacyProfile.profiles
                    or {}
                if #legacyEntries > 0 then
                    local activeProfile = self.db.profile
                    activeProfile.profiles = activeProfile.profiles or {}
                    activeProfile.nextId = activeProfile.nextId or 1
                    for _, legacyEntry in ipairs(legacyEntries) do
                        local buffs = type(legacyEntry.buffs) == "table" and legacyEntry.buffs or {}
                        if #buffs > 0 then
                            ns.Pure.NormalizeConfig(buffs)
                            local mergedEntry = {
                                id = activeProfile.nextId,
                                name = (legacyEntry.name or "?") .. " (old)",
                                buffs = buffs,
                            }
                            activeProfile.profiles[#activeProfile.profiles + 1] = mergedEntry
                            activeProfile.active = activeProfile.active or mergedEntry.id
                            activeProfile.nextId = activeProfile.nextId + 1
                        end
                    end
                end
                self.db:DeleteProfile(profileKey, true)
            end
        end
    end

    self.db.RegisterCallback(self, "OnProfileChanged", "ReloadActiveProfile")
    -- Deleting a non-active profile fires no "changed" event, so refresh the dropdown/options here.
    self.db.RegisterCallback(self, "OnProfileDeleted", "OnProfileListChanged")

    -- One-time 1.x migration: fold this character's legacy v1 config (the per-char
    -- ConsumableTrackerConfiguration single buff list) into the AceDB profile as its first profile.
    -- Runs before EnsureProfileShape so a genuinely new character (no legacy data) falls through to a
    -- fresh default profile instead.
    local prof = self.db.profile
    if
        type(ConsumableTrackerConfiguration) == "table"
        and ConsumableTrackerConfiguration.trackedBuffs
        and type(prof.profiles) ~= "table"
    then
        prof.profiles = { { id = 1, name = L.DEFAULT_PROFILE, buffs = ConsumableTrackerConfiguration.trackedBuffs } }
        prof.nextId = 2
        prof.active = 1
        prof.specProfiles = {}
        ConsumableTrackerConfiguration.trackedBuffs = nil
    end
    -- Initialize a fresh profile if none exists yet (no OnProfileChanged on load).
    self:EnsureProfileShape()

    -- Run pre-frame migration on the loaded profile's config. ReloadActiveProfile covers
    -- subsequent profile switches; this catches session load (SetProfile above fires before
    -- callbacks register, so OnProfileChanged → ReloadActiveProfile doesn't fire here).
    ns.MigrateProfileConfig(self.db.profile.config, ns.CONFIG_DEFAULTS.version)

    local LDB = LibStub("LibDataBroker-1.1")
    local LDBIcon = LibStub("LibDBIcon-1.0")

    -- Create data object
    local minimapButton = LDB:NewDataObject("ConsumableTracker", {
        type = "launcher",
        icon = ns.icons.BRAND,
        OnClick = function()
            ConsumableTrackerAddon:OpenBlizzardSettings()
        end,
        OnTooltipShow = function(tooltip)
            tooltip:AddLine(addonName)
            tooltip:AddLine(C_AddOns.GetAddOnMetadata(addonName, "Version"), 0.8, 0.8, 0.8)
            tooltip:AddLine(L.MINIMAP_OPEN_HINT, 1, 1, 1)
        end,
    })

    local conf = ConsumableTrackerAddon.db.profile.config

    LDBIcon:Register("ConsumableTracker", minimapButton, conf.minimap)
    ns.InitializeStatusBroker(self)

    local folder = "Interface\\AddOns\\ConsumableTracker\\sounds\\"

    -- default to first sound; can take this away in later version
    if #conf.alarmSound == 0 then
        conf.alarmSound = folder .. "alarm_bell.ogg"
    end

    ConsumableTrackerAddon.frames = buildMainContainers()
    setBuffContainerSize()

    -- Build + register the native Bliz Settings panels (see options.lua).
    ns.BuildOptions()

    -- Legacy anchoring logic
    if conf.windowPosition.anchor then
        if
            conf.windowPosition.anchor == "BOTTOM"
            or conf.windowPosition.anchor == "BOTTOMLEFT"
            or conf.windowPosition.anchor == "BOTTOMRIGHT"
        then
            conf.mainAnchor = "BOTTOMLEFT"
        end
        conf.windowPosition.x = 0
        conf.windowPosition.y = 0
        conf.windowPosition.anchor = nil
    end
    ConsumableTrackerAddon.frames.mainConsumablesContainer:SetPoint(
        conf.mainAnchor,
        UIParent,
        "CENTER",
        conf.windowPosition.x,
        conf.windowPosition.y
    )
    determineVisibility()

    -- Initial label paint so the header isn't blank during the ~0.5s PLAYER_ENTERING_WORLD
    -- loadTimer delay before the bar reload fires. Bars catch up on that reload.
    refreshProfileLabel()
end

function ConsumableTrackerAddon:OnEnable()
    -- Register comm prefixes up front so receivers can take the WHISPER even if they
    -- never personally trigger the share UI this session.
    ensureShareCommRegistered()
    self:RegisterEvent("UNIT_AURA")
    self:RegisterEvent("PLAYER_ENTERING_WORLD")
    self:RegisterEvent("BAG_UPDATE_DELAYED")
    self:RegisterEvent("BAG_UPDATE_COOLDOWN")
    self:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    self:RegisterEvent("PLAYER_REGEN_DISABLED")
    self:RegisterEvent("PLAYER_REGEN_ENABLED")
    -- The combat log is restricted to Blizzard code on WoW Forever, so protection potions show
    -- their estimated absorb there without draining as damage is absorbed.
    if not ns.isForever then
        self:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
    else
        self:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
    end
    self:RegisterEvent("WEAPON_ENCHANT_CHANGED")
    self:RegisterEvent("GROUP_ROSTER_UPDATE")
    -- CURSOR_CHANGED fires on item pickup across Classic/TBC; CURSOR_UPDATE does not (and the
    -- gating to it broke the enchant zone). Prefer CURSOR_CHANGED, fall back if it's unknown.
    if not pcall(self.RegisterEvent, self, "CURSOR_CHANGED", "OnCursorChanged") then
        self:RegisterEvent("CURSOR_UPDATE", "OnCursorChanged")
    end
    -- Dual-spec auto-switch. The event/API only exist where dual spec does (e.g. WotLK Classic);
    -- pcall so registration is a no-op on Era/TBC where it's absent.
    pcall(self.RegisterEvent, self, "ACTIVE_TALENT_GROUP_CHANGED")
    self:RegisterChatCommand("consumabletracker", "SlashCommand")
    self:RegisterChatCommand("ct", "SlashCommand")

    -- Resolve the spec API once. The setter/getter names differ across clients (Classic Era HC,
    -- TBC/Wrath, Retail) but they all share a (spec:integer) signature where 1 = primary, 2 =
    -- secondary. Whichever resolves first wins; subsequent code calls ns.specSet / ns.specGet
    -- without caring which client it's on. ns.dualSpecAvailable is true only when both getter +
    -- setter resolved AND the player actually has more than one talent group available.
end

-- The active talent group (spec) changed: switch to the config bound to it, if one is assigned and
-- still exists. SetActiveConfig defers its secure rebuild in combat (handled by the bar reload).
function ConsumableTrackerAddon:ACTIVE_TALENT_GROUP_CHANGED()
    if not ns.specGet then
        return
    end
    local p = self.db.profile
    local id = p.specProfiles[ns.specGet()]
    if id and id ~= p.active and entryById(id) then
        self:SetActiveConfig(id)
    end
end

---@return boolean applied
local function applySettings()
    if InCombatLockdown() then
        return false
    end
    -- Replay the cached resolved config instead of re-validating: buffs haven't changed,
    -- only their rendering inputs (rowSize/fontSize/etc.) and we don't want a transient
    -- item-cache miss to hold the visual update until the item data arrives (awaitItems).
    -- While a reload is waiting for item data, leave the bars alone: replaying the previous
    -- config would cancel that wait, and the reload applies these settings when it lands.
    if not ConsumableTrackerAddon.addonState.pendingItems then
        applyConfig(ConsumableTrackerAddon.addonState.resolvedConfiguration)
    end
    reanchorMainContainer() -- if top/bottom anchor was changed, we need to store the correct value
    determineVisibility()
    return true
end

-- Debounced live-apply: option setters call this so changes show as you drag sliders, without an
-- apply/OK button, while bursts of rapid changes collapse into a single rebuild ~0.2s after the last.
local settingsApplyTimer
function scheduleSettingsApply()
    if settingsApplyTimer then
        settingsApplyTimer:Cancel()
    end
    settingsApplyTimer = C_Timer.NewTimer(0.2, function()
        settingsApplyTimer = nil
        applySettings()
    end)
end
ns.scheduleSettingsApply = scheduleSettingsApply

---@param msg string
function ConsumableTrackerAddon:SlashCommand(msg)
    if msg == "reset" then
        if not InCombatLockdown() then
            -- Any editor showing the old profile would survive the reset with stale text
            -- visible and a save-back path that could clobber the new defaults. Close all
            -- config surfaces (advanced editor, Bliz options, row-edit modal) first.
            self:CloseConfigForCombat()
            setTrackedBuffs(ConsumableTrackerAddon:BuildDefaultConfig())
            reloadActiveConfig() -- may return 1 on first run while item cache populates; retry runs in the background
            local className = UnitClass("player")
            self:Print(string.format(L.MSG_CONFIG_RESET, ns.ColorCurrentPlayerName(className)))
            -- Re-center the window. Keep the user's mainAnchor choice (TOPLEFT vs
            -- BOTTOMLEFT) so the layout direction is preserved; just zero out the offset
            -- so the frame lands at UIParent's center.
            ConsumableTrackerAddon.db.profile.config.windowPosition.x = 0
            ConsumableTrackerAddon.db.profile.config.windowPosition.y = 0
            self.frames.mainConsumablesContainer:ClearAllPoints()
            self.frames.mainConsumablesContainer:SetPoint(
                ConsumableTrackerAddon.db.profile.config.mainAnchor,
                UIParent,
                "CENTER",
                0,
                0
            )
        else
            self:Print(L.ERR_RESET_COMBAT)
        end
    elseif msg == "show" then
        if not InCombatLockdown() then
            if not ConsumableTrackerAddon.frames.mainConsumablesContainer:IsShown() then
                ConsumableTrackerAddon.frames.mainConsumablesContainer:Show()
            end
        else
            self:Print(L.ERR_SHOWHIDE_COMBAT)
        end
    elseif msg == "settings" then
        ConsumableTrackerAddon:OpenBlizzardSettings()
    elseif msg == "config" then
        ConsumableTrackerAddon:OpenSettings()
    elseif msg == "profiles" then
        ns.OpenProfilesPanel()
    else
        self:PrintHelp()
    end
end

-- Print every slash command with a short description. Command tokens stay literal
-- (untranslated); only the descriptions are localized.
function ConsumableTrackerAddon:PrintHelp()
    local cmdColor = { r = 0.25, g = 1, b = 0.25 }
    local commands = {
        { "/ct help", L.HELP_HELP },
        { "/ct reset", L.HELP_RESET },
        { "/ct show", L.HELP_SHOW },
        { "/ct settings", L.HELP_SETTINGS },
        { "/ct config", L.HELP_CONFIG },
        { "/ct profiles", L.HELP_PROFILES },
    }
    self:Print(L.HELP_HEADER)
    for _, entry in ipairs(commands) do
        self:Print(utils.EncapsulateStringInColor(entry[1], cmdColor) .. " - " .. entry[2])
    end
end

---@param tooltip GameTooltipFrame
---@param itemID integer?
local function addItemIdLine(tooltip, itemID)
    if not itemID or not ConsumableTrackerAddon.db.profile.config.showIdOnTooltip then
        return
    end
    tooltip:AddLine(string.format(L.TOOLTIP_ITEM_ID, itemID), 0.5, 1, 0.5)
end

---@param tooltip GameTooltipFrame
---@param spellID integer?
local function addSpellIdLines(tooltip, spellID)
    if not spellID or not ConsumableTrackerAddon.db.profile.config.showIdOnTooltip then
        return
    end
    local rank = ns.api.GetSpellSubtext(spellID)
    if rank and rank ~= "" then
        tooltip:AddLine(rank, 0.7, 0.7, 0.7)
    end
    tooltip:AddLine(string.format(L.TOOLTIP_SPELL_ID, spellID), 0.5, 1, 0.5)
end

-- WoW Forever's client has no OnTooltipSetItem/OnTooltipSetSpell scripts; tooltip data goes
-- through TooltipDataProcessor post-calls instead.
if ns.isForever then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        if tooltip == GameTooltip and data then
            addItemIdLine(tooltip, data.id)
        end
    end)
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Spell, function(tooltip, data)
        if tooltip == GameTooltip and data then
            addSpellIdLines(tooltip, data.id)
        end
    end)
else
    GameTooltip:HookScript("OnTooltipSetItem", function(self)
        local _, link = self:GetItem()
        addItemIdLine(self, link and tonumber(string.match(link, "item:(%d+)")))
    end)
    GameTooltip:HookScript("OnTooltipSetSpell", function(self)
        local _, id = self:GetSpell()
        addSpellIdLines(self, id)
    end)
end
