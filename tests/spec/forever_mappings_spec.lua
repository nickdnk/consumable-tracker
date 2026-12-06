-- Item → buff and enchant mappings differ between Classic Era and WoW Forever.

local function loadNs(projectId)
    local ns = {}
    local function loadModule(path)
        local loader = assert(loadfile(path))
        return loader("ConsumableTracker", ns)
    end
    local saved = _G.WOW_PROJECT_ID
    loadModule("stubs/wow.lua")
    loadModule("Locale/enUS.lua")
    _G.WOW_PROJECT_ID = projectId
    loadModule("util.lua")
    _G.WOW_PROJECT_ID = saved
    return ns
end

describe("Classic Era mappings", function()
    local ns = loadNs(nil)
    local items = ns.mappedItems

    it("keeps the vanilla well fed buffs", function()
        assert.equals(19709, ns.mappedItemBuffs[items.BARBECUED_BUZZARD_WING])
        assert.equals(19710, ns.mappedItemBuffs[items.TENDER_WOLF_STEAK])
        assert.equals(24799, ns.mappedItemBuffs[items.SMOKED_DESERT_DUMPLING])
    end)

    it("maps Winter Veil Cookie to the level-scaled stamina and spirit buff", function()
        assert.equals(24870, ns.mappedItemBuffs[items.WINTER_VEIL_COOKIE])
    end)

    it("does not map food that only gives a buff on Forever", function()
        assert.is_nil(ns.mappedItemBuffs[items.UNDERMINE_CLAM_CHOWDER])
        assert.is_nil(ns.mappedItemBuffs[items.TENDER_WOLF_STEAK_FOREVER])
    end)

    it("does not map the Forever-only stone items", function()
        assert.is_nil(ns.mappedEnchantItems[items.ELEMENTAL_SHARPENING_STONE_FOREVER])
    end)

    it("keeps classic imbue durations and poison charges", function()
        assert.equals(5, ns.mappedEnchantSpells[ns.mappedImbues.WINDFURY_WEAPON_4].duration)
        assert.equals(115, ns.mappedEnchantItems[items.INSTANT_POISON_6].charges)
    end)
end)

describe("WoW Forever mappings", function()
    local ns = loadNs(18)
    local items = ns.mappedItems

    it("is detected as Forever", function()
        assert.is_true(ns.isForever)
    end)

    it("maps reworked food to the per-stat buffs", function()
        assert.equals(1248421, ns.mappedItemBuffs[items.BARBECUED_BUZZARD_WING])
        assert.equals(1248422, ns.mappedItemBuffs[items.SMOKED_DESERT_DUMPLING])
        assert.equals(1249519, ns.mappedItemBuffs[items.MIGHTFISH_STEAK])
        assert.equals(1249523, ns.mappedItemBuffs[items.GRILLED_SQUID])
        assert.equals(1248406, ns.mappedItemBuffs[items.UNDERMINE_CLAM_CHOWDER])
    end)

    it("maps both Tender Wolf Steak items to the agility buff", function()
        assert.equals(1248420, ns.mappedItemBuffs[items.TENDER_WOLF_STEAK])
        assert.equals(1248420, ns.mappedItemBuffs[items.TENDER_WOLF_STEAK_FOREVER])
        assert.is_true(ns.mappedBuffItems[1248420][items.TENDER_WOLF_STEAK])
        assert.is_true(ns.mappedBuffItems[1248420][items.TENDER_WOLF_STEAK_FOREVER])
    end)

    it("leaves food Forever did not rework on its vanilla buff", function()
        assert.equals(25661, ns.mappedItemBuffs[items.DIRGES_CHIMERA_CHOPS])
        assert.equals(19705, ns.mappedItemBuffs[items.CANDY_BAR])
        assert.equals(19710, ns.mappedItemBuffs[items.CLAMLETTE_SURPRISE])
    end)

    it("drops vanilla buff ids for reworked food from the reverse lookup", function()
        assert.is_nil((ns.mappedBuffItems[19709] or {})[items.BARBECUED_BUZZARD_WING])
    end)

    it("maps Coyote Steak to the agility buff", function()
        assert.equals(1248420, ns.mappedItemBuffs[items.COYOTE_STEAK])
    end)

    it("maps the second stone items to the same enchants", function()
        assert.equals(2506, ns.mappedEnchantItems[items.ELEMENTAL_SHARPENING_STONE_FOREVER].id)
        assert.equals(40, ns.mappedEnchantItems[items.ROUGH_SHARPENING_STONE_FOREVER].id)
    end)

    it("uses hour-long imbues and Forever poison charges", function()
        for _, imbue in pairs(ns.mappedEnchantSpells) do
            assert.equals(60, imbue.duration)
        end
        assert.equals(250, ns.mappedEnchantItems[items.INSTANT_POISON_6].charges)
        assert.equals(240, ns.mappedEnchantItems[items.DEADLY_POISON_5].charges)
    end)
end)
