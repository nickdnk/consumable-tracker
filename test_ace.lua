local AceGUI = LibStub("AceGUI-3.0")

function ConsumableTrackerAddon:OpenAceSettings()
    -- Create the main window (using "List" layout for vertical stacking)
    local frame = AceGUI:Create("Frame")
    frame:SetTitle("My Addon Configuration")
    frame:SetLayout("List") -- Use "List" to stack children vertically
    frame.frame:SetParent(UIParent)
    frame.frame:SetSize(500, 300)
    frame:Show()
    frame:EnableResize(false)

    -- Try to hide the "Okay" button by searching for it among children
    for _, child in ipairs({ frame.frame:GetChildren() }) do
        if child:IsObjectType("Button") then
            child:Hide()
            child:SetParent(nil)
            child:SetScript("OnClick", nil)
        end
    end

    -- Create a container for the content (EditBox)
    local contentGroup = AceGUI:Create("SimpleGroup")
    contentGroup:SetFullWidth(true)
    contentGroup:SetHeight(250)
    contentGroup:SetLayout("Fill") -- Fill the container
    frame:AddChild(contentGroup)

    -- Create the MultiLineEditBox (takes up most of the frame space)
    local editBox = AceGUI:Create("MultiLineEditBox")
    editBox:SetLabel("Edit your config:")
    editBox:SetNumLines(20)
    editBox:SetFullWidth(true)
    editBox:SetFullHeight(true)
    editBox:DisableButton(true)

    -- Optional: handle text input
    editBox:SetCallback("OnTextChanged", function(widget, event, text)
        print("Current text:", text)
    end)

    -- Add the MultiLineEditBox to the content container
    contentGroup:AddChild(editBox)

    -- Create a container for the button below the edit box
    local buttonContainer = AceGUI:Create("SimpleGroup")
    buttonContainer:SetFullWidth(true)
    buttonContainer:SetHeight(60)
    buttonContainer:SetLayout("Flow") -- Use Flow layout to handle button position
    frame:AddChild(buttonContainer)

    -- Create the button
    local button = AceGUI:Create("Button")
    button:SetText("Click Me")
    button:SetFullWidth(true) -- Make the button full width
    button:SetCallback("OnClick", function()
        print("Button clicked")
    end)

    -- Create the button
    local label = AceGUI:Create("Label")
    label:SetText("Label")

    -- Add the button to the button container
    buttonContainer:AddChild(button)
    buttonContainer:AddChild(label)
end

local c = {
    {
      -- The name of the row - used only when the buff is inactive and references more than one item or buff
      name = "Demon Armor",
      -- The buffs to track on this row.
      buffs = {
        11735 -- rank 5
      },
      -- custom 120 warning for this row, overriding the global default
      warning = 120
    },
    {
      name = "Defense Elixirs",
      items = {
        13445, -- Superior Defense
        8951, -- Greater Defense
        5997 -- Minor Defense
      }
    }
  }
