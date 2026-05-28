---@type string, table
local addonName, ns = ...
local L = ns.L
local utils = ns.utils

local LABEL_YELLOW = { r = 1, g = 0.82, b = 0 }
local CMD_GREEN = { r = 0.25, g = 1, b = 0.25 }
local MUTED_GREY = { r = 0.55, g = 0.55, b = 0.55 }

-- Native Bliz Settings panel for ConsumableTracker. Replaces the AceConfig dialog with canvas
-- categories registered via the Settings API (present on every supported client: Retail, Classic
-- Era 1.15+, WotLK Classic 3.4.3+, Cata Classic). Each panel is a Frame; widgets are real Bliz
-- templates (UICheckButtonTemplate, OptionsSliderTemplate, UIDropDownMenuTemplate) so the look
-- matches the rest of the game's UI.
--
-- Setters write ConsumableTrackerConfiguration directly and call ns.scheduleSettingsApply() — the
-- existing debounced live-apply flow rebuilds the tracker ~0.2s after the last change.

local SOUND_FOLDER = "Interface\\AddOns\\ConsumableTracker\\sounds\\"
local SOUND_VALUES = {
    { value = SOUND_FOLDER .. "alarm_bell.ogg", text = "Alarm Bell" },
    { value = SOUND_FOLDER .. "pop_drink.ogg", text = "Bottle-pop-drink" },
    { value = SOUND_FOLDER .. "doorbell.mp3", text = "Doorbell" },
    { value = SOUND_FOLDER .. "gravel_step.ogg", text = "Gravel step" },
    { value = SOUND_FOLDER .. "mogreaggro1.ogg", text = "Ogre-laugh" },
    { value = SOUND_FOLDER .. "pig_squeal.ogg", text = "Pig Oink" },
    { value = SOUND_FOLDER .. "pirate_huh.ogg", text = "Pirate huh" },
    { value = SOUND_FOLDER .. "sonar.ogg", text = "Sonar Ping" },
    { value = SOUND_FOLDER .. "leaves_step.ogg", text = "Step-on-leaves" },
    { value = SOUND_FOLDER .. "teleport.ogg", text = "Teleport" },
}

-- UIDropDownMenuTemplate looks up child frames by name (e.g. `name .. "Button"`, `name .. "Text"`).
-- Anonymous frames break UIDropDownMenu_DisableDropDown. Give each dropdown a unique global name.
local dropdownCounter = 0
local function nextDropdownName()
    dropdownCounter = dropdownCounter + 1
    return "ConsumableTrackerOptionsDropDown" .. dropdownCounter
end

local CHANNEL_VALUES = {
    { value = "Master", text = L.VAL_CHAN_MASTER },
    { value = "SFX", text = L.VAL_CHAN_SFX },
    { value = "Music", text = L.VAL_CHAN_MUSIC },
    { value = "Ambience", text = L.VAL_CHAN_AMBIENCE },
    { value = "Dialog", text = L.VAL_CHAN_DIALOG },
}

--- One options sub-panel. Bag of refresher callbacks + an anchor cursor (the last placed widget,
--- so the next factory knows where to anchor itself).
---@class CTOptionsPanel : Frame
---@field name string                @category label used by Settings.RegisterCanvas*
---@field title FontString           @top-of-panel heading FontString
---@field lastAnchor Region          @most recently placed widget; next widget anchors below it
---@field refreshers function[]      @callbacks that re-sync widget state from the live config

---@param key string
local function Get(key)
    return ConsumableTrackerConfiguration[key]
end

---@param key string
---@param value any
local function Set(key, value)
    ConsumableTrackerConfiguration[key] = value
    if ns.scheduleSettingsApply then
        ns.scheduleSettingsApply()
    end
end

-- ----- Widget factories --------------------------------------------------------------------------
-- Each factory returns the created frame and registers a `refresh()` closure on the panel so the
-- widget can re-sync from the live config (panel OnShow, or after a profile/state change).

---@param panel CTOptionsPanel
---@param title string
local function addTitle(panel, title)
    local t = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    t:SetPoint("TOPLEFT", 16, -16)
    t:SetText(title)
    panel.title = t
    panel.lastAnchor = t
end

-- Layout constants. All widgets share a left margin from the panel edge; vertical position chains
-- off the previous widget. Splitting the two anchors (TOP from lastAnchor, LEFT absolute to panel)
-- prevents indent cascades when a previous lastAnchor is itself indented (e.g. inline help text).
local PANEL_LEFT_MARGIN = 16
-- UIDropDownMenuTemplate inserts ~20px of invisible chrome on its left edge; anchor the dropdown
-- container that many pixels left of the standard margin so the *visible* box lines up with the
-- checkboxes and sliders.
local UIDROPDOWN_TEMPLATE_PADDING = 20

-- Vertical spacing (px between widgets).
local GAP_BEFORE_SECTION = 32
local GAP_BEFORE_CHECKBOX = 18
local GAP_BEFORE_SLIDER = 40
local GAP_BEFORE_DROPDOWN = 30
local HELP_GAP_DEFAULT = 6
-- Sliders need more clearance below: the value text sits to the slider's right at the same y, and
-- the slider's hit box extends below its visible bar.
local HELP_GAP_SLIDER = 16

-- Inline-help left indent relative to PANEL_LEFT_MARGIN. All controls (checkbox/slider/dropdown)
-- align help text to the control's left edge for consistency across rows.
local CHECKBOX_HELP_INDENT = 0
local SLIDER_HELP_INDENT = 0
local DROPDOWN_HELP_INDENT = 0

---@param panel CTOptionsPanel
---@param widget Region
---@param yGap number
local function anchorBelow(panel, widget, yGap)
    widget:SetPoint("TOP", panel.lastAnchor, "BOTTOM", 0, -yGap)
    widget:SetPoint("LEFT", panel, "LEFT", PANEL_LEFT_MARGIN, 0)
    panel.lastAnchor = widget
end

-- Inline help text rendered under a control instead of as a hover tooltip. Wraps to the right edge.
-- `indentX` aligns the text under the control's body (past a checkbox icon, etc.).
---@param panel CTOptionsPanel
---@param text string
---@param indentX number
---@param yGap number?
local function addInlineHelp(panel, text, indentX, yGap)
    local f = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    f:SetPoint("TOP", panel.lastAnchor, "BOTTOM", 0, -(yGap or HELP_GAP_DEFAULT))
    f:SetPoint("LEFT", panel, "LEFT", PANEL_LEFT_MARGIN + indentX, 0)
    f:SetPoint("RIGHT", panel, "RIGHT", -32, 0)
    f:SetJustifyH("LEFT")
    f:SetJustifyV("TOP")
    f:SetText(text)
    panel.lastAnchor = f
end

---@param panel CTOptionsPanel
---@param text string
local function addSectionHeader(panel, text)
    local f = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    f:SetText(text)
    f:SetTextColor(1, 0.82, 0)
    anchorBelow(panel, f, GAP_BEFORE_SECTION)
end

---@param panel CTOptionsPanel
---@param refresh function
local function addRefresher(panel, refresh)
    panel.refreshers[#panel.refreshers + 1] = refresh
end

-- Wrapped paragraph that fills the panel width minus a right margin.
---@param panel CTOptionsPanel
---@param text string
---@param fontObject string?
local function addDescription(panel, text, fontObject)
    local f = panel:CreateFontString(nil, "ARTWORK", fontObject or "GameFontHighlightSmall")
    f:SetPoint("TOP", panel.lastAnchor, "BOTTOM", 0, -10)
    f:SetPoint("LEFT", panel, "LEFT", PANEL_LEFT_MARGIN, 0)
    f:SetPoint("RIGHT", panel, "RIGHT", -32, 0)
    f:SetJustifyH("LEFT")
    f:SetJustifyV("TOP")
    f:SetText(text)
    panel.lastAnchor = f
end

---@param panel CTOptionsPanel
---@param key string
---@param label string
---@param tooltip string?
local function addCheckbox(panel, key, label, tooltip)
    local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    anchorBelow(panel, cb, GAP_BEFORE_CHECKBOX)
    local lbl = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    lbl:SetPoint("LEFT", cb, "RIGHT", 2, 1)
    lbl:SetText(label)
    cb:SetHitRectInsets(0, -math.floor(lbl:GetStringWidth() + 4), 0, 0)
    cb:SetScript("OnClick", function(self)
        Set(key, self:GetChecked() and true or false)
    end)
    addRefresher(panel, function()
        cb:SetChecked(Get(key) and true or false)
    end)
    if tooltip then
        addInlineHelp(panel, tooltip, CHECKBOX_HELP_INDENT)
    end
    return cb
end

---@param panel CTOptionsPanel
---@param key string
---@param label string
---@param min integer
---@param max integer
---@param step integer
---@param tooltip string?
local function addSlider(panel, key, label, min, max, step, tooltip)
    local s = CreateFrame("Slider", nil, panel, "OptionsSliderTemplate")
    anchorBelow(panel, s, GAP_BEFORE_SLIDER)
    s:SetWidth(220)
    s:SetMinMaxValues(min, max)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)
    if s.Low then
        s.Low:SetText(tostring(min))
    end
    if s.High then
        s.High:SetText(tostring(max))
    end
    if s.Text then
        s.Text:SetText(label)
    end
    local valueText = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    valueText:SetPoint("LEFT", s, "RIGHT", 12, 1)
    s:SetScript("OnValueChanged", function(self, value)
        local v = math.floor(value + 0.5)
        if v ~= Get(key) then
            Set(key, v)
        end
        valueText:SetText(tostring(v))
    end)
    addRefresher(panel, function()
        local v = Get(key) or min
        s:SetValue(v)
        valueText:SetText(tostring(v))
    end)
    if tooltip then
        addInlineHelp(panel, tooltip, SLIDER_HELP_INDENT, HELP_GAP_SLIDER)
    end
    return s
end

-- Pull-down menu using UIDropDownMenu. `items` = list of { value=..., text=... }. `onChange` is an
-- optional extra callback (sound preview uses it).
---@param panel CTOptionsPanel
---@param key string
---@param label string
---@param items {value:any, text:string}[]
---@param tooltip string?
---@param onChange function?
local function addDropdown(panel, key, label, items, tooltip, onChange)
    local container = CreateFrame("Frame", nil, panel)
    -- Shift the container left by UIDROPDOWN_TEMPLATE_PADDING so the dropdown's visible box (which
    -- starts that many pixels in from the frame's actual LEFT) lines up with the checkboxes/sliders.
    container:SetPoint("TOP", panel.lastAnchor, "BOTTOM", 0, -GAP_BEFORE_DROPDOWN)
    container:SetPoint("LEFT", panel, "LEFT", PANEL_LEFT_MARGIN - UIDROPDOWN_TEMPLATE_PADDING, 0)
    panel.lastAnchor = container
    container:SetSize(260, 44)

    local labelFs = container:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    -- Pull the label back to PANEL_LEFT_MARGIN by offsetting the same UIDROPDOWN_TEMPLATE_PADDING.
    labelFs:SetPoint("TOPLEFT", UIDROPDOWN_TEMPLATE_PADDING, 0)
    labelFs:SetText(label)

    local dd = CreateFrame("Frame", nextDropdownName(), container, "UIDropDownMenuTemplate")
    dd:SetPoint("TOPLEFT", container, "TOPLEFT", 0, -16)
    UIDropDownMenu_SetWidth(dd, 200)

    local function textForValue(v)
        for _, it in ipairs(items) do
            if it.value == v then
                return it.text
            end
        end
        return ""
    end

    UIDropDownMenu_Initialize(dd, function(self, level)
        for _, it in ipairs(items) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = it.text
            info.value = it.value
            info.checked = Get(key) == it.value
            info.func = function(b)
                Set(key, b.value)
                UIDropDownMenu_SetText(dd, textForValue(b.value))
                CloseDropDownMenus()
                if onChange then
                    onChange(b.value)
                end
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    local function setEnabled(enabled)
        if enabled then
            UIDropDownMenu_EnableDropDown(dd)
            labelFs:SetTextColor(1, 0.82, 0)
        else
            UIDropDownMenu_DisableDropDown(dd)
            labelFs:SetTextColor(0.5, 0.5, 0.5)
        end
    end
    container.SetWidgetEnabled = setEnabled

    addRefresher(panel, function()
        local v = Get(key)
        local text = textForValue(v)
        -- Fallback when the stored value is missing or no longer matches an item (e.g. nil because
        -- a key was never initialized). Display the first option so the dropdown is never blank.
        if text == "" and items[1] then
            text = items[1].text
        end
        UIDropDownMenu_SetText(dd, text)
    end)

    if tooltip then
        addInlineHelp(panel, tooltip, DROPDOWN_HELP_INDENT)
    end
    return container
end

-- ----- Panel construction ------------------------------------------------------------------------

-- Module-local list of panels so we can broadcast refresh (e.g. after a profile switch).
---@type CTOptionsPanel[]
local allPanels = {}
---@type SettingsCategory?
local rootCategory
---@type CTOptionsPanel?
local rootPanel

---@param name string
---@return CTOptionsPanel
local function newPanel(name)
    ---@type CTOptionsPanel
    local panel = CreateFrame("Frame", nil, UIParent)
    panel:Hide()
    panel.name = name
    panel.refreshers = {}
    panel:SetScript("OnShow", function()
        for _, fn in ipairs(panel.refreshers) do
            fn()
        end
    end)
    allPanels[#allPanels + 1] = panel
    return panel
end

--- Register `panel` with the Settings API. Pass `parentCategory` (returned by a previous
--- registerPanel call) to nest under it; pass nil to register a top-level category.
---@param panel CTOptionsPanel
---@param parentCategory SettingsCategory?
---@return SettingsCategory category
local function registerPanel(panel, parentCategory)
    local category
    if parentCategory then
        category = Settings.RegisterCanvasLayoutSubcategory(parentCategory, panel, panel.name)
    else
        category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
    end
    Settings.RegisterAddOnCategory(category)
    return category
end

-- Root panel: credits + description + slash command reference + translator acknowledgements. No
-- settings here; those live in the General sub-category (and the other sub-categories below).
local function buildAboutPanel()
    local panel = newPanel("ConsumableTracker")
    addTitle(panel, "ConsumableTracker")

    addDescription(panel, L.OPT_ABOUT_DESC)

    local version = C_AddOns.GetAddOnMetadata(addonName, "Version") or ""
    addDescription(
        panel,
        utils.EncapsulateStringInColor(L.OPT_VERSION, LABEL_YELLOW)
            .. " "
            .. version
            .. "\n"
            .. utils.EncapsulateStringInColor(L.OPT_AUTHORS, LABEL_YELLOW)
            .. " Nyxito "
            .. utils.EncapsulateStringInColor("- Nek'Rosh", MUTED_GREY)
    )

    addSectionHeader(panel, L.HELP_HEADER)
    local cmds = {
        { "/ct help", L.HELP_HELP },
        { "/ct reset", L.HELP_RESET },
        { "/ct show", L.HELP_SHOW },
        { "/ct settings", L.HELP_SETTINGS },
        { "/ct config", L.HELP_CONFIG },
        { "/ct profiles", L.HELP_PROFILES },
    }
    local lines = {}
    for _, c in ipairs(cmds) do
        lines[#lines + 1] = utils.EncapsulateStringInColor(c[1], CMD_GREEN) .. "  " .. c[2]
    end
    addDescription(panel, table.concat(lines, "\n"))

    -- Each Locale/<X>.lua file appends a translator entry to ns.translators *before* its locale
    -- guard, so all entries accumulate regardless of which client locale is active. The map below
    -- resolves the entry's langKey to the active-locale label using explicit L.* access so the
    -- linter sees every key in use.
    local LANG_NAME_FOR_KEY = {
        LANG_FRENCH = L.LANG_FRENCH,
        LANG_GERMAN = L.LANG_GERMAN,
    }
    local translators = ns.translators
    if translators and #translators > 0 then
        addSectionHeader(panel, L.OPT_TRANSLATIONS_HEADER)
        local lines = {}
        for _, t in ipairs(translators) do
            local langName = LANG_NAME_FOR_KEY[t.langKey] or t.langKey
            lines[#lines + 1] = utils.EncapsulateStringInColor(langName .. ":", LABEL_YELLOW)
                .. " "
                .. t.names
                .. " "
                .. utils.EncapsulateStringInColor("- " .. t.realm, MUTED_GREY)
        end
        addDescription(panel, table.concat(lines, "\n"))
    end
    return panel
end

local function buildGeneralPanel()
    local panel = newPanel(L.OPT_GENERAL)
    addTitle(panel, L.OPT_GENERAL)

    addDropdown(panel, "mainVisibility", L.OPT_VISIBILITY_NAME, {
        { value = "always", text = L.VAL_ALWAYS },
        { value = "raid_party", text = L.VAL_RAID_PARTY },
        { value = "raid", text = L.VAL_RAID },
    }, L.OPT_VISIBILITY_DESC)
    addCheckbox(panel, "hideInCombat", L.OPT_HIDECOMBAT_NAME, L.OPT_HIDECOMBAT_DESC)
    addCheckbox(panel, "onlyShowMissingOrWarning", L.OPT_HIDEACTIVE_NAME, L.OPT_HIDEACTIVE_DESC)
    addCheckbox(panel, "lockTracker", L.OPT_LOCK_NAME, L.OPT_LOCK_DESC)
    addCheckbox(panel, "showIdOnTooltip", L.OPT_SHOWIDS_NAME, L.OPT_SHOWIDS_DESC)
    return panel
end

local function buildDisplayPanel()
    local panel = newPanel(L.OPT_HDR_SIZE)
    addTitle(panel, L.OPT_HDR_SIZE)

    addSlider(panel, "rowSize", L.OPT_ROWSIZE_NAME, 14, 30, 1, L.OPT_ROWSIZE_DESC)
    addSlider(panel, "itemIconSize", L.OPT_ICONSIZE_NAME, 20, 40, 1, L.OPT_ICONSIZE_DESC)

    -- rightAlign is stored as a bool; expose as a two-value dropdown to match the existing UX.
    addDropdown(panel, "rightAlign", L.OPT_ICONANCHOR_NAME, {
        { value = false, text = L.VAL_LEFT },
        { value = true, text = L.VAL_RIGHT },
    }, L.OPT_ICONANCHOR_DESC)
    addDropdown(panel, "mainAnchor", L.OPT_MAINANCHOR_NAME, {
        { value = "TOPLEFT", text = L.VAL_TOP },
        { value = "BOTTOMLEFT", text = L.VAL_BOTTOM },
    }, L.OPT_MAINANCHOR_DESC)
    return panel
end

local function buildProtectionPanel()
    local panel = newPanel(L.OPT_HDR_PROT)
    addTitle(panel, L.OPT_HDR_PROT)

    addDropdown(panel, "initialProtectionValue", L.OPT_PROTVALUE_NAME, {
        { value = "min", text = L.VAL_MIN },
        { value = "avg", text = L.VAL_AVG },
        { value = "max", text = L.VAL_MAX },
    }, L.OPT_PROTVALUE_DESC)
    addDropdown(panel, "protectionPotionMode", L.OPT_PROTDISPLAY_NAME, {
        { value = "auto", text = L.VAL_PROTMODE_AUTO },
        { value = "amount", text = L.VAL_PROTMODE_AMOUNT },
        { value = "both", text = L.VAL_PROTMODE_BOTH },
    }, L.OPT_PROTDISPLAY_DESC)
    addSlider(panel, "protectionPortionWarning", L.OPT_PROTWARN_NAME, 0, 90, 1, L.OPT_PROTWARN_DESC)
    return panel
end

local function buildAlertsPanel()
    local panel = newPanel(L.OPT_HDR_SOUNDWARN)
    addTitle(panel, L.OPT_HDR_SOUNDWARN)

    addSectionHeader(panel, L.OPT_WARNLEVELS)
    addCheckbox(panel, "warnInChat", L.OPT_WARNCHAT_NAME, L.OPT_WARNCHAT_DESC)
    addSlider(panel, "remainingTimeWarning", L.OPT_DURWARN_NAME, 0, 600, 1, L.OPT_DURWARN_DESC)

    addSectionHeader(panel, L.OPT_SOUNDS)
    local playToggle = addCheckbox(panel, "playWarningAudio", L.OPT_PLAYSOUND_NAME, L.OPT_PLAYSOUND_DESC)

    local soundDd = addDropdown(
        panel,
        "alarmSound",
        L.OPT_WARNSOUND_NAME,
        SOUND_VALUES,
        L.OPT_WARNSOUND_DESC,
        function(value)
            if value and #value > 0 then
                PlaySoundFile(value, ConsumableTrackerConfiguration.alarmChannel)
            end
        end
    )
    local channelDd = addDropdown(
        panel,
        "alarmChannel",
        L.OPT_SOUNDCHANNEL_NAME,
        CHANNEL_VALUES,
        L.OPT_SOUNDCHANNEL_DESC,
        function()
            local snd = ConsumableTrackerConfiguration.alarmSound
            if snd and #snd > 0 then
                PlaySoundFile(snd, ConsumableTrackerConfiguration.alarmChannel)
            end
        end
    )

    -- Footer note (mirrors the AceConfig description block).
    local foot = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    anchorBelow(panel, foot, 18)
    foot:SetPoint("RIGHT", panel, "RIGHT", -32, 0)
    foot:SetJustifyH("LEFT")
    foot:SetText(L.OPT_SOUND_FOOTER)

    -- Sound/channel dropdowns are only useful while audio warnings are enabled. Re-evaluate on
    -- every refresh (panel show) and when the play toggle is clicked.
    local function syncAudioDisabled()
        local enabled = Get("playWarningAudio") and true or false
        soundDd.SetWidgetEnabled(enabled)
        channelDd.SetWidgetEnabled(enabled)
    end
    addRefresher(panel, syncAudioDisabled)
    playToggle:HookScript("OnClick", syncAudioDisabled)

    return panel
end

-- ----- Public API --------------------------------------------------------------------------------

-- Build all panels and register them with the Settings API. Idempotent guard: callers (slash open)
-- can rely on rootCategory being set; this function only runs once.
function ns.BuildOptions()
    if rootCategory or rootPanel then
        return
    end
    rootPanel = buildAboutPanel()
    rootCategory = registerPanel(rootPanel, nil)
    registerPanel(buildGeneralPanel(), rootCategory)
    registerPanel(buildDisplayPanel(), rootCategory)
    registerPanel(buildProtectionPanel(), rootCategory)
    registerPanel(buildAlertsPanel(), rootCategory)
end

-- Refresh widget states from the live config. Used after a profile/active-config switch so an
-- already-open panel reflects the new values.
function ns.RefreshOptions()
    for _, panel in ipairs(allPanels) do
        if panel:IsShown() then
            for _, fn in ipairs(panel.refreshers) do
                fn()
            end
        end
    end
end

-- Toggle the Bliz Settings panel: open if closed, close if open. Caller is the slash command +
-- header menu entry. Tracks the close time so the advanced editor's anti-double-click guard works.
function ns.ToggleOptions()
    if SettingsPanel:IsShown() then
        HideUIPanel(SettingsPanel)
        ns.settingsClosedAt = GetTime()
        return
    end
    ns.BuildOptions()
    -- BuildOptions populates rootCategory; the cast quiets need-check-nil at this call site.
    ---@cast rootCategory SettingsCategory
    Settings.OpenToCategory(rootCategory.ID or rootCategory:GetID())
end

-- Close the panel without flipping the toggle. Used by the combat-enter handler.
function ns.CloseOptions()
    if SettingsPanel:IsShown() then
        HideUIPanel(SettingsPanel)
        ns.settingsClosedAt = GetTime()
    end
end

-- Whether the Bliz Settings panel is currently up (any category).
---@return boolean
function ns.IsOptionsOpen()
    return SettingsPanel:IsShown() and true or false
end
