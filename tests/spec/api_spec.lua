-- ns.api picks legacy globals on Classic/TBC and the C_* namespaces on WoW Forever.

local function loadNs()
    local ns = {}
    local function loadModule(path)
        local loader = assert(loadfile(path))
        return loader("ConsumableTracker", ns)
    end
    loadModule("stubs/wow.lua")
    loadModule("Locale/enUS.lua")
    loadModule("util.lua")
    return ns
end

describe("ns.api on Classic/TBC", function()
    local ns = loadNs()

    it("is not Forever", function()
        assert.is_false(ns.isForever)
    end)

    it("forwards to the legacy globals", function()
        local saved = _G.GetSpellInfo
        _G.GetSpellInfo = function(id)
            return "Legacy " .. id, "Rank 1", 123
        end
        local name, rank, icon = ns.api.GetSpellInfo(10)
        _G.GetSpellInfo = saved
        assert.equals("Legacy 10", name)
        assert.equals("Rank 1", rank)
        assert.equals(123, icon)
    end)

    it("lists mainhand and offhand enchants from the legacy global", function()
        local saved = _G.GetWeaponEnchantInfo
        _G.GetWeaponEnchantInfo = function()
            return true, 1000, 5, 2628, true, 2000, 0, 2506
        end
        local active = ns.api.GetWeaponEnchants()
        _G.GetWeaponEnchantInfo = saved
        assert.same({
            { slot = 16, id = 2628, timeLeft = 1000, charges = 5 },
            { slot = 17, id = 2506, timeLeft = 2000, charges = 0 },
        }, active)
    end)

    it("treats every value as readable without issecretvalue", function()
        assert.is_false(ns.api.IsSecret(5))
    end)

    it("never reports hidden auras outside Forever, even where C_Secrets exists", function()
        local saved = _G.C_Secrets
        _G.C_Secrets = {
            ShouldAurasBeSecret = function()
                return true
            end,
        }
        local hidden = ns.api.AurasHidden()
        _G.C_Secrets = saved
        assert.is_false(hidden)
    end)
end)

describe("ns.api on WoW Forever", function()
    local saved = {}
    local globals = {
        "WOW_PROJECT_ID",
        "WOW_PROJECT_CAMELOT",
        "C_Spell",
        "C_Item",
        "C_SpellBook",
        "Enum",
        "issecretvalue",
        "C_Secrets",
        "GetSpellInfo",
    }
    local ns

    setup(function()
        for _, k in ipairs(globals) do
            saved[k] = _G[k]
        end
        _G.WOW_PROJECT_ID = 18
        _G.WOW_PROJECT_CAMELOT = 18
        ns = loadNs()
        -- Legacy globals are gone on Forever: any call into them must fail the test.
        _G.GetSpellInfo = function()
            error("legacy GetSpellInfo called")
        end
        _G.Enum = { SpellBookSpellBank = { Player = 0, Pet = 1 }, WeaponSlot = { MainHand = 0, OffHand = 1 } }
        _G.C_Spell = {
            GetSpellInfo = function(id)
                return { name = "Spell " .. id, iconID = 99, castTime = 0, minRange = 0, maxRange = 0, spellID = id }
            end,
            GetSpellSubtext = function()
                return "Rank 3"
            end,
            GetSpellCooldown = function()
                return { startTime = 5, duration = 10, isEnabled = true, modRate = 1 }
            end,
        }
        _G.C_Item = {
            GetItemInfo = function(id)
                return "Item " .. id
            end,
            GetItemInfoInstant = function(id)
                return id
            end,
            GetItemIconByID = function()
                return 77
            end,
            GetItemSpell = function()
                return "Use", 42
            end,
            GetItemCount = function()
                return 0
            end,
            GetWeaponEnchantInfo = function(weaponSlot)
                if weaponSlot ~= 0 then
                    return { { hasEnchant = false } }
                end
                return {
                    { hasEnchant = true, enchantType = 3, enchantID = 8717, timeLeft = 1000, charges = 0 },
                    { hasEnchant = true, enchantType = 2, enchantID = 2628, timeLeft = 2000, charges = 0 },
                }
            end,
        }
        _G.C_SpellBook = {
            IsSpellInSpellBook = function(id, bank)
                return id == 1 and bank == 0
            end,
            GetSpellBookItemName = function(index, bank)
                return bank == 0 and ("Book " .. index) or nil
            end,
        }
        _G.issecretvalue = function(v)
            return v == "secret"
        end
    end)

    teardown(function()
        for _, k in ipairs(globals) do
            _G[k] = saved[k]
        end
    end)

    it("detects Forever from the project id", function()
        assert.is_true(ns.isForever)
    end)

    it("maps C_Spell.GetSpellInfo onto the legacy return order", function()
        local name, rank, icon, _, _, _, spellId = ns.api.GetSpellInfo(10)
        assert.equals("Spell 10", name)
        assert.is_nil(rank)
        assert.equals(99, icon)
        assert.equals(10, spellId)
    end)

    it("returns nil for an unknown spell", function()
        _G.C_Spell.GetSpellInfo = function()
            return nil
        end
        assert.is_nil(ns.api.GetSpellInfo(10))
    end)

    it("maps C_Spell.GetSpellCooldown onto the legacy return order", function()
        local start, duration, enabled, modRate = ns.api.GetSpellCooldown(10)
        assert.same({ 5, 10, true, 1 }, { start, duration, enabled, modRate })
    end)

    it("uses C_Spell.GetSpellSubtext", function()
        assert.equals("Rank 3", ns.api.GetSpellSubtext(10))
    end)

    it("uses C_Item for item lookups", function()
        assert.equals("Item 7", ns.api.GetItemInfo(7))
        assert.equals(7, ns.api.GetItemInfoInstant(7))
        assert.equals(77, ns.api.GetItemIcon(7))
        assert.same({ "Use", 42 }, { ns.api.GetItemSpell(7) })
    end)

    it("lists an imbue and an oil on the same weapon", function()
        assert.same({
            { slot = 16, id = 8717, timeLeft = 1000, charges = 0 },
            { slot = 16, id = 2628, timeLeft = 2000, charges = 0 },
        }, ns.api.GetWeaponEnchants())
    end)

    it("checks the player spellbook bank", function()
        assert.is_true(ns.api.IsSpellKnown(1))
        assert.is_false(ns.api.IsSpellKnown(2))
        assert.is_false(ns.api.IsSpellKnown(1, true))
        assert.equals("Book 3", ns.api.GetPlayerSpellBookItemName(3))
    end)

    it("prefers C_SpellBook.IsSpellKnown when present", function()
        _G.C_SpellBook.IsSpellKnown = function(id)
            return id == 2
        end
        assert.is_true(ns.api.IsSpellKnown(2))
        _G.C_SpellBook.IsSpellKnown = nil
    end)

    it("reports secret values", function()
        assert.is_true(ns.api.IsSecret("secret"))
        assert.is_false(ns.api.IsSecret(1))
    end)

    it("reports whether restrictions hide auras", function()
        local hidden = true
        _G.C_Secrets = {
            ShouldAurasBeSecret = function()
                return hidden
            end,
        }
        assert.is_true(ns.api.AurasHidden())
        hidden = false
        assert.is_false(ns.api.AurasHidden())
    end)

    it("reports denied aura access instead of throwing", function()
        local aura, denied = ns.api.GetPlayerAura(function()
            error("Auras cannot be accessed when secret")
        end, 1)
        assert.is_nil(aura)
        assert.is_true(denied)
    end)

    it("tells a missing aura from denied access", function()
        local expected = { spellId = 5 }
        local function getter(unit, id)
            return unit == "player" and id == 1 and expected or nil
        end
        local aura, denied = ns.api.GetPlayerAura(getter, 1)
        assert.is_true(aura == expected)
        assert.is_false(denied)
        aura, denied = ns.api.GetPlayerAura(getter, 2)
        assert.is_nil(aura)
        assert.is_false(denied)
    end)
end)
