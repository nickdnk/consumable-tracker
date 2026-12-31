---@type string, table
local addonName, ns = ...
local L = ns.L
local utils = ns.utils

---@type ConsumableTrackerAddon
local ConsumableTrackerAddon = ConsumableTrackerAddon

local LABEL_YELLOW = { r = 1, g = 0.82, b = 0 }
local CMD_GREEN = { r = 0.25, g = 1, b = 0.25 }
local MUTED_GREY = { r = 0.55, g = 0.55, b = 0.55 }

-- Native Bliz Settings panel for ConsumableTracker. Replaces the AceConfig dialog with canvas
-- categories registered via the Settings API (present on every supported client: Retail, Classic
-- Era 1.15+, WotLK Classic 3.4.3+, Cata Classic). Each panel is a Frame; widgets are real Bliz
-- templates (UICheckButtonTemplate, OptionsSliderTemplate, UIDropDownMenuTemplate) so the look
-- matches the rest of the game's UI.
--
-- Setters write ConsumableTrackerAddon.db.profile.config directly and call
-- ns.scheduleSettingsApply() — the existing debounced live-apply flow rebuilds the tracker
-- ~0.2s after the last change.

---@alias ProfileSeed 'copy'|'defaults'|'blank'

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
---@return string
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
    return ConsumableTrackerAddon.db.profile.config[key]
end

---@param key string
---@param value any
local function Set(key, value)
    ConsumableTrackerAddon.db.profile.config[key] = value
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
    local t = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalHuge")
    t:SetPoint("TOPLEFT", 16, -16)
    t:SetText(title)
    panel.title = t
    panel.lastAnchor = t
end

-- Layout constants live in ns.layout (util.lua) so both this panel and the row-edit modal share
-- the same spacing.
-- Inline-help left indent relative to ns.layout.PANEL_LEFT_MARGIN. All controls (checkbox/slider/dropdown)
-- align help text to the control's left edge for consistency across rows.
local CHECKBOX_HELP_INDENT = 0
local SLIDER_HELP_INDENT = 0
local DROPDOWN_HELP_INDENT = 0

---@param panel CTOptionsPanel
---@param widget Region
---@param yGap number
local function anchorBelow(panel, widget, yGap)
    widget:SetPoint("TOP", panel.lastAnchor, "BOTTOM", 0, -yGap)
    widget:SetPoint("LEFT", panel, "LEFT", ns.layout.PANEL_LEFT_MARGIN, 0)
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
    f:SetPoint("TOP", panel.lastAnchor, "BOTTOM", 0, -(yGap or ns.layout.HELP_GAP_DEFAULT))
    f:SetPoint("LEFT", panel, "LEFT", ns.layout.PANEL_LEFT_MARGIN + indentX, 0)
    f:SetPoint("RIGHT", panel, "RIGHT", -32, 0)
    f:SetJustifyH("LEFT")
    f:SetJustifyV("TOP")
    f:SetText(text)
    panel.lastAnchor = f
end

---@param panel CTOptionsPanel
---@param text string
---@return FontString
local function addSectionHeader(panel, text)
    local f = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    f:SetText(text)
    f:SetTextColor(1, 0.82, 0)
    anchorBelow(panel, f, ns.layout.GAP_BEFORE_SECTION)
    return f
end

-- Backdrop card with embedded white header. Wraps a logical group of widgets so each section
-- reads as a discrete container with a clear label, instead of a free-floating column under a
-- yellow section header. Content widgets anchor below card.header (or below TOPLEFT + CARD_HEADER_H).
---@class CTCard : Frame
---@field header FontString
---@field subtitle FontString?
---@field contentY number   @y offset (negative) below the title/subtitle area where content should anchor

local CARD_INSET_X = 10
local CARD_INSET_Y = 8
local CARD_HEADER_H = 22 -- vertical space the title reserves before content starts
local CARD_GAP_Y = 14 -- vertical space between adjacent cards

---@param panel CTOptionsPanel
---@param title string
---@param subtitle string?  @muted helper text rendered below the title (nil to omit)
---@param contentHeight number  @height reserved for widgets BELOW the title+subtitle area
---@return CTCard
local function addCard(panel, title, subtitle, contentHeight)
    local headerH = CARD_HEADER_H
    local subtitleH = subtitle and 28 or 0 -- room for one wrapped line of muted text
    local totalH = CARD_INSET_Y + headerH + subtitleH + contentHeight + CARD_INSET_Y

    ---@type CTCard
    local card = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    card:SetPoint("TOP", panel.lastAnchor, "BOTTOM", 0, -CARD_GAP_Y)
    card:SetPoint("LEFT", panel, "LEFT", ns.layout.PANEL_LEFT_MARGIN, 0)
    card:SetPoint("RIGHT", panel, "RIGHT", -32, 0)
    card:SetHeight(totalH)
    if card.SetBackdrop then
        card:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true,
            tileSize = 16,
            edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        card:SetBackdropColor(0, 0, 0, 0.25)
    end
    local header = card:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    header:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_INSET_X, -CARD_INSET_Y)
    header:SetTextColor(1, 1, 1)
    header:SetText(title)
    card.header = header

    if subtitle then
        local sub = card:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        sub:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -2)
        sub:SetPoint("RIGHT", card, "RIGHT", -CARD_INSET_X, 0)
        sub:SetJustifyH("LEFT")
        sub:SetText(subtitle)
        card.subtitle = sub
    end

    -- Y offset (negative) inside the card where content widgets should anchor their TOPLEFT.
    card.contentY = -(CARD_INSET_Y + headerH + subtitleH)
    panel.lastAnchor = card
    return card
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
    f:SetPoint("LEFT", panel, "LEFT", ns.layout.PANEL_LEFT_MARGIN, 0)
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
    anchorBelow(panel, cb, ns.layout.GAP_BEFORE_CHECKBOX)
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
        addInlineHelp(panel, tooltip, CHECKBOX_HELP_INDENT, ns.layout.HELP_GAP_CHECKBOX)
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
---@param formatFn? fun(value:integer):string  optional value-to-text formatter (defaults to tostring)
---@param siblingOf? Region   if set, anchor to the right of this widget on the same row; help renders compact under this slider, panel.lastAnchor stays at the previous row's anchor
---@param compact? boolean    if true (or implied when siblingOf is set), render help below this slider constrained to slider width instead of panel-wide
local function addSlider(panel, key, label, min, max, step, tooltip, formatFn, siblingOf, compact)
    formatFn = formatFn or tostring
    local s = CreateFrame("Slider", nil, panel, "OptionsSliderTemplate")
    if siblingOf then
        s:SetPoint("TOPLEFT", siblingOf, "TOPRIGHT", 80, 0)
        compact = true
    else
        anchorBelow(panel, s, ns.layout.GAP_BEFORE_SLIDER)
    end
    s:SetWidth(220)
    s:SetMinMaxValues(min, max)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)
    if s.Low then
        s.Low:SetText(formatFn(min))
    end
    if s.High then
        s.High:SetText(formatFn(max))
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
        valueText:SetText(formatFn(v))
    end)
    addRefresher(panel, function()
        local v = Get(key) or min
        s:SetValue(v)
        valueText:SetText(formatFn(v))
    end)
    if tooltip then
        if compact then
            -- Compact help: anchored under the slider itself, constrained to roughly the
            -- slider's width so two side-by-side sliders' helps don't overlap.
            local f = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
            f:SetPoint("TOPLEFT", s, "BOTTOMLEFT", 0, -ns.layout.HELP_GAP_SLIDER)
            f:SetWidth(s:GetWidth() + 40)
            f:SetJustifyH("LEFT")
            f:SetJustifyV("TOP")
            f:SetText(tooltip)
            -- Only advance panel.lastAnchor on the first (non-sibling) slider so the next
            -- widget below anchors past this row. The sibling shares the row vertically.
            if not siblingOf then
                panel.lastAnchor = f
            end
        else
            addInlineHelp(panel, tooltip, SLIDER_HELP_INDENT, ns.layout.HELP_GAP_SLIDER)
        end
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
    -- Shift the container left by ns.layout.UIDROPDOWN_TEMPLATE_PADDING so the dropdown's visible box (which
    -- starts that many pixels in from the frame's actual LEFT) lines up with the checkboxes/sliders.
    container:SetPoint("TOP", panel.lastAnchor, "BOTTOM", 0, -ns.layout.GAP_BEFORE_DROPDOWN)
    container:SetPoint("LEFT", panel, "LEFT", ns.layout.PANEL_LEFT_MARGIN - ns.layout.UIDROPDOWN_TEMPLATE_PADDING, 0)
    panel.lastAnchor = container
    container:SetSize(260, 44)

    local labelFs = container:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    -- Pull the label back to ns.layout.PANEL_LEFT_MARGIN by offsetting the same ns.layout.UIDROPDOWN_TEMPLATE_PADDING.
    labelFs:SetPoint("TOPLEFT", ns.layout.UIDROPDOWN_TEMPLATE_PADDING, 0)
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
            -- Capture `it.value` directly in the closure rather than reading b.value off the
            -- clicked button. UIDropDownMenu_AddButton has version-specific quirks around
            -- propagating boolean `false` values to button.value (some builds coerce false -> nil),
            -- which broke the rightAlign dropdown (selecting "Left" -> value=nil -> empty text).
            local capturedValue = it.value
            info.func = function()
                Set(key, capturedValue)
                UIDropDownMenu_SetText(dd, textForValue(capturedValue))
                if onChange then
                    onChange(capturedValue)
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

-- Capture-style keybind row: label + button showing the current binding. Click the button to
-- enter "press a key" mode; the next non-modifier keypress is bound. Escape clears the binding.
-- `getCurrent`/`setBinding` come from ns so the actual SaveBindings call lives near the rest of
-- the binding plumbing in core.lua.
---@param panel CTOptionsPanel
---@param label string
---@param getCurrent fun():string?
---@param setBinding fun(key:string?)
---@param tooltip string?
local function addKeybind(panel, label, getCurrent, setBinding, tooltip)
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetText(label)
    title:SetTextColor(1, 0.82, 0)
    anchorBelow(panel, title, ns.layout.GAP_BEFORE_CHECKBOX)

    local btn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    btn:SetSize(160, 22)
    ns.applySkin(btn, { "HandleButton" })
    anchorBelow(panel, btn, ns.layout.HELP_GAP_DEFAULT)

    -- The catcher is a transient invisible frame parented to UIParent. Shown for the duration
    -- of a single key capture. The button itself never enables keyboard input, so it can't
    -- silently swallow keystrokes if the user navigates away mid-listen.
    local catcher = CreateFrame("Frame", nil, UIParent)
    catcher:Hide()
    catcher:EnableKeyboard(true)
    catcher:SetPropagateKeyboardInput(false)

    local function refreshLabel()
        if catcher:IsShown() then
            btn:SetText(L.OPT_KEYBIND_PRESS)
        else
            local current = getCurrent()
            btn:SetText(current and current ~= "" and current or L.OPT_KEYBIND_NONE)
        end
    end

    local function stopListening()
        catcher:Hide()
        refreshLabel()
    end

    catcher:SetScript("OnKeyDown", function(_, key)
        -- Modifiers alone don't commit; wait for the actual key. Esc clears the binding and
        -- stops listening; the catcher's SetPropagateKeyboardInput(false) keeps the keystroke
        -- from leaking to the parent panel (which would otherwise close the window too).
        if key == "LSHIFT" or key == "RSHIFT" or key == "LCTRL" or key == "RCTRL" or key == "LALT" or key == "RALT" then
            return
        end
        if key == "ESCAPE" then
            setBinding(nil)
        else
            local parts = {}
            if IsAltKeyDown() then
                parts[#parts + 1] = "ALT"
            end
            if IsControlKeyDown() then
                parts[#parts + 1] = "CTRL"
            end
            if IsShiftKeyDown() then
                parts[#parts + 1] = "SHIFT"
            end
            parts[#parts + 1] = key
            setBinding(table.concat(parts, "-"))
        end
        stopListening()
    end)

    btn:SetScript("OnClick", function()
        catcher:Show()
        refreshLabel()
    end)
    btn:SetScript("OnHide", stopListening)
    panel:HookScript("OnHide", stopListening)

    addRefresher(panel, refreshLabel)
    refreshLabel()
    if tooltip then
        addInlineHelp(panel, tooltip, ns.layout.HELP_GAP_DEFAULT)
    end
    return btn
end

-- ----- Panel construction ------------------------------------------------------------------------

-- Module-local list of panels so we can broadcast refresh (e.g. after a profile switch).
---@type CTOptionsPanel[]
local allPanels = {}
---@type SettingsCategory?
local rootCategory
---@type SettingsCategory?
local profilesCategory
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

    addDescription(panel, L.OPT_ABOUT_DESC, "GameFontHighlight")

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
            .. "\n"
            .. utils.EncapsulateStringInColor(L.OPT_CONTRIBUTOR, LABEL_YELLOW)
            .. " Lynel "
            .. utils.EncapsulateStringInColor("- Nek'Rosh", MUTED_GREY),
        "GameFontHighlight"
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

---@return CTOptionsPanel
local function buildGeneralPanel()
    local panel = newPanel(L.OPT_GENERAL)
    addTitle(panel, L.OPT_GENERAL)

    addDropdown(panel, "mainVisibility", L.OPT_VISIBILITY_NAME, {
        { value = "always", text = L.VAL_ALWAYS },
        { value = "raid_party", text = L.VAL_RAID_PARTY },
        { value = "raid", text = L.VAL_RAID },
        { value = "databar", text = L.VAL_DATABAR },
    }, L.OPT_VISIBILITY_DESC)
    addCheckbox(panel, "hideInCombat", L.OPT_HIDECOMBAT_NAME, L.OPT_HIDECOMBAT_DESC)
    addCheckbox(panel, "onlyShowMissingOrWarning", L.OPT_HIDEACTIVE_NAME, L.OPT_HIDEACTIVE_DESC)
    addCheckbox(panel, "lockTracker", L.OPT_LOCK_NAME, L.OPT_LOCK_DESC)
    addCheckbox(panel, "showIdOnTooltip", L.OPT_SHOWIDS_NAME, L.OPT_SHOWIDS_DESC)
    addKeybind(
        panel,
        L.OPT_KEYBIND_TOGGLE_NAME,
        ns.getCollapseKeybind,
        ns.setCollapseKeybind,
        L.OPT_KEYBIND_TOGGLE_DESC
    )
    return panel
end

---@return CTOptionsPanel
local function buildDisplayPanel()
    local panel = newPanel(L.OPT_HDR_SIZE)
    addTitle(panel, L.OPT_HDR_SIZE)

    local rowSizeSlider = addSlider(panel, "rowSize", L.OPT_ROWSIZE_NAME, 14, 30, 1, L.OPT_ROWSIZE_DESC, nil, nil, true)
    addSlider(panel, "barFontSize", L.OPT_BARFONTSIZE_NAME, 6, 16, 1, L.OPT_BARFONTSIZE_DESC, nil, rowSizeSlider)
    local iconSizeSlider =
        addSlider(panel, "itemIconSize", L.OPT_ICONSIZE_NAME, 20, 40, 1, L.OPT_ICONSIZE_DESC, nil, nil, true)
    -- The minimum is below any width the window can be dragged to, so opening the panel never
    -- changes a stored width.
    addSlider(
        panel,
        "windowWidth",
        L.OPT_WINDOWWIDTH_NAME,
        40,
        ns.layout.WINDOW_MAX_WIDTH,
        1,
        L.OPT_WINDOWWIDTH_DESC,
        nil,
        iconSizeSlider
    )

    -- rightAlign is stored as a bool; expose as a two-value dropdown to match the existing UX.
    addDropdown(panel, "rightAlign", L.OPT_ICONANCHOR_NAME, {
        { value = false, text = L.VAL_LEFT },
        { value = true, text = L.VAL_RIGHT },
    }, L.OPT_ICONANCHOR_DESC)
    addDropdown(panel, "mainAnchor", L.OPT_MAINANCHOR_NAME, {
        { value = "TOPLEFT", text = L.VAL_TOP },
        { value = "BOTTOMLEFT", text = L.VAL_BOTTOM },
    }, L.OPT_MAINANCHOR_DESC)
    addCheckbox(panel, "popoutOwnedOnly", L.OPT_POPOUTOWNED_NAME, L.OPT_POPOUTOWNED_DESC)
    return panel
end

---@return CTOptionsPanel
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
    addSlider(panel, "protectionPortionWarning", L.OPT_PROTWARN_NAME, 0, 90, 1, L.OPT_PROTWARN_DESC, function(v)
        return tostring(v) .. "%"
    end)
    return panel
end

---@return CTOptionsPanel
local function buildAlertsPanel()
    local panel = newPanel(L.OPT_HDR_SOUNDWARN)
    addTitle(panel, L.OPT_HDR_SOUNDWARN)

    addSectionHeader(panel, L.OPT_WARNLEVELS)
    addCheckbox(panel, "warnInChat", L.OPT_WARNCHAT_NAME, L.OPT_WARNCHAT_DESC)
    addSlider(panel, "remainingTimeWarning", L.OPT_DURWARN_NAME, 0, 600, 1, L.OPT_DURWARN_DESC, ns.utils.FormatDuration)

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
                PlaySoundFile(value, ConsumableTrackerAddon.db.profile.config.alarmChannel)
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
            local snd = ConsumableTrackerAddon.db.profile.config.alarmSound
            if snd and #snd > 0 then
                PlaySoundFile(snd, ConsumableTrackerAddon.db.profile.config.alarmChannel)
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

-- ----- Profiles panel ----------------------------------------------------------------------------
-- Manage profiles (create / rename / delete / reorder + spec assignment). Lives as a Settings sub-
-- category so ElvUI auto-skins everything except the dropdown (stock-Bliz styling) for free. The
-- header dropdown's "Manage profiles" entry + /ct profiles both open this panel.

local PROFILES_ROW_H = 26
local PROFILES_ROW_GAP = 4
local PROFILES_COL_SELECT_W = 100
local PROFILES_COL_NAME_W = 200
local PROFILES_COL_DELETE_W = 80
local PROFILES_COL_GAP = 10
local PROFILES_SPEC_DROPDOWN_W = 180
-- Profile list viewport width: Select (80) + gap + Name (220) + gap + Delete (80) + gap + Arrow (18)
-- = 428 of content. Add inner padding + scrollbar room. Keep the backdrop hugging this width
-- instead of stretching across the whole panel.
local PROFILES_LIST_W = 470

---@class ProfileRowSlot
---@field row Frame
---@field selectBtn Button
---@field nameBox EditBox
---@field delBtn Button
---@field upArrow Button
---@field downArrow Button

---One-time per pool slot: build the row's frames + child widgets. Anchors, text, enabled-
---state, and OnClick handlers are all (re)applied by updateProfileRow each rebuild.
---@param scrollChild Frame
---@return ProfileRowSlot
local function createProfileRowSlot(scrollChild)
    local row = CreateFrame("Frame", nil, scrollChild)
    row:SetSize(scrollChild:GetWidth(), PROFILES_ROW_H)

    local rx = 0

    local selectBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    selectBtn:SetSize(PROFILES_COL_SELECT_W, 22)
    selectBtn:SetPoint("LEFT", row, "LEFT", rx, 0)
    selectBtn:SetText(L.SELECT)
    rx = rx + PROFILES_COL_SELECT_W + PROFILES_COL_GAP

    local nameBox = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
    nameBox:SetSize(PROFILES_COL_NAME_W, 22)
    nameBox:SetPoint("LEFT", row, "LEFT", rx + 6, 0)
    nameBox:SetAutoFocus(false)
    nameBox:SetMaxLetters(64)
    rx = rx + PROFILES_COL_NAME_W + PROFILES_COL_GAP

    local delBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    delBtn:SetSize(PROFILES_COL_DELETE_W, 22)
    delBtn:SetPoint("LEFT", row, "LEFT", rx, 0)
    delBtn:SetText(DELETE)
    rx = rx + PROFILES_COL_DELETE_W + PROFILES_COL_GAP

    local function makeArrow(yOffset, texture)
        local btn = CreateFrame("Button", nil, row)
        btn:SetSize(12, 12)
        btn:SetPoint("LEFT", row, "LEFT", rx, yOffset)
        btn:SetNormalTexture(texture)
        btn:SetHighlightTexture(texture)
        btn:GetHighlightTexture():SetBlendMode("ADD")
        return btn
    end
    local upArrow = makeArrow(6, "Interface\\ChatFrame\\UI-ChatIcon-ScrollUp-Up")
    local downArrow = makeArrow(-6, "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")

    return {
        row = row,
        selectBtn = selectBtn,
        nameBox = nameBox,
        delBtn = delBtn,
        upArrow = upArrow,
        downArrow = downArrow,
    }
end

---@param slot ProfileRowSlot
---@param index integer
---@param entry CTProfileEntry
---@param count integer
---@param canDelete boolean
---@param isActive boolean
---@param rebuild fun()
local function updateProfileRow(slot, index, entry, count, canDelete, isActive, rebuild)
    local id = entry.id
    local parent = slot.row:GetParent()
    slot.row:ClearAllPoints()
    slot.row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -((index - 1) * (PROFILES_ROW_H + PROFILES_ROW_GAP)))

    slot.selectBtn:SetEnabled(not isActive)
    slot.selectBtn:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        ConsumableTrackerAddon:SetActiveConfig(id)
    end)

    slot.nameBox:SetText(entry.name)
    slot.nameBox:SetScript("OnEscapePressed", function(self)
        self:SetText(entry.name)
        self:ClearFocus()
    end)
    slot.nameBox:SetScript("OnEnterPressed", function(self)
        local v = self:GetText()
        v = v and v:gsub("^%s+", ""):gsub("%s+$", "") or ""
        if v ~= "" and v ~= entry.name then
            ConsumableTrackerAddon:RenameConfig(id, v)
            rebuild()
        end
        self:ClearFocus()
    end)

    slot.delBtn:SetEnabled(canDelete)
    slot.delBtn:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        ConsumableTrackerAddon:DeleteConfig(id)
        rebuild()
    end)

    local function applyArrow(btn, enabled, delta)
        btn:GetNormalTexture():SetDesaturated(not enabled)
        btn:SetEnabled(enabled)
        if enabled then
            btn:SetScript("OnClick", function()
                PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
                ConsumableTrackerAddon:MoveConfig(id, delta)
                rebuild()
            end)
        else
            btn:SetScript("OnClick", nil)
        end
    end
    applyArrow(slot.upArrow, index > 1, -1)
    applyArrow(slot.downArrow, index < count, 1)

    slot.row:Show()
end

---@return CTOptionsPanel
local function buildProfilesPanel()
    local panel = newPanel(L.PROFILES)
    addTitle(panel, L.PROFILES)

    -- Forward-declared so spec-dropdown OnClick callbacks (built before this function is assigned)
    -- can resync both dropdown texts after exclusivity reshuffles map[]. Resolved at call time.
    local rebuild

    local specMenu = ns.isDualSpecAvailable() -- gate at build time; refresh re-evaluates below

    -- ----- Create section -----
    local createRow = addCard(panel, L.NEW_PROFILE, nil, 50)

    -- Match the spec-dropdown label style: GameFontNormal in accent yellow above the control.
    local nameLabel = createRow:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    nameLabel:SetPoint("TOPLEFT", createRow, "TOPLEFT", CARD_INSET_X, createRow.contentY)
    nameLabel:SetTextColor(1, 0.82, 0)
    nameLabel:SetText(L.NEW_PROFILE_PROMPT)

    local nameBox = CreateFrame("EditBox", nil, createRow, "InputBoxTemplate")
    nameBox:SetPoint("TOPLEFT", nameLabel, "BOTTOMLEFT", 6, -4)
    nameBox:SetSize(200, 22)
    nameBox:SetAutoFocus(false)
    nameBox:SetMaxLetters(64)
    nameBox:SetScript("OnEscapePressed", nameBox.ClearFocus)

    ---@type ProfileSeed
    local selectedSeed = "copy"
    local seedItems = {
        { value = "copy", text = L.SEED_COPY },
        { value = "defaults", text = L.SEED_DEFAULTS },
        { value = "blank", text = L.SEED_BLANK },
    }
    local function seedText(v)
        for _, it in ipairs(seedItems) do
            if it.value == v then
                return it.text
            end
        end
        return ""
    end

    local seedLabel = createRow:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    seedLabel:SetPoint("TOPLEFT", nameLabel, "TOPLEFT", 220, 0)
    seedLabel:SetTextColor(1, 0.82, 0)
    seedLabel:SetText(L.SEED_LABEL)

    local seedDd = CreateFrame("Frame", nextDropdownName(), createRow, "UIDropDownMenuTemplate")
    seedDd:SetPoint("TOPLEFT", seedLabel, "BOTTOMLEFT", -18, -4)
    UIDropDownMenu_SetWidth(seedDd, 220)
    UIDropDownMenu_SetText(seedDd, seedText(selectedSeed))
    UIDropDownMenu_Initialize(seedDd, function(_, level)
        for _, it in ipairs(seedItems) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = it.text
            info.checked = selectedSeed == it.value
            info.func = function()
                selectedSeed = it.value
                UIDropDownMenu_SetText(seedDd, it.text)
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    local createBtn = CreateFrame("Button", nil, createRow, "UIPanelButtonTemplate")
    createBtn:SetSize(100, 22)
    createBtn:SetPoint("LEFT", seedDd, "RIGHT", -2, 4)
    createBtn:SetText(L.OPT_CREATE)
    local function submitCreate()
        local name = nameBox:GetText()
        name = name and name:gsub("^%s+", ""):gsub("%s+$", "") or ""
        if name ~= "" then
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            ConsumableTrackerAddon:CreateConfig(name, selectedSeed)
            nameBox:SetText("")
            nameBox:ClearFocus()
        end
    end
    createBtn:SetScript("OnClick", submitCreate)
    nameBox:SetScript("OnEnterPressed", submitCreate)

    -- ----- Spec assignment dropdowns -----
    -- Always renders the card so users can see the feature exists; disabled state with greyed
    -- labels + non-clickable dropdowns when this character doesn't have dual spec available yet
    -- (e.g. Classic Era HC pre-purchase, Wrath without the 1000g unlock).
    local specRow = addCard(panel, L.OPT_SPEC_ASSIGNMENT, L.OPT_SPEC_DESC, 86)
    ---@type Frame, Frame
    local primaryDd, secondaryDd

    local function buildSpecDropdown(parent, spec, label, anchorX)
        local lbl = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        lbl:SetPoint("TOPLEFT", parent, "TOPLEFT", anchorX + CARD_INSET_X, parent.contentY)
        lbl:SetTextColor(1, 0.82, 0)
        lbl:SetText(label)

        local dd = CreateFrame("Frame", nextDropdownName(), parent, "UIDropDownMenuTemplate")
        dd:SetPoint("TOPLEFT", lbl, "BOTTOMLEFT", -18, -4)
        UIDropDownMenu_SetWidth(dd, PROFILES_SPEC_DROPDOWN_W)
        UIDropDownMenu_Initialize(dd, function(_, level)
            local map = ConsumableTrackerAddon.db.profile.specProfiles
            local current = map[spec]
            local none = UIDropDownMenu_CreateInfo()
            none.text = utils.EncapsulateStringInColor(L.NO_PROFILE, MUTED_GREY)
            none.checked = current == nil
            none.func = function()
                map[spec] = nil
                rebuild()
            end
            UIDropDownMenu_AddButton(none, level)
            for _, entry in ipairs(ConsumableTrackerAddon.db.profile.profiles) do
                local info = UIDropDownMenu_CreateInfo()
                info.text = entry.name
                info.checked = current == entry.id
                info.func = function()
                    for s, id in pairs(map) do
                        if id == entry.id then
                            map[s] = nil
                        end
                    end
                    map[spec] = entry.id
                    -- rebuild() syncs both dropdown texts (in case exclusivity cleared the
                    -- other one) instead of just this dropdown's via UIDropDownMenu_SetText.
                    rebuild()
                end
                UIDropDownMenu_AddButton(info, level)
            end
        end)
        -- Initial enable-state from current availability; rebuild() re-syncs whenever the panel
        -- refreshes (catches late init of C_SpecializationInfo / dual spec purchased mid-session).
        dd.specLabel = lbl
        return dd
    end

    -- Left column starts at x=0, right column at half the panel content width.
    primaryDd = buildSpecDropdown(specRow, 1, L.SPEC_PRIMARY, 0)
    secondaryDd = buildSpecDropdown(specRow, 2, L.SPEC_SECONDARY, PROFILES_SPEC_DROPDOWN_W + 60)

    -- Per-character toggle: gates the auto-spec-swap behavior in core.lua's SetActiveConfig.
    -- Stored on db.profile.config.autoSwitchSpecOnProfile; default false via CONFIG_DEFAULTS.
    local autoSwitchCb = CreateFrame("CheckButton", nil, specRow, "UICheckButtonTemplate")
    autoSwitchCb:SetPoint("TOPLEFT", primaryDd, "BOTTOMLEFT", 18, -14)
    autoSwitchCb:SetScript("OnClick", function(self)
        ConsumableTrackerAddon.db.profile.config.autoSwitchSpecOnProfile = self:GetChecked() and true or false
    end)
    local autoSwitchLbl = specRow:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    autoSwitchLbl:SetPoint("LEFT", autoSwitchCb, "RIGHT", 2, 1)
    autoSwitchLbl:SetText(L.OPT_AUTO_SWITCH_SPEC)
    autoSwitchCb:SetHitRectInsets(0, -math.floor(autoSwitchLbl:GetStringWidth() + 4), 0, 0)
    autoSwitchCb.label = autoSwitchLbl

    -- ----- Copy from another character -----
    -- AceDB stores each character's whole profile bundle (profiles[], active, specProfiles, nextId)
    -- under that character's key. The OnAccept handler below deep-copies the source bundle,
    -- merges it into the live profile on top of fresh defaults, then calls ReloadActiveProfile
    -- to rebuild secure frames + refresh open panels.
    -- Extra height (30 → 60) reserves a row for the include-settings checkbox below
    -- the dropdown/buttons.
    local copyRow = addCard(panel, L.OPT_COPY_FROM_CHAR, L.OPT_COPY_FROM_CHAR_DESC, 60)

    ---@type string?
    local selectedSource = nil
    local copyDd = CreateFrame("Frame", nextDropdownName(), copyRow, "UIDropDownMenuTemplate")
    copyDd:SetPoint("TOPLEFT", copyRow, "TOPLEFT", CARD_INSET_X - 18, copyRow.contentY + 4)
    UIDropDownMenu_SetWidth(copyDd, 220)

    local copyBtn = CreateFrame("Button", nil, copyRow, "UIPanelButtonTemplate")
    copyBtn:SetSize(100, 22)
    copyBtn:SetPoint("LEFT", copyDd, "RIGHT", -2, 2)
    copyBtn:SetText(L.OPT_COPY)

    -- Delete button removes the selected character's profile bundle from the global saved var.
    -- Behind a popup confirmation since this is irreversible and the data isn't recoverable.
    local deleteBtn = CreateFrame("Button", nil, copyRow, "UIPanelButtonTemplate")
    deleteBtn:SetSize(90, 22)
    deleteBtn:SetPoint("LEFT", copyBtn, "RIGHT", 6, 0)
    deleteBtn:SetText(DELETE)

    -- Toggle whether the source character's full settings block (sound, warnings,
    -- positions, sizes, anchoring, visibility, etc.) overwrites this character's.
    -- Default off so a quick copy lands the source's profile list + spec bindings
    -- but keeps the user's window placement and personal preferences intact.
    local includeBtn = CreateFrame("CheckButton", nil, copyRow, "UICheckButtonTemplate")
    includeBtn:SetPoint("TOPLEFT", copyDd, "BOTTOMLEFT", 18, -2)
    local includeLbl = copyRow:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    includeLbl:SetPoint("LEFT", includeBtn, "RIGHT", 2, 1)
    includeLbl:SetText(L.OPT_COPY_INCLUDE_SETTINGS)
    includeBtn:SetHitRectInsets(0, -math.floor(includeLbl:GetStringWidth() + 4), 0, 0)
    includeBtn:SetChecked(false)
    ns.applySkin(includeBtn, { "HandleCheckBox" })

    local function listOtherChars()
        local db = ConsumableTrackerAddon.db
        local current = db:GetCurrentProfile()
        local out = {}
        for _, name in ipairs(db:GetProfiles()) do
            -- Only id-format keys ("name - <classID> - realm"). Hides legacy token-format
            -- keys for alts that haven't logged in under this version yet (their config
            -- subtable is absent → copy would silently land on defaults).
            if name ~= current and name:match("^.- %- %d+ %- .+$") then
                out[#out + 1] = name
            end
        end
        table.sort(out)
        return out
    end

    UIDropDownMenu_Initialize(copyDd, function(_, level)
        local others = listOtherChars()
        if #others == 0 then
            local info = UIDropDownMenu_CreateInfo()
            info.text = L.OPT_NO_OTHER_CHARS
            info.disabled = true
            info.notCheckable = true
            UIDropDownMenu_AddButton(info, level)
            return
        end
        for _, name in ipairs(others) do
            local info = UIDropDownMenu_CreateInfo()
            local display = ns.DisplayProfileName(name)
            info.text = display
            info.checked = selectedSource == name
            info.func = function()
                selectedSource = name
                UIDropDownMenu_SetText(copyDd, display)
                copyBtn:SetEnabled(true)
                deleteBtn:SetEnabled(true)
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    copyBtn:SetEnabled(false)
    deleteBtn:SetEnabled(false)

    local function clearSelection()
        selectedSource = nil
        UIDropDownMenu_SetText(copyDd, "")
        copyBtn:SetEnabled(false)
        deleteBtn:SetEnabled(false)
    end

    -- Reset the copy-from-character selection whenever the panel hides (Esc, X button,
    -- category switch). Avoids the next open showing a stale name pre-selected.
    panel:HookScript("OnHide", clearSelection)

    -- Copy + delete both run behind a popup confirmation. The copy wipes all of this
    -- character's profiles in one shot, so users get a chance to back out — same UX as
    -- delete's irreversible-data guard.
    StaticPopupDialogs["CONSUMABLE_TRACKER_COPY_PROFILE"] = StaticPopupDialogs["CONSUMABLE_TRACKER_COPY_PROFILE"]
        or {
            text = L.OPT_COPY_PROFILE_CONFIRM,
            button1 = ACCEPT,
            button2 = CANCEL,
            OnAccept = function(_, data)
                if not (data and data.source) then
                    return
                end
                local db = ConsumableTrackerAddon.db
                ---@type CTProfile?
                local source = db.profiles[data.source]
                if not source then
                    return
                end
                -- Owned deep copy so we never mutate source. AceDB strips default-matching
                -- keys on save → source may be sparse. Pre-2.x source has no config subtable
                -- (lived in per-char globals); includeSettings=ON lands on defaults until
                -- that char logs in and gets migrated.
                local payload = ns.Pure.DeepCopy(source)
                -- includeSettings OFF: keep this char's config; only profiles+specs change.
                if not data.includeSettings then
                    payload.config = ns.Pure.DeepCopy(db.profile.config)
                end
                -- Wipe + re-apply defaults so stripped-default keys land correctly on dst.
                -- Suppress callbacks; we fire ReloadActiveProfile manually after the merge.
                db:ResetProfile(true, true)
                local dst = db.profile
                local function merge(src, into)
                    for k, v in pairs(src) do
                        if type(v) == "table" and type(into[k]) == "table" then
                            merge(v, into[k])
                        else
                            into[k] = v
                        end
                    end
                end
                merge(payload, dst)
                ConsumableTrackerAddon:ReloadActiveProfile()
                -- Re-point LDBIcon at the new minimap subtable (its reference is now stale).
                LibStub("LibDBIcon-1.0"):Refresh("ConsumableTracker", db.profile.config.minimap)
                if data.onCopied then
                    data.onCopied()
                end
            end,
            timeout = 0,
            whileDead = true,
            hideOnEscape = true,
            preferredIndex = 3,
        }

    copyBtn:SetScript("OnClick", function()
        if not selectedSource then
            return
        end
        if InCombatLockdown() then
            ConsumableTrackerAddon:Print(L.ERR_SWITCH_PROFILE_COMBAT)
            return
        end
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        local dialog = StaticPopup_Show("CONSUMABLE_TRACKER_COPY_PROFILE", ns.DisplayProfileName(selectedSource))
        if dialog then
            dialog.data = {
                source = selectedSource,
                onCopied = clearSelection,
                includeSettings = includeBtn:GetChecked() == true,
            }
        end
    end)

    StaticPopupDialogs["CONSUMABLE_TRACKER_DELETE_PROFILE"] = StaticPopupDialogs["CONSUMABLE_TRACKER_DELETE_PROFILE"]
        or {
            text = L.OPT_DELETE_PROFILE_CONFIRM,
            button1 = ACCEPT,
            button2 = CANCEL,
            OnAccept = function(self, data)
                if data and data.name then
                    ConsumableTrackerAddon.db:DeleteProfile(data.name, true)
                    if data.onDeleted then
                        data.onDeleted()
                    end
                end
            end,
            timeout = 0,
            whileDead = true,
            hideOnEscape = true,
            preferredIndex = 3,
        }

    deleteBtn:SetScript("OnClick", function()
        if not selectedSource then
            return
        end
        local dialog = StaticPopup_Show("CONSUMABLE_TRACKER_DELETE_PROFILE", ns.DisplayProfileName(selectedSource))
        if dialog then
            dialog.data = { name = selectedSource, onDeleted = clearSelection }
        end
    end)

    -- ----- Profile list -----
    -- Same card chrome as the other sections (BackdropTemplate via addCard semantics). Header is
    -- updated dynamically by rebuild() to "Profiles for X (N)". UIPanelScrollFrameTemplate inside
    -- gives a native scrollbar. The list isn't large enough to warrant view recycling — rebuild()
    -- destroys + recreates rows on every change.
    local listFrame = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    listFrame:SetPoint("TOP", panel.lastAnchor, "BOTTOM", 0, -CARD_GAP_Y)
    listFrame:SetPoint("LEFT", panel, "LEFT", ns.layout.PANEL_LEFT_MARGIN, 0)
    listFrame:SetPoint("BOTTOM", panel, "BOTTOM", 0, 16)
    listFrame:SetWidth(PROFILES_LIST_W)
    if listFrame.SetBackdrop then
        listFrame:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true,
            tileSize = 16,
            edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        listFrame:SetBackdropColor(0, 0, 0, 0.25)
    end
    local listHeader = listFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    listHeader:SetPoint("TOPLEFT", listFrame, "TOPLEFT", CARD_INSET_X, -CARD_INSET_Y)
    listHeader:SetTextColor(1, 1, 1)
    panel.lastAnchor = listFrame

    local scrollFrame = CreateFrame("ScrollFrame", nil, listFrame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", listHeader, "BOTTOMLEFT", -4, -6)
    scrollFrame:SetPoint("BOTTOMRIGHT", listFrame, "BOTTOMRIGHT", -26, 6)

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    scrollChild:SetSize(1, 1)
    scrollFrame:SetScrollChild(scrollChild)
    scrollFrame:HookScript("OnSizeChanged", function(_, w)
        scrollChild:SetWidth(w)
    end)

    ---@type ProfileRowSlot[]
    local rowPool = {}

    function rebuild()
        local p = ConsumableTrackerAddon.db.profile
        local count = #p.profiles
        local canDelete = count > 1
        listHeader:SetText(
            string.format(L.OPT_PROFILES_FOR, ns.ColorCurrentPlayerName(UnitName("player") or "?"), count)
        )
        scrollChild:SetHeight(math.max(1, count * (PROFILES_ROW_H + PROFILES_ROW_GAP)))
        for index, entry in ipairs(p.profiles) do
            local slot = rowPool[index]
            if not slot then
                slot = createProfileRowSlot(scrollChild)
                rowPool[index] = slot
            end
            updateProfileRow(slot, index, entry, count, canDelete, entry.id == p.active, rebuild)
        end
        for i = count + 1, #rowPool do
            rowPool[i].row:Hide()
        end

        local available = ns.isDualSpecAvailable()
        local function setDdText(dd, spec)
            if not dd then
                return
            end
            local id = p.specProfiles[spec]
            local text = L.NO_PROFILE
            for _, e in ipairs(p.profiles) do
                if e.id == id then
                    text = e.name
                    break
                end
            end
            UIDropDownMenu_SetText(dd, text)
            -- Re-sync enable state on every refresh: catches C_SpecializationInfo populating after
            -- OnEnable, and the user purchasing dual spec mid-session.
            if available then
                UIDropDownMenu_EnableDropDown(dd)
                if dd.specLabel then
                    dd.specLabel:SetTextColor(1, 0.82, 0)
                end
            else
                UIDropDownMenu_DisableDropDown(dd)
                if dd.specLabel then
                    dd.specLabel:SetTextColor(0.5, 0.5, 0.5)
                end
            end
        end
        setDdText(primaryDd, 1)
        setDdText(secondaryDd, 2)

        if autoSwitchCb then
            autoSwitchCb:SetChecked(ConsumableTrackerAddon.db.profile.config.autoSwitchSpecOnProfile)
            autoSwitchCb:SetEnabled(available)
            if autoSwitchCb.label then
                autoSwitchCb.label:SetTextColor(available and 1 or 0.5, available and 1 or 0.5, available and 1 or 0.5)
            end
        end
    end

    -- ns.RefreshOptions (called by ReloadActiveConfig) walks all panels and runs their refreshers,
    -- so this rebuild fires whenever the active config changes from any surface while the panel is
    -- visible.
    addRefresher(panel, rebuild)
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
    profilesCategory = registerPanel(buildProfilesPanel(), rootCategory)
end

-- Tear down the per-row edit modal entirely. Called when entering another config surface so the
-- row modal's stale row reference can't get out of sync with the underlying profile. Delegates
-- to the addon method that all close paths share.
local function closeRowEditDialog()
    if ConsumableTrackerAddon.CloseRowEditDialog then
        ConsumableTrackerAddon:CloseRowEditDialog()
    end
end

-- Open the Profiles sub-category directly. Used by /ct profiles + the foldout dropdown's
-- "Manage profiles" entry.
function ns.OpenProfilesPanel()
    closeRowEditDialog()
    ns.BuildOptions()
    if profilesCategory then
        ---@cast profilesCategory SettingsCategory
        Settings.OpenToCategory(profilesCategory.ID or profilesCategory:GetID())
    end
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
    closeRowEditDialog()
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
