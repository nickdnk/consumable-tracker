-- Tests for Pure.ComputeBuffState — buff state builder extracted from setBuffTimer.

local ns = {}
local function loadModule(path)
    local loader = assert(loadfile(path))
    return loader("ConsumableTracker", ns)
end
loadModule("pure.lua")
local Pure = ns.Pure

---@type ProtectionPotion
local FIRE_POTION = { school = "Fire", min_value = 2800, max_value = 4001 }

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
---@return ResolvedBuff
local function multiItemBuff(spellId)
    return {
        spell = { spellID = spellId },
        item = { { itemID = 1 }, { itemID = 2 } },
        isMultiItem = true,
        row = 1,
    }
end

---@param opts { protectionPots:table<integer,ProtectionPotion>?, currentAbsorbed:integer?, currentTime:number?, multiItemIcon:integer?, multiItemName:string? }?
---@return BuffStateDeps
local function makeDeps(opts)
    opts = opts or {}
    return {
        protectionPots = opts.protectionPots or {},
        currentAbsorbed = opts.currentAbsorbed,
        currentTime = opts.currentTime or 70,
        multiItemIcon = opts.multiItemIcon,
        multiItemName = opts.multiItemName,
    }
end

describe("Pure.ComputeBuffState", function()
    describe("icon and name", function()
        it("uses aura icon/name for spell-only buff", function()
            local r = Pure.ComputeBuffState(spellOnlyBuff(1), makeAura({ name = "Kings", icon = 555 }), makeDeps())
            assert.equals("Kings", r.state.name)
            assert.equals(555, r.state.icon)
        end)
        it("uses item icon/name for single-item buff", function()
            ---@type ResolvedItem
            local item = { itemID = 1, name = "Stone", icon = 700, count = 0 }
            local r = Pure.ComputeBuffState(singleItemBuff(1, item), makeAura({}), makeDeps())
            assert.equals("Stone", r.state.name)
            assert.equals(700, r.state.icon)
        end)
        it("uses pre-computed multi-item icon/name for multi-item buff", function()
            local r = Pure.ComputeBuffState(
                multiItemBuff(1),
                makeAura({}),
                makeDeps({ multiItemIcon = 800, multiItemName = "Combined" })
            )
            assert.equals(800, r.state.icon)
            assert.equals("Combined", r.state.name)
        end)
    end)

    describe("duration and charges", function()
        it("sets fullBar when duration == 0", function()
            local r = Pure.ComputeBuffState(spellOnlyBuff(1), makeAura({ duration = 0 }), makeDeps())
            assert.is_true(r.state.fullBar)
            assert.is_nil(r.state.duration)
            assert.is_nil(r.state.charges)
        end)
        it("sets duration and zero charges when duration > 0", function()
            local r =
                Pure.ComputeBuffState(spellOnlyBuff(1), makeAura({ duration = 30, expirationTime = 130 }), makeDeps())
            assert.is_nil(r.state.fullBar)
            assert.equals(30, r.state.duration.duration)
            assert.equals(130, r.state.duration.expirationTime)
            assert.equals(0, r.state.charges.maximum)
            assert.equals(0, r.state.charges.remaining)
        end)
    end)

    describe("protection (potion)", function()
        ---@type table<integer,ProtectionPotion>
        local pots = { [42] = FIRE_POTION }

        it("returns zero protection when no potion mapped", function()
            local r = Pure.ComputeBuffState(spellOnlyBuff(1), makeAura({}), makeDeps({ protectionPots = pots }))
            assert.equals(0, r.state.protection.min)
            assert.equals(0, r.state.protection.max)
            assert.equals(0, r.state.protection.average)
            assert.equals(0, r.state.protection.absorbed)
            assert.is_false(r.shouldResetAbsorbed)
        end)

        it("resets absorbed when no prior state", function()
            local r = Pure.ComputeBuffState(
                spellOnlyBuff(42),
                makeAura({ duration = 30, expirationTime = 100 }),
                makeDeps({ protectionPots = pots, currentAbsorbed = nil, currentTime = 70 })
            )
            assert.is_true(r.shouldResetAbsorbed)
            assert.equals(0, r.absorbedAfter)
            assert.equals(0, r.state.protection.absorbed)
            assert.equals(2800, r.state.protection.min)
            assert.equals(4001, r.state.protection.max)
            assert.equals(3400, r.state.protection.average)
        end)

        it("resets absorbed when fresh aura applied (full duration remaining)", function()
            -- expiration - now >= duration → freshly applied
            local r = Pure.ComputeBuffState(
                spellOnlyBuff(42),
                makeAura({ duration = 30, expirationTime = 100 }),
                makeDeps({ protectionPots = pots, currentAbsorbed = 500, currentTime = 70 })
            )
            assert.is_true(r.shouldResetAbsorbed)
            assert.equals(0, r.absorbedAfter)
            assert.equals(0, r.state.protection.absorbed)
        end)

        it("preserves absorbed when buff already running", function()
            -- expiration - now < duration → already ticking
            local r = Pure.ComputeBuffState(
                spellOnlyBuff(42),
                makeAura({ duration = 30, expirationTime = 90 }),
                makeDeps({ protectionPots = pots, currentAbsorbed = 500, currentTime = 70 })
            )
            assert.is_false(r.shouldResetAbsorbed)
            assert.equals(500, r.absorbedAfter)
            assert.equals(500, r.state.protection.absorbed)
        end)

        it("uses 5ms grace window", function()
            -- expiration + 0.005 - now exactly == duration → reset
            local r = Pure.ComputeBuffState(
                spellOnlyBuff(42),
                makeAura({ duration = 30, expirationTime = 99.996 }),
                makeDeps({ protectionPots = pots, currentAbsorbed = 500, currentTime = 70 })
            )
            assert.is_true(r.shouldResetAbsorbed)
        end)
    end)

    describe("baseline state fields", function()
        it("always sets white textColor and desaturateIcon false", function()
            local r = Pure.ComputeBuffState(spellOnlyBuff(1), makeAura({}), makeDeps())
            assert.same({ r = 1, g = 1, b = 1 }, r.state.textColor)
            assert.is_false(r.state.desaturateIcon)
        end)
    end)
end)
