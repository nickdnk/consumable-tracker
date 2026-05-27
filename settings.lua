---@type string
local addonName, ns = ...
local L = ns.L

---@type ConsumableTrackerUtils
local utils = ns.utils

---@class MainConfigPanel : Frame
---@field undoEditBox UndoEditBox
---@field saveButton Button
---@field resultText FontString

---@type MainConfigPanel?
local mainConfigPanel

--- @type BuffConfig[]?,ResolvedRow[]?, FunctionContainer?, FunctionContainer?, boolean
local configurationToSave, rowsToLoad, retryTimer, debounceTimer, isWaiting = nil, nil, nil, nil, false

local function shouldEnableSaveButton()
    if mainConfigPanel and mainConfigPanel.saveButton then
        mainConfigPanel.saveButton:SetEnabled(configurationToSave ~= nil)
    end
end

---@param inputObject BuffConfig[]
---@param ignoreItemError boolean
local function checkConfiguration(inputObject, ignoreItemError)
    local result, rows, configErrorDescription = ns.Validator.Validate(ignoreItemError, inputObject)
    ---@cast mainConfigPanel MainConfigPanel -- non-nil this
    local fontString = mainConfigPanel.resultText
    if result ~= 0 then
        configurationToSave = nil
        rowsToLoad = nil
        if result == 1 and ignoreItemError then
            fontString:SetTextColor(
                utils.ActiveBarWarningColor.r,
                utils.ActiveBarWarningColor.g,
                utils.ActiveBarWarningColor.b
            )
            fontString:SetText(L.CFG_VALIDATING)
            if retryTimer then
                retryTimer:Cancel()
            end
            retryTimer = C_Timer.NewTimer(2, function()
                retryTimer = nil
                checkConfiguration(inputObject, false)
            end)
        else
            fontString:SetTextColor(1, 0, 0)
            fontString:SetText(configErrorDescription or L.CFG_UNKNOWN_ERR)
        end
    else
        fontString:SetTextColor(0, 1, 0)
        fontString:SetText(string.format(#inputObject == 1 and L.CFG_VALID_ONE or L.CFG_VALID_MANY, #inputObject))
        configurationToSave = inputObject
        rowsToLoad = rows
    end
    shouldEnableSaveButton()
end

function ConsumableTrackerAddon:OpenBlizzardSettings()
    local acd = LibStub("AceConfigDialog-3.0")
    -- Only hook the OnHide functon once, as the frame remains.
    local widget = acd.OpenFrames["ConsumableTracker"]
    if widget and widget.frame and widget.frame:IsShown() then
        widget.frame:Hide()
        return
    end
    acd:Open("ConsumableTracker")
    widget = acd.OpenFrames["ConsumableTracker"]
    if widget and widget.frame then
        if not widget._wasHooked then
            widget._wasHooked = true
            widget.frame:HookScript("OnHide", function()
                ConsumableTrackerAddon:UpdateSettingsOnClose()
            end)
        end
    end
end

-- Open the settings dialog straight to the AceDB profiles tab (header dropdown "Manage profiles").
function ConsumableTrackerAddon:OpenProfilesSettings()
    local acd = LibStub("AceConfigDialog-3.0")
    local widget = acd.OpenFrames["ConsumableTracker"]
    if not (widget and widget.frame and widget.frame:IsShown()) then
        ConsumableTrackerAddon:OpenBlizzardSettings()
    end
    acd:SelectGroup("ConsumableTracker", "profiles")
end

---@param save boolean
local function closeSettings(save)
    if not mainConfigPanel then
        return
    end

    ns.settingsClosedAt = GetTime()
    if save then
        if InCombatLockdown() then
            mainConfigPanel.resultText:SetText(L.CFG_SAVE_COMBAT)
            mainConfigPanel.resultText:SetTextColor(
                utils.ActiveBarWarningColor.r,
                utils.ActiveBarWarningColor.g,
                utils.ActiveBarWarningColor.b
            )
            return
        end
        if configurationToSave then
            ConsumableTrackerAddon.db.profile.trackedBuffs = configurationToSave
        end
        ConsumableTrackerAddon:LoadConfiguration(rowsToLoad)
    end

    if retryTimer then
        retryTimer:Cancel()
        retryTimer = nil
    end
    if debounceTimer then
        debounceTimer:Cancel()
        debounceTimer = nil
    end

    mainConfigPanel.undoEditBox:KillTimer()
    mainConfigPanel:Hide()

    for _, child in pairs({ mainConfigPanel:GetChildren() }) do
        child:Hide()
        child:SetParent(nil)
    end

    mainConfigPanel, rowsToLoad, configurationToSave, isWaiting = nil, nil, nil, false
end

---@return boolean
function ConsumableTrackerAddon:IsConfigOpen()
    return mainConfigPanel ~= nil
end

-- Close both config surfaces (advanced panel + the AceConfigDialog with the profiles tab) when
-- combat starts. Loading/switching a profile in combat rebuilds secure frames and breaks things.
-- Runs on every combat-enter, so both checks are cheap ref lookups: no work unless something is open.
function ConsumableTrackerAddon:CloseConfigForCombat()
    if self:IsConfigOpen() then
        closeSettings(false)
    end
    local acd = LibStub("AceConfigDialog-3.0")
    if acd.OpenFrames["ConsumableTracker"] then
        acd:Close("ConsumableTracker")
    end
end

function ConsumableTrackerAddon:OpenSettings()
    if mainConfigPanel then
        closeSettings(false)
        return
    end

    if ConsumableTrackerAddon:IsNewProfileDialogOpen() then
        ConsumableTrackerAddon:Print(L.ERR_PROFILE_DIALOG_OPEN)
        return
    end

    if ConsumableTrackerAddon:IsEditModeActive() then
        ConsumableTrackerAddon:ToggleEditMode()
    end

    mainConfigPanel = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    mainConfigPanel:EnableMouse(true)
    mainConfigPanel:SetMovable(true)
    mainConfigPanel:RegisterForDrag("LeftButton")
    mainConfigPanel:SetClampedToScreen(true)
    mainConfigPanel:SetScript("OnDragStart", function(s)
        s:StartMoving()
    end)
    mainConfigPanel:SetScript("OnDragStop", function(s)
        s:StopMovingOrSizing()
    end)
    mainConfigPanel:SetClipsChildren(true)
    mainConfigPanel:SetSize(600, 620)
    mainConfigPanel:SetPoint("CENTER")
    mainConfigPanel:SetFrameStrata("DIALOG")
    mainConfigPanel:SetToplevel(true)
    mainConfigPanel:SetScript("OnKeyDown", function(s, key)
        if key == "ESCAPE" then
            closeSettings(false)
            if not InCombatLockdown() then
                s:SetPropagateKeyboardInput(false)
            end
        else
            -- or you can't move when options is open!
            if not InCombatLockdown() then
                s:SetPropagateKeyboardInput(true)
            end
        end
    end)

    mainConfigPanel:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        tile = false,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    mainConfigPanel:SetBackdropColor(0, 0, 0, 0.9) -- r, g, b, alpha
    mainConfigPanel:SetBackdropBorderColor(0, 0, 0, 1)

    -- Header container
    local headerBG = CreateFrame("Frame", nil, mainConfigPanel, "BackdropTemplate")
    headerBG:SetPoint("TOPLEFT", 0, -3)
    headerBG:SetPoint("RIGHT", 0, 0)
    headerBG:SetFrameLevel(50)
    headerBG:SetHeight(32)

    local closeBtn = CreateFrame("Button", nil, mainConfigPanel, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", headerBG, "TOPRIGHT", -2, 1)
    closeBtn:SetFrameLevel(51)
    closeBtn:SetScript("OnClick", function()
        closeSettings(false)
    end)

    local header = headerBG:CreateFontString(nil, "OVERLAY")
    header:SetFont(utils.NotoSans, 12)
    header:SetPoint("TOPLEFT", 10, -5)
    header:SetText("ConsumableTracker")

    local versionString = headerBG:CreateFontString(nil, "OVERLAY")
    versionString:SetFont(utils.NotoSans, 8)
    versionString:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 1, -1)
    versionString:SetText(
        string.format("%s by %s", C_AddOns.GetAddOnMetadata(addonName, "Version"), "Nyxito, Nek'Rosh")
    )
    versionString:SetTextColor(0.7, 0.7, 0.7)

    local divider = headerBG:CreateTexture(nil, "OVERLAY")
    divider:SetTexture("Interface\\Buttons\\WHITE8x8")
    divider:SetPoint("BOTTOMLEFT", headerBG, "BOTTOMLEFT", 2, 0)
    divider:SetPoint("BOTTOMRIGHT", headerBG, "BOTTOMRIGHT", -2, 0)
    divider:SetHeight(2)
    divider:SetVertexColor(0.2, 0.2, 0.2, 0.5)

    local scrollContainer = ns.CreateUndoEditBox(
        mainConfigPanel,
        divider,
        mainConfigPanel,
        utils.PrettyPrintTable(ConsumableTrackerAddon.db.profile.trackedBuffs or {})
    )

    local configurationLabel = mainConfigPanel:CreateFontString(nil, "OVERLAY")
    configurationLabel:SetFont(utils.NotoSans, 10)
    configurationLabel:SetPoint("BOTTOMLEFT", scrollContainer, "TOPLEFT", 1, 1)
    configurationLabel:SetText(L.CONFIG_TITLE)
    configurationLabel:SetTextColor(0.7, 0.7, 0.7)

    mainConfigPanel.undoEditBox = scrollContainer

    local footer = CreateFrame("Frame", nil, mainConfigPanel)
    footer:SetPoint("TOPLEFT", scrollContainer, "BOTTOMLEFT", 0, -3)
    footer:SetPoint("RIGHT", scrollContainer, "RIGHT", 0, 0)
    footer:SetPoint("BOTTOM", mainConfigPanel, "BOTTOM", 0, 0)

    local saveBtn = CreateFrame("Button", nil, footer, "UIPanelButtonTemplate")
    saveBtn:SetSize(50, 26)
    saveBtn:SetText(L.BTN_SAVE)
    saveBtn:SetPoint("BOTTOMRIGHT", footer, "BOTTOMRIGHT", -0, 20)
    saveBtn:SetEnabled(false)
    saveBtn:SetScript("OnClick", function()
        closeSettings(true)
    end)

    local resultText = footer:CreateFontString(nil, "OVERLAY")
    resultText:SetFont(utils.NotoSans, 9, "")
    resultText:SetPoint("TOPLEFT", footer, "TOPLEFT", 3, 0)
    resultText:SetPoint("BOTTOMRIGHT", saveBtn, "BOTTOMLEFT", -10)
    resultText:SetText("")
    resultText:SetJustifyH("LEFT")
    resultText:SetJustifyV("TOP")
    resultText:SetMaxLines(3)

    mainConfigPanel.saveButton = saveBtn
    mainConfigPanel.resultText = resultText

    --- @param text string
    local function checkConfigCallback(text)
        isWaiting = false
        local loadedObject, error = utils.ParseLuaInput(text)
        if error or not loadedObject then
            resultText:SetText(error or L.CFG_PARSE_ERR)
            resultText:SetTextColor(1, 0, 0)
        else
            checkConfiguration(loadedObject, true)
        end
    end

    scrollContainer.SetTextChangedHandler(function(text)
        if not isWaiting then
            isWaiting = true
            resultText:SetText(L.CFG_WAITING)
            resultText:SetTextColor(0.7, 0.7, 0.7)
            saveBtn:SetEnabled(false)
        end

        if debounceTimer then
            debounceTimer:Cancel()
        end

        debounceTimer = C_Timer.NewTimer(1.5, function()
            checkConfigCallback(text)
        end)
    end)

    mainConfigPanel:SetScript("OnMouseDown", function()
        scrollContainer.editBox:ClearFocus()
    end)

    checkConfigCallback(scrollContainer.editBox:GetText())

    --[[if ElvUI then
    local E = unpack(ElvUI)
    local S = E:GetModule("Skins")
    S:HandleFrame(mainConfigPanel)
    --S:HandleButton(saveBtn)
   -- S:HandleButton(closeBtn)
   -- S:HandleButton(settingsBtn)
  end]]
end
