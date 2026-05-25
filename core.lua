ConsumableTrackerWindowPosition = ConsumableTrackerWindowPosition or { x = 0, y = 0, width = 190 }

---@type string
local addonName, ns = ...

BINDING_NAME_CONSUMABLETRACKER_TOGGLECOLLAPSE = "Collapse buff container"

---@type CurrentConfiguration
local selectedUnappliedSettings

---@type ConsumableTrackerUtils
local utils = ns.utils

---@class ConsumableTrackerAddon : AceAddon-3.0,AceEvent-3.0,AceConsole-3.0
---@field addonState ConsumableTrackerState
---@field protectionPots table<integer, ProtectionPotion>
---@field frames UIElements
ConsumableTrackerAddon = LibStub("AceAddon-3.0"):NewAddon("ConsumableTracker", "AceEvent-3.0", "AceConsole-3.0")

local spacing = 1              -- space between rows
local durationWidth = 32       -- minimum width of the container holding the time remaining text
local currentConfigVersion = 8 -- for migration purposes, we update this when changing the saved variables

--- This keeps track of the current state of the loaded configuration.
---@class ConsumableTrackerState
---@field didLoad boolean
---@field loadTimer FunctionContainer?
---@field retryLoadTimer FunctionContainer?
---@field countDebounce FunctionContainer?
---@field lastSoundPlayed number
---@field initAfterCombatEnds boolean
---@field auraInstances table<integer, integer>
---@field bars table<integer, BuffBarWrapper>
---@field spellIdToResolvedBuff table<integer, ResolvedBuff>
---@field enchantIdIdToResolvedBuff table<16|17, table<integer, ResolvedBuff>>
---@field resolvedConfiguration ResolvedRow[]
---@field rowSelectionOpen boolean
---@field requiresFrameUpdates boolean
---@field requiresVisibilityUpdate boolean
---@field groupType 'solo'|'party'|'raid'
---@field lockTracker boolean

---@return 'raid'|'party'|'solo'
local function getGroupType()
    if IsInRaid() then
        return 'raid'
    end
    if IsInGroup() then
        return 'party'
    end
    return 'solo'
end

function ConsumableTrackerAddon:resetState()
    if ConsumableTrackerAddon.addonState then
        local s = ConsumableTrackerAddon.addonState
        -- Clean up existing bars, if any.
        for _, b in pairs(s.bars) do
            for _, btn in pairs(b.itemContainer.buttons) do
                btn:Hide()
                btn:ClearAllPoints()
                btn:SetParent(nil)
            end

            b.bar:SetScript("OnUpdate", nil)
            b.bar:Hide()
            b.bar:ClearAllPoints()
            b.bar:SetParent(nil)

            b.selectionToggle:Hide()
            b.selectionToggle:ClearAllPoints()
            b.selectionToggle:SetParent(nil)

            b.absorbBar:Hide()
            b.absorbBar:ClearAllPoints()
            b.absorbBar:SetParent(nil)

            b.itemContainer:Hide()
            b.itemContainer:ClearAllPoints()
            b.itemContainer:SetParent(nil)

            b.hoverFrame:Hide()
            b.hoverFrame:ClearAllPoints()
            b.hoverFrame:SetParent(nil)

            b:Hide()
            b:ClearAllPoints()
            b:SetParent(nil)
        end

        if s.countDebounce then
            s.countDebounce:Cancel()
            s.countDebounce = nil
        end
        if s.retryLoadTimer then
            s.retryLoadTimer:Cancel()
            s.retryLoadTimer = nil
        end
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
        requiresVisibilityUpdate = false,
        auraInstances = {},
        bars = {},
        spellIdToResolvedBuff = {},
        enchantIdIdToResolvedBuff = {
            [utils.ENCHANT_SLOT_MAINHAND] = {},
            [utils.ENCHANT_SLOT_OFFHAND] = {}
        },
        resolvedConfiguration = {},
        rowSelectionOpen = false,
        groupType = getGroupType()
    }
end

---@class UIElements
---@field mainConsumablesContainer Frame
---@field buffContainer Frame
---@field optionsFrame Frame?
---@field optionsFrameId integer?
---@field minimizeButtonTexture Texture
---@field toggleRowTexture Texture
---@field resizeButton Button
---@field headerRow Frame

---@class CurrentConfiguration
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
---@field onlyShowMissingOrWarning boolean
---@field mainVisibility 'always'|'raid_party'|'raid'

-- The config state that should be persisted
---@class ConsumableTrackerConfiguration : CurrentConfiguration
---@field collapsed boolean
---@field trackedBuffs BuffConfig[]
---@field version integer
---@field minimap any

---@class ResolvedEnchant
---@field id integer
---@field duration integer
---@field charges integer?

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
---@field equipmentSlot|nil

---@class ResolvedBuff
---@field row integer
---@field spell ResolvedSpell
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
---@field items table<integer,integer|MultiItemBuff>|nil
---@field enchants BuffEnchant[]|nil
---@field slot 'mainhand'|'offhand'|nil
---@field hidden boolean|nil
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

---@class ProtectionState
---@field max integer
---@field min integer
---@field average integer
---@field absorbed integer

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

---@class BuffBarWrapper : Frame
---@field bar BuffStatusBar
---@field absorbBar BuffStatusBar
---@field itemContainer ItemContainer
---@field state BarState
---@field index integer
---@field hoverFrame Frame
---@field rightAlign boolean
---@field showProtectionBar boolean
---@field selectionToggle Button

---@class BuffStatusBar : StatusBar
---@field text FontString
---@field durationText FontString
---@field texture Texture

---@class BarButton : Button
---@field countString FontString?
---@field icon Texture
---@field cooldown Cooldown

---@class ItemContainer : Frame
---@field buttons BarButton[]

local keybindCommand = "CONSUMABLETRACKER_TOGGLECOLLAPSE"

---@param newKey string?
local function setKeybind(newKey)

    for i = 1, GetNumBindings() do
        local cmd, _, key1, _ = GetBinding(i)
        if cmd == keybindCommand then
            if key1 then SetBinding(key1, nil) end
        end
    end

    if newKey and newKey ~= "" then
        SetBinding(newKey, keybindCommand)
    end

    SaveBindings(GetCurrentBindingSet())
end

---@return string?
local function getKeybind()
    for i = 1, GetNumBindings() do
        local cmd, _, key1, _ = GetBinding(i)
        if cmd == keybindCommand then
            return key1
        end
    end
end

local function determineVisibility()
    ---@return boolean
    local function shouldBeVisible()
        local groupType = ConsumableTrackerAddon.addonState.groupType
        if ConsumableTrackerConfiguration.mainVisibility == 'raid_party' and (groupType == 'raid' or groupType == 'party') then
            return true
        end
        if ConsumableTrackerConfiguration.mainVisibility == 'raid' and groupType == 'raid' then
            return true
        end
        return ConsumableTrackerConfiguration.mainVisibility == 'always'
    end

    local visible = shouldBeVisible()
    if ConsumableTrackerAddon.frames.mainConsumablesContainer:IsShown() and not visible then
        ConsumableTrackerAddon.frames.mainConsumablesContainer:Hide()
    elseif not ConsumableTrackerAddon.frames.mainConsumablesContainer:IsShown() and visible then
        ConsumableTrackerAddon.frames.mainConsumablesContainer:Show()
    end
    ConsumableTrackerAddon.addonState.requiresVisibilityUpdate = false
end

---@param wrapper BuffBarWrapper
---@param rightAlign boolean
---@param showProtectionBar boolean
local function setConstraintsForProtectionBar(wrapper, rightAlign, showProtectionBar)
    -- Only update frames if necessary.
    if (wrapper.rightAlign ~= nil and wrapper.showProtectionBar ~= nil) and (rightAlign == wrapper.rightAlign and showProtectionBar == wrapper.showProtectionBar) then
        return
    end

    wrapper.bar:ClearAllPoints()
    wrapper.absorbBar:ClearAllPoints()

    local protectionHeight = showProtectionBar and 6 or 0
    if rightAlign then
        wrapper.bar:SetPoint("TOPRIGHT", wrapper, "TOPRIGHT", -(ConsumableTrackerConfiguration.rowSize + 1), -spacing)
        wrapper.bar:SetPoint("BOTTOMLEFT", wrapper, "BOTTOMLEFT", 0, protectionHeight or 0)
    else
        wrapper.bar:SetPoint("TOPLEFT", wrapper, "TOPLEFT", ConsumableTrackerConfiguration.rowSize + 1, -spacing)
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

    wrapper.rightAlign = rightAlign
    wrapper.showProtectionBar = showProtectionBar
end

---Creates a new bar frame.
---@param index integer The row index
---@param resolvedRow ResolvedRow
---@param barCount integer
---@param rightAlign boolean
---@return BuffBarWrapper
local function createBar(index, resolvedRow, barCount, rightAlign)
    ---@type BuffBarWrapper
    local wrapper = CreateFrame("Frame", nil, ConsumableTrackerAddon.frames.buffContainer)
    wrapper.index = index

    ---@type BuffStatusBar
    wrapper.bar = CreateFrame("StatusBar", nil, wrapper)

    wrapper.bar.texture = wrapper.bar:CreateTexture(nil, "ARTWORK")
    wrapper.bar.texture:SetSize(ConsumableTrackerConfiguration.rowSize - (spacing / 2),
        ConsumableTrackerConfiguration.rowSize - (spacing / 2))

    if rightAlign then
        wrapper.bar.texture:SetPoint("RIGHT", wrapper, "RIGHT")
    else
        wrapper.bar.texture:SetPoint("LEFT", wrapper, "LEFT")
    end

    wrapper.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
    wrapper.bar:SetMinMaxValues(0, 1)
    wrapper.bar:SetValue(0)
    wrapper.bar:SetStatusBarColor(
        utils.ActiveBarColor.r,
        utils.ActiveBarColor.g,
        utils.ActiveBarColor.b
    )

    local textFrame = CreateFrame("Frame", nil, wrapper.bar)
    textFrame:SetHeight(ConsumableTrackerConfiguration.rowSize)
    textFrame:SetPoint("LEFT", wrapper.bar, "LEFT", 0, 0)
    textFrame:SetClipsChildren(true)

    wrapper.bar.text = textFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    wrapper.bar.text:SetFont(utils.NotoSans, 8)
    wrapper.bar.text:SetPoint("LEFT", 4, 0)
    wrapper.bar.text:SetTextColor(1, 1, 1, 1)

    -- duration frame is used to cover the title when collapsing the columns
    local durationFrame = CreateFrame("Frame", nil, wrapper.bar)
    durationFrame:SetSize(durationWidth, ConsumableTrackerConfiguration.rowSize)
    durationFrame:SetPoint("RIGHT", wrapper.bar, "RIGHT", -6, 0)

    wrapper.bar.durationText = durationFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    wrapper.bar.durationText:SetFont(utils.NotoSans, 8)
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
    wrapper.absorbBar.durationText:SetFont(utils.NotoSans, 6)
    wrapper.absorbBar.durationText:SetPoint("RIGHT", -6, 0)
    wrapper.absorbBar.durationText:SetJustifyH("RIGHT")
    wrapper.absorbBar.durationText:SetTextColor(1, 1, 1, 1)

    ---@type CheckButton
    local toggle = CreateFrame("CheckButton", nil, wrapper, "UICheckButtonTemplate")
    toggle:SetSize(ConsumableTrackerConfiguration.rowSize - 1, ConsumableTrackerConfiguration.rowSize - 1)
    if rightAlign then
        toggle:SetPoint("RIGHT", wrapper, "LEFT")
    else
        toggle:SetPoint("LEFT", wrapper, "RIGHT")
    end
    toggle:SetChecked(resolvedRow.isSelected)
    toggle:SetScript("OnClick", function()
        resolvedRow.isSelected = not resolvedRow.isSelected
    end
    );
    toggle:Hide()

    wrapper.selectionToggle = toggle

    ---@param idx integer
    ---@param parent Frame
    ---@param icon integer
    ---@return BarButton
    local function createBtn(idx, parent, icon)
        ---@class BarButton
        local btn = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
        local itemSize = ConsumableTrackerConfiguration.itemIconSize
        btn:SetSize(itemSize, itemSize)
        local yOffset = math.floor((idx - 1) / 3) * itemSize
        local xOffset = ((idx - 1) % 3) * itemSize
        btn:SetPoint("TOPLEFT", parent, "TOPLEFT", xOffset, -yOffset)
        btn:EnableMouse(true)
        btn:RegisterForClicks("LeftButtonDown")
        btn:SetFrameStrata("HIGH")

        btn.cooldown = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
        btn.cooldown:SetAllPoints()

        function btn:EnableHighlight()
            btn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
        end

        local i = btn:CreateTexture(nil, "ARTWORK")
        i:SetAllPoints()
        i:SetTexture(icon)

        btn.icon = i

        return btn
    end

    ---@param idx integer
    ---@param parent Frame
    ---@param item ResolvedItem
    ---@param enchantSlot 16|17|nil
    ---@return BarButton
    local function createItemBtn(idx, parent, item, enchantSlot)
        local btn = createBtn(idx, parent, item.icon)

        btn:SetAttribute("type", "macro")
        local macro = "/use item:" .. item.itemID
        if enchantSlot ~= nil then
            macro = macro .. "\n/use " .. enchantSlot
        end
        btn:SetAttribute("macrotext", macro)
        btn:SetAttribute("item", item.itemID) -- used to fetch cooldown for item, not for using it!

        btn:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
            GameTooltip:SetItemByID(item.itemID)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)

        local countText = btn:CreateFontString(nil, "OVERLAY")
        countText:SetFont(utils.NotoSans, 11, "OUTLINE")
        countText:SetPoint("BOTTOMRIGHT", -3, 2)
        countText:SetText(tostring(item.count))
        countText:SetJustifyH("RIGHT")
        countText:SetShadowOffset(-1, -1)
        countText:SetShadowColor(0, 0, 0, 1)

        btn.countString = countText

        return btn
    end

    ---@param idx integer
    ---@param parent Frame
    ---@param spell ResolvedSpell
    ---@type BarButton
    local function createSpellBtn(idx, parent, spell)
        local btn = createBtn(idx, parent, spell.icon)
        btn:SetAttribute("type", "spell")
        btn:SetAttribute("spell", spell.knownById and spell.spellID or spell.name)
        btn:EnableHighlight()
        btn:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
            GameTooltip:SetSpellByID(spell.spellID)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        return btn
    end

    ---@type ItemContainer
    local itemContainer = CreateFrame("Frame", nil, wrapper,
        "SecureHandlerAttributeTemplate,SecureHandlerEnterLeaveTemplate")
    if rightAlign then
        itemContainer:SetPoint("LEFT", wrapper, "RIGHT", 3, 0)
    else
        itemContainer:SetPoint("RIGHT", wrapper, "LEFT", -3, 0)
    end
    itemContainer:SetAttribute("foldout", false)
    itemContainer.buttons = {}
    itemContainer:SetFrameStrata("HIGH")
    itemContainer:Hide()
    itemContainer:SetAttribute("_onattributechanged", [[
        if name == "foldout" then
            -- For some reason, RegisterAutoHide and UnregisterAutoHide are only available inside the template.
            if value then
                self:Show()
                self:RegisterAutoHide(0.3)
            else
                self:Hide()
                self:UnregisterAutoHide()
            end
        end
    ]])
    wrapper.itemContainer = itemContainer

    local containerBg = itemContainer:CreateTexture(nil, "BACKGROUND")
    containerBg:SetAllPoints()
    containerBg:SetColorTexture(0, 0, 0, 0.5)

    local btnIndex = 1
    for _, buff in ipairs(resolvedRow.buffs) do
        if buff.item ~= nil then
            if buff.isMultiItem then
                for _, item in ipairs(buff.item) do
                    itemContainer.buttons[item.itemID] = createItemBtn(btnIndex, itemContainer, item,
                        resolvedRow.enchantSlot or item.equipmentSlot)
                    btnIndex = btnIndex + 1
                end
            else
                itemContainer.buttons[buff.item.itemID] = createItemBtn(btnIndex, itemContainer, buff.item,
                    resolvedRow.enchantSlot or buff.item.equipmentSlot)
                btnIndex = btnIndex + 1
            end
        elseif (buff.spell.isUseable) then
            itemContainer.buttons[buff.spell.spellID] = createSpellBtn(btnIndex, itemContainer, buff.spell)
            btnIndex = btnIndex + 1
        end
    end

    local hoverFrame = CreateFrame("Frame", nil, wrapper, "SecureHandlerEnterLeaveTemplate")
    -- Cover the icon, but add 5 poins of protusion on the left side to bridge the gap to the item container
    if rightAlign then
        hoverFrame:SetPoint("RIGHT", wrapper, "RIGHT", 5, 0)
    else
        hoverFrame:SetPoint("LEFT", wrapper, "LEFT", -5, 0)
    end
    hoverFrame:SetSize(ConsumableTrackerConfiguration.rowSize + 5, ConsumableTrackerConfiguration.rowSize)
    hoverFrame:EnableMouse(true)

    -- used outside to create all the itemrefs after all bars have been created
    wrapper.hoverFrame = hoverFrame

    -- if there are no usable spells/items (index still at 1), remain at 0x0 size and dont enable hover logic
    if btnIndex > 1 then
        local itemSize = ConsumableTrackerConfiguration.itemIconSize
        local height = math.ceil((btnIndex - 1) / 3) * itemSize
        local width = min((btnIndex - 1), 3) * itemSize
        itemContainer:SetSize(width, height)

        --- we can't do loops inside the secure template, so we need to create one line here for each container to hide/show per bar
        local showActions = ""
        for i = 1, barCount do
            showActions = showActions ..
                string.format("self:GetFrameRef('row_%d'):SetAttribute('foldout', %s);", i, tostring(i == index))
        end

        -- show own item container and hide any others on hover
        hoverFrame:SetAttribute("_onenter", showActions)
        -- hide own item container on leave if the mouse is not currently on top of it (if you hover anything but left/right on the icon)
        hoverFrame:SetAttribute("_onleave",
            string.format(
                "local ic = self:GetFrameRef('row_%d');if ic:IsUnderMouse(true) then return end;ic:SetAttribute('foldout', false)",
                index))
    end

    -- init bar state
    wrapper.state = {
        fullBar = false,
        name = "",
        value = 0,
        lastWholeSecond = 0,
        belowThreshold = nil
    }

    setConstraintsForProtectionBar(wrapper, rightAlign, false)

    return wrapper
end

local function setBuffContainerSize()
    local minWidth = durationWidth + 1 + ConsumableTrackerConfiguration.rowSize
    local frames = ConsumableTrackerAddon.frames
    frames.mainConsumablesContainer:SetResizeBounds(minWidth, 100, 400, UIParent:GetHeight())
    if frames.mainConsumablesContainer:GetWidth() < minWidth then
        frames.mainConsumablesContainer:SetWidth(minWidth)
    end

    local rowSelectionOpen = ConsumableTrackerAddon.addonState.rowSelectionOpen
    frames.minimizeButtonTexture:SetDesaturated(rowSelectionOpen)
    frames.toggleRowTexture:SetDesaturated(not rowSelectionOpen)

    if ConsumableTrackerConfiguration.collapsed then
        frames.minimizeButtonTexture:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollUp-Up")
        frames.buffContainer:ClearAllPoints()
        frames.buffContainer:SetHeight(0)
        frames.mainConsumablesContainer:SetHeight(frames.headerRow:GetHeight())
        frames.buffContainer:SetClipsChildren(true)
        frames.resizeButton:Hide()
    else
        frames.minimizeButtonTexture:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")

        if #ConsumableTrackerAddon.addonState.resolvedConfiguration > 0 then
            local height, hideActive = 0, ConsumableTrackerConfiguration.onlyShowMissingOrWarning
            for index, v in ipairs(ConsumableTrackerAddon.addonState.resolvedConfiguration) do
                local wrapper = ConsumableTrackerAddon.addonState.bars[index]

                if rowSelectionOpen and not wrapper.selectionToggle:IsShown() then
                    wrapper.selectionToggle:Show()
                elseif not rowSelectionOpen and wrapper.selectionToggle:IsShown() then
                    wrapper.selectionToggle:Hide()
                end

                wrapper:ClearAllPoints()
                wrapper:SetPoint("TOPLEFT", frames.buffContainer, "TOPLEFT", 0, -height)
                wrapper:SetPoint("RIGHT", frames.buffContainer, "RIGHT")
                local enableMouse = true

                if rowSelectionOpen or (v.isSelected and (not hideActive or v.isMissingOrBelowWarning)) then
                    wrapper:SetHeight(ConsumableTrackerConfiguration.rowSize)
                    wrapper:SetAlpha(1)
                    height = height + ConsumableTrackerConfiguration.rowSize
                else
                    wrapper:SetHeight(1)         -- height 0 does not behave well
                    wrapper:SetAlpha(0)          -- we use alpha 0 over hide as we need OnUpdate to still fire!
                    enableMouse = false
                    wrapper.itemContainer:Hide() -- hide item container if shown while getting the buff
                end
                wrapper.itemContainer:EnableMouse(enableMouse)
                wrapper.hoverFrame:EnableMouse(enableMouse)
                wrapper.absorbBar:EnableMouse(enableMouse)
                wrapper.bar:EnableMouse(enableMouse)
                wrapper:EnableMouse(enableMouse)
            end
            frames.mainConsumablesContainer:SetHeight(frames.headerRow:GetHeight() + height)
            frames.buffContainer:SetHeight(height)
            frames.buffContainer:SetPoint("TOPLEFT", frames.headerRow, "BOTTOMLEFT")
            frames.buffContainer:SetPoint("BOTTOMRIGHT", frames.mainConsumablesContainer, "BOTTOMRIGHT")
        else
            frames.mainConsumablesContainer:SetHeight(frames.headerRow:GetHeight())
        end
        frames.buffContainer:SetClipsChildren(false)
        frames.resizeButton:Show()
    end
    ConsumableTrackerAddon.addonState.requiresFrameUpdates = false
end

local function attemptToUpdateVisibleRows()
    if not ConsumableTrackerConfiguration.onlyShowMissingOrWarning or not ConsumableTrackerAddon.addonState.requiresFrameUpdates then
        return
    end
    if not InCombatLockdown() then
        setBuffContainerSize()
    end
end

---@param row integer
---@param state StateUpdate
function ConsumableTrackerAddon:updateState(row, state)
    local wrapper = ConsumableTrackerAddon.addonState.bars[row]
    local bar = wrapper.bar

    if (state.name ~= nil and state.name ~= wrapper.state.name)
        or (state.itemCount ~= nil and state.itemCount ~= wrapper.state.itemCount) then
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
                if buff.isMultiItem then
                    for _, item in ipairs(buff.item) do
                        updateItemCount(item.count, wrapper.itemContainer.buttons[item.itemID])
                    end
                else
                    updateItemCount(buff.item.count, wrapper.itemContainer.buttons[buff.item.itemID])
                end
            end
        end
        wrapper.state.itemCount = state.itemCount
    end

    if state.tooltip then
        bar:SetScript("OnEnter", function(s)
            GameTooltip:SetOwner(s, "ANCHOR_CURSOR_RIGHT")
            GameTooltip:SetText(state.tooltip)
            GameTooltip:Show()
        end)
        bar:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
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
                GameTooltip:SetText(string.format("%s %s\n\n%s %d\n%s ~%d\n%s %d",
                    utils.EncapsulateIconString(wrapper.state.icon, 14),
                    wrapper.state.name,
                    utils.EncapsulateStringInColor("Absorbed:", { r = 1, g = 1, b = 1 }),
                    max(0, wrapper.state.protection.absorbed),
                    utils.EncapsulateStringInColor("Remaining:", { r = 1, g = 1, b = 1 }),
                    value,
                    utils.EncapsulateStringInColor("Max:", { r = 1, g = 1, b = 1 }),
                    wrapper.state.protection.max
                ))
                GameTooltip:Show()
            end)
            wrapper.absorbBar:SetScript("OnLeave", function()
                GameTooltip:Hide()
            end)
            wrapper.state.lastWholeSecond = 0 -- triggers immediate update in the duration OnUpdate if only protection was updated.
            setConstraintsForProtectionBar(wrapper, ConsumableTrackerConfiguration.rightAlign,
                ConsumableTrackerConfiguration.protectionPotionMode == 'both')
        else
            wrapper.absorbBar:SetMinMaxValues(0, 0)
            wrapper.absorbBar:SetValue(0)
            wrapper.absorbBar.durationText:SetText("")
            wrapper.absorbBar:SetScript("OnEnter", nil)
            wrapper.absorbBar:SetScript("OnLeave", nil)
            setConstraintsForProtectionBar(wrapper, ConsumableTrackerConfiguration.rightAlign, false)
        end
    end

    if state.duration ~= nil and (wrapper.state.duration == nil or (
            state.duration.duration ~= wrapper.state.duration.duration
            or state.duration.expirationTime ~= wrapper.state.duration.expirationTime
        )) then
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
                return
            end

            -- Assume that charges and protection starts at 0 percent on evert iteration.
            local durationPercentage, chargesPercentage, protectionPercentage = remaining / duration * 100, 0, 0
            local dmgRemaining, dmgMax, warnRemainingDamage, warnRemainingCharges, haveProtectionPotion = 0, 0, false, false, false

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
            local configuredWarningLevel = resolvedRow.warning or
                ConsumableTrackerConfiguration.remainingTimeWarning

            local value, warningLevel
            if chargesPercentage > 0 and chargesPercentage < durationPercentage then
                b.durationText:SetText(string.format("%d/%d", wrapper.state.charges.remaining,
                    wrapper.state.charges.maximum))
                value, warningLevel = chargesPercentage,
                (configuredWarningLevel / duration) * wrapper.state.charges.maximum
                warnRemainingCharges = true
            elseif haveProtectionPotion
                and (
                    (protectionPercentage < durationPercentage and ConsumableTrackerConfiguration.protectionPotionMode == 'auto')
                    or ConsumableTrackerConfiguration.protectionPotionMode == 'amount'
                ) then
                b.durationText:SetText(tostring(dmgRemaining))
                value, warningLevel = protectionPercentage, ConsumableTrackerConfiguration.protectionPortionWarning
            else
                b.durationText:SetText(utils.FormatDuration(remainingWholeSeconds))
                value, warningLevel = durationPercentage, ((configuredWarningLevel / duration) * 100)
            end
            b:SetValue(value)

            --We have this out here as we want to do this for all protection potion modes, not just (auto + lower percentage) and amount.
            warnRemainingDamage = haveProtectionPotion and protectionPercentage <= ConsumableTrackerConfiguration.protectionPortionWarning
            local belowThreshold = value <= warningLevel or warnRemainingDamage
            if belowThreshold and not wrapper.state.belowThreshold then
                -- For buffs that are shorter or equalto the warning level at full duration, we don't emit a warning or sound,
                -- but we still want to show it if required, so we check this in here!
                if duration > configuredWarningLevel then
                    -- prevent triggering audio and text warnings when closing settings.
                    if ns.settingsClosedAt < t - 0.1 and ConsumableTrackerAddon.addonState.resolvedConfiguration[row].isSelected then
                        if ConsumableTrackerAddon.frames.mainConsumablesContainer:IsShown()
                            and ConsumableTrackerConfiguration.playWarningAudio
                            and ConsumableTrackerConfiguration.alarmSound
                            and #ConsumableTrackerConfiguration.alarmSound > 0 then
                            -- prevent playing sounds too close to each other.
                            if ConsumableTrackerAddon.addonState.lastSoundPlayed == 0 or t - ConsumableTrackerAddon.addonState.lastSoundPlayed > 0.3 then
                                PlaySoundFile(ConsumableTrackerConfiguration.alarmSound,
                                    ConsumableTrackerConfiguration.alarmChannel)
                                ConsumableTrackerAddon.addonState.lastSoundPlayed = t
                            end
                        end
                        if ConsumableTrackerConfiguration.warnInChat then
                            local colorRed, colorSpell = { r = 1, g = 0.4, b = 0.4 },
                                { r = 50 / 255, g = 177 / 255, b = 212 / 255 }

                            if warnRemainingCharges then
                                utils.PrintWarningText(string.format("%s %s has only %s charges remaining.",
                                    utils.EncapsulateIconString(wrapper.state.icon, 12),
                                    utils.EncapsulateStringInColor(wrapper.state.name, colorSpell),
                                    utils.EncapsulateStringInColor(tostring(wrapper.state.charges.remaining), colorRed)))
                            elseif warnRemainingDamage then
                                utils.PrintWarningText(string.format("%s %s has only %s damage remaining.",
                                    utils.EncapsulateIconString(wrapper.state.icon, 12),
                                    utils.EncapsulateStringInColor(wrapper.state.name, colorSpell),
                                    utils.EncapsulateStringInColor(tostring(dmgRemaining), colorRed)))
                            else
                                utils.PrintWarningText(string.format("%s %s is running out in %s.",
                                    utils.EncapsulateIconString(wrapper.state.icon, 12),
                                    utils.EncapsulateStringInColor(wrapper.state.name, colorSpell),
                                    utils.EncapsulateStringInColor(utils.FormatDuration(remainingWholeSeconds), colorRed)))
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
                bar:SetStatusBarColor(
                    utils.ActiveBarColor.r,
                    utils.ActiveBarColor.g,
                    utils.ActiveBarColor.b
                )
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
        wrapper.state.lastWholeSecond = min(wrapper.state.duration.duration,
            math.ceil(wrapper.state.duration.expirationTime - GetTime()))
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
        bar:SetStatusBarColor(
            utils.ActiveBarColor.r,
            utils.ActiveBarColor.g,
            utils.ActiveBarColor.b
        )
        bar:SetMinMaxValues(0, 1)
        bar:SetValue(state.fullBar and 1 or 0)
        bar.durationText:Hide()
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

local function reanchorMainContainer()
    local mainConsumablesContainer = ConsumableTrackerAddon.frames.mainConsumablesContainer
    local parentCenterX, parentCenterY = mainConsumablesContainer:GetParent():GetCenter()
    local x, y = 0, 0
    if ConsumableTrackerConfiguration.mainAnchor == "TOPLEFT" then
        x, y = mainConsumablesContainer:GetLeft() - parentCenterX,
            mainConsumablesContainer:GetTop() - parentCenterY
    else
        x, y = mainConsumablesContainer:GetLeft() - parentCenterX,
            mainConsumablesContainer:GetBottom() - parentCenterY
    end
    mainConsumablesContainer:ClearAllPoints()
    mainConsumablesContainer:SetPoint(ConsumableTrackerConfiguration.mainAnchor, UIParent, "CENTER", x, y)
    ConsumableTrackerWindowPosition.x = x
    ConsumableTrackerWindowPosition.y = y
end

--- This function is run only once; it creates the UI elements we only create one time.
---@return UIElements
local function buildMainContainers()
    local mainConsumablesContainer = CreateFrame("Frame", nil, UIParent)
    mainConsumablesContainer:SetSize(ConsumableTrackerWindowPosition.width or 190, 100)
    mainConsumablesContainer:SetResizable(true)
    mainConsumablesContainer:SetMovable(true)
    mainConsumablesContainer:SetClampedToScreen(true)
    mainConsumablesContainer:Hide()

    local resizeButton = CreateFrame("Button", nil, mainConsumablesContainer)
    resizeButton:SetSize(11, 11)
    resizeButton:SetPoint("BOTTOMRIGHT", 2, -2)
    resizeButton:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    resizeButton:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    resizeButton:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    resizeButton:RegisterForDrag("LeftButton")

    resizeButton:SetScript("OnDragStart", function()
        if ConsumableTrackerConfiguration.lockTracker then
            return
        end
        mainConsumablesContainer:StartSizing("RIGHT")
    end)

    resizeButton:SetScript("OnDragStop", function()
        if ConsumableTrackerConfiguration.lockTracker then
            return
        end
        mainConsumablesContainer:StopMovingOrSizing()
        ConsumableTrackerWindowPosition.width = mainConsumablesContainer:GetWidth()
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
        if ConsumableTrackerConfiguration.lockTracker then
            return
        end
        mainConsumablesContainer:StartMoving()
    end)
    headerRow:SetScript("OnDragStop", function()
        if ConsumableTrackerConfiguration.lockTracker then
            return
        end
        mainConsumablesContainer:StopMovingOrSizing()
        reanchorMainContainer()
    end)

    local headerLabelFrame = CreateFrame("Frame", nil, headerRow)
    headerLabelFrame:SetPoint("LEFT", 4, 0)
    headerLabelFrame:SetPoint("TOP")
    headerLabelFrame:SetPoint("BOTTOM")
    headerLabelFrame:SetClipsChildren(true)

    local label = headerLabelFrame:CreateFontString(nil, "OVERLAY")
    label:SetPoint("LEFT", 0, 0)
    label:SetFont(utils.NotoSans, 8)
    label:SetTextColor(1, 1, 1)
    label:SetText(addonName)

    local buttonFrame = CreateFrame("Frame", nil, headerRow)
    buttonFrame:SetWidth(32)
    buttonFrame:SetPoint("TOPRIGHT", -1, 0)
    buttonFrame:SetPoint("BOTTOM", 0, 0)
    local buttonFrameTexture = buttonFrame:CreateTexture(nil, "BACKGROUND")
    buttonFrameTexture:SetAllPoints()
    buttonFrameTexture:SetColorTexture(0, 0, 0, 1)

    local settingsBtn = CreateFrame("Button", nil, buttonFrame)
    settingsBtn:SetSize(15, 15)
    settingsBtn:SetPoint("RIGHT")
    settingsBtn:SetScript("OnClick", function()
        ConsumableTrackerAddon:ShowSettingsDropdownMenu()
    end)
    settingsBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
    settingsBtn:SetScript("OnEnter", function()
        GameTooltip:SetOwner(settingsBtn, "ANCHOR_RIGHT")
        GameTooltip:SetText("Modify consumable configuration.")
        GameTooltip:Show()
    end)
    settingsBtn:SetScript("OnLeave", GameTooltip_Hide)

    local buttonTexture = settingsBtn:CreateTexture()
    buttonTexture:SetAllPoints(settingsBtn)
    buttonTexture:SetTexture("Interface\\Icons\\trade_engineering")

    local minimizeButton = CreateFrame("Button", nil, buttonFrame)
    minimizeButton:SetSize(15, 15)
    minimizeButton:SetPoint("RIGHT", settingsBtn, "LEFT", -1, 0)
    minimizeButton:SetScript("OnClick", function()
        ConsumableTrackerAddon:ToggleCollapse()
    end)
    minimizeButton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
    minimizeButton:SetScript("OnEnter", function()
        GameTooltip:SetOwner(minimizeButton, "ANCHOR_RIGHT")
        GameTooltip:SetText("Collapse/expand all rows.")
        GameTooltip:Show()
    end)
    minimizeButton:SetScript("OnLeave", GameTooltip_Hide)

    local minimizeTexture = minimizeButton:CreateTexture()
    minimizeTexture:SetAllPoints(minimizeButton)

    local rowSelectButton = CreateFrame("Button", nil, buttonFrame)
    rowSelectButton:SetSize(15, 15)
    rowSelectButton:SetPoint("RIGHT", minimizeButton, "LEFT", -1, 0)
    rowSelectButton:SetScript("OnClick", function()
        ConsumableTrackerAddon:ToggleSelectionRow()
    end)
    rowSelectButton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
    rowSelectButton:SetScript("OnEnter", function()
        GameTooltip:SetOwner(rowSelectButton, "ANCHOR_RIGHT")
        GameTooltip:SetText("Toggle row visibility.\nClick again to save selected rows.")
        GameTooltip:Show()
    end)
    rowSelectButton:SetScript("OnLeave", GameTooltip_Hide)

    local rowToggleTexture = rowSelectButton:CreateTexture()
    rowToggleTexture:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    rowToggleTexture:SetAllPoints(rowSelectButton)

    local buffContainer = CreateFrame("Frame", nil, mainConsumablesContainer, "BackdropTemplate")
    buffContainer:SetBackdrop({ bgFile = "Interface/Tooltips/UI-Tooltip-Background" })
    buffContainer:SetBackdropColor(0, 0, 0, 0.8)
    resizeButton:SetFrameLevel(buffContainer:GetFrameLevel() + 3)

    return {
        mainConsumablesContainer = mainConsumablesContainer,
        buffContainer = buffContainer,
        headerRow = headerRow,
        minimizeButtonTexture = minimizeTexture,
        resizeButton = resizeButton,
        toggleRowTexture = rowToggleTexture,
    }
end

function ConsumableTrackerAddon:ShowSettingsDropdownMenu()
    local menuFrame = CreateFrame("Frame", nil, UIParent, "UIDropDownMenuTemplate")

    local function InitMenu(_, level)
        if level ~= 1 then return end

        local title = UIDropDownMenu_CreateInfo()
        title.text = "ConsumableTracker"
        title.isTitle = true
        title.notCheckable = true
        UIDropDownMenu_AddButton(title, level)

        local settings = UIDropDownMenu_CreateInfo()
        settings.text = "Addon Settings"
        settings.func = function()
            ConsumableTrackerAddon:OpenBlizzardSettings()
            menuFrame:ClearAllPoints()
            menuFrame:SetParent(nil)
        end
        settings.notCheckable = true
        UIDropDownMenu_AddButton(settings, level)

        local conf = UIDropDownMenu_CreateInfo()
        conf.text = "Edit Configuration"
        conf.func = function()
            menuFrame:ClearAllPoints()
            menuFrame:SetParent(nil)
            ConsumableTrackerAddon:OpenSettings()
        end
        conf.notCheckable = true
        UIDropDownMenu_AddButton(conf, level)
    end
    UIDropDownMenu_Initialize(menuFrame, InitMenu, "MENU")
    ToggleDropDownMenu(1, nil, menuFrame, "cursor", 0, 0)
end

function ConsumableTrackerAddon:ToggleCollapse()
    -- We don't allow minimizing the container when row selection is enabled.
    if InCombatLockdown() then
        ConsumableTrackerAddon:Print("Cannot toggle collapse in combat.")
        return
    end
    if not ConsumableTrackerAddon.addonState.rowSelectionOpen then
        ConsumableTrackerConfiguration.collapsed = not ConsumableTrackerConfiguration.collapsed
        setBuffContainerSize()
    end
end

function ConsumableTrackerAddon:ToggleSelectionRow()
    if InCombatLockdown() then
        ConsumableTrackerAddon:Print("Cannot modify options in combat.")
        return
    end
    ConsumableTrackerAddon.addonState.rowSelectionOpen = not ConsumableTrackerAddon.addonState.rowSelectionOpen
    if ConsumableTrackerAddon.addonState.rowSelectionOpen then
        -- Reset this if modifying rows.
        ConsumableTrackerConfiguration.collapsed = false
    end
    for k, v in ipairs(ConsumableTrackerAddon.addonState.resolvedConfiguration) do
        if ConsumableTrackerConfiguration.trackedBuffs[k] then
            ConsumableTrackerConfiguration.trackedBuffs[k].hidden = (not v.isSelected) and true or nil
        end
    end
    setBuffContainerSize()
end

-- If the user makes a configuration error, we'll find it and tell them where it's wrong.
-- return 0 if success, 1 if item error and 2 if any other (non-recoverable) error.
---@param ignoreItemError boolean
---@param config BuffConfig[]
---@return 0|1|2,ResolvedRow[]?,string?
function ConsumableTrackerAddon:ValidateConfiguration(ignoreItemError, config)
    local itemError = false
    local foundMhEnchant, foundOhEnchant = 0, 0
    ---@type ResolvedRow[]
    local resolvedRows = {}

    if type(config) ~= "table" or #config == 0 then
        return 2, nil, "Configuration must be non-empty table."
    end

    ---@type table<integer,integer>
    local spellIdsFoundAtRow = {}
    ---@type table<integer,integer>
    local itemIdsFoundAtRow = {}
    ---@type table<string,integer>
    local spellSchoolAbsorbFoundAtRow = {}

    -- Checks that the root object is a proper sequence, not a dictionary.
    local dictCount, dictionaryError = 0, false
    for k in pairs(config) do
        if not utils.ValidateInteger(k) then
            dictionaryError = true
            break
        end
        dictCount = dictCount + 1
    end

    for i = 1, dictCount do
        if config[i] == nil then
            dictionaryError = true
            break
        end
    end

    if dictionaryError then
        return 2, nil, "Your configuration must be a LUA sequence, not a key-value object."
    end

    for row, rowData in ipairs(config) do
        if type(rowData) ~= "table" then
            return 2, nil, string.format("Buff at index %d is not a table.", row)
        end

        for k, _ in pairs(rowData) do
            if k ~= "buffs"
                and k ~= "enchants"
                and k ~= "name"
                and k ~= "slot"
                and k ~= "warning"
                and k ~= "hidden"
                and k ~= "items" then
                return 2, nil,
                    string.format(
                        "Buff at index %d has unknown key '%s'.\nSupported keys are 'name', 'buffs', 'items', 'enchants', 'hidden', 'warning' and 'slot'.",
                        row, k)
            end
        end

        if type(rowData.name) ~= "string" or #rowData.name == 0 then
            return 2, nil, string.format("Buff at index %d must have non-empty 'name' property of type string.", row)
        end

        if rowData.warning and (type(rowData.warning) ~= "number" or rowData.warning < 0) then
            return 2, nil,
                string.format("Buff at index %d has invalid 'warning' property. Must be non-negative number.", row)
        end

        if type(rowData.buffs) ~= "table" and type(rowData.enchants) ~= "table" and type(rowData.items) ~= "table" then
            return 2, nil,
                string.format("Buff at index %d must have a 'buffs', 'enchants' or 'items' property of type table.", row)
        end

        ---@type integer,'buffs'|'enchants'|'items'
        local found, iterateKey = 0, nil
        for k, _ in pairs(rowData) do
            if k == "buffs" or k == "enchants" or k == "items" then
                found = found + 1
                iterateKey = k
            end
        end

        if found > 1 then
            return 2, nil,
                string.format(
                    "Buff at index %d has both 'buffs', 'items' and/or 'enchants' defined.\nBuffs, items and enchants are mutually exclusive.",
                    row)
        end

        ---@type ResolvedRow
        local resolvedRow = {
            name                    = rowData.name,
            buffs                   = {},
            enchantSlot             = nil,
            warning                 = rowData.warning,
            isSelected              = (not rowData.hidden),
            isMissingOrBelowWarning = true -- init this to true; assume the buff is not there.
        }

        if rowData.slot ~= nil then
            if rowData.slot == "mainhand" then
                if foundMhEnchant > 0 then
                    return 2, nil,
                        string.format(
                            "Enchant at index %d (%s) is set as mainhand.\nEnchant 'mainhand' was already defined at index %d.",
                            row,
                            rowData.name, foundMhEnchant)
                else
                    foundMhEnchant = row
                end
                resolvedRow.enchantSlot = utils.ENCHANT_SLOT_MAINHAND
            elseif rowData.slot == "offhand" then
                if foundOhEnchant > 0 then
                    return 2, nil,
                        string.format(
                            "Enchant at index %d (%s) is set as offhand.\nEnchant 'offhand' was already defined at index %d.",
                            row,
                            rowData.name, foundOhEnchant)
                else
                    foundOhEnchant = row
                end
                resolvedRow.enchantSlot = utils.ENCHANT_SLOT_OFFHAND
            else
                return 2, nil,
                    string.format(
                        "Enchant at index %d (%s) has invalid enchant slot selector '%s'.\nMust be 'mainhand' or 'offhand'.",
                        row,
                        rowData.name, type(rowData.slot) == 'table' and '<table>' or tostring(rowData.slot))
            end
            if iterateKey ~= "enchants" then
                return 2, nil, string.format(
                    "Enchant at index %d (%s) is defined as an enchant (via 'slot'), but does not have 'enchants' list.",
                    row,
                    rowData.name)
            end
        elseif rowData.enchants then
            return 2, nil, string.format(
                "Buff at index %d (%s) is defined as an enchant (via 'enchants'), but does not have a 'slot' property.",
                row,
                rowData.name)
        end

        ---@type table<integer,boolean>
        local duplicateEnchantItemCheck = {}
        ---@type table<integer,boolean>
        local duplicateEnchantSpellCheck = {}
        ---@type table<integer,integer>
        -- Tracks spellID -> index in resolvedRow.buffs for collapsing
        -- bare item IDs that share the same buff into one multi-item entry.
        local spellToBuffIdxThisRow = {}

        for i, data in ipairs(rowData[iterateKey]) do
            ---@type ResolvedBuff
            local resolvedBuff = {
                row = row,
                item = nil,
                spell = nil,
                enchant = nil,
                isMultiItem = false
            }
            local mergedIntoExisting = false

            ---@cast data integer

            if iterateKey == "enchants" then
                if type(data) ~= "number" then
                    return 2, nil,
                        string.format("Buff at index %d (%s) has invalid enchant item '%s' at index %d.",
                            row,
                            rowData.name, (type(data) == "table" and "<table>" or tostring(data)), i)
                end
                ---@type ResolvedEnchant?,ResolvedEnchant?
                local enchantItem, enchantSpell = ns.mappedEnchantItems[data], ns.mappedEnchantSpells[data]
                if enchantItem then
                    local foundItem = utils.ValidateItem(data)
                    if not foundItem then
                        itemError = true
                        if not ignoreItemError then
                            return 1, nil,
                                string.format("Buff at index %d (%s) has invalid item '%s' at index %d.", row,
                                    rowData.name, (type(data) == "table" and "<table>" or tostring(data)), i)
                        end
                    else
                        if duplicateEnchantItemCheck[foundItem.itemID] then
                            return 2, nil,
                                string.format("Buff at index %d (%s) has duplicate enchant item '%d' at index %d.",
                                    row,
                                    rowData.name, foundItem.itemID, i)
                        end
                        duplicateEnchantItemCheck[foundItem.itemID] = true
                        resolvedBuff.item = foundItem
                    end

                    resolvedBuff.enchant = enchantItem
                elseif enchantSpell then
                    local foundSpell = utils.ValidateSpell(data)
                    if not foundSpell then
                        return 2, nil,
                            string.format("Buff at index %d (%s) has invalid spell '%s' at index %d.", row,
                                rowData.name, (type(data) == "table" and "<table>" or tostring(data)), i)
                    else
                        if duplicateEnchantSpellCheck[foundSpell.spellID] then
                            return 2, nil,
                                string.format("Buff at index %d (%s) has duplicate enchant spell '%d' at index %d.",
                                    row,
                                    rowData.name, foundSpell.spellID, i)
                        end
                        duplicateEnchantSpellCheck[foundSpell.spellID] = true
                        resolvedBuff.spell = foundSpell
                    end
                    resolvedBuff.enchant = enchantSpell
                else
                    return 2, nil,
                        string.format(
                            "Buff at index %d (%s) contains item/spell '%s' at index %d which does not map to a known enchant, poison or weapon imbue.",
                            row,
                            rowData.name, (type(data) == "table" and "<table>" or tostring(data)), i)
                end
            elseif iterateKey == "items" then
                if type(data) == "table" then
                    resolvedBuff.item = {}

                    if not data.buff then
                        return 2, nil,
                            string.format(
                                "Buff at index %d (%s) is missing property 'buff' in item object at index %d.", row,
                                rowData.name, i)
                    end

                    local spell = utils.ValidateSpell(data.buff)
                    if not spell then
                        return 2, nil,
                            string.format("Buff at index %d (%s) has invalid spell '%s' in item object at index %d.",
                                row,
                                rowData.name, (type(data.buff) == "table" and "<table>" or tostring(data.buff)), i)
                    end

                    if spellIdsFoundAtRow[spell.spellID] then
                        return 2, nil,
                            string.format(
                                "Buff at index %d (%s) has duplicate spell '%d' already defined at index %d.", row,
                                rowData.name, spell.spellID, spellIdsFoundAtRow[spell.spellID])
                    end
                    spellIdsFoundAtRow[spell.spellID] = row

                    resolvedBuff.spell = spell

                    if not data.ids or type(data.ids) ~= "table" or #data.ids == 0 then
                        return 2, nil,
                            string.format(
                                "Buff at index %d (%s) has missing or invalid 'ids' property in item object at index %d. Must be a non-empty list of item IDs.",
                                row,
                                rowData.name, i)
                    end
                    local itemIds = {}
                    for idx, itemId in ipairs(data.ids) do
                        if itemIds[itemId] then
                            return 2, nil, string.format(
                                "Buff at index %d (%s) has duplicate item ID '%d' in item object at index %d.",
                                row,
                                rowData.name,
                                itemId,
                                i)
                        end
                        itemIds[itemId] = true
                        local item = utils.ValidateItem(itemId)
                        if not item then
                            if not ignoreItemError then
                                return 1, nil,
                                    string.format(
                                        "Buff at index %d (%s) has invalid item '%s' at index %d in item object at index %d.",
                                        row,
                                        rowData.name, (type(itemId) == "table" and "<table>" or tostring(itemId)),
                                        idx, i)
                            end
                        else
                            if ns.mappedEnchantItems[item.itemID] ~= nil then
                                return 2, nil, string.format(
                                    "Buff at index %d (%s) has enchant item '%d' in item object at index %d. Enchants/poisons should go in an 'enchants' object.",
                                    row,
                                    rowData.name,
                                    item.itemID,
                                    i)
                            end
                            if itemIdsFoundAtRow[item.itemID] then
                                return 2, nil,
                                    string.format(
                                        "Buff at index %d (%s) has duplicate item '%d' already defined at index %d.",
                                        row,
                                        rowData.name, item.itemID, itemIdsFoundAtRow[item.itemID])
                            end
                            itemIdsFoundAtRow[item.itemID] = row
                        end

                        item.equipmentSlot = ns.mappedItemUseSlots[item.itemID]
                        resolvedBuff.item[#resolvedBuff.item + 1] = item
                    end
                    if #resolvedBuff.item == 1 then
                        -- reassign to single-item logic if only one item in the list.
                        resolvedBuff.item = resolvedBuff.item[#resolvedBuff.item]
                    else
                        resolvedBuff.isMultiItem = true
                    end
                else
                    if type(data) ~= "number" then
                        return 2, nil,
                            string.format("Buff at index %d (%s) has invalid item '%s' at index %d.", row,
                                rowData.name, (type(data) == "table" and "<table>" or tostring(data)), i)
                    end

                    local foundItem = utils.ValidateItem(data)
                    if not foundItem then
                        itemError = true
                        if not ignoreItemError then
                            return 1, nil,
                                string.format("Buff at index %d (%s) has invalid item '%s' at index %d.", row,
                                    rowData.name, (type(data) == "table" and "<table>" or tostring(data)), i)
                        end
                    else
                        if ns.mappedEnchantItems[foundItem.itemID] ~= nil then
                            return 2, nil, string.format(
                                "Buff at index %d (%s) has enchant item '%d' at index %d. Enchants/poisons should go in an 'enchants' object.",
                                row,
                                rowData.name,
                                foundItem.itemID,
                                i)
                        end
                        if itemIdsFoundAtRow[foundItem.itemID] then
                            return 2, nil,
                                string.format(
                                    "Buff at index %d (%s) has duplicate item '%d' already defined at index %d.", row,
                                    rowData.name, foundItem.itemID, itemIdsFoundAtRow[foundItem.itemID])
                        end
                        itemIdsFoundAtRow[foundItem.itemID] = row

                        foundItem.equipmentSlot = ns.mappedItemUseSlots[foundItem.itemID]

                        -- nil-check comment; checked above
                        ---@cast foundItem ResolvedItem

                        local spellId
                        if ns.mappedItemBuffs[foundItem.itemID] then
                            spellId = ns.mappedItemBuffs[foundItem.itemID]
                        else
                            spellId = select(2, C_Item.GetItemSpell(foundItem.itemID))
                        end
                        if not spellId then
                            return 2, nil,
                                string.format(
                                    "Buff at index %d (%s) has item ('%s') at index %d that does not have an on-use ability.",
                                    row, rowData.name, foundItem.name, i)
                        end
                        local spell = utils.ValidateSpell(spellId)

                        if spell then
                            local potion = ConsumableTrackerAddon.protectionPots[spell.spellID]
                            if potion then
                                if spellSchoolAbsorbFoundAtRow[potion.school] and spellSchoolAbsorbFoundAtRow[potion.school] ~= row then
                                    return 2, nil,
                                        string.format(
                                            "Buff at index %d (%s) has protection item '%s' for damage type '%s' already mapped in row %d. You must put all protection items for the same damage type on the same row.",
                                            row,
                                            rowData.name, foundItem.name, potion.school,
                                            spellSchoolAbsorbFoundAtRow[potion.school])
                                end
                                spellSchoolAbsorbFoundAtRow[potion.school] = row
                            end

                            local existingBuffIdx = spellToBuffIdxThisRow[spell.spellID]
                            if existingBuffIdx then
                                -- Same row, same spell: merge into existing entry.
                                local existing = resolvedRow.buffs[existingBuffIdx]
                                if not existing.isMultiItem then
                                    existing.item = { existing.item, foundItem }
                                    existing.isMultiItem = true
                                else
                                    existing.item[#existing.item + 1] = foundItem
                                end
                                mergedIntoExisting = true
                            elseif spellIdsFoundAtRow[spell.spellID] then
                                return 2, nil,
                                    string.format(
                                        "Buff at index %d (%s) has duplicate spell '%d' already defined at index %d.",
                                        row,
                                        rowData.name, spell.spellID, spellIdsFoundAtRow[spell.spellID])
                            else
                                spellIdsFoundAtRow[spell.spellID] = row
                                spellToBuffIdxThisRow[spell.spellID] = #resolvedRow.buffs + 1
                            end
                        end

                        if not mergedIntoExisting then
                            resolvedBuff.item = foundItem
                            resolvedBuff.spell = spell
                        end
                    end
                end
            else
                local spell = utils.ValidateSpell(data)
                if not spell then
                    return 2, nil,
                        string.format("Buff at index %d (%s) has invalid spell '%s' at index %d.", row, rowData.name,
                            (type(data) == "table" and "<table>" or tostring(data)), i)
                end

                if spellIdsFoundAtRow[spell.spellID] then
                    return 2, nil,
                        string.format("Buff at index %d (%s) has duplicate spell '%d' already defined at index %d.",
                            row,
                            rowData.name, spell.spellID, spellIdsFoundAtRow[spell.spellID])
                end
                spellIdsFoundAtRow[spell.spellID] = row

                resolvedBuff.spell = spell
            end


            if not mergedIntoExisting then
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

---@param resolvedRow ResolvedRow
---@return integer,string,Color,boolean
local function determineIconForNonActiveSpell(resolvedRow)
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
        -- for rows with multiple spells, we use the name
        -- defined in the configuration and the icon of the first spell we can use
        name = resolvedRow.name
        -- If we didn't find a spell we can use, use index 1 icon
        icon = iconOfFirstUsableSpell or resolvedRow.buffs[1].spell.icon
        -- if any of the spells are castable by self, we set the color to yellow over red.
        textColor = hasUseableSpell and utils.ActiveBarWarningColor or utils.NoItemColor
    else
        for i, buff in ipairs(resolvedRow.buffs) do
            -- break after first find.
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
        textColor = (hasUseableSpell or (resolvedRow.totalItemCount ~= nil and resolvedRow.totalItemCount > 0)) and
            utils.ActiveBarWarningColor or utils.NoItemColor
    end

    if resolvedRow.enchantSlot then
        name = AddEnchantPrefix(resolvedRow.enchantSlot, name)
    end

    return icon, name, textColor, hasUseableSpell
end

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
        desaturateIcon = false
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
    if next(ConsumableTrackerAddon.addonState.enchantIdIdToResolvedBuff[utils.ENCHANT_SLOT_MAINHAND]) == nil
        and next(ConsumableTrackerAddon.addonState.enchantIdIdToResolvedBuff[utils.ENCHANT_SLOT_OFFHAND]) == nil then
        -- No enchants mapped, nothing to do.
        return {}
    end

    local hasMh, mhExpiration, mhCharges, mhEnchantId, hasOh, ohExpiration, ohCharges, ohEnchantId = GetWeaponEnchantInfo()

    if chargesOnly and (not hasMh or mhCharges == 0) and (not hasOh or ohCharges == 0) then
        return {} -- return value ignored here.
    end

    ---@type table<integer,true>
    local foundEnchantsAtRows = {}

    local function convertExpiration(msExpiration)
        -- for some reason, this is milliseconds.
        return GetTime() + (msExpiration / 1000)
    end

    if (hasMh or hasOh) then
        for slot, map in pairs(ConsumableTrackerAddon.addonState.enchantIdIdToResolvedBuff) do
            for enchantId, data in pairs(map) do
                if (slot == utils.ENCHANT_SLOT_MAINHAND and enchantId == mhEnchantId)
                    or (slot == utils.ENCHANT_SLOT_OFFHAND and enchantId == ohEnchantId) then
                    -- used to prevent resetting updated rows after this function.
                    foundEnchantsAtRows[data.row] = true

                    ---@type PoisonCharges
                    local charges = {
                        remaining = slot == utils.ENCHANT_SLOT_MAINHAND and mhCharges or ohCharges,
                        maximum = (data.enchant and data.enchant.charges) or 0
                    }

                    if chargesOnly then
                        ConsumableTrackerAddon:updateState(data.row, {
                            charges = charges
                        })
                    else
                        ---@type StateUpdate
                        local update = {
                            charges = charges,
                            duration = {
                                duration = data.enchant.duration * 60, -- provided in minutes
                                expirationTime = convertExpiration(
                                    slot == utils.ENCHANT_SLOT_MAINHAND
                                    and mhExpiration
                                    or ohExpiration
                                )
                            },
                            textColor = { r = 1, g = 1, b = 1 },
                            desaturateIcon = false
                        }
                        if data.item then
                            -- Use the name and icon of the applied item
                            update.name = AddEnchantPrefix(slot, data.item.name)
                            update.icon = data.item.icon
                        end
                        if data.spell then
                            -- Use the name and icon of the spell
                            update.name = AddEnchantPrefix(slot, data.spell.name)
                            update.icon = data.spell.icon
                        end
                        ConsumableTrackerAddon:updateState(data.row, update)
                    end
                end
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

            -- Skip rows with active buffs/enchants
            if not rowsWithActiveBuffs[row] then
                local icon, name, textColor, hasUseableSpell = determineIconForNonActiveSpell(ConsumableTrackerAddon.addonState
                    .resolvedConfiguration[row])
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
end

---@param resolvedBuff ResolvedBuff
---@param auraData AuraData
local function setBuffTimer(resolvedBuff, auraData)
    ---@type StateUpdate
    local state = {
        textColor = { r = 1, g = 1, b = 1 },
        desaturateIcon = false
    }

    if not resolvedBuff.item then
        state.name = auraData.name
        state.icon = auraData.icon
    elseif not resolvedBuff.isMultiItem then
        state.name = resolvedBuff.item.name
        state.icon = resolvedBuff.item.icon
    else
        local icon, name = determineIconForNonActiveSpell(ConsumableTrackerAddon.addonState.resolvedConfiguration
            [resolvedBuff.row])
        state.name = name
        state.icon = icon
    end

    if auraData.duration == 0 then
        state.fullBar = true
    else
        state.duration = {
            duration = auraData.duration,
            expirationTime = auraData.expirationTime,
        }
        -- make sure to reset charges to 0 for buffs.
        state.charges = {
            maximum = 0,
            remaining = 0
        }
    end
    local potion = ConsumableTrackerAddon.protectionPots[resolvedBuff.spell.spellID]
    if potion then
        -- If we just applied this, reset the counter.
        -- We don't do this in combat log because it loses the state when you log back in
        -- as it will broadcast SPELL_AURA_APPLIED on login, resettting it.
        -- Due to inaccuricies in the GetTime() call, we add 5ms. In theory, this leaves a 5ms
        -- window where you can get hit after applying a potion which will then be reset to 0.
        -- But we will live with that given that it's already not 100% accurate.
        local absorbed = 0
        if not ConsumableTrackerAddonProtections[resolvedBuff.spell.spellID]
                or (auraData.expirationTime + 0.005) - GetTime() >= auraData.duration then
            ConsumableTrackerAddonProtections[resolvedBuff.spell.spellID] = 0
        else
            -- Else we read the current value.
            absorbed = ConsumableTrackerAddonProtections[resolvedBuff.spell.spellID]
        end
        state.protection = {
            min = potion.min_value,
            max = potion.max_value,
            average = ConsumableTrackerAddon:getAverageForProtection(potion),
            absorbed = absorbed
        }
    else
        -- if no potion mapped to this spell, remove any protection logic for this row.
        state.protection = {
            min = 0,
            max = 0,
            average = 0,
            absorbed = 0
        }
    end

    ConsumableTrackerAddon:updateState(resolvedBuff.row, state)
end

---@param auraIds integer[]
local function updateBuffsFromAuras(auraIds)
    for _, auraId in pairs(auraIds) do
        -- check if the buff is one we're tracking
        if ConsumableTrackerAddon.addonState.auraInstances[auraId] then
            local auraData = C_UnitAuras.GetAuraDataByAuraInstanceID("player", auraId)

            if auraData then
                setBuffTimer(ConsumableTrackerAddon.addonState.spellIdToResolvedBuff[auraData.spellId], auraData)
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
        local spellId = ConsumableTrackerAddon.addonState.auraInstances[auraId]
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
                    setBuffTimer(otherBuff, replacingAura)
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
    -- reset aura mappings
    ConsumableTrackerAddon.addonState.auraInstances = {}

    ---@type table<integer, boolean>
    local rowsToNotReset = {}

    for i = 1, 40 do
        local auraData = C_UnitAuras.GetBuffDataByIndex("player", i)
        if not auraData then
            break
        end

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

local function checkItemCooldowns()
    for _, bar in pairs(ConsumableTrackerAddon.addonState.bars) do
        for _, btn in pairs(bar.itemContainer.buttons) do
            if btn.cooldown then
                local item = btn:GetAttribute("item")
                if item then
                    ---@type number
                    local itemAsNumber = tonumber(item)
                    local start, duration, enable, modrate = C_Container.GetItemCooldown(itemAsNumber)
                    if enable and duration > 0 then
                        btn.cooldown:SetCooldown(start, duration, modrate)
                    else
                        btn.cooldown:Clear()
                    end
                else
                    local spell = btn:GetAttribute("spell")
                    if spell then
                        local start, duration, enable, modrate = GetSpellCooldown(spell)
                        if enable and duration > 0 then
                            btn.cooldown:SetCooldown(start, duration, modrate)
                        else
                            btn.cooldown:Clear()
                        end
                    end
                end
            end
        end
    end
end

---@type FunctionContainer?
local enchantPoller = nil
local function pollEnchants()
    if enchantPoller then
        enchantPoller:Cancel()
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

---Assumes the input has been validated.
---Pass nil to reload the current config.
---@param configuration ResolvedRow[]?
function ConsumableTrackerAddon:LoadConfiguration(configuration)
    if not configuration and #ConsumableTrackerAddon.addonState.resolvedConfiguration == 0 then
        return
    end

    local existingConfig = ConsumableTrackerAddon.addonState.resolvedConfiguration
    ConsumableTrackerAddon:resetState() -- resets state, so we retain existing config above first, if we want to reuse it.
    local state = ConsumableTrackerAddon.addonState

    state.resolvedConfiguration = configuration or existingConfig
    for row, rowData in ipairs(state.resolvedConfiguration) do
        local bar = createBar(row, rowData, #state.resolvedConfiguration, ConsumableTrackerConfiguration.rightAlign)
        state.bars[row] = bar
        for _, v in ipairs(rowData.buffs) do
            if rowData.enchantSlot then
                state.enchantIdIdToResolvedBuff[rowData.enchantSlot][v.enchant.id] = v
            elseif v.spell then
                state.spellIdToResolvedBuff[v.spell.spellID] = v
            end
        end
    end

    -- set all the frame references so each bar knows how to access others.
    -- This is used to hide item containers of other rows when hovering a row.
    for _, parentBar in pairs(state.bars) do
        for _, barToMap in pairs(state.bars) do
            ---@diagnostic disable-next-line: undefined-field
            parentBar.hoverFrame:SetFrameRef("row_" .. barToMap.index, barToMap.itemContainer)
        end
    end

    -- make sure we never try anything before successful load.
    state.didLoad = true

    countItems() -- also checks enchants
    checkBuffs()
    checkItemCooldowns()

    -- Sets the height of the parent frame to match the number of rows loaded, as well as shows/hides rows
    -- Do this after count/check as we'll know which rows to hide.
    setBuffContainerSize()
end

---@param ignoreItemError boolean
local function init(ignoreItemError)
    local loadResult, configuration, errorDescription = ConsumableTrackerAddon:ValidateConfiguration(ignoreItemError,
        ConsumableTrackerConfiguration.trackedBuffs)

    if InCombatLockdown() then
        ConsumableTrackerAddon.addonState.initAfterCombatEnds = true
        return
    end

    -- if we did retry and still got item or spell problems, print them.
    if loadResult ~= 0 then
        -- Because item lookups need to go to the server, we have to "try" them all once
        -- and only if they continue to fail do we consider it an error.
        if ignoreItemError and loadResult == 1 then
            if ConsumableTrackerAddon.addonState.retryLoadTimer then
                ConsumableTrackerAddon.addonState.retryLoadTimer:Cancel()
            end
            -- Try again if first attempt fails due to item lookup errors.
            ConsumableTrackerAddon.addonState.retryLoadTimer = C_Timer.NewTimer(2, function()
                ConsumableTrackerAddon.addonState.retryLoadTimer = nil
                init(false)
            end)
            return
        end
        ConsumableTrackerAddon:Print(errorDescription)
    else
        ConsumableTrackerAddon:LoadConfiguration(configuration)
    end
    determineVisibility()
end

local function initConfig()
    --- Migration logic
    ---@type ConsumableTrackerConfiguration
    if ConsumableTrackerConfiguration then
        local loadedConfigVersion = (ConsumableTrackerConfiguration.version or 1)

        if loadedConfigVersion < 2 then
            for _, k in ipairs(ConsumableTrackerConfiguration.trackedBuffs) do
                if k.enchant == 'mainhand' then
                    k.slot = 'mainhand'
                elseif k.enchant == 'offhand' then
                    k.slot = 'offhand'
                end
                ---@diagnostic disable-next-line: inject-field
                k.enchant = nil
            end
        end

        if loadedConfigVersion < 3 then
            ConsumableTrackerConfiguration.warnInChat = true
            ConsumableTrackerConfiguration.alarmChannel = "SFX"
            ConsumableTrackerConfiguration.rowSize = 17
            ConsumableTrackerConfiguration.rightAlign = false
            ConsumableTrackerConfiguration.playWarningAudio = #ConsumableTrackerConfiguration.alarmSound > 0
        end
        if loadedConfigVersion < 5 then
            if ConsumableTrackerConfiguration.showIdOnTooltip == nil then
                ConsumableTrackerConfiguration.showIdOnTooltip = true
            end
            if not ConsumableTrackerConfiguration.initialProtectionValue then
                ConsumableTrackerConfiguration.initialProtectionValue = 'avg'
            end
            if not ConsumableTrackerConfiguration.protectionPotionMode then
                ConsumableTrackerConfiguration.protectionPotionMode = 'both'
            end
            if not ConsumableTrackerConfiguration.protectionPortionWarning then
                ConsumableTrackerConfiguration.protectionPortionWarning = 40
            end
            if not ConsumableTrackerConfiguration.itemIconSize then
                ConsumableTrackerConfiguration.itemIconSize = 30
            end
        end
        if loadedConfigVersion < 6 then
            if ConsumableTrackerConfiguration.onlyShowMissingOrWarning == nil then
                ConsumableTrackerConfiguration.onlyShowMissingOrWarning = false
            end
            if not ConsumableTrackerConfiguration.mainAnchor then
                ConsumableTrackerConfiguration.mainAnchor = "TOPLEFT"
            end
        end
        if loadedConfigVersion < 7 then
            if not ConsumableTrackerConfiguration.mainVisibility then
                ConsumableTrackerConfiguration.mainVisibility = 'always'
            end
            if not ConsumableTrackerConfiguration.minimap then
                ConsumableTrackerConfiguration.minimap = {
                    hide = false
                }
            end
        end
        if loadedConfigVersion < 8 then
            if ConsumableTrackerConfiguration.lockTracker == nil then
                ConsumableTrackerConfiguration.lockTracker = false
            end
        end
        ConsumableTrackerConfiguration.version = currentConfigVersion
    else
        ---@type ConsumableTrackerConfiguration
        local sample = {
            alarmSound = "",
            playWarningAudio = false,
            alarmChannel = "SFX",
            hideInCombat = false,
            collapsed = false,
            remainingTimeWarning = 90,
            showIdOnTooltip = true,
            rightAlign = false,
            mainAnchor = "TOPLEFT",
            rowSize = 17,
            warnInChat = true,
            protectionPotionMode = 'both',
            initialProtectionValue = 'avg',
            protectionPortionWarning = 40,
            itemIconSize = 30,
            trackedBuffs = ConsumableTrackerAddon:BuildDefaultConfig(),
            onlyShowMissingOrWarning = false,
            version = currentConfigVersion,
            mainVisibility = 'always',
            lockTracker = false,
            minimap = {
                hide = false
            }
        }

        ConsumableTrackerConfiguration = sample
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

    if ConsumableTrackerAddon.addonState.retryLoadTimer then
        ConsumableTrackerAddon.addonState.retryLoadTimer:Cancel()
        ConsumableTrackerAddon.addonState.retryLoadTimer = nil
    end

    -- Debounce loading in case we get a lot of these at the same time.
    ConsumableTrackerAddon.addonState.loadTimer = C_Timer.NewTimer(0.5, function()
        init(true)
    end)
end

function ConsumableTrackerAddon:PLAYER_REGEN_DISABLED()
    if not ConsumableTrackerAddon.addonState.didLoad then
        return
    end

    pollEnchants()

    if not InCombatLockdown() then
        if ConsumableTrackerAddon.addonState.rowSelectionOpen then
            ConsumableTrackerAddon.addonState.rowSelectionOpen = false
            setBuffContainerSize()
        end
        if ConsumableTrackerConfiguration.hideInCombat then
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
                init(true)
            end
        end)
        return
    elseif not InCombatLockdown() then
        determineVisibility() -- always call this because of "hide in combat" feature.
        if ConsumableTrackerAddon.addonState.requiresFrameUpdates then
            setBuffContainerSize()
        end
    end

    stopEnchantPoller()
end

function ConsumableTrackerAddon:BAG_UPDATE_DELAYED()
    -- Fires for any change in inventory items, so we use this to update item counts.
    -- Supposedly, this is a debounced event for changes to inventory.

    if not ConsumableTrackerAddon.addonState.didLoad then
        return
    end

    if ConsumableTrackerAddon.addonState.countDebounce then
        ConsumableTrackerAddon.addonState.countDebounce:Cancel()
    end

    -- Bag updates fire very frequently, so we debounce this for a second.
    ConsumableTrackerAddon.addonState.countDebounce = C_Timer.NewTimer(1, function()
        if ConsumableTrackerAddon.addonState.didLoad then
            countItems()
            attemptToUpdateVisibleRows()
        end
        ConsumableTrackerAddon.addonState.countDebounce = nil
    end)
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
    else
        ConsumableTrackerAddon.addonState.requiresVisibilityUpdate = true
    end
end

function ConsumableTrackerAddon:BAG_UPDATE_COOLDOWN()
    if not ConsumableTrackerAddon.addonState.didLoad then
        return
    end

    checkItemCooldowns()
end

---@param target UnitToken
---@param data UnitAuraUpdateInfo
function ConsumableTrackerAddon:UNIT_AURA(_, target, data)
    if not ConsumableTrackerAddon.addonState.didLoad or target ~= "player" then
        return
    end
    -- Whenever an aura affects the player, we obviously update buffs.
    -- Enchants don't trigger this event.

    if data.isFullUpdate then
        checkBuffs()
    else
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

function ConsumableTrackerAddon:OnInitialize()
    -- Global state of damage absorbed by potion since it was applied. Stored as a per-character SavedVariable to retain value between reloads.
    ---@type table<integer,integer>
    if not ConsumableTrackerAddonProtections then
        ConsumableTrackerAddonProtections = {}
    end

    ConsumableTrackerAddon:resetState()
    -- This loads the config object, it does not create frames, so safe to do in combat and *must* be the first thing we do.
    initConfig()

    local AC = LibStub("AceConfig-3.0")
    local ACD = LibStub("AceConfigDialog-3.0")
    local LDB = LibStub("LibDataBroker-1.1")
    local LDBIcon = LibStub("LibDBIcon-1.0")

    -- Create data object
    local minimapButton = LDB:NewDataObject("ConsumableTracker", {
        type = "launcher",
        icon = "Interface\\Icons\\Ability_paladin_beaconoflight",
        OnClick = function(_, button)
            if button == "RightButton" then
                ConsumableTrackerAddon:OpenBlizzardSettings()
            else
                ConsumableTrackerAddon:OpenSettings()
            end
        end,
        OnTooltipShow = function(tooltip)
            tooltip:AddLine(string.format("%s %s", addonName, C_AddOns.GetAddOnMetadata(addonName, "Version")))
            tooltip:AddLine("")
            tooltip:AddLine(string.format("%s | Open consumable configuration",
                utils.EncapsulateStringInColor("Left-click", { r = 0, g = 1, b = 1 })))
            tooltip:AddLine(string.format("%s | Open addon settings",
                utils.EncapsulateStringInColor("Right-click", { r = 0, g = 1, b = 1 })))
        end
    })

    LDBIcon:Register("MyAddon", minimapButton, ConsumableTrackerConfiguration.minimap)

    local folder = "Interface\\AddOns\\ConsumableTracker\\sounds\\"

    selectedUnappliedSettings = {
        hideInCombat = ConsumableTrackerConfiguration.hideInCombat,
        alarmSound = ConsumableTrackerConfiguration.alarmSound,
        alarmChannel = ConsumableTrackerConfiguration.alarmChannel,
        warnInChat = ConsumableTrackerConfiguration.warnInChat,
        remainingTimeWarning = ConsumableTrackerConfiguration.remainingTimeWarning,
        rightAlign = ConsumableTrackerConfiguration.rightAlign,
        rowSize = ConsumableTrackerConfiguration.rowSize,
        playWarningAudio = ConsumableTrackerConfiguration.playWarningAudio,
        showIdOnTooltip = ConsumableTrackerConfiguration.showIdOnTooltip,
        initialProtectionValue = ConsumableTrackerConfiguration.initialProtectionValue,
        protectionPotionMode = ConsumableTrackerConfiguration.protectionPotionMode,
        protectionPortionWarning = ConsumableTrackerConfiguration.protectionPortionWarning,
        itemIconSize = ConsumableTrackerConfiguration.itemIconSize,
        onlyShowMissingOrWarning = ConsumableTrackerConfiguration.onlyShowMissingOrWarning,
        mainAnchor = ConsumableTrackerConfiguration.mainAnchor,
        mainVisibility = ConsumableTrackerConfiguration.mainVisibility,
        lockTracker = ConsumableTrackerConfiguration.lockTracker
    }

    -- default to first sound; can take this away in later version
    if #selectedUnappliedSettings.alarmSound == 0 then
        selectedUnappliedSettings.alarmSound = folder .. "alarm_bell.ogg"
    end

    local options = {
        name = "ConsumableTracker",
        type = "group",
        childGroups = "tab",
        args = {
            general = {
                type = "group",
                name = "General Settings",
                order = 1,
                args = {
                    headerLayout = {
                        order = 0,
                        type = "header",
                        name = "Visibility & Display",
                        width = "full",
                    },
                    showInParty = {
                        order = 4,
                        type = "select",
                        style = "dropdown",
                        name = "Visibility",
                        desc =
                        "When to show the addon. If the addon is hidden, alerts will not fire either.\n\nType '/ct show' to bring the addon back without being in a group.\n\nType '/ct settings' to bring up the settings.",
                        values = {
                            ['always'] = "Always show",
                            ['raid_party'] = "Show in party or raid",
                            ['raid'] = "Show in raid",
                        },
                        get = function()
                            return selectedUnappliedSettings.mainVisibility
                        end,
                        set = function(_, value)
                            ---@cast value 'always'|'raid'|'raid_party'
                            selectedUnappliedSettings.mainVisibility = value
                        end
                    },
                    hideInCombat = {
                        order = 5,
                        type = "toggle",
                        name = "Hide in Combat",
                        desc = "Whether to hide the buff container during combat.",
                        get = function()
                            return selectedUnappliedSettings.hideInCombat
                        end,
                        set = function(_, value)
                            selectedUnappliedSettings.hideInCombat = value
                        end
                    },
                    onlyShowMissing = {
                        order = 6,
                        type = "toggle",
                        name = "Hide active buffs",
                        desc =
                        "Hides bars for buffs you already have that are above their warning threshold. Note that these bars will not show or hide during combat; the bars will update when you exit combat.",
                        get = function()
                            return selectedUnappliedSettings.onlyShowMissingOrWarning
                        end,
                        set = function(_, value)
                            selectedUnappliedSettings.onlyShowMissingOrWarning = value
                        end
                    },
                    lockTracker = {
                        order = 6.5,
                        type = "toggle",
                        name = "Lock Window",
                        desc = "Prevents the window from being moved or resized.",
                        get = function()
                            return selectedUnappliedSettings.lockTracker
                        end,
                        set = function(_, value)
                            selectedUnappliedSettings.lockTracker = value
                        end
                    },
                    keybind = {
                        order = 7,
                        type = "keybinding",
                        name = "Collapse Keybinding",
                        desc =
                        "Sets a keybind for collapsing/expanding the buff container. Note that this cannot be done in combat.",
                        get = function()
                            return getKeybind()
                        end,
                        set = function(_, key)
                            setKeybind(key)
                        end,
                    },
                    showIds = {
                        order = 8,
                        type = "toggle",
                        name = "Show IDs on Tooltip",
                        desc = "Adds item and spell IDs to the game tooltip on hover.",
                        get = function()
                            return selectedUnappliedSettings.showIdOnTooltip
                        end,
                        set = function(_, value)
                            selectedUnappliedSettings.showIdOnTooltip = value
                        end
                    },
                    sizeAnchorHeader = {
                        order = 11,
                        type = "header",
                        name = "Size & Anchors",
                        width = "full",
                    },
                    spacer1 = {
                        order = 12,
                        type = "description",
                        name = "",
                        width = "full",
                    },
                    rowSize = {
                        order = 16,
                        type = "range",
                        min = 14,
                        max = 30,
                        step = 1,
                        name = "Row Size",
                        desc = "The size of the icons and height of the buff duration bars.",
                        get = function()
                            return selectedUnappliedSettings.rowSize
                        end,
                        set = function(_, value)
                            ---@cast value integer
                            selectedUnappliedSettings.rowSize = value
                        end
                    },
                    itemIconSize = {
                        order = 20,
                        type = "range",
                        min = 14,
                        max = 40,
                        step = 1,
                        name = "Item Icon Size",
                        desc = "The size of the clickable item icons in the fold-out menu.",
                        get = function()
                            return selectedUnappliedSettings.itemIconSize
                        end,
                        set = function(_, value)
                            ---@cast value integer
                            selectedUnappliedSettings.itemIconSize = value
                        end
                    },
                    alignment = {
                        order = 21,
                        type = "select",
                        style = "dropdown",
                        name = "Icon Anchor",
                        desc =
                        "Whether to anchor icons and the foldout-menu to the left or right of the buff duration bars.",
                        values = {
                            [0] = "Left",
                            [1] = "Right",
                        },
                        get = function()
                            return selectedUnappliedSettings.rightAlign and 1 or 0
                        end,
                        set = function(_, value)
                            ---@cast value integer
                            selectedUnappliedSettings.rightAlign = value > 0 and true or false
                        end
                    },
                    mainAnchor = {
                        order = 22,
                        type = "select",
                        style = "dropdown",
                        name = "Main Anchor",
                        desc =
                        "Whether to anchor the main container frame at its top or bottom.\n\nIf anchored at the bottom, the frame will collapse downwards and grow upwards.\n\nIf anchored at the top, the frame will collapse upwards and grow downwards.",
                        values = {
                            ["TOPLEFT"] = "Top",
                            ["BOTTOMLEFT"] = "Bottom",
                        },
                        get = function()
                            return selectedUnappliedSettings.mainAnchor
                        end,
                        set = function(_, value)
                            ---@cast value 'TOPLEFT'|'BOTTOMLEFT'
                            selectedUnappliedSettings.mainAnchor = value
                        end
                    },
                    protectionPotionsHeader = {
                        order = 23,
                        type = "header",
                        name = "Protection Potions",
                        width = "full",
                    },
                    initialProtValue = {
                        order = 24,
                        type = "select",
                        style = "dropdown",
                        name = "Assumed Protection Potion Value",
                        desc =
                        "The absorb value to assume a protection potion grants, which will used to indicate the amount remaining. There is no way to determine the value; we only know the minimum and maximum.",
                        values = {
                            ["min"] = "Minimum",
                            ["avg"] = "Average",
                            ["max"] = "Maximum"
                        },
                        get = function()
                            return selectedUnappliedSettings.initialProtectionValue
                        end,
                        set = function(_, value)
                            ---@cast value 'min'|'avg'|'max'
                            selectedUnappliedSettings.initialProtectionValue = value
                        end
                    },
                    protectionMode = {
                        order = 25,
                        type = "select",
                        style = "dropdown",
                        name = "Protection Potion Display",
                        desc =
                        "Whether to display time remaining, estimated absorb remaining or a combination for protection potions. If you select automatic, the proportionally lower value between duration and remaining damage will be displayed.",
                        values = {
                            ["auto"] = "Automatic",
                            ["amount"] = "Amount",
                            ["both"] = "Both"
                        },
                        get = function()
                            return selectedUnappliedSettings.protectionPotionMode
                        end,
                        set = function(_, value)
                            ---@cast value 'auto'|'amount'|'both'
                            selectedUnappliedSettings.protectionPotionMode = value
                        end
                    }
                },
            },
            sounds = {
                type = "group",
                name = "Sounds & Warnings",
                order = 1,
                args = {
                    headerWarnings = {
                        order = 30,
                        type = "header",
                        name = "Warning Levels",
                        width = "full",
                    },
                    printToChat = {
                        order = 31,
                        type = "toggle",
                        name = "Print Warning to Chat",
                        desc =
                        "Whether to print a warning in the chat when a buff reaches the defined warning threshold.",
                        get = function()
                            return selectedUnappliedSettings.warnInChat
                        end,
                        set = function(_, value)
                            selectedUnappliedSettings.warnInChat = value
                        end
                    },
                    spacer2 = {
                        order = 32,
                        type = "description",
                        name = "",
                        width = "full",
                    },
                    protectionWarningPercent = {
                        order = 33,
                        type = "range",
                        name = "Protection Potion Warning %",
                        desc =
                        "The percentage at which to warn about expiring protection potions when displaying amount instead of duration.",
                        min = 0,
                        max = 90,
                        step = 1,
                        get = function()
                            return selectedUnappliedSettings.protectionPortionWarning
                        end,
                        set = function(_, value)
                            selectedUnappliedSettings.protectionPortionWarning = value
                        end
                    },
                    warningDuration = {
                        order = 34,
                        type = "range",
                        min = 0,
                        max = 600,
                        step = 1,
                        name = "Duration Warning Threshold",
                        desc =
                        "The threshold at which to color a row yellow and optionally emit a sound or text warning, given in remaining seconds. Set to 0 to disable. This can be overridden per buff by specifying a 'warning' property in the configuration.",
                        get = function()
                            return selectedUnappliedSettings.remainingTimeWarning
                        end,
                        set = function(_, value)
                            if ns.utils.ValidateInteger(value) then
                                selectedUnappliedSettings.remainingTimeWarning = value
                            end
                        end
                    },

                    --[[  warningColor = {
                        order = 7,
                        type = "color",
                        name = "Warning Color",
                        desc =
                        "The color to apply to the bar when it reaches the remaining duration threshold.",
                        get = function()
                            return utils.ActiveBarWarningColor.r, utils.ActiveBarWarningColor.g, utils.ActiveBarWarningColor.b, 1
                        end,
                        set = function(_, value)

                        end
                    },]]
                    headerSound = {
                        order = 130,
                        type = "header",
                        name = "Sounds",
                        width = "full",
                    },
                    playSound = {
                        order = 140,
                        type = "toggle",
                        name = "Play Warning Sound",
                        desc = "Play a sound when a buff crosses its warning threshold.",
                        get = function()
                            return selectedUnappliedSettings.playWarningAudio
                        end,
                        set = function(_, value)
                            selectedUnappliedSettings.playWarningAudio = value
                        end
                    },
                    spacer3 = {
                        order = 141,
                        type = "description",
                        name = "",
                        width = "full",
                    },
                    sound = {
                        order = 150,
                        type = "select",
                        style = "dropdown",
                        name = "Warning Sound",
                        disabled = function()
                            return not selectedUnappliedSettings.playWarningAudio
                        end,
                        values = {
                            [folder .. "alarm_bell.ogg"] = "Alarm Bell",
                            [folder .. "pop_drink.ogg"] = "Bottle-pop-drink",
                            [folder .. "doorbell.mp3"] = "Doorbell",
                            [folder .. "gravel_step.ogg"] = "Gravel step",
                            [folder .. "mogreaggro1.ogg"] = "Ogre-laugh",
                            [folder .. "pig_squeal.ogg"] = "Pig Oink",
                            [folder .. "pirate_huh.ogg"] = "Pirate huh",
                            [folder .. "sonar.ogg"] = "Sonar Ping",
                            [folder .. "leaves_step.ogg"] = "Step-on-leaves",
                            [folder .. "teleport.ogg"] = "Teleport",
                        },
                        desc = "The sound to emit whenever a buff or consumable reaches the warning level.",
                        get = function()
                            return selectedUnappliedSettings.alarmSound
                        end,
                        set = function(_, value)
                            selectedUnappliedSettings.alarmSound = value
                            if #value > 0 then
                                PlaySoundFile(value, selectedUnappliedSettings.alarmChannel)
                            end
                        end
                    },
                    channel = {
                        order = 160,
                        type = "select",
                        style = "dropdown",
                        name = "Sound Channel",
                        values = {
                            ["Master"] = "Master",
                            ["SFX"] = "Sound Effects",
                            ["Music"] = "Music",
                            ["Ambience"] = "Ambience",
                            ["Dialog"] = "Dialog",
                        },
                        disabled = function()
                            return not selectedUnappliedSettings.playWarningAudio
                        end,
                        desc = "The audio channel to use for the warning sound.",
                        get = function()
                            return selectedUnappliedSettings.alarmChannel
                        end,
                        set = function(_, value)
                            selectedUnappliedSettings.alarmChannel = value
                            if #selectedUnappliedSettings.alarmSound > 0 then
                                PlaySoundFile(selectedUnappliedSettings.alarmSound,
                                    selectedUnappliedSettings.alarmChannel)
                            end
                        end
                    },
                    soudDescription = {
                        order = 170,
                        type = "description",
                        name =
                        "The warning sound is played when a buff or consumable crosses the warning threshold. The sound is played only once per buff.",
                        width = "full",
                    },
                },
            }
        }
    }

    ConsumableTrackerAddon.frames = buildMainContainers()
    setBuffContainerSize()

    AC:RegisterOptionsTable("ConsumableTracker", options)
    ConsumableTrackerAddon.frames.optionsFrame, ConsumableTrackerAddon.frames.optionsFrameId = ACD:AddToBlizOptions("ConsumableTracker")
    ConsumableTrackerAddon.frames.optionsFrame:HookScript("OnHide", function()
        self:UpdateSettingsOnClose()
    end)

    -- Legacy anchoring logic
    if ConsumableTrackerWindowPosition.anchor then
        if ConsumableTrackerWindowPosition.anchor == "BOTTOM"
            or ConsumableTrackerWindowPosition.anchor == "BOTTOMLEFT"
            or ConsumableTrackerWindowPosition.anchor == "BOTTOMRIGHT" then
            ConsumableTrackerConfiguration.mainAnchor = "BOTTOMLEFT"
            selectedUnappliedSettings.mainAnchor = ConsumableTrackerConfiguration.mainAnchor
        end
        ConsumableTrackerWindowPosition.x = 0
        ConsumableTrackerWindowPosition.y = 0
        ConsumableTrackerWindowPosition.anchor = nil
    end
    ConsumableTrackerAddon.frames.mainConsumablesContainer:SetPoint(ConsumableTrackerConfiguration.mainAnchor, UIParent, "CENTER",
        ConsumableTrackerWindowPosition.x, ConsumableTrackerWindowPosition.y)
    ConsumableTrackerAddon.frames.mainConsumablesContainer:SetWidth(ConsumableTrackerWindowPosition.width or 190)
    determineVisibility()
end

function ConsumableTrackerAddon:OnEnable()
    self:RegisterEvent("UNIT_AURA")
    self:RegisterEvent("PLAYER_ENTERING_WORLD")
    self:RegisterEvent("BAG_UPDATE_DELAYED")
    self:RegisterEvent("BAG_UPDATE_COOLDOWN")
    self:RegisterEvent("PLAYER_REGEN_DISABLED")
    self:RegisterEvent("PLAYER_REGEN_ENABLED")
    self:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
    self:RegisterEvent("GROUP_ROSTER_UPDATE")
    self:RegisterChatCommand("consumabletracker", "SlashCommand")
    self:RegisterChatCommand("ct", "SlashCommand")
end

function ConsumableTrackerAddon:UpdateSettingsOnClose()
    ns.settingsClosedAt = GetTime()
    if not InCombatLockdown() then
        for k, v in pairs(selectedUnappliedSettings) do
            ConsumableTrackerConfiguration[k] = v
        end
        self:LoadConfiguration(nil)
        reanchorMainContainer() -- if top/bottom anchor was changed, we need to store the correct value
        determineVisibility()
    else
        -- Reset selections as they won't have been applied.
        for k, v in pairs(ConsumableTrackerConfiguration) do
            if selectedUnappliedSettings[k] then
                selectedUnappliedSettings[k] = v
            end
        end
        self:Print("Cannot update configuration in combat.")
    end
end

function ConsumableTrackerAddon:SlashCommand(msg)
    if msg == "reset" then
        if not InCombatLockdown() then
            ConsumableTrackerConfiguration.trackedBuffs = ConsumableTrackerAddon:BuildDefaultConfig()
            init(true)
            local className = UnitClass("player")
            self:Print(string.format("Configuration reset to %s default.", utils.EncapsulateStringInColor(className, { r = 1, g = 1, b = 0 })))
        else
            self:Print("Cannot reset configuration in combat.")
        end
    elseif msg == "show" then
        if not InCombatLockdown() then
            if not ConsumableTrackerAddon.frames.mainConsumablesContainer:IsShown() then
                ConsumableTrackerAddon.frames.mainConsumablesContainer:Show()
            end
        else
            self:Print("Cannot show or hide in combat.")
        end
    elseif msg == "settings" then
        ConsumableTrackerAddon:OpenBlizzardSettings()
    elseif msg == "config" then
        ConsumableTrackerAddon:OpenSettings()
    else
        self:Print("Available commands: reset, show, settings, config")
    end
end

GameTooltip:HookScript("OnTooltipSetItem", function(self)
    if not ConsumableTrackerConfiguration.showIdOnTooltip then
        return
    end
    local _, link = self:GetItem()
    if link then
        local itemID = tonumber(string.match(link, "item:(%d+)"))
        if itemID then
            self:AddLine("Item ID: " .. itemID, 0.5, 1, 0.5)
        end
    end
end)

GameTooltip:HookScript("OnTooltipSetSpell", function(self)
    if not ConsumableTrackerConfiguration.showIdOnTooltip then
        return
    end
    local _, id = self:GetSpell()
    if id then
        self:AddLine("Spell ID: " .. id, 0.5, 1, 0.5)
    end
end)
