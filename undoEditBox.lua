---@class UndoEditBox : Frame,BackdropTemplate
---@field undoStack table<integer,string>
---@field previousText string
---@field previousCursor integer
---@field previousOffset number
---@field undoTimer FunctionContainer?
---@field isUndoing boolean
---@field editBox EditBox
---@field SetTextChangedHandler fun(callback: fun(text: string))
---@field KillTimer fun()
---@field ResetForReuse fun(newText: string)  @reset editbox text + undo stack between opens

---@type string
local _, ns = ...

---@type ConsumableTrackerUtils
local utils = ns.utils

---@param parent Frame
---@param topAnchor table  Anchor point for top edge: { point, relativeTo, relativePoint, x, y }
---@param bottomAnchor table  Anchor point for bottom edge: { point, relativeTo, relativePoint, x, y }
---@param initialText string
---@return UndoEditBox
function ns.CreateUndoEditBox(parent, topAnchor, bottomAnchor, initialText)
    local borderWidth = 2

    ---@type UndoEditBox
    local scrollContainer = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    scrollContainer:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 12,
        insets = { left = borderWidth, right = borderWidth, top = borderWidth, bottom = borderWidth },
    })
    -- Full alpha so the background reads as one solid block. At 0.8 the area outside the
    -- editbox's own 1.0-alpha backdrop looked translucent on TBC, making only the text region
    -- appear "fully black".
    scrollContainer:SetBackdropColor(0, 0, 0, 1)
    scrollContainer:SetClipsChildren(true)

    -- you should think we could do this outside creating the frame, but it has to be done before adding the scroll children
    scrollContainer:SetPoint("TOPLEFT", topAnchor, "BOTTOMLEFT", 20, -18)
    scrollContainer:SetPoint("BOTTOMRIGHT", bottomAnchor, "BOTTOMRIGHT", -20, 60)

    local border = CreateFrame("Frame", nil, scrollContainer, "BackdropTemplate")
    border:SetPoint("TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", 1, -1)
    border:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
    })
    border:SetBackdropColor(0.1, 0.1, 0.1, 1)

    scrollContainer:SetFrameLevel(border:GetFrameLevel() + 1)

    scrollContainer.previousCursor = 0
    scrollContainer.previousOffset = 0
    scrollContainer.previousText = ""
    scrollContainer.isUndoing = false
    scrollContainer.undoStack = {}

    local didLoad = false
    local handlers = {}

    ---@param cb fun(text:string)
    function scrollContainer.SetTextChangedHandler(cb)
        handlers[#handlers + 1] = cb
    end

    function scrollContainer.KillTimer()
        if scrollContainer.undoTimer then
            scrollContainer.undoTimer:Cancel()
            scrollContainer.undoTimer = nil
        end
    end

    local scrollFrame = CreateFrame("ScrollFrame", nil, scrollContainer, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", borderWidth, -borderWidth)
    scrollFrame:SetPoint("BOTTOMRIGHT", -(borderWidth + 23), borderWidth)
    -- Paint the viewport itself black. The editBox's own backdrop only covers its sized
    -- area; when the text is short the empty bottom of the viewport otherwise shows
    -- scrollFrame's transparent default chrome instead of solid dark.
    local scrollBg = scrollFrame:CreateTexture(nil, "BACKGROUND")
    scrollBg:SetAllPoints(scrollFrame)
    scrollBg:SetColorTexture(0, 0, 0, 1)

    local editBox = CreateFrame("EditBox", nil, scrollFrame, "BackdropTemplate")
    scrollContainer.editBox = editBox

    ---@param newText string
    function scrollContainer.ResetForReuse(newText)
        scrollContainer.KillTimer()
        scrollContainer.undoStack = {}
        scrollContainer.isUndoing = false
        scrollContainer.previousText = newText
        scrollContainer.previousCursor = 0
        scrollContainer.previousOffset = 0
        editBox:SetText(newText)
        editBox:ClearFocus()
        editBox:SetCursorPosition(0)
        -- Reset scroll after the editbox finishes laying out the new text (the EditBox's
        -- content height isn't authoritative immediately after SetText).
        C_Timer.After(0, function()
            scrollFrame:SetVerticalScroll(0)
        end)
    end
    editBox:SetSize(scrollFrame:GetWidth(), scrollFrame:GetHeight())
    editBox:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = nil,
        tile = false,
        tileSize = 0,
        edgeSize = 0,
        insets = { left = 0, right = 0, top = 0, bottom = 0 },
    })
    editBox:SetBackdropColor(0, 0, 0, 1)
    editBox:SetMultiLine(true)
    editBox:SetAutoFocus(false)
    editBox:SetTextInsets(10, 10, 10, 10)
    editBox:SetText(initialText)

    scrollFrame:SetScrollChild(editBox)

    -- Allow tab and shift-tab for editing as well as ctrl-z.
    editBox:SetScript("OnKeyDown", function(self, key)
        if key == "ESCAPE" then
            self:ClearFocus()
        elseif key == "TAB" then
            if IsShiftKeyDown() then
                local cursor, text = self:GetCursorPosition(), self:GetText()
                if cursor >= 2 and self:GetText():sub(cursor - 1, cursor) == "  " then
                    self:SetText(text:sub(1, cursor - 2) .. text:sub(cursor + 1))
                    self:SetCursorPosition(cursor - 2)
                end
            else
                self:Insert("  ")
            end
        elseif IsControlKeyDown() and key == "Z" then
            if scrollContainer.isUndoing then
                return
            end
            if scrollContainer.undoTimer then
                scrollContainer.undoTimer:Cancel()
            end
            if #scrollContainer.undoStack > 0 then
                scrollContainer.isUndoing = true
                local previous = table.remove(scrollContainer.undoStack, #scrollContainer.undoStack)
                self:SetText(previous.text)
                -- async move cursor and offset as we need to wait for the text to draw
                -- In the meantime, ignore any OnTextChanged events as these would be coming from the actual
                -- undo, and undo changes should not go on the stack.
                ---In order for scrolling to correctly work, this needs a bit more of a delay than 0.
                C_Timer.After(0.01, function()
                    scrollFrame:SetVerticalScroll(previous.scrollOffset)
                    self:SetCursorPosition(previous.cursor)

                    -- If we add changes are pushing back on the stack, we want to make sure our new "current state"
                    -- gets updated to the state we just popped back to.
                    scrollContainer.previousText = previous.text
                    scrollContainer.previousCursor = previous.cursor
                    scrollContainer.previousOffset = previous.scrollOffset
                    scrollContainer.isUndoing = false
                end)
            end
        end
    end)

    --- This scrolls up and down when moving the cursor.
    --- height arg is line height
    editBox:SetScript("OnCursorChanged", function(_, _, y, _, height)
        if not scrollContainer.isUndoing then
            local positiveYOffset, scrollFrameHeight, scrollOffset =
                -y, scrollFrame:GetHeight(), scrollFrame:GetVerticalScroll()

            if (scrollOffset + scrollFrameHeight) < (positiveYOffset + (height * 2)) then
                scrollFrame:SetVerticalScroll((positiveYOffset - scrollFrameHeight) + (height * 2) + 15)
            elseif positiveYOffset <= scrollOffset - height then
                scrollFrame:SetVerticalScroll(positiveYOffset)
            elseif positiveYOffset == 0 then
                scrollFrame:SetVerticalScroll(0)
            end

            -- if someone only moves the cursor but does not change the text (which would trigger undoTimer)
            -- we want to update the previous state. The problem is that this method is always called *before*
            -- OnTextChanged if you change the text. We also ignore this when popping back through the undo stack.
            C_Timer.After(0, function()
                if not scrollContainer.undoTimer then
                    scrollContainer.previousCursor = editBox:GetCursorPosition()
                    scrollContainer.previousOffset = scrollFrame:GetVerticalScroll()
                end
            end)
        end
    end)

    editBox:SetScript("OnTextChanged", function(self, isUserInput)
        local textChanged = scrollContainer.previousText ~= self:GetText()

        if not scrollContainer.isUndoing and textChanged then
            if isUserInput then
                -- Only user-input should push onto the undo stack.
                if not scrollContainer.undoTimer then
                    local change = {
                        text = scrollContainer.previousText,
                        cursor = scrollContainer.previousCursor,
                        scrollOffset = scrollContainer.previousOffset,
                    }

                    table.insert(scrollContainer.undoStack, change)
                    if #scrollContainer.undoStack > 50 then
                        table.remove(scrollContainer.undoStack, 1)
                    end
                end
            end

            scrollContainer.previousText = self:GetText()
            scrollContainer.previousCursor = self:GetCursorPosition()
            scrollContainer.previousOffset = scrollFrame:GetVerticalScroll()

            -- Debounce when we want to create the next "save point"
            if scrollContainer.undoTimer then
                scrollContainer.undoTimer:Cancel()
            end
            scrollContainer.undoTimer = C_Timer.NewTimer(0.1, function()
                scrollContainer.undoTimer = nil
            end)
        end

        if didLoad and textChanged then
            for _, handler in ipairs(handlers) do
                handler(self:GetText())
            end
        end
    end)

    C_Timer.After(0, function()
        scrollFrame:SetVerticalScroll(0) -- scroll to top, or the text field starts at the bottom.
        didLoad = true -- prevents calling textChanged when the frame loads.
    end)

    --[[ if ElvUI then
        local E = unpack(ElvUI)
        local S = E:GetModule("Skins")
        S:HandleFrame(scrollContainer)
        S:HandleFrame(editBox)
        S:HandleFrame(scrollFrame)
    end]]

    editBox:SetFont(utils.SpaceMono, 10, "")
    editBox:SetTextColor(1, 1, 1, 1)

    return scrollContainer
end
