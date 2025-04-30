---@type MainConfigPanel?
local mainConfigPanel

---@type string
local addonName, ns = ...

---@type ConsumableTrackerUtils
local utils = ns.utils

---@class MainConfigPanel : Frame
---@field undoEditBox UndoEditBox
---@field saveButton Button
---@field resultText FontString

--- @type  BuffConfig[]?,ResolvedRow[]?, FunctionContainer?, FunctionContainer?, boolean, integer?, string?, boolean
local configurationToSave, rowsToLoad, retryTimer, debounceTimer, isWaiting, warningDuration, soundToSave, saveHideInCombat =
    nil, nil, nil, nil, false, nil,
    nil, false

local function shouldEnableSaveButton()
  if mainConfigPanel and mainConfigPanel.saveButton then
    mainConfigPanel.saveButton:SetEnabled(configurationToSave ~= nil)
  end
end

---@param inputObject BuffConfig[]
---@param ignoreItemError boolean
local function checkConfiguration(inputObject, ignoreItemError)
  local result, rows, configErrorDescription = ValidateConfiguration(ignoreItemError, inputObject)
  ---@cast mainConfigPanel MainConfigPanel -- non-nil this
  local fontString = mainConfigPanel.resultText
  if result ~= 0 then
    configurationToSave = nil
    rowsToLoad = nil
    if result == 1 and ignoreItemError then
      fontString:SetTextColor(utils.ActiveBarWarningColor.r, utils.ActiveBarWarningColor.g, utils.ActiveBarWarningColor.b)
      fontString:SetText("Validating items...")
      if retryTimer then
        retryTimer:Cancel()
      end
      retryTimer = C_Timer.NewTimer(2, function()
        retryTimer = nil
        checkConfiguration(inputObject, false)
      end)
    else
      fontString:SetTextColor(1, 0, 0)
      fontString:SetText(configErrorDescription)
    end
  else
    fontString:SetTextColor(0, 1, 0)
    fontString:SetText("Configuration is valid. Tracking " ..
      #inputObject .. " buff" .. (#inputObject > 1 and "s" or "") .. ".")
    configurationToSave = inputObject
    rowsToLoad = rows
  end
  shouldEnableSaveButton()
end

---@param save boolean
local function closeSettings(save)
  if not mainConfigPanel then
    return
  end

  local function tearDown()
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

  if InCombatLockdown() then
    if save then
      mainConfigPanel.resultText:SetText("Configuration cannot be saved in combat.")
      mainConfigPanel.resultText:SetTextColor(utils.ActiveBarWarningColor.r, utils.ActiveBarWarningColor.g,
        utils.ActiveBarWarningColor.b)
      return
    else
      -- if exiting in combat, don't modify/reload anything, just close.
      tearDown()
      return
    end
  end

  if warningDuration then
    ConsumableTrackerConfiguration.remainingTimeWarning = warningDuration
  end
  ConsumableTrackerConfiguration.hideInCombat = saveHideInCombat
  ConsumableTrackerConfiguration.alarmSound = soundToSave

  if save then
    if configurationToSave then
      ConsumableTrackerConfiguration.trackedBuffs = configurationToSave
    end
    LoadConfiguration(rowsToLoad)
  else
    LoadConfiguration(nil) -- reloads current config (but now taking into account alarmSound, hideInCombat and remainingTimeWarning)
  end

  tearDown()
end

---@return Frame
local function createSoundDropDown()
  local folder = "Interface\\AddOns\\ConsumableTracker\\sounds\\"
  local sounds = {
    { name = "No Sound",         file = "" },
    { name = "Alarm Bell",       file = folder .. "alarm_bell.ogg" },
    { name = "Bottle-pop-drink", file = folder .. "pop_drink.ogg" },
    { name = "Doorbell",         file = folder .. "doorbell.mp3" },
    { name = "Gravel step",      file = folder .. "gravel_step.ogg" },
    { name = "Ogre-laugh",       file = folder .. "mogreaggro1.ogg" },
    { name = "Pig Oink",         file = folder .. "pig_squeal.ogg" },
    { name = "Pirate huh",       file = folder .. "pirate_huh.ogg" },
    { name = "Sonar Ping",       file = folder .. "sonar.ogg" },
    { name = "Step-on-leaves",   file = folder .. "leaves_step.ogg" },
    { name = "Teleport",         file = folder .. "teleport.ogg" },
  }

  local dropdown = CreateFrame("Frame", nil, mainConfigPanel, "UIDropDownMenuTemplate")
  UIDropDownMenu_Initialize(dropdown, function(_, level)
    for _, sound in ipairs(sounds) do
      local info = UIDropDownMenu_CreateInfo()
      info.text = sound.name
      info.value = sound.file
      info.func = function(self)
        soundToSave = self.value
        UIDropDownMenu_SetSelectedValue(dropdown, self.value)
        if #self.value > 0 then
          PlaySoundFile(self.value, "SFX")
        end
      end
      UIDropDownMenu_AddButton(info, level)
    end
  end)
  UIDropDownMenu_SetWidth(dropdown, 150)
  UIDropDownMenu_SetText(dropdown, "Select Sound")
  UIDropDownMenu_SetSelectedValue(dropdown, ConsumableTrackerConfiguration.alarmSound)

  return dropdown
end

---@class ConsumableSettingOptionsContainer : Frame
---@field explanationLabel FontString

---@param headerText string
---@param subtext string
---@param parent any
---@param anchorTo any
---@return ConsumableSettingOptionsContainer
local function createHeaderAndSubheaderOptions(headerText, subtext, parent, anchorTo)
  local container = CreateFrame("Frame", nil, parent)
  container:SetPoint("TOPLEFT", anchorTo, "BOTTOMLEFT", 0, -2)
  container:SetSize(380, 50)

  local label = container:CreateFontString(nil, "OVERLAY")
  label:SetFont(utils.NotoSans, 10)
  label:SetPoint("TOPLEFT", 24, -14)
  label:SetText(headerText)

  container.explanationLabel = container:CreateFontString(nil, "OVERLAY")
  container.explanationLabel:SetFont(utils.NotoSans, 7)
  container.explanationLabel:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -4)
  container.explanationLabel:SetText(subtext)
  container.explanationLabel:SetJustifyH("LEFT")
  container.explanationLabel:SetJustifyV("TOP")
  container.explanationLabel:SetHeight(14)
  container.explanationLabel:SetTextColor(0.8, 0.8, 0.8)
  container.explanationLabel:SetMaxLines(2)

  return container
end

---@class ConsumableSettingInputFrame : ConsumableSettingOptionsContainer
---@field inputField EditBox

---@param headerText string
---@param subtext string
---@param parent Frame
---@param anchorTo any
---@return ConsumableSettingInputFrame
local function createInputFieldContainer(headerText, subtext, parent, anchorTo)
  ---@type ConsumableSettingInputFrame
  local container = createHeaderAndSubheaderOptions(headerText, subtext, parent, anchorTo)

  container.inputField = CreateFrame("EditBox", nil, container, "InputBoxTemplate")
  container.inputField:SetTextInsets(0, 6, 0, 0)
  container.inputField:SetSize(100, 20)
  container.inputField:SetAutoFocus(false)
  container.inputField:SetPoint("BOTTOMRIGHT", -10, 10)
  container.inputField:SetScript("OnEscapePressed", container.inputField.ClearFocus)
  container.inputField:SetJustifyH("RIGHT")

  return container
end

---@class ConsumableSettingToggleFrame : ConsumableSettingOptionsContainer
---@field checkbox CheckButton

---@param headerText string
---@param subtext string
---@param parent Frame
---@param anchorTo any
---@return ConsumableSettingToggleFrame
local function createToggleSettingsContainer(headerText, subtext, parent, anchorTo)
  ---@type ConsumableSettingToggleFrame
  local container = createHeaderAndSubheaderOptions(headerText, subtext, parent, anchorTo)

  container.checkbox = CreateFrame("CheckButton", nil, container, "InterfaceOptionsCheckButtonTemplate")
  container.checkbox:SetSize(25, 25)
  container.checkbox:SetPoint("BOTTOMRIGHT", -7, 5)

  return container
end

function OpenSettings()
  if mainConfigPanel then
    closeSettings(false)
    return
  end

  mainConfigPanel = CreateFrame("Frame", "mainConfigPanel", UIParent, "BackdropTemplate")
  mainConfigPanel:EnableMouse(true)
  mainConfigPanel:SetMovable(true)
  mainConfigPanel:RegisterForDrag("LeftButton")
  mainConfigPanel:SetClampedToScreen(true)
  mainConfigPanel:SetScript("OnDragStart", function(self) self:StartMoving() end)
  mainConfigPanel:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  mainConfigPanel:SetClipsChildren(true)
  mainConfigPanel:SetSize(600, 620)
  mainConfigPanel:SetPoint("CENTER")
  mainConfigPanel:SetFrameStrata("DIALOG")
  mainConfigPanel:SetScript("OnKeyDown", function(self, key)
    if key == "ESCAPE" then
      closeSettings(false)
      self:SetPropagateKeyboardInput(false)
    else
      -- or you can't move when options is open!
      self:SetPropagateKeyboardInput(true)
    end
  end)

  mainConfigPanel:SetBackdrop({
    bgFile = "Interface\\FrameGeneral\\UI-Background-Marble",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true,
    tileSize = 100,
    edgeSize = 10,
    insets = { left = 2, right = 2, top = 2, bottom = 2 }
  })

  -- Header container
  local headerBG = CreateFrame("Frame", nil, mainConfigPanel, "BackdropTemplate")
  headerBG:SetPoint("TOPLEFT", 3, -3)
  headerBG:SetPoint("RIGHT", -3, 0)
  headerBG:SetHeight(32)
  headerBG:SetBackdrop({
    bgFile = "Interface\\FrameGeneral\\UI-Background-Marble",
    tile = true,
    tileSize = 100,
  })

  local closeBtn = CreateFrame("Button", nil, mainConfigPanel, "UIPanelCloseButton")
  closeBtn:SetPoint("TOPRIGHT", headerBG, "TOPRIGHT", 3, 3)
  closeBtn:SetScript("OnClick", function()
    closeSettings(false)
  end)

  local header = headerBG:CreateFontString(nil, "OVERLAY")
  header:SetFont(utils.NotoSans, 12)
  header:SetPoint("TOPLEFT", 7, -5)
  header:SetText("ConsumableTracker Options")

  local versionString = headerBG:CreateFontString(nil, "OVERLAY")
  versionString:SetFont(utils.NotoSans, 8)
  versionString:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 1, -2)
  versionString:SetText(C_AddOns.GetAddOnMetadata(addonName, "Version"))
  versionString:SetTextColor(0.7, 0.7, 0.7)

  local divider = headerBG:CreateTexture(nil, "OVERLAY")
  divider:SetTexture("Interface\\Buttons\\WHITE8x8")
  divider:SetPoint("BOTTOMLEFT", headerBG, "BOTTOMLEFT", 0, 0)
  divider:SetPoint("BOTTOMRIGHT", headerBG, "BOTTOMRIGHT", 0, 0)
  divider:SetHeight(2)
  divider:SetVertexColor(0.2, 0.2, 0.2, 0.5)

  local durationInput = createInputFieldContainer("Warning",
    "Number of seconds remaining at which point to color bars\nyellow and emit a warning sound. Valid input is 0-600.",
    mainConfigPanel, divider)

  durationInput.inputField:SetText(tostring(ConsumableTrackerConfiguration.remainingTimeWarning))
  durationInput.inputField:SetScript("OnTextChanged", function(self, _)
    local newValue = tonumber(self:GetText(), 10)
    if newValue and utils.ValidateInteger(newValue) and newValue >= 0 and newValue <= 600 then
      warningDuration = newValue
      durationInput.inputField:SetTextColor(1, 1, 1)
    else
      warningDuration = nil
      durationInput.inputField:SetTextColor(1, 0, 0)
    end
    shouldEnableSaveButton()
  end)

  local combatToggle = createToggleSettingsContainer("Hide in combat",
    "If enabled, the buff list will hide during combat.\nThis also disables the audio alert during combat.",
    mainConfigPanel, durationInput)
  combatToggle.checkbox:SetChecked(ConsumableTrackerConfiguration.hideInCombat or false)
  combatToggle.checkbox:SetScript("OnClick", function(self)
    saveHideInCombat = self:GetChecked()
    if not MainConsumablesContainer:IsShown() and not self:GetChecked() and not InCombatLockdown then
      MainConsumablesContainer:Show()
    end
  end)

  local dropDown = createSoundDropDown()
  dropDown:SetPoint("LEFT", durationInput, "RIGHT", 10, -7)

  local scrollContainer = CreateUndoEditBox(mainConfigPanel, combatToggle, mainConfigPanel,
    utils.PrettyPrintTable(ConsumableTrackerConfiguration.trackedBuffs or {}))

  mainConfigPanel.undoEditBox = scrollContainer

  local footer = CreateFrame("Frame", nil, mainConfigPanel)
  footer:SetPoint("TOPLEFT", scrollContainer, "BOTTOMLEFT", 0, -3)
  footer:SetPoint("RIGHT", scrollContainer, "RIGHT", 0, 0)
  footer:SetPoint("BOTTOM", mainConfigPanel, "BOTTOM", 0, 0)

  local saveBtn = CreateFrame("Button", nil, footer, "UIPanelButtonTemplate")
  saveBtn:SetSize(50, 26)
  saveBtn:SetText("Save")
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
    if error then
      resultText:SetText(error)
      resultText:SetTextColor(1, 0, 0)
    else
      checkConfiguration(loadedObject, true)
    end
  end

  scrollContainer.SetTextChangedHandler(function(text)
    if not isWaiting then
      isWaiting = true
      resultText:SetText("Waiting for config...")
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
    durationInput.inputField:ClearFocus()
  end)

  -- call this immediately on load.
  warningDuration = ConsumableTrackerConfiguration.remainingTimeWarning
  saveHideInCombat = ConsumableTrackerConfiguration.hideInCombat
  soundToSave = ConsumableTrackerConfiguration.alarmSound
  checkConfigCallback(scrollContainer.editBox:GetText())
end
