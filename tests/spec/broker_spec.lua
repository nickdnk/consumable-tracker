-- Small fixtures intentionally provide only fields consumed by the broker.
---@diagnostic disable: missing-fields
local ns = {}
for _, path in ipairs({ "stubs/wow.lua", "Locale/enUS.lua", "util.lua", "pure.lua", "broker.lua" }) do
    assert(loadfile(path))("ConsumableTracker", ns)
end

local function fixture()
    local state = {
        didLoad = true,
        bars = {},
        resolvedConfiguration = {},
        unknownRows = {},
    }
    for i = 1, 10 do
        state.resolvedConfiguration[i] = {
            name = "Consume " .. i,
            buffs = { { spell = { spellID = i } } },
            isSelected = true,
            isMissingOrBelowWarning = false,
        }
        state.bars[i] = { state = { duration = { duration = 600, expirationTime = 700 } } }
    end
    return state
end

local function snapshot(state, now, pending)
    return ns.Pure.BuildBrokerSnapshot(state, { remainingTimeWarning = 60 }, now or 100, pending or false)
end

describe("broker status snapshot", function()
    it("counts every present consume", function()
        local result = snapshot(fixture())
        assert.equals(10, result.present)
        assert.equals(10, result.total)
        assert.equals("ready", result.status)
    end)

    it("warns as timers expire even without visible frame updates", function()
        local state = fixture()
        state.bars[1].state.duration.expirationTime = 150
        local result = snapshot(state)
        assert.equals(10, result.present)
        assert.equals("warning", result.status)
        assert.equals(50, result.rows[1].remaining)
    end)

    it("uses per-row warning overrides, including zero", function()
        local state = fixture()
        state.bars[1].state.duration.expirationTime = 150
        state.resolvedConfiguration[1].warning = 0
        assert.equals("ready", snapshot(state).status)
        state.resolvedConfiguration[1].warning = 100
        assert.equals("warning", snapshot(state).status)
    end)

    it("makes missing consumes take precedence over warnings", function()
        local state = fixture()
        state.bars[1].state.duration.expirationTime = 150
        state.bars[2].state.duration = nil
        state.resolvedConfiguration[2].isMissingOrBelowWarning = true
        local result = snapshot(state)
        assert.equals(9, result.present)
        assert.equals(10, result.total)
        assert.equals("missing", result.status)
    end)

    it("treats expired readable timers as missing", function()
        local state = fixture()
        state.bars[1].state.duration.expirationTime = 100
        assert.equals("missing", snapshot(state).status)
    end)

    it("keeps unreadable auras unknown and preserves running timers", function()
        local state = fixture()
        assert.equals("ready", snapshot(state, 100, true).status)
        state.bars[1].state.duration.expirationTime = 100
        local result = snapshot(state, 100, true)
        assert.equals("unknown", result.status)
        assert.is_true(result.hasUnknown)
        assert.equals(9, result.present)
        state.bars[1].state.duration = nil
        state.unknownRows[1] = true
        assert.equals("unknown", snapshot(state).status)
    end)

    it("still knows expired weapon enchants are missing during aura restrictions", function()
        local state = fixture()
        state.resolvedConfiguration[1].enchantSlot = 16
        state.bars[1].state.duration.expirationTime = 100
        assert.equals("missing", snapshot(state, 100, true).status)
    end)

    it("excludes deselected rows and handles empty configurations", function()
        local state = fixture()
        state.resolvedConfiguration[1].isSelected = false
        assert.equals(9, snapshot(state).total)
        state.resolvedConfiguration = {}
        assert.equals(0, snapshot(state).total)
    end)

    it("uses stock targets for inventory-only rows", function()
        local state = fixture()
        local row = state.resolvedConfiguration[1]
        row.buffs = { { item = { itemID = 1 } } }
        row.minimum = 5
        row.totalItemCount = 5
        state.bars[1].state.duration = nil
        assert.equals("ready", snapshot(state).status)
        row.totalItemCount = 4
        assert.equals("warning", snapshot(state).status)
        row.totalItemCount = 0
        assert.equals("missing", snapshot(state).status)
    end)

    it("shows loading for pending config rebuilds", function()
        assert.is_true(snapshot(nil).loading)
        local state = fixture()
        state.pendingItems = { [1] = true }
        assert.is_true(snapshot(state).loading)
        state.pendingItems = nil
        state.initAfterCombatEnds = true
        assert.is_true(snapshot(state).loading)
    end)
end)

describe("broker publication", function()
    local originalLibStub, originalTicker, originalTime
    local originalPending, originalCombat
    local object, tick

    before_each(function()
        originalLibStub, originalTicker, originalTime = LibStub, C_Timer.NewTicker, GetTime
        originalCombat = InCombatLockdown
        _G.InCombatLockdown = function()
            return false
        end
        originalPending = ns.BrokerAurasPending
        _G.LibStub = function(name)
            assert.equals("LibDataBroker-1.1", name)
            return {
                NewDataObject = function(_, source, value)
                    assert.equals("ConsumableTracker Status", source)
                    object = value
                    return value
                end,
            }
        end
        C_Timer.NewTicker = function(seconds, callback)
            assert.equals(1, seconds)
            tick = callback
            return {}
        end
        _G.GetTime = function()
            return 100
        end
        ns.BrokerAurasPending = function()
            return false
        end
    end)

    after_each(function()
        _G.LibStub, C_Timer.NewTicker, _G.GetTime = originalLibStub, originalTicker, originalTime
        _G.InCombatLockdown = originalCombat
        ns.BrokerAurasPending = originalPending
    end)

    it("left-click toggles the list in Data Bar only mode; right-click opens settings", function()
        local shown, settingsOpened = false, false
        local addon = {
            addonState = fixture(),
            db = { profile = { config = { remainingTimeWarning = 60, mainVisibility = "databar" } } },
            frames = {
                mainConsumablesContainer = {
                    IsShown = function()
                        return shown
                    end,
                    Show = function()
                        shown = true
                    end,
                    Hide = function()
                        shown = false
                    end,
                },
            },
            OpenBlizzardSettings = function()
                settingsOpened = true
            end,
        }
        ns.InitializeStatusBroker(addon)
        object.OnClick(nil, "LeftButton")
        assert.is_true(shown)
        object.OnClick(nil, "LeftButton")
        assert.is_false(shown)
        object.OnClick(nil, "RightButton")
        assert.is_true(settingsOpened)
        assert.is_false(shown)
        assert.equals("databar", addon.db.profile.config.mainVisibility)
    end)

    it("refuses visibility changes in combat without stopping the broker", function()
        local shown, message = false, nil
        local addon = {
            addonState = fixture(),
            db = { profile = { config = { remainingTimeWarning = 60 } } },
            frames = {
                mainConsumablesContainer = {
                    IsShown = function()
                        return shown
                    end,
                    Show = function()
                        shown = true
                    end,
                },
            },
            Print = function(_, text)
                message = text
            end,
        }
        ns.InitializeStatusBroker(addon)
        _G.InCombatLockdown = function()
            return true
        end
        object.OnClick(nil, "LeftButton")
        assert.is_false(shown)
        assert.equals(ns.L.ERR_SHOWHIDE_COMBAT, message)
        tick()
        assert.equals("|cff33ff66Consumes: 10/10|r", object.text)
    end)

    it("ignores unused mouse buttons and clicks before the window is built", function()
        local addon = {
            addonState = fixture(),
            db = { profile = { config = { remainingTimeWarning = 60 } } },
        }
        ns.InitializeStatusBroker(addon)
        assert.has_no_error(function()
            object.OnClick(nil, "LeftButton")
        end)
        assert.has_no_error(function()
            object.OnClick(nil, "MiddleButton")
        end)
    end)

    it("publishes green/orange/red counts and tooltip durations through its own ticker", function()
        local addon = {
            addonState = fixture(),
            db = { profile = { config = { remainingTimeWarning = 60 } } },
            OpenBlizzardSettings = function() end,
        }
        addon.addonState.bars[1].state.charges = { remaining = 0, maximum = 0 }
        addon.addonState.resolvedConfiguration[1].totalItemCount = 9
        addon.addonState.bars[3].state.charges = { remaining = 2, maximum = 5 }
        ns.InitializeStatusBroker(addon)
        assert.equals("|cff33ff66Consumes: 10/10|r", object.text)
        addon.addonState.bars[1].state.duration.expirationTime = 150
        tick()
        assert.equals("|cffff9900Consumes: 10/10|r", object.text)
        addon.addonState.bars[2].state.duration = nil
        addon.addonState.resolvedConfiguration[2].isMissingOrBelowWarning = true
        tick()
        assert.equals("|cffff3333Consumes: 9/10|r", object.text)

        local rows = {}
        local tip = {
            ClearLines = function()
                rows = {}
            end,
            AddLine = function() end,
            AddDoubleLine = function(_, name, detail)
                rows[#rows + 1] = { name, detail }
            end,
            GetOwner = function()
                return nil
            end,
        }
        object.OnTooltipShow(tip)
        assert.equals(10, #rows)
        assert.equals("Consume 1", rows[1][1])
        assert.is_not_nil(rows[1][2]:find(ns.utils.FormatDuration(50), 1, true))
        assert.is_not_nil(rows[1][2]:find(string.format(ns.L.BROKER_STOCK, 9), 1, true))
        assert.is_nil(rows[1][2]:find("(0/0)", 1, true))
        assert.is_not_nil(rows[3][2]:find("(2/5)", 1, true))
    end)
end)
