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
    ns.ToggleOptions()
end

---@param save boolean
local function closeSettings(save)
    if not mainConfigPanel or not mainConfigPanel:IsShown() then
        return
    end

    ns.settingsClosedAt = GetTime()
    if save then
        if configurationToSave then
            ns.setTrackedBuffs(configurationToSave)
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

    rowsToLoad, configurationToSave, isWaiting = nil, nil, false
end

---@return boolean
function ConsumableTrackerAddon:IsConfigOpen()
    return mainConfigPanel ~= nil and mainConfigPanel:IsShown()
end

-- Close both config surfaces (advanced editor + the Bliz Settings panel) when combat starts.
-- Loading/switching a profile in combat rebuilds secure frames and breaks things. Both checks are
-- cheap ref lookups, so this is safe to run on every combat-enter.
function ConsumableTrackerAddon:CloseConfigForCombat()
    if self:IsConfigOpen() then
        closeSettings(false)
    end
    ns.CloseOptions()
    self:CloseRowEditDialog()
end

---@type fun(text:string)?  @cached per-open validation kickoff, lives across Show/Hide cycles
local checkConfigCallback

function ConsumableTrackerAddon:OpenSettings()
    if mainConfigPanel and mainConfigPanel:IsShown() then
        closeSettings(false)
        return
    end

    if ConsumableTrackerAddon:IsEditModeActive() then
        ConsumableTrackerAddon:ToggleEditMode()
    end

    if not mainConfigPanel then
        -- One-time build. Bliz Frames can't be freed; reuse across Open/Close cycles.
        mainConfigPanel =
            CreateFrame("Frame", "ConsumableTrackerAdvancedConfig", UIParent, "BasicFrameTemplateWithInset")
        ns.applySkin(mainConfigPanel, { "HandleFrame" })
        mainConfigPanel:SetSize(600, 620)
        mainConfigPanel:SetPoint("CENTER")
        mainConfigPanel:SetFrameStrata("DIALOG")
        mainConfigPanel:SetToplevel(true)
        mainConfigPanel:SetMovable(true)
        mainConfigPanel:EnableMouse(true)
        mainConfigPanel:RegisterForDrag("LeftButton")
        mainConfigPanel:SetClampedToScreen(true)
        mainConfigPanel:SetScript("OnDragStart", mainConfigPanel.StartMoving)
        mainConfigPanel:SetScript("OnDragStop", mainConfigPanel.StopMovingOrSizing)
        mainConfigPanel:EnableKeyboard(true)
        mainConfigPanel:SetScript("OnKeyDown", function(self, key)
            if key == "ESCAPE" then
                closeSettings(false)
                return
            end
            -- The editbox has its own focus + key handling; when it's focused the panel's
            -- OnKeyDown doesn't fire. When it's NOT focused, propagate so action bars +
            -- other game keybinds keep working while the modal is open.
            self:SetPropagateKeyboardInput(true)
        end)
        mainConfigPanel.TitleText:SetText(L.MENU_ADVANCED)
        if mainConfigPanel.CloseButton then
            mainConfigPanel.CloseButton:SetScript("OnClick", function()
                closeSettings(false)
            end)
        end

        -- Muted helper text below the title strip explaining what this modal is for. Left
        -- edge shifts in by 20px (CreateUndoEditBox's internal indent) so it lines up with
        -- the editor's text start instead of the modal's left edge.
        local helperText = mainConfigPanel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        helperText:SetPoint("TOPLEFT", mainConfigPanel, "TOPLEFT", 28, -32)
        helperText:SetPoint("RIGHT", mainConfigPanel, "RIGHT", -16, 0)
        helperText:SetJustifyH("LEFT")
        helperText:SetJustifyV("TOP")
        helperText:SetText(L.CFG_ADV_DESC)

        local topAnchor = CreateFrame("Frame", nil, mainConfigPanel)
        topAnchor:SetPoint("TOP", helperText, "BOTTOM", 0, 12)
        topAnchor:SetPoint("LEFT", mainConfigPanel, "LEFT", 0, 0)
        topAnchor:SetPoint("RIGHT", mainConfigPanel, "RIGHT", 0, 0)
        topAnchor:SetHeight(1)

        local scrollContainer = ns.CreateUndoEditBox(
            mainConfigPanel,
            topAnchor,
            mainConfigPanel,
            utils.PrettyPrintTable(ns.getTrackedBuffs() or {})
        )
        ns.applySkin(scrollContainer, { "HandleEditBox", "HandleFrame" })
        mainConfigPanel.undoEditBox = scrollContainer

        local footer = CreateFrame("Frame", nil, mainConfigPanel)
        footer:SetPoint("TOPLEFT", scrollContainer, "BOTTOMLEFT", 0, -6)
        footer:SetPoint("RIGHT", scrollContainer, "RIGHT", 0, 0)
        footer:SetPoint("BOTTOM", mainConfigPanel, "BOTTOM", 0, 14)

        local saveBtn = CreateFrame("Button", nil, footer, "UIPanelButtonTemplate")
        saveBtn:SetSize(80, 22)
        saveBtn:SetText(L.BTN_SAVE)
        saveBtn:SetPoint("BOTTOMRIGHT", footer, "BOTTOMRIGHT", 0, 0)
        saveBtn:SetEnabled(false)
        saveBtn:SetScript("OnClick", function()
            closeSettings(true)
        end)
        ns.applySkin(saveBtn, { "HandleButton" })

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

        checkConfigCallback = function(text)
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
    end

    -- Per-open: reset editbox content to the latest tracked buffs, clear undo history, kick
    -- off validation, and show the panel.
    isWaiting = false
    configurationToSave, rowsToLoad = nil, nil
    if mainConfigPanel.resultText then
        mainConfigPanel.resultText:SetText("")
    end
    if mainConfigPanel.saveButton then
        mainConfigPanel.saveButton:SetEnabled(false)
    end
    local newText = utils.PrettyPrintTable(ns.getTrackedBuffs() or {})
    mainConfigPanel.undoEditBox.ResetForReuse(newText)
    if checkConfigCallback then
        checkConfigCallback(newText)
    end
    mainConfigPanel:Show()
end
