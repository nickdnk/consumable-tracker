-- Item → buff and enchant mappings differ between Classic Era and WoW Forever.

local function loadNs(projectId, expansionLevel)
    local ns = {}
    local function loadModule(path)
        local loader = assert(loadfile(path))
        return loader("ConsumableTracker", ns)
    end
    local saved = _G.WOW_PROJECT_ID
    loadModule("stubs/wow.lua")
    loadModule("Locale/enUS.lua")
    _G.WOW_PROJECT_ID = projectId
    WowMockFixtures.expansionLevel = expansionLevel or 0
    loadModule("util.lua")
    loadModule("pure.lua")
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

    it("does not map the Forever-only stone and oil items", function()
        assert.is_nil(ns.mappedEnchantItems[items.ELEMENTAL_SHARPENING_STONE_FOREVER])
        assert.is_nil(ns.mappedEnchantItems[items.LESSER_WIZARD_OIL_FOREVER])
    end)

    it("does not map the Forever-only mage imbue scrolls", function()
        assert.is_nil(ns.mappedEnchantItems[items.SCROLL_OF_IMBUE_GREATER_FROST])
    end)

    it("does not map the warlock stones, which are off-hand items there", function()
        assert.is_nil(ns.mappedEnchantItems[items.MAJOR_FIRESTONE])
        assert.is_nil(ns.mappedEnchantItems[items.MAJOR_SPELLSTONE])
    end)

    it("keeps classic imbue durations and poison charges", function()
        assert.equals(5, ns.mappedEnchantSpells[ns.mappedImbues.WINDFURY_WEAPON_4].duration)
        assert.equals(115, ns.mappedEnchantItems[items.INSTANT_POISON_6].charges)
    end)
end)

describe("TBC and later mappings", function()
    it("drops poison charges and uses half-hour shaman imbues on TBC", function()
        local ns = loadNs(nil, 1)
        local items = ns.mappedItems
        assert.is_nil(ns.mappedEnchantItems[items.INSTANT_POISON_6].charges)
        assert.is_nil(ns.mappedEnchantItems[items.DEADLY_POISON_5].charges)
        for _, imbue in pairs(ns.mappedEnchantSpells) do
            assert.equals(30, imbue.duration)
        end
        assert.equals(10, ns.mappedEnchantItems[items.AQUADYNAMIC_FISH_ATTRACTOR].duration)
        assert.equals(2684, ns.mappedEnchantItems[items.CONSECRATED_SHARPENING_STONE].id)
    end)

    it("maps the consecrated stone and blessed oil to their Wrath enchants", function()
        local ns = loadNs(nil, 2)
        local items = ns.mappedItems
        assert.equals(3593, ns.mappedEnchantItems[items.CONSECRATED_SHARPENING_STONE].id)
        assert.equals(3592, ns.mappedEnchantItems[items.BLESSED_WIZARD_OIL].id)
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

    it("maps the second stone and oil items to the same enchants", function()
        assert.equals(2506, ns.mappedEnchantItems[items.ELEMENTAL_SHARPENING_STONE_FOREVER].id)
        assert.equals(40, ns.mappedEnchantItems[items.ROUGH_SHARPENING_STONE_FOREVER].id)
        assert.equals(2626, ns.mappedEnchantItems[items.LESSER_WIZARD_OIL_FOREVER].id)
    end)

    it("maps every mage imbue scroll to an hour-long enchant", function()
        local expected = {
            SCROLL_OF_IMBUE_LESSER_FLAME = 8700,
            SCROLL_OF_IMBUE_CHILLKNIFE = 8698,
            SCROLL_OF_IMBUE_FROST = 8709,
            SCROLL_OF_IMBUE_STRIKING = 8708,
            SCROLL_OF_IMBUE_BALEFLAME = 8706,
            SCROLL_OF_IMBUE_ICEKNIFE = 8710,
            SCROLL_OF_IMBUE_SPARK = 8707,
            SCROLL_OF_IMBUE_ACCURACY = 8711,
            SCROLL_OF_IMBUE_QUICKENING = 8712,
            SCROLL_OF_IMBUE_BALEFROST = 8714,
            SCROLL_OF_IMBUE_FLAME = 8713,
            SCROLL_OF_IMBUE_MANABLADE = 8715,
            SCROLL_OF_IMBUE_GREATER_FLAME = 8716,
            SCROLL_OF_IMBUE_GREATER_FROST = 8717,
            SCROLL_OF_IMBUE_PRECISION = 8718,
            SCROLL_OF_IMBUE_SPELLBREAK = 8700,
        }
        for name, enchantId in pairs(expected) do
            local enchant = ns.mappedEnchantItems[items[name]]
            assert.is_true(enchant ~= nil, name)
            assert.equals(enchantId, enchant.id, name)
            assert.equals(60, enchant.duration, name)
        end
    end)

    it("maps every warlock stone rank to a two-hour imbue", function()
        local expected = {
            LESSER_FIRESTONE = 1803,
            FIRESTONE = 1823,
            GREATER_FIRESTONE = 1824,
            MAJOR_FIRESTONE = 1825,
            SPELLSTONE = 8059,
            GREATER_SPELLSTONE = 8060,
            MAJOR_SPELLSTONE = 8061,
        }
        for name, enchantId in pairs(expected) do
            local enchant = ns.mappedEnchantItems[items[name]]
            assert.is_true(enchant ~= nil, name)
            assert.equals(enchantId, enchant.id, name)
            assert.equals(120, enchant.duration, name)
            assert.is_true(ns.Pure.IsImbue(items[name]), name)
        end
    end)

    it("uses hour-long imbues and Forever poison charges", function()
        for _, imbue in pairs(ns.mappedEnchantSpells) do
            assert.equals(60, imbue.duration)
        end
        assert.equals(250, ns.mappedEnchantItems[items.INSTANT_POISON_6].charges)
        assert.equals(240, ns.mappedEnchantItems[items.DEADLY_POISON_5].charges)
    end)
end)

describe("dropping enchants that stack", function()
    local OIL, OIL_2, STONE = 20749, 20750, 12404
    local SCROLL, SCROLL_2, POISON, WINDFURY = 277501, 277500, 8928, 16362

    describe("on WoW Forever", function()
        local Pure = loadNs(18).Pure

        it("classifies imbues and temporary enchants", function()
            for _, id in ipairs({ SCROLL, POISON, WINDFURY, 3775, 5654 }) do
                assert.is_true(Pure.IsImbue(id), tostring(id))
            end
            for _, id in ipairs({ OIL, STONE, 3824, 287980, 6529 }) do
                assert.is_false(Pure.IsImbue(id), tostring(id))
            end
        end)

        it("puts a scroll on its own row next to an oil row", function()
            local config = { { name = "Oil", enchants = { OIL }, slot = "mainhand" } }
            assert.same({ "added", 2 }, { Pure.PlaceDroppedEnchant(config, SCROLL, "mainhand", "Scroll", false, true) })
            assert.same({ "merged", 2 }, { Pure.PlaceDroppedEnchant(config, SCROLL_2, "mainhand", "x", false, true) })
            assert.same({ "merged", 1 }, { Pure.PlaceDroppedEnchant(config, OIL_2, "mainhand", "x", false, true) })
            assert.same({ OIL, OIL_2 }, config[1].enchants)
            assert.same({ SCROLL, SCROLL_2 }, config[2].enchants)
        end)

        it("does not merge into a row that mixes both types", function()
            local config = { { name = "Mixed", enchants = { STONE, POISON }, slot = "mainhand" } }
            assert.same({ "added", 2 }, { Pure.PlaceDroppedEnchant(config, OIL, "mainhand", "Oil", false, true) })
        end)

        it("finds a duplicate on a later row of the slot", function()
            local config = {
                { name = "Oil", enchants = { OIL }, slot = "mainhand" },
                { name = "Scroll", enchants = { SCROLL }, slot = "mainhand" },
            }
            assert.same({ "duplicate", 2 }, { Pure.PlaceDroppedEnchant(config, SCROLL, "mainhand", "x", false, true) })
        end)
    end)

    it("merges poisons and stones on Classic Era, where they do not stack", function()
        local Pure = loadNs(nil).Pure
        local config = { { name = "Stone", enchants = { STONE }, slot = "mainhand" } }
        assert.same({ "merged", 1 }, { Pure.PlaceDroppedEnchant(config, POISON, "mainhand", "x", false, true) })
    end)
end)

describe("Pure.RemoveMisplacedEnchants", function()
    local ns = loadNs(18)
    local Pure = ns.Pure
    local SCROLL, SCROLL_2, OIL, ELIXIR = 277501, 277500, 20749, 9206

    it("removes enchants from items rows and keeps the rest in order", function()
        local config = {
            { name = "Mixed", items = { SCROLL, ELIXIR, OIL } },
            { name = "Scrolls", items = { SCROLL_2 } },
            { name = "Oil", enchants = { OIL }, slot = "mainhand" },
        }
        local removed = Pure.RemoveMisplacedEnchants(config)
        assert.same({
            { id = SCROLL, rowName = "Mixed" },
            { id = OIL, rowName = "Mixed" },
            { id = SCROLL_2, rowName = "Scrolls" },
        }, removed)
        assert.same({
            { name = "Mixed", items = { ELIXIR } },
            { name = "Oil", enchants = { OIL }, slot = "mainhand" },
        }, config)
    end)

    it("cleans multi-item entries", function()
        local config = {
            { name = "A", items = { { buff = 1, ids = { SCROLL, ELIXIR } }, { buff = 2, ids = { OIL } } } },
        }
        assert.equals(2, #Pure.RemoveMisplacedEnchants(config))
        assert.same({ { name = "A", items = { { buff = 1, ids = { ELIXIR } } } } }, config)
    end)

    it("leaves valid and malformed configs alone", function()
        local config = { { name = "A", items = { ELIXIR } }, { name = "B", items = {} }, "junk" }
        assert.same({}, Pure.RemoveMisplacedEnchants(config))
        assert.equals(3, #config)
        assert.same({}, Pure.RemoveMisplacedEnchants(nil))
    end)
end)
