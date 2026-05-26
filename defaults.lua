local _, ns = ...
function ConsumableTrackerAddon:BuildDefaultConfig()
    --- Appends every list arg into t1 in place.
    --- @param t1 table
    --- @param ... table
    --- @return table
    local function concatTables(t1, ...)
        for _, t2 in ipairs({ ... }) do
            for i = 1, #t2 do
                t1[#t1 + 1] = t2[i]
            end
        end
        return t1
    end

    --- Returns a new list containing every element from each input list.
    --- @param ... table
    --- @return table
    local function concat(...)
        return concatTables({}, ...)
    end

    local _, _, classIndex = UnitClass("player")

    local function buildClassic()
        -- Flask sets.
        local flaskSets = {
            physical = {
                ns.mappedItems.FLASK_OF_THE_TITANS,
            },
            caster = {
                ns.mappedItems.FLASK_OF_SUPREME_POWER,
                ns.mappedItems.FLASK_OF_THE_TITANS,
            },
            healer = {
                ns.mappedItems.FLASK_OF_DISTILLED_WISDOM,
                ns.mappedItems.FLASK_OF_THE_TITANS,
            },
        }

        -- Elixir sets (all stack in vanilla).
        local elixirSets = {
            strength = {
                ns.mappedItems.JUJU_POWER,
                ns.mappedItems.ELIXIR_OF_GIANTS,
                ns.mappedItems.ROIDS,
            },
            ap = {
                ns.mappedItems.JUJU_MIGHT,
                ns.mappedItems.WINTERFALL_FIREWATER,
            },
            agility = {
                ns.mappedItems.ELIXIR_OF_THE_MONGOOSE,
                ns.mappedItems.GROUND_SCORPOK_ASSAY,
            },
            spell = {
                ns.mappedItems.ARCANE_ELIXIR,
                ns.mappedItems.GREATER_ARCANE_ELIXIR,
            },
            fire = {
                ns.mappedItems.ELIXIR_OF_GREATER_FIREPOWER,
            },
            frost = {
                ns.mappedItems.ELIXIR_OF_FROST_POWER,
            },
            shadow = {
                ns.mappedItems.ELIXIR_OF_SHADOW_POWER,
            },
            mageblood = {
                ns.mappedItems.MAGEBLOOD_POTION,
            },
            fortitude = {
                ns.mappedItems.ELIXIR_OF_FORTITUDE,
            },
            defense = {
                ns.mappedItems.ELIXIR_OF_GREATER_DEFENSE,
                ns.mappedItems.ELIXIR_OF_SUPERIOR_DEFENSE,
            },
            trolls = {
                ns.mappedItems.MIGHTY_TROLLS_BLOOD_POTION,
                ns.mappedItems.MAJOR_TROLLS_BLOOD_POTION,
            },
            arthas = {
                ns.mappedItems.GIFT_OF_ARTHAS,
            },
            mongoose = {
                ns.mappedItems.ELIXIR_OF_THE_MONGOOSE,
            },
            jujuMight = {
                ns.mappedItems.JUJU_MIGHT,
            },
        }

        local elixirNames = {
            strength = "Strength",
            ap = "Attack Power",
            agility = "Agility",
            spell = "Spell Power",
            fire = "Elixir of Firepower",
            frost = "Elixir of Frost Power",
            shadow = "Elixir of Shadow Power",
            mageblood = "Mageblood",
            fortitude = "Elixir of Fortitude",
            defense = "Elixir of Defense",
            trolls = "Troll's Blood",
            arthas = "Gift of Arthas",
            mongoose = "Elixir of the Mongoose",
            jujuMight = "Juju Might",
        }

        -- Blasted Lands / Zanza sets.
        local zanzaSets = {
            melee = {
                ns.mappedItems.LUNG_JUICE_COCKTAIL,
                ns.mappedItems.ROIDS,
                ns.mappedItems.GROUND_SCORPOK_ASSAY,
                ns.mappedItems.SPIRIT_OF_ZANZA,
            },
            caster = {
                ns.mappedItems.LUNG_JUICE_COCKTAIL,
                ns.mappedItems.CEREBRAL_CORTEX_COMPOUND,
                ns.mappedItems.GIZZARD_GUM,
                ns.mappedItems.SPIRIT_OF_ZANZA,
            },
        }

        --- Concat one or more set keys into a deduped list.
        ---@param sets table<string,integer[]>
        ---@param ... string
        ---@return integer[]
        local function pickSets(sets, ...)
            local out, seen = {}, {}
            for _, key in ipairs({ ... }) do
                for _, id in ipairs(sets[key]) do
                    if not seen[id] then
                        seen[id] = true
                        out[#out + 1] = id
                    end
                end
            end
            return out
        end

        ---@param ... string
        ---@return table
        local function flask(...)
            return { name = "Flask", items = pickSets(flaskSets, ...) }
        end
        ---@param key string
        ---@return table
        local function elixir(key)
            return { name = elixirNames[key], items = elixirSets[key] }
        end
        ---@param key string
        ---@return table
        local function zanza(key)
            return { name = "Blasted Lands/Zanza", items = zanzaSets[key] }
        end

        -- Weapon enhancements.
        local sharpStoneEnchants = {
            ns.mappedItems.DENSE_SHARPENING_STONE,
            ns.mappedItems.DENSE_WEIGHTSTONE,
            ns.mappedItems.ELEMENTAL_SHARPENING_STONE,
        }
        ---@param slot WeaponSlot
        ---@param extraEnchants integer[]?
        ---@return table
        local function sharpStone(slot, extraEnchants)
            local e = sharpStoneEnchants
            if extraEnchants then
                e = concat(sharpStoneEnchants, extraEnchants)
            end
            return { name = "Sharpening/Weight Stone", enchants = e, slot = slot }
        end

        local wizardOilEnchants = {
            ns.mappedItems.LESSER_WIZARD_OIL,
            ns.mappedItems.WIZARD_OIL,
            ns.mappedItems.BRILLIANT_WIZARD_OIL,
        }
        ---@param slot WeaponSlot
        ---@return table
        local function wizardOil(slot)
            return { name = "Wizard Oil", enchants = wizardOilEnchants, slot = slot }
        end

        local manaOilEnchants = {
            ns.mappedItems.LESSER_MANA_OIL,
            ns.mappedItems.BRILLIANT_MANA_OIL,
        }
        ---@param slot WeaponSlot
        ---@param name string?
        ---@param extraEnchants integer[]?
        ---@return table
        local function manaOil(slot, name, extraEnchants)
            local e = manaOilEnchants
            if extraEnchants then
                e = concat(manaOilEnchants, extraEnchants)
            end
            return { name = name or "Mana Oil", enchants = e, slot = slot }
        end

        -- Rogue poisons (mainhand + offhand).
        local roguePoisons = {
            ns.mappedItems.INSTANT_POISON_6,
            ns.mappedItems.DEADLY_POISON_6,
        }

        -- Shaman imbues.
        local shamanImbues = {
            ns.mappedItems.ROCKBITER_WEAPON_7,
            ns.mappedItems.WINDFURY_WEAPON_4,
        }

        -- Shared rows (apply to all classes).
        local sharedRows = {
            elixir("fortitude"),
            elixir("defense"),
            elixir("trolls"),
            {
                name = "Beer",
                items = {
                    ns.mappedItems.RUMSEY_RUM,
                    ns.mappedItems.RUMSEY_RUM_BLACK_LABEL,
                    ns.mappedItems.GORDOK_GREEN_GROG,
                },
            },
            {
                name = "Food",
                items = {
                    -- Well Fed +12
                    {
                        ids = {
                            ns.mappedItems.CLAMLETTE_SURPRISE,
                            ns.mappedItems.HEAVY_KODO_STEW,
                            ns.mappedItems.MONSTER_OMELETTE,
                            ns.mappedItems.SPICED_CHILI_CRAB,
                            ns.mappedItems.SPIDER_SAUSAGE,
                            ns.mappedItems.TENDER_WOLF_STEAK,
                        },
                        buff = 19710,
                    },
                    -- Agility Squid
                    { ids = { ns.mappedItems.GRILLED_SQUID }, buff = 18192 },
                    -- Chimera
                    { ids = { ns.mappedItems.DIRGES_CHIMERA_CHOPS }, buff = 25661 },
                    -- Desert Dumplings
                    { ids = { ns.mappedItems.SMOKED_DESERT_DUMPLING }, buff = 24799 },
                    -- Nightfin Soup
                    { ids = { ns.mappedItems.NIGHTFIN_SOUP }, buff = 18194 },
                    -- Blessed Sunfruit
                    { ids = { ns.mappedItems.BLESSED_SUNFRUIT }, buff = 18125 },
                    -- Blessed Sunfruit Juice
                    { ids = { ns.mappedItems.BLESSED_SUNFRUIT_JUICE }, buff = 18141 },
                },
            },
        }

        -- Protection potions.
        local protectionPotions = {
            {
                name = "Fire Protection",
                items = {
                    ns.mappedItems.FIRE_PROTECTION_POTION,
                    ns.mappedItems.GREATER_FIRE_PROTECTION_POTION,
                },
            },
            {
                name = "Shadow Protection",
                items = {
                    ns.mappedItems.SHADOW_PROTECTION_POTION,
                    ns.mappedItems.GREATER_SHADOW_PROTECTION_POTION,
                },
            },
            {
                name = "Nature Protection",
                items = {
                    ns.mappedItems.NATURE_PROTECTION_POTION,
                    ns.mappedItems.GREATER_NATURE_PROTECTION_POTION,
                },
            },
            {
                name = "Arcane Protection",
                items = {
                    -- no regular arcane protection potion exists
                    ns.mappedItems.GREATER_ARCANE_PROTECTION_POTION,
                },
            },
            {
                name = "Frost Protection",
                items = {
                    ns.mappedItems.FROST_PROTECTION_POTION,
                    ns.mappedItems.GREATER_FROST_PROTECTION_POTION,
                },
            },
        }

        -- Common role bundles.
        local function meleeRows()
            return {
                sharpStone("mainhand"),
                sharpStone("offhand"),
                elixir("strength"),
                elixir("ap"),
                flask("physical"),
                elixir("mongoose"),
                zanza("melee"),
            }
        end
        local function casterRows()
            return {
                wizardOil("mainhand"),
                flask("caster"),
                elixir("spell"),
                elixir("fire"),
                elixir("mageblood"),
                zanza("caster"),
            }
        end
        local function healerRows()
            return {
                manaOil("mainhand"),
                flask("healer"),
                elixir("mageblood"),
                zanza("caster"),
            }
        end

        local rows = {}

        if classIndex == 1 then
            -- Warrior
            rows = concatTables(meleeRows(), { elixir("arthas") })
        elseif classIndex == 2 then
            -- Paladin
            rows = concatTables({
                {
                    name = "Salvation",
                    buffs = {
                        ns.mappedClassSpells.SALVATION,
                        ns.mappedClassSpells.GREATER_SALVATION,
                    },
                },
                {
                    name = "Aura",
                    buffs = {
                        ns.mappedClassSpells.AURA_SHADOW_RESISTANCE_3,
                        ns.mappedClassSpells.AURA_RETRIBUTION_5,
                        ns.mappedClassSpells.AURA_DEVOTION_7,
                        ns.mappedClassSpells.AURA_FIRE_RESISTANCE_3,
                        ns.mappedClassSpells.AURA_FROST_RESISTANCE_3,
                        ns.mappedClassSpells.AURA_CONCENTRATION,
                    },
                },
            }, healerRows())
        elseif classIndex == 3 then
            -- Hunter
            rows = {
                {
                    name = "Trueshot Aura",
                    buffs = {
                        ns.mappedClassSpells.TRUESHOT_AURA_3,
                    },
                },
                {
                    name = "Aspect",
                    buffs = {
                        -- AQ20 book for classic
                        IsSpellKnown(ns.mappedClassSpells.ASPECT_HAWK_7) and ns.mappedClassSpells.ASPECT_HAWK_7
                            or ns.mappedClassSpells.ASPECT_HAWK_6,
                        ns.mappedClassSpells.ASPECT_MONKEY,
                        ns.mappedClassSpells.ASPECT_WILD,
                        ns.mappedClassSpells.ASPECT_PACK,
                        ns.mappedClassSpells.ASPECT_CHEETAH,
                    },
                },
                elixir("jujuMight"),
                flask("physical"),
                elixir("mongoose"),
                zanza("melee"),
            }
        elseif classIndex == 4 then
            -- Rogue (poisons replace stone slot enchants)
            rows = {
                sharpStone("mainhand", roguePoisons),
                sharpStone("offhand", roguePoisons),
                elixir("strength"),
                elixir("ap"),
                flask("physical"),
                elixir("mongoose"),
                zanza("melee"),
            }
        elseif classIndex == 5 then
            -- Priest
            rows = concatTables({
                {
                    name = "Inner Fire",
                    buffs = {
                        ns.mappedClassSpells.INNER_FIRE_6,
                    },
                },
                {
                    name = "Divine Spirit",
                    buffs = {
                        ns.mappedClassSpells.DIVINE_SPIRIT_4,
                        ns.mappedClassSpells.PRAYER_SPIRIT_1,
                    },
                },
                {
                    name = "Prayer/PW Fortitude",
                    buffs = {
                        ns.mappedClassSpells.PW_FORTITUDE_6,
                        ns.mappedClassSpells.PRAYER_FORTITUDE_2,
                    },
                },
                {
                    name = "Shadow Protection",
                    buffs = {
                        ns.mappedClassSpells.PRAYER_SHADOW_PROTECTION_2,
                        ns.mappedClassSpells.SHADOW_PROTECTION_3,
                        ns.mappedClassSpells.AURA_SHADOW_RESISTANCE_3, -- Pala Shadow protection; doesn't stack.
                    },
                },
            }, healerRows())
        elseif classIndex == 7 then
            -- Shaman (replace mana oil row with mana oil + imbues)
            rows = {
                {
                    name = "Lightning Shield",
                    buffs = {
                        ns.mappedClassSpells.LIGHTNING_SHIELD_7,
                    },
                },
                manaOil("mainhand", "Mana Oil/Imbue", shamanImbues),
                flask("healer"),
                elixir("mageblood"),
                zanza("caster"),
            }
        elseif classIndex == 8 then
            -- Mage
            rows = concatTables({
                {
                    name = "Armor",
                    buffs = {
                        ns.mappedClassSpells.MAGE_ARMOR_3,
                        ns.mappedClassSpells.ICE_ARMOR_4,
                        ns.mappedClassSpells.FROST_ARMOR_3,
                    },
                },
                {
                    name = "Arcane Intellect",
                    buffs = {
                        ns.mappedClassSpells.ARCANE_INTELLECT_5,
                        ns.mappedClassSpells.ARCANE_BRILLIANCE_1,
                    },
                },
                elixir("frost"),
            }, casterRows())
        elseif classIndex == 9 then
            -- Warlock
            rows = concatTables({
                {
                    name = "Demon Armor",
                    buffs = {
                        ns.mappedClassSpells.DEMON_ARMOR_5,
                    },
                },
                {
                    name = "Pet/Sacrifice",
                    buffs = {
                        ns.mappedClassSpells.BURNING_WISH,
                        ns.mappedClassSpells.FEL_STAMINA,
                        ns.mappedClassSpells.TOUCH_OF_SHADOW_SUCCUBUS,
                        ns.mappedClassSpells.BLOOD_PACT_5,
                        ns.mappedClassSpells.SOUL_LINK,
                        ns.mappedClassSpells.MASTER_DEMONOLOGIST,
                    },
                },
                elixir("shadow"),
            }, casterRows())
        elseif classIndex == 11 then
            -- Druid
            rows = concatTables({
                {
                    name = "Mark/Gift of the Wild",
                    buffs = {
                        ns.mappedClassSpells.MARK_WILD_7,
                        ns.mappedClassSpells.GIFT_WILD_2,
                    },
                },
                { name = "Thorns", buffs = {
                    ns.mappedClassSpells.THORNS_6,
                } },
                {
                    name = "Omen of Clarity",
                    buffs = {
                        ns.mappedClassSpells.OMEN_CLARITY,
                    },
                },
                elixir("mongoose"),
                elixir("arthas"),
            }, healerRows())
        end

        return concatTables(rows, sharedRows, protectionPotions)
    end

    local function buildTBC()
        -- Flask sets (counts as both Battle + Guardian).
        local flaskSets = {
            physical = {
                ns.mappedItems.FLASK_OF_RELENTLESS_ASSAULT,
                ns.mappedItems.SHATTRATH_FLASK_OF_RELENTLESS_ASSAULT,
            },
            caster = {
                ns.mappedItems.FLASK_OF_PURE_DEATH,
                ns.mappedItems.FLASK_OF_BLINDING_LIGHT,
                ns.mappedItems.SHATTRATH_FLASK_OF_PURE_DEATH,
                ns.mappedItems.SHATTRATH_FLASK_OF_BLINDING_LIGHT,
                ns.mappedItems.SHATTRATH_FLASK_OF_SUPREME_POWER,
                ns.mappedItems.FLASK_OF_SUPREME_POWER,
            },
            healer = {
                ns.mappedItems.FLASK_OF_MIGHTY_RESTORATION,
                ns.mappedItems.SHATTRATH_FLASK_OF_MIGHTY_RESTORATION,
                ns.mappedItems.FLASK_OF_DISTILLED_WISDOM,
            },
            tank = {
                ns.mappedItems.FLASK_OF_FORTIFICATION,
                ns.mappedItems.SHATTRATH_FLASK_OF_FORTIFICATION,
                ns.mappedItems.FLASK_OF_THE_TITANS,
            },
        }

        -- Battle Elixir sets.
        local battleSets = {
            strength = {
                ns.mappedItems.ELIXIR_OF_MAJOR_STRENGTH,
                ns.mappedItems.ONSLAUGHT_ELIXIR,
                ns.mappedItems.FEL_STRENGTH_ELIXIR,
                ns.mappedItems.WINTERFALL_FIREWATER,
                ns.mappedItems.JUJU_MIGHT,
                ns.mappedItems.JUJU_POWER,
                ns.mappedItems.ELIXIR_OF_GIANTS,
            },
            agility = {
                ns.mappedItems.ELIXIR_OF_MAJOR_AGILITY,
                ns.mappedItems.ELIXIR_OF_THE_MONGOOSE,
                ns.mappedItems.ONSLAUGHT_ELIXIR,
                ns.mappedItems.GROUND_SCORPOK_ASSAY,
            },
            spell = {
                ns.mappedItems.ADEPTS_ELIXIR,
                ns.mappedItems.GREATER_ARCANE_ELIXIR,
                ns.mappedItems.ARCANE_ELIXIR,
                ns.mappedItems.ELIXIR_OF_MASTERY,
            },
            fire = {
                ns.mappedItems.ELIXIR_OF_MAJOR_FIREPOWER,
                ns.mappedItems.ELIXIR_OF_GREATER_FIREPOWER,
            },
            frost = {
                ns.mappedItems.ELIXIR_OF_MAJOR_FROST_POWER,
                ns.mappedItems.ELIXIR_OF_FROST_POWER,
            },
            shadow = {
                ns.mappedItems.ELIXIR_OF_MAJOR_SHADOW_POWER,
                ns.mappedItems.ELIXIR_OF_SHADOW_POWER,
            },
            healing = {
                ns.mappedItems.ELIXIR_OF_HEALING_POWER,
                ns.mappedItems.ADEPTS_ELIXIR,
            },
        }

        -- Guardian Elixir sets.
        local guardianSets = {
            mana = {
                ns.mappedItems.ELIXIR_OF_MAJOR_MAGEBLOOD,
                ns.mappedItems.MAGEBLOOD_POTION,
                ns.mappedItems.ELIXIR_OF_DRAENIC_WISDOM,
            },
            wisdom = {
                ns.mappedItems.ELIXIR_OF_DRAENIC_WISDOM,
                ns.mappedItems.ELIXIR_OF_MAJOR_MAGEBLOOD,
                ns.mappedItems.MAGEBLOOD_POTION,
            },
            defense = {
                ns.mappedItems.ELIXIR_OF_MAJOR_DEFENSE,
                ns.mappedItems.ELIXIR_OF_MAJOR_FORTITUDE,
                ns.mappedItems.ELIXIR_OF_IRONSKIN,
                ns.mappedItems.EARTHEN_ELIXIR,
                ns.mappedItems.ELIXIR_OF_SUPERIOR_DEFENSE,
            },
            fortitude = {
                ns.mappedItems.ELIXIR_OF_MAJOR_FORTITUDE,
                ns.mappedItems.MAJOR_TROLLS_BLOOD_POTION,
                ns.mappedItems.ELIXIR_OF_FORTITUDE,
            },
        }

        --- Concat one or more set keys into a deduped list.
        ---@param sets table<string,integer[]>
        ---@param ... string
        ---@return integer[]
        local function pickSets(sets, ...)
            local out, seen = {}, {}
            for _, key in ipairs({ ... }) do
                for _, id in ipairs(sets[key]) do
                    if not seen[id] then
                        seen[id] = true
                        out[#out + 1] = id
                    end
                end
            end
            return out
        end

        ---@param ... string
        ---@return table
        local function flask(...)
            return { name = "Flask", items = pickSets(flaskSets, ...) }
        end
        ---@param ... string
        ---@return table
        local function battle(...)
            return { name = "Battle Elixir", items = pickSets(battleSets, ...) }
        end
        ---@param ... string
        ---@return table
        local function guardian(...)
            return { name = "Guardian Elixir", items = pickSets(guardianSets, ...) }
        end

        -- Weapon enhancements.
        local sharpStoneEnchants = {
            ns.mappedItems.ADAMANTITE_SHARPENING_STONE,
            ns.mappedItems.ADAMANTITE_WEIGHTSTONE,
            ns.mappedItems.FEL_SHARPENING_STONE,
            ns.mappedItems.FEL_WEIGHTSTONE,
            ns.mappedItems.ELEMENTAL_SHARPENING_STONE,
        }
        ---@param slot WeaponSlot
        ---@return table
        local function sharpStone(slot)
            return { name = "Sharpening/Weight Stone", enchants = sharpStoneEnchants, slot = slot }
        end

        local wizardOilEnchants = {
            ns.mappedItems.SUPERIOR_WIZARD_OIL,
            ns.mappedItems.BRILLIANT_WIZARD_OIL,
        }
        ---@param slot WeaponSlot
        ---@return table
        local function wizardOil(slot)
            return { name = "Wizard Oil", enchants = wizardOilEnchants, slot = slot }
        end

        local manaOilEnchants = {
            ns.mappedItems.SUPERIOR_MANA_OIL,
            ns.mappedItems.BRILLIANT_MANA_OIL,
        }
        ---@param slot WeaponSlot
        ---@return table
        local function manaOil(slot)
            return { name = "Mana Oil", enchants = manaOilEnchants, slot = slot }
        end

        -- Shaman imbues (mainhand).
        local shamanImbueEnchants = {
            ns.mappedItems.WINDFURY_WEAPON_5,
            ns.mappedItems.FLAMETONGUE_WEAPON_7,
            ns.mappedItems.FROSTBRAND_WEAPON_6,
            ns.mappedItems.ROCKBITER_WEAPON_7,
        }

        -- Rogue poisons (apply both hands).
        local roguePoisonEnchants = {
            ns.mappedItems.INSTANT_POISON_7,
            ns.mappedItems.DEADLY_POISON_7,
            ns.mappedItems.WOUND_POISON_5,
            ns.mappedItems.MIND_NUMBING_POISON_3,
            ns.mappedItems.CRIPPLING_POISON_2,
        }

        -- Protection potions (uncategorized — not bound by elixir slot).
        local protectionPotions = {
            {
                name = "Fire Protection",
                items = {
                    ns.mappedItems.GREATER_FIRE_PROTECTION_POTION,
                    ns.mappedItems.MAJOR_FIRE_PROTECTION_POTION,
                },
            },
            {
                name = "Shadow Protection",
                items = {
                    ns.mappedItems.GREATER_SHADOW_PROTECTION_POTION,
                    ns.mappedItems.MAJOR_SHADOW_PROTECTION_POTION,
                },
            },
            {
                name = "Nature Protection",
                items = {
                    ns.mappedItems.GREATER_NATURE_PROTECTION_POTION,
                    ns.mappedItems.MAJOR_NATURE_PROTECTION_POTION,
                },
            },
            {
                name = "Arcane Protection",
                items = {
                    ns.mappedItems.GREATER_ARCANE_PROTECTION_POTION,
                    ns.mappedItems.MAJOR_ARCANE_PROTECTION_POTION,
                },
            },
            {
                name = "Frost Protection",
                items = {
                    ns.mappedItems.GREATER_FROST_PROTECTION_POTION,
                    ns.mappedItems.MAJOR_FROST_PROTECTION_POTION,
                },
            },
            {
                name = "Holy Protection",
                items = {
                    ns.mappedItems.GREATER_HOLY_PROTECTION_POTION,
                    ns.mappedItems.MAJOR_HOLY_PROTECTION_POTION,
                },
            },
        }

        -- TBC well-fed food, grouped by the buff each item grants.
        ---@type table<integer,integer[]>
        local foodSets = {
            [33256] = { ns.mappedItems.ROASTED_CLEFTHOOF, ns.mappedItems.ORONOKS_TUBER_OF_STRENGTH }, -- +20 Str / +20 Spi
            [33259] = { ns.mappedItems.RAVAGER_DOG }, -- +40 AP / +20 Spi
            [33261] = {
                ns.mappedItems.WARP_BURGER,
                ns.mappedItems.GRILLED_MUDFISH,
                ns.mappedItems.ORONOKS_TUBER_OF_AGILITY,
            }, -- +20 Agi / +20 Spi
            [33263] = {
                ns.mappedItems.BLACKENED_BASILISK,
                ns.mappedItems.POACHED_BLUEFISH,
                ns.mappedItems.CRUNCHY_SERPENT,
                ns.mappedItems.ORONOKS_TUBER_OF_SPELL_POWER,
            }, -- +23 Spell Dmg / +20 Spi
            [33265] = { ns.mappedItems.BLACKENED_SPOREFISH }, -- +8 mp5 / +20 Stam
            [33268] = { ns.mappedItems.GOLDEN_FISH_STICKS, ns.mappedItems.ORONOKS_TUBER_OF_HEALING }, -- +44 Healing / +20 Spi
            [33257] = { ns.mappedItems.SPICY_CRAWDAD, ns.mappedItems.FISHERMANS_FEAST }, -- +30 Stam / +20 Spi
            [33254] = {
                ns.mappedItems.BUZZARD_BITES,
                ns.mappedItems.FELTAIL_DELIGHT,
                ns.mappedItems.CLAM_BAR,
                ns.mappedItems.SPICY_SMOKED_SAUSAGE,
            }, -- +8 mp5 / +20 Stam (alt set)
            [35272] = {
                ns.mappedItems.TALBUK_STEAK,
                ns.mappedItems.MOKNATHAL_SHORTRIBS,
                ns.mappedItems.THE_GOLDEN_LINK,
                ns.mappedItems.HONEYED_HOLIDAY_HAM,
            }, -- +20 Stam / +20 Spi
            [43764] = { ns.mappedItems.SPICY_HOT_TALBUK }, -- +20 Hit / +20 Spi
        }

        ---@param ... integer buff spell IDs
        ---@return table
        local function food(...)
            local entries = {}
            for _, buff in ipairs({ ... }) do
                entries[#entries + 1] = { ids = foodSets[buff], buff = buff }
            end
            return { name = "Food", items = entries }
        end

        local rows = {}

        if classIndex == 1 then
            -- Warrior (DPS + Prot)
            rows = {
                flask("physical", "tank"),
                battle("strength", "agility"),
                guardian("fortitude", "defense", "mana"),
                sharpStone("mainhand"),
                sharpStone("offhand"),
                food(33256, 33259, 33257, 35272, 43764),
            }
        elseif classIndex == 2 then
            -- Paladin (Holy/Ret/Prot)
            rows = {
                {
                    name = "Salvation",
                    buffs = {
                        ns.mappedClassSpells.GREATER_SALVATION,
                        ns.mappedClassSpells.SALVATION,
                    },
                },
                {
                    name = "Aura",
                    buffs = {
                        ns.mappedClassSpells.AURA_SHADOW_RESISTANCE_4,
                        ns.mappedClassSpells.AURA_RETRIBUTION_6,
                        ns.mappedClassSpells.AURA_DEVOTION_8,
                        ns.mappedClassSpells.AURA_FIRE_RESISTANCE_4,
                        ns.mappedClassSpells.AURA_FROST_RESISTANCE_4,
                        ns.mappedClassSpells.AURA_CONCENTRATION,
                        ns.mappedClassSpells.AURA_CRUSADER,
                    },
                },
                flask("healer", "physical", "tank"),
                battle("healing", "strength", "spell"),
                guardian("mana", "wisdom", "defense", "fortitude"),
                {
                    name = "Mana Oil/Sharpening Stone",
                    enchants = concat(manaOilEnchants, sharpStoneEnchants),
                    slot = "mainhand",
                },
                food(33268, 33256, 33259, 33257, 33265, 43764, 35272),
            }
        elseif classIndex == 3 then
            -- Hunter (DPS)
            rows = {
                {
                    name = "Trueshot Aura",
                    buffs = {
                        ns.mappedClassSpells.TRUESHOT_AURA_4,
                    },
                },
                {
                    name = "Aspect",
                    buffs = {
                        ns.mappedClassSpells.ASPECT_HAWK_8,
                        ns.mappedClassSpells.ASPECT_MONKEY,
                        ns.mappedClassSpells.ASPECT_WILD,
                        ns.mappedClassSpells.ASPECT_PACK,
                        ns.mappedClassSpells.ASPECT_CHEETAH,
                    },
                },
                flask("physical"),
                battle("agility"),
                guardian("mana", "fortitude"),
                sharpStone("mainhand"),
                food(33261, 43764, 35272),
            }
        elseif classIndex == 4 then
            -- Rogue (DPS)
            rows = {
                flask("physical"),
                battle("agility"),
                guardian("fortitude", "mana"),
                {
                    name = "Poison/Stone",
                    enchants = concat(roguePoisonEnchants, sharpStoneEnchants),
                    slot = "mainhand",
                },
                {
                    name = "Poison/Stone",
                    enchants = concat(roguePoisonEnchants, sharpStoneEnchants),
                    slot = "offhand",
                },
                food(33261, 43764, 35272),
            }
        elseif classIndex == 5 then
            -- Priest (Holy/Disc/Shadow)
            rows = {
                {
                    name = "Inner Fire",
                    buffs = {
                        ns.mappedClassSpells.INNER_FIRE_7,
                    },
                },
                {
                    name = "Divine Spirit",
                    buffs = {
                        ns.mappedClassSpells.DIVINE_SPIRIT_5,
                        ns.mappedClassSpells.PRAYER_SPIRIT_2,
                    },
                },
                {
                    name = "Prayer/PW Fortitude",
                    buffs = {
                        ns.mappedClassSpells.PW_FORTITUDE_7,
                        ns.mappedClassSpells.PRAYER_FORTITUDE_3,
                    },
                },
                {
                    name = "Shadow Protection",
                    buffs = {
                        ns.mappedClassSpells.PRAYER_SHADOW_PROTECTION_3,
                        ns.mappedClassSpells.SHADOW_PROTECTION_4,
                        ns.mappedClassSpells.AURA_SHADOW_RESISTANCE_4,
                    },
                },
                flask("healer", "caster"),
                battle("healing", "shadow", "spell"),
                guardian("mana", "wisdom"),
                {
                    name = "Wizard/Mana Oil",
                    enchants = concat(manaOilEnchants, wizardOilEnchants),
                    slot = "mainhand",
                },
                food(33268, 33265, 33263, 33254, 35272),
            }
        elseif classIndex == 7 then
            -- Shaman (Resto/Ele/Enh)
            rows = {
                {
                    name = "Lightning Shield",
                    buffs = {
                        ns.mappedClassSpells.LIGHTNING_SHIELD_9,
                    },
                },
                flask("healer", "caster", "physical"),
                battle("healing", "spell", "strength"),
                guardian("mana", "wisdom"),
                {
                    name = "Mana Oil/Imbue",
                    enchants = concat(manaOilEnchants, shamanImbueEnchants),
                    slot = "mainhand",
                },
                { name = "Imbue", enchants = shamanImbueEnchants, slot = "offhand" },
                food(33268, 33265, 33263, 33256, 35272),
            }
        elseif classIndex == 8 then
            -- Mage
            rows = {
                {
                    name = "Armor",
                    buffs = {
                        ns.mappedClassSpells.MAGE_ARMOR_4,
                        ns.mappedClassSpells.ICE_ARMOR_5,
                        ns.mappedClassSpells.FROST_ARMOR_4,
                    },
                },
                {
                    name = "Arcane Intellect",
                    buffs = {
                        ns.mappedClassSpells.ARCANE_INTELLECT_6,
                        ns.mappedClassSpells.ARCANE_BRILLIANCE_2,
                    },
                },
                flask("caster"),
                battle("fire", "frost", "spell"),
                guardian("mana", "wisdom"),
                wizardOil("mainhand"),
                food(33263, 33265, 35272),
            }
        elseif classIndex == 9 then
            -- Warlock
            rows = {
                {
                    name = "Demon Armor",
                    buffs = {
                        ns.mappedClassSpells.DEMON_ARMOR_6,
                    },
                },
                {
                    name = "Pet/Sacrifice",
                    buffs = {
                        ns.mappedClassSpells.BURNING_WISH,
                        ns.mappedClassSpells.FEL_STAMINA,
                        ns.mappedClassSpells.TOUCH_OF_SHADOW_SUCCUBUS,
                        ns.mappedClassSpells.TOUCH_OF_SHADOW_FELGUARD,
                        ns.mappedClassSpells.FEL_ENERGY,
                        ns.mappedClassSpells.BLOOD_PACT_6,
                        ns.mappedClassSpells.SOUL_LINK,
                        ns.mappedClassSpells.MASTER_DEMONOLOGIST,
                    },
                },
                flask("caster"),
                battle("shadow", "fire", "spell"),
                guardian("mana", "wisdom"),
                wizardOil("mainhand"),
                food(33263, 33265, 35272),
            }
        elseif classIndex == 11 then
            -- Druid (Resto/Boomkin/Feral DPS/Feral Tank)
            rows = {
                {
                    name = "Mark/Gift of the Wild",
                    buffs = {
                        ns.mappedClassSpells.MARK_WILD_8,
                        ns.mappedClassSpells.GIFT_WILD_3,
                    },
                },
                { name = "Thorns", buffs = {
                    ns.mappedClassSpells.THORNS_7,
                } },
                {
                    name = "Omen of Clarity",
                    buffs = {
                        ns.mappedClassSpells.OMEN_CLARITY,
                    },
                },
                flask("healer", "caster", "physical", "tank"),
                battle("healing", "spell", "agility"),
                guardian("mana", "wisdom", "fortitude", "defense"),
                manaOil("mainhand"),
                food(33268, 33265, 33263, 33261, 35272),
            }
        end

        return concatTables(rows, protectionPotions)
    end

    if GetExpansionLevel() >= 1 then
        return buildTBC()
    end
    return buildClassic()
end
