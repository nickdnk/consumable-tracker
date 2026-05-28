---@type string, table
local addonName, ns = ...
local L = ns.L

-- Seed for a new profile: "copy" = current profile's buffs, "defaults" = class defaults, "blank" = empty.
---@alias ProfileSeed 'copy'|'defaults'|'blank'

---@return boolean
function ConsumableTrackerAddon:IsManageDialogOpen()
    return self.frames ~= nil and self.frames.manageWidget ~= nil
end

-- Release the AceGUI manage-profiles dialog if open. Safe to call repeatedly (clears the ref first).
function ConsumableTrackerAddon:CloseManageConfigsDialog()
    local widget = self.frames and self.frames.manageWidget
    if widget then
        self.frames.manageWidget = nil
        self.frames.manageRefresh = nil
        LibStub("AceGUI-3.0"):Release(widget)
    end
end

-- AceGUI manage-profiles window: a create section (name + seed + create) on top, then a scrollable
-- list of profiles each with rename (edit box, enter to apply) + delete (disabled at one profile).
-- Cross-character copying is separate (AceDBOptions profiles tab). Combat closes it.
function ConsumableTrackerAddon:ShowManageConfigsDialog()
    if InCombatLockdown() then
        self:Print(L.ERR_SWITCH_PROFILE_COMBAT)
        return
    end
    if self.frames.manageWidget then
        return
    end
    if self:IsEditModeActive() then
        self:ToggleEditMode()
    end
    local AceGUI = LibStub("AceGUI-3.0")
    local frame = AceGUI:Create("Frame")
    frame:SetTitle(L.MANAGE_PROFILES)
    frame:SetLayout("Fill") -- the scroll fills the window; create + header + rows live inside it
    frame:SetWidth(520)
    frame:SetHeight(440)
    -- Clamp how far the window can be resized (width and height). SetResizeBounds on newer clients,
    -- SetMinResize/SetMaxResize on Classic/TBC.
    local f = frame.frame
    if f.SetResizeBounds then
        f:SetResizeBounds(560, 380, 700, 700)
    else
        f:SetMinResize(560, 380)
        f:SetMaxResize(700, 700)
    end
    self.frames.manageWidget = frame
    frame:SetCallback("OnClose", function()
        ConsumableTrackerAddon:CloseManageConfigsDialog()
    end)
    -- ESC closes the window (consume ESC, let other keys through for the edit boxes).
    f:EnableKeyboard(true)
    f:SetScript("OnKeyDown", function(self, key)
        if key == "ESCAPE" then
            self:SetPropagateKeyboardInput(false)
            ConsumableTrackerAddon:CloseManageConfigsDialog()
        else
            self:SetPropagateKeyboardInput(true)
        end
    end)

    local specMenu = type(GetActiveTalentGroup) == "function"
    ---@type ProfileSeed
    local selectedSeed = "copy"
    -- Row callbacks call rebuildRows() to re-render after a change. Forward-declared so the create
    -- section's callbacks can reference it.
    local rebuildRows

    -- The ScrollFrame must be the Fill child of the frame to lay out its contents; everything
    -- (create section, header, rows) goes inside it.
    local scroll = AceGUI:Create("ScrollFrame")
    scroll:SetLayout("List")
    frame:AddChild(scroll)

    ---@param parent table  -- AceGUI container widget
    ---@param text string
    ---@param width number
    local function headerLabel(parent, text, width)
        local lbl = AceGUI:Create("Label")
        lbl:SetText(text)
        lbl:SetWidth(width)
        lbl:SetColor(1, 0.82, 0)
        parent:AddChild(lbl)
    end

    -- A P/S spec toggle: checked = this profile is bound to that spec. Toggling reassigns (one profile
    -- per spec, one spec per profile), so the rows are rebuilt to reflect it.
    ---@param row table  -- AceGUI row container
    ---@param spec integer  -- 1 = primary, 2 = secondary
    ---@param label string
    ---@param tooltip string
    ---@param id integer  -- config id
    local function specToggle(row, spec, label, tooltip, id)
        local toggle = AceGUI:Create("CheckBox")
        toggle:SetLabel(label)
        toggle:SetWidth(44)
        toggle:SetValue(ConsumableTrackerAddon.db.profile.specProfiles[spec] == id)
        toggle:SetCallback("OnValueChanged", function()
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            ConsumableTrackerAddon:AssignSpecProfile(spec, id)
            rebuildRows()
        end)
        toggle:SetCallback("OnEnter", function(widget)
            GameTooltip:SetOwner(widget.frame, "ANCHOR_RIGHT")
            GameTooltip:SetText(tooltip)
            GameTooltip:Show()
        end)
        toggle:SetCallback("OnLeave", GameTooltip_Hide)
        row:AddChild(toggle)
    end

    -- Small reorder arrow. AceGUI's Icon anchors its image to the top and reserves a label strip,
    -- which leaves dead space in the hitbox; we recenter the image and drop the label so the clickable
    -- box matches the texture. Built-in hover highlight; desaturated + no-op at the clamp ends.
    ---@param parent table  -- AceGUI container widget
    ---@param texture string
    ---@param enabled boolean
    ---@param delta integer  -- -1 up, +1 down
    ---@param id integer  -- config id
    local function arrow(parent, texture, enabled, delta, id)
        local icon = AceGUI:Create("Icon")
        icon:SetImageSize(16, 16)
        icon:SetWidth(16)
        icon:SetHeight(16)
        icon:SetImage(texture)
        icon.label:SetText("")
        icon.label:SetHeight(0)
        icon.image:ClearAllPoints()
        icon.image:SetPoint("CENTER")
        icon.image:SetDesaturated(not enabled)
        icon:SetCallback("OnClick", function()
            if enabled then
                PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
                ConsumableTrackerAddon:MoveConfig(id, delta)
                rebuildRows()
            end
        end)
        parent:AddChild(icon)
    end

    -- Re-render the scroll: create section, column headers, then a row per profile.
    local function buildRows()
        scroll:ReleaseChildren()
        local p = ConsumableTrackerAddon.db.profile
        local count = #p.profiles
        local canDelete = count > 1
        -- Put the AceGUI status bar (bottom strip, left of the close button) to use.
        frame:SetStatusText(
            string.format(L.CURRENT_PROFILE, ns.getActiveProfile().name) .. string.format("  (%d)", count)
        )

        -- Create section.
        local create = AceGUI:Create("InlineGroup")
        create:SetTitle(L.NEW_PROFILE)
        create:SetFullWidth(true)
        create:SetLayout("Flow")
        scroll:AddChild(create)

        local nameBox = AceGUI:Create("EditBox")
        nameBox:SetLabel(L.NEW_PROFILE_PROMPT)
        nameBox:SetWidth(220)
        nameBox:DisableButton(true)
        nameBox:SetMaxLetters(64)
        create:AddChild(nameBox)

        local seedDropdown = AceGUI:Create("Dropdown")
        seedDropdown:SetLabel(L.SEED_LABEL)
        seedDropdown:SetWidth(200)
        seedDropdown:SetList({ copy = L.SEED_COPY, defaults = L.SEED_DEFAULTS, blank = L.SEED_BLANK }, {
            "copy",
            "defaults",
            "blank",
        })
        seedDropdown:SetValue(selectedSeed)
        seedDropdown:SetCallback("OnValueChanged", function(_, _, value)
            selectedSeed = value
        end)
        create:AddChild(seedDropdown)

        local function submitCreate()
            local name = nameBox:GetText()
            name = name and name:gsub("^%s+", ""):gsub("%s+$", "") or ""
            if name ~= "" then
                PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
                ConsumableTrackerAddon:CreateConfig(name, selectedSeed) -- refreshes via ReloadActiveConfig
            end
        end
        nameBox:SetCallback("OnEnterPressed", submitCreate)

        local createBtn = AceGUI:Create("Button")
        createBtn:SetText(ACCEPT)
        createBtn:SetWidth(120)
        createBtn:SetCallback("OnClick", submitCreate)
        create:AddChild(createBtn)

        -- Column headers (widths match the row widgets).
        local header = AceGUI:Create("SimpleGroup")
        header:SetFullWidth(true)
        header:SetLayout("Flow")
        headerLabel(header, L.SELECT, 90)
        headerLabel(header, L.COL_NAME, 160)
        if specMenu then
            headerLabel(header, "P", 44)
            headerLabel(header, "S", 44)
        end
        headerLabel(header, DELETE, 80)
        headerLabel(header, L.COL_ORDER, 36)
        scroll:AddChild(header)

        for index, entry in ipairs(p.profiles) do
            local id = entry.id
            local row = AceGUI:Create("SimpleGroup")
            row:SetFullWidth(true)
            row:SetLayout("Flow")

            local select = AceGUI:Create("Button")
            select:SetText(L.SELECT)
            select:SetWidth(90)
            select:SetDisabled(id == p.active)
            select:SetCallback("OnClick", function()
                PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
                ConsumableTrackerAddon:SetActiveConfig(id) -- triggers manageRefresh via ReloadActiveConfig
            end)
            row:AddChild(select)

            local edit = AceGUI:Create("EditBox")
            edit:SetText(entry.name)
            edit:SetWidth(160)
            edit:SetCallback("OnEnterPressed", function(_, _, value)
                value = value and value:gsub("^%s+", ""):gsub("%s+$", "") or ""
                if value ~= "" and value ~= entry.name then
                    ConsumableTrackerAddon:RenameConfig(id, value)
                    rebuildRows()
                end
            end)
            row:AddChild(edit)

            if specMenu then
                specToggle(row, 1, "P", L.SPEC_MAKE_PRIMARY, id)
                specToggle(row, 2, "S", L.SPEC_MAKE_SECONDARY, id)
            end

            local del = AceGUI:Create("Button")
            del:SetText(DELETE)
            del:SetWidth(80)
            del:SetDisabled(not canDelete)
            del:SetCallback("OnClick", function()
                PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
                ConsumableTrackerAddon:DeleteConfig(id)
                rebuildRows()
            end)
            row:AddChild(del)

            local arrows = AceGUI:Create("SimpleGroup")
            arrows:SetLayout("List")
            arrows:SetWidth(20)
            arrows:SetHeight(34)
            arrow(arrows, "Interface\\ChatFrame\\UI-ChatIcon-ScrollUp-Up", index > 1, -1, id)
            arrow(arrows, "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up", index < count, 1, id)
            row:AddChild(arrows)

            scroll:AddChild(row)
        end
        scroll:DoLayout()
    end
    rebuildRows = buildRows
    -- Let external active-config changes (e.g. switching via the header dropdown) refresh this list.
    self.frames.manageRefresh = rebuildRows

    buildRows()
end
