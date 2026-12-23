-- Tests for Pure.ComputeBuffState — buff state builder extracted from setBuffTimer.

local ns = {}
local function loadModule(path)
    local loader = assert(loadfile(path))
    return loader("ConsumableTracker", ns)
end
loadModule("stubs/wow.lua")
loadModule("Locale/enUS.lua")
loadModule("util.lua")
loadModule("pure.lua")
---@diagnostic disable-next-line: missing-fields
_G.ConsumableTrackerAddon = {}
loadModule("protections.lua")
local Pure = ns.Pure

-- Real protections.lua: [28511] = Major Fire Protection (TBC), school=Fire, min=2800, max=4000.
local FIRE_SPELL_ID = 28511

---@param opts { name:string?, icon:integer?, duration:number?, expirationTime:number?, spellId:integer? }
---@return AuraData
local function makeAura(opts)
    return {
        name = opts.name or "Buff",
        icon = opts.icon or 999,
        duration = opts.duration or 30,
        expirationTime = opts.expirationTime or 100,
        spellId = opts.spellId or 1,
    }
end

---@param spellId integer
---@return ResolvedBuff
local function spellOnlyBuff(spellId)
    return {
        spell = { spellID = spellId },
        item = nil,
        isMultiItem = false,
        row = 1,
    }
end

---@param spellId integer
---@param item ResolvedItem
---@return ResolvedBuff
local function singleItemBuff(spellId, item)
    return {
        spell = { spellID = spellId },
        item = item,
        isMultiItem = false,
        row = 1,
    }
end

---@param spellId integer
---@param items ResolvedItem[]
---@return ResolvedBuff
local function multiItemBuff(spellId, items)
    return {
        spell = { spellID = spellId },
        item = items,
        isMultiItem = true,
        row = 1,
    }
end

---@param buff ResolvedBuff
---@param name string?
---@return ResolvedRow
local function makeRow(buff, name)
    return {
        name = name or "Row",
        buffs = { buff },
        enchantSlot = nil,
        warning = nil,
        isSelected = true,
        isMissingOrBelowWarning = false,
        clickable = true,
    }
end

describe("Pure.ComputeBuffState", function()
    describe("icon and name", function()
        it("uses aura icon/name for spell-only buff", function()
            local buff = spellOnlyBuff(1)
            local r = Pure.ComputeBuffState(makeRow(buff), buff, makeAura({ name = "Kings", icon = 555 }), nil, 70)
            assert.equals("Kings", r.state.name)
            assert.equals(555, r.state.icon)
        end)
        it("uses item icon/name for single-item buff", function()
            ---@type ResolvedItem
            local item = { itemID = 1, name = "Stone", icon = 700, count = 0 }
            local buff = singleItemBuff(1, item)
            local r = Pure.ComputeBuffState(makeRow(buff), buff, makeAura({}), nil, 70)
            assert.equals("Stone", r.state.name)
            assert.equals(700, r.state.icon)
        end)
        it("derives multi-item icon/name from resolvedRow", function()
            local items = {
                { itemID = 1, name = "A", icon = 800, count = 0 },
                { itemID = 2, name = "B", icon = 801, count = 0 },
            }
            local buff = multiItemBuff(1, items)
            local r = Pure.ComputeBuffState(makeRow(buff, "Combined"), buff, makeAura({}), nil, 70)
            assert.equals(800, r.state.icon)
            assert.equals("Combined", r.state.name)
        end)
    end)

    describe("duration and charges", function()
        it("sets fullBar when duration == 0", function()
            local buff = spellOnlyBuff(1)
            local r = Pure.ComputeBuffState(makeRow(buff), buff, makeAura({ duration = 0 }), nil, 70)
            assert.is_true(r.state.fullBar)
            assert.is_nil(r.state.duration)
            assert.is_nil(r.state.charges)
        end)
        it("sets duration and zero charges when duration > 0", function()
            local buff = spellOnlyBuff(1)
            local r =
                Pure.ComputeBuffState(makeRow(buff), buff, makeAura({ duration = 30, expirationTime = 130 }), nil, 70)
            assert.is_nil(r.state.fullBar)
            assert.equals(30, r.state.duration.duration)
            assert.equals(130, r.state.duration.expirationTime)
            assert.equals(0, r.state.charges.maximum)
            assert.equals(0, r.state.charges.remaining)
        end)
    end)

    describe("protection (potion)", function()
        it("returns zero protection when no potion mapped", function()
            local buff = spellOnlyBuff(1)
            local r = Pure.ComputeBuffState(makeRow(buff), buff, makeAura({}), nil, 70)
            assert.equals(0, r.state.protection.min)
            assert.equals(0, r.state.protection.max)
            assert.equals(0, r.state.protection.average)
            assert.equals(0, r.state.protection.absorbed)
            assert.is_false(r.shouldResetAbsorbed)
        end)

        it("resets absorbed when no prior state", function()
            local buff = spellOnlyBuff(FIRE_SPELL_ID)
            local r =
                Pure.ComputeBuffState(makeRow(buff), buff, makeAura({ duration = 30, expirationTime = 100 }), nil, 70)
            assert.is_true(r.shouldResetAbsorbed)
            assert.equals(0, r.absorbedAfter)
            assert.equals(0, r.state.protection.absorbed)
            assert.equals(2800, r.state.protection.min)
            assert.equals(4000, r.state.protection.max)
            assert.equals(3400, r.state.protection.average)
        end)

        it("resets absorbed when fresh aura applied (full duration remaining)", function()
            -- expiration - now >= duration → freshly applied
            local buff = spellOnlyBuff(FIRE_SPELL_ID)
            local r =
                Pure.ComputeBuffState(makeRow(buff), buff, makeAura({ duration = 30, expirationTime = 100 }), 500, 70)
            assert.is_true(r.shouldResetAbsorbed)
            assert.equals(0, r.absorbedAfter)
            assert.equals(0, r.state.protection.absorbed)
        end)

        it("preserves absorbed when buff already running", function()
            -- expiration - now < duration → already ticking
            local buff = spellOnlyBuff(FIRE_SPELL_ID)
            local r =
                Pure.ComputeBuffState(makeRow(buff), buff, makeAura({ duration = 30, expirationTime = 90 }), 500, 70)
            assert.is_false(r.shouldResetAbsorbed)
            assert.equals(500, r.absorbedAfter)
            assert.equals(500, r.state.protection.absorbed)
        end)

        it("uses 50ms grace window", function()
            -- expiration + 0.050 - now exactly == duration → reset
            local buff = spellOnlyBuff(FIRE_SPELL_ID)
            local r =
                Pure.ComputeBuffState(makeRow(buff), buff, makeAura({ duration = 30, expirationTime = 99.96 }), 500, 70)
            assert.is_true(r.shouldResetAbsorbed)
        end)
    end)

    describe("baseline state fields", function()
        it("always sets white textColor and desaturateIcon false", function()
            local buff = spellOnlyBuff(1)
            local r = Pure.ComputeBuffState(makeRow(buff), buff, makeAura({}), nil, 70)
            assert.same({ r = 1, g = 1, b = 1 }, r.state.textColor)
            assert.is_false(r.state.desaturateIcon)
        end)
    end)
end)

describe("Pure.GetRunningAuras", function()
    it("drops expired auras, keeps permanent ones and orders by instance ID", function()
        local function aura(id, duration, expirationTime)
            local data = makeAura({ duration = duration, expirationTime = expirationTime })
            data.auraInstanceID = id
            return data
        end
        local running = Pure.GetRunningAuras({
            [9] = aura(9, 30, 101),
            [4] = aura(4, 30, 100),
            [2] = aura(2, 0, 0),
        }, 100)
        assert.equals(2, #running)
        assert.equals(2, running[1].auraInstanceID)
        assert.equals(9, running[2].auraInstanceID)
    end)

    it("returns nothing when no auras are known", function()
        assert.same({}, Pure.GetRunningAuras({}, 100))
    end)
end)
