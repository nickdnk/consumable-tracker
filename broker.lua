local _, ns = ...
local L = ns.L

local COLORS = {
    ready = "|cff33ff66",
    warning = "|cffff9900",
    missing = "|cffff3333",
    unknown = "|cffaaaaaa",
}

---@param addon ConsumableTrackerAddon
function ns.InitializeStatusBroker(addon)
    local tooltip, tooltipOwner
    local snapshot
    local labels = {
        ready = L.BROKER_READY,
        warning = L.BROKER_WARNING,
        missing = L.BROKER_MISSING,
        unknown = L.BROKER_UNKNOWN,
    }

    local function drawTooltip(tip)
        tip:ClearLines()
        tip:AddLine(L.BROKER_TITLE)
        if snapshot.loading then
            tip:AddLine(L.BROKER_LOADING, 0.7, 0.7, 0.7)
        elseif snapshot.total == 0 then
            tip:AddLine(L.BROKER_EMPTY, 0.7, 0.7, 0.7)
        else
            for _, row in ipairs(snapshot.rows) do
                local detail = labels[row.status]
                if row.remaining and row.remaining > 0 then
                    detail = detail .. " - " .. ns.utils.FormatDuration(math.ceil(row.remaining))
                end
                if row.charges and row.charges.maximum > 0 and row.remaining and row.remaining > 0 then
                    detail = detail .. string.format(" (%d/%d)", row.charges.remaining, row.charges.maximum)
                end
                if row.count ~= nil then
                    detail = detail .. string.format(L.BROKER_STOCK, row.count)
                end
                tip:AddDoubleLine(row.name, COLORS[row.status] .. detail .. "|r", 1, 1, 1)
            end
        end
        tip:AddLine(" ")
        tip:AddLine(L.BROKER_CLICK_HINT, 0.8, 0.8, 0.8)
    end

    local broker = LibStub("LibDataBroker-1.1"):NewDataObject("ConsumableTracker Status", {
        type = "data source",
        label = L.BROKER_TITLE,
        icon = ns.icons.BRAND,
        OnClick = function(_, button)
            if button == "RightButton" then
                addon:OpenBlizzardSettings()
                return
            end
            if button ~= "LeftButton" then
                return
            end
            if InCombatLockdown() then
                addon:Print(L.ERR_SHOWHIDE_COMBAT)
                return
            end
            local frame = addon.frames and addon.frames.mainConsumablesContainer
            if not frame then
                return
            end
            if frame:IsShown() then
                frame:Hide()
            else
                frame:Show()
            end
        end,
        OnTooltipShow = function(tip)
            snapshot = ns.Pure.BuildBrokerSnapshot(
                addon.addonState,
                addon.db.profile.config,
                GetTime(),
                ns.BrokerAurasPending()
            )
            tooltip, tooltipOwner = tip, tip:GetOwner()
            drawTooltip(tip)
        end,
    })

    -- Independent of the main window so Data Bar only mode keeps counting down.
    -- LDB only notifies displays when the published text changes.
    local function refresh()
        snapshot =
            ns.Pure.BuildBrokerSnapshot(addon.addonState, addon.db.profile.config, GetTime(), ns.BrokerAurasPending())
        local text
        if snapshot.loading then
            text = L.BROKER_LOADING
        elseif snapshot.total == 0 then
            text = L.BROKER_EMPTY
        else
            text = string.format(L.BROKER_SUMMARY, snapshot.present, snapshot.total)
            if snapshot.hasUnknown then
                text = text .. " (?)"
            end
        end
        broker.text = COLORS[snapshot.status] .. text .. "|r"
        if tooltip and tooltip:IsShown() and tooltip:GetOwner() == tooltipOwner then
            drawTooltip(tooltip)
            tooltip:Show()
        else
            tooltip, tooltipOwner = nil, nil
        end
    end

    refresh()
    addon.statusBrokerTicker = C_Timer.NewTicker(1, refresh)
end
