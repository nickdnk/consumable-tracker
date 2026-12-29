local _, ns = ...
local L = ns.L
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

        -- WoW Forever turns Greater Firepower into a Holy elixir, adds a 30-minute elixir line and
        -- a healing elixir row for healers.
        if ns.isForever then
            local items = ns.mappedItems
            elixirSets.fire = { items.ELIXIR_OF_FIRE_POWER }
            elixirSets.strength = concat(elixirSets.strength, { items.ELIXIR_OF_THE_GRIZZLY, items.ELIXIR_OF_FEROCITY })
            elixirSets.mongoose = concat(elixirSets.mongoose, { items.ELIXIR_OF_CUNNING })
            elixirSets.spell = concat(elixirSets.spell, { items.ELIXIR_OF_THE_OWL })
            elixirSets.mageblood = concat(elixirSets.mageblood, { items.GREATER_MAGEBLOOD_ELIXIR })
            elixirSets.fortitude = { items.ELIXIR_OF_GREATER_FORTITUDE, items.ELIXIR_OF_FORTITUDE_FOREVER }
            elixirSets.defense = concat(elixirSets.defense, { items.ELIXIR_OF_THE_PHALANX })
            elixirSets.cleric = { items.GREATER_CLERICS_ELIXIR }
            elixirNames.cleric = "Cleric's Elixir"
        end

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
            return { name = L.ROW_FLASK, items = pickSets(flaskSets, ...) }
        end
        ---@param key string
        ---@return table
        local function elixir(key)
            return { name = elixirNames[key], items = elixirSets[key] }
        end
        ---@param key string
        ---@return table
        local function zanza(key)
            return { name = L.ROW_BLASTED_ZANZA, items = zanzaSets[key] }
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
            return { name = L.ROW_SHARP_WEIGHT, enchants = e, slot = slot }
        end

        local wizardOilEnchants = {
            ns.mappedItems.LESSER_WIZARD_OIL,
            ns.mappedItems.WIZARD_OIL,
            ns.mappedItems.BRILLIANT_WIZARD_OIL,
        }
        ---@param slot WeaponSlot
        ---@return table
        local function wizardOil(slot)
            return { name = L.ROW_WIZARD_OIL, enchants = wizardOilEnchants, slot = slot }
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
            return { name = name or L.ROW_MANA_OIL, enchants = e, slot = slot }
        end

        -- Rogue poisons (mainhand + offhand).
        local roguePoisons = {
            ns.mappedItems.INSTANT_POISON_6,
            ns.mappedItems.DEADLY_POISON_5,
        }

        -- Shaman imbues.
        local shamanImbues = {
            ns.mappedImbues.ROCKBITER_WEAPON_7,
            ns.mappedImbues.WINDFURY_WEAPON_4,
            ns.mappedImbues.FLAMETONGUE_WEAPON_6,
            ns.mappedImbues.FROSTBRAND_WEAPON_5,
        }

        local classicFood = {
            ns.mappedItems.CLAMLETTE_SURPRISE,
            ns.mappedItems.HEAVY_KODO_STEW,
            ns.mappedItems.MONSTER_OMELETTE,
            ns.mappedItems.SPICED_CHILI_CRAB,
            ns.mappedItems.SPIDER_SAUSAGE,
            ns.mappedItems.TENDER_WOLF_STEAK,
            ns.mappedItems.GRILLED_SQUID,
            ns.mappedItems.DIRGES_CHIMERA_CHOPS,
            ns.mappedItems.SMOKED_DESERT_DUMPLING,
            ns.mappedItems.NIGHTFIN_SOUP,
            ns.mappedItems.BLESSED_SUNFRUIT,
            ns.mappedItems.BLESSED_SUNFRUIT_JUICE,
        }

        -- WoW Forever food grants one stat per item; sets hold the highest tiers of each stat.
        local foreverFoodSets = {
            stamina = {
                ns.mappedItems.SAVORY_TURTLE_STEW,
                ns.mappedItems.CLAM_LINGUINE,
                ns.mappedItems.DIRGES_CHIMERA_CHOPS,
                ns.mappedItems.MONSTER_OMELETTE,
                ns.mappedItems.SPIDER_SAUSAGE,
            },
            agility = {
                ns.mappedItems.FLANK_AU_POIVRE,
                ns.mappedItems.SWIFTSTRIKE_STEAK,
                ns.mappedItems.TENDER_WOLF_STEAK,
                ns.mappedItems.TENDER_WOLF_STEAK_FOREVER,
                ns.mappedItems.JUNGLE_STEW,
            },
            intellect = {
                ns.mappedItems.SOARING_PAMPLONA,
                ns.mappedItems.BAT_HACHEE,
                ns.mappedItems.PREHISTORIC_PULLED_RAPTOR,
                ns.mappedItems.RUNN_TUM_TUBER_SURPRISE,
            },
            strength = {
                ns.mappedItems.SMOKED_DESERT_DUMPLING,
                ns.mappedItems.BEAR_BRUSCITTI,
                ns.mappedItems.STEAMING_STAG_STEAK,
                ns.mappedItems.BLESSED_SUNFRUIT,
            },
            ap = {
                ns.mappedItems.POACHED_SUNSCALE_SALMON,
                ns.mappedItems.MIGHTFISH_STEAK,
            },
            spell = {
                ns.mappedItems.LOBSTER_STEW,
                ns.mappedItems.BAKED_SALMON,
            },
            crit = {
                ns.mappedItems.GRILLED_SQUID,
                ns.mappedItems.HOT_SMOKED_BASS,
            },
            healing = {
                ns.mappedItems.SAGES_TEA,
            },
            spirit = {
                ns.mappedItems.WICKED_SMOOTHIE,
                ns.mappedItems.BLESSED_SUNFRUIT_JUICE,
            },
            armor = {
                ns.mappedItems.PLATED_ARMORFISH,
            },
        }

        -- Stats each class's default rows are built around (melee, caster or healer).
        local foreverFoodByClass = {
            [1] = { "strength", "ap", "crit", "stamina", "armor" }, -- Warrior
            [2] = { "healing", "intellect", "spirit", "stamina" }, -- Paladin
            [3] = { "agility", "ap", "crit", "stamina" }, -- Hunter
            [4] = { "agility", "ap", "crit", "stamina" }, -- Rogue
            [5] = { "healing", "spell", "intellect", "spirit", "stamina" }, -- Priest
            [7] = { "healing", "intellect", "spirit", "stamina" }, -- Shaman
            [8] = { "spell", "intellect", "stamina" }, -- Mage
            [9] = { "spell", "intellect", "stamina" }, -- Warlock
            [11] = { "healing", "intellect", "spirit", "stamina" }, -- Druid
        }

        ---@return integer[]
        local function foodItems()
            local stats = ns.isForever and foreverFoodByClass[classIndex]
            if not stats then
                return classicFood
            end
            return pickSets(foreverFoodSets, unpack(stats))
        end

        -- Shared rows (apply to all classes).
        local sharedRows = {
            elixir("fortitude"),
            elixir("defense"),
            elixir("trolls"),
            {
                name = L.ROW_BEER,
                items = {
                    ns.mappedItems.RUMSEY_RUM,
                    ns.mappedItems.RUMSEY_RUM_BLACK_LABEL,
                    ns.mappedItems.GORDOK_GREEN_GROG,
                },
            },
            {
                name = L.ROW_FOOD,
                items = foodItems(),
            },
        }

        -- Protection potions.
        local protectionPotions = {
            {
                name = L.ROW_FIRE_PROT,
                items = {
                    ns.mappedItems.FIRE_PROTECTION_POTION,
                    ns.mappedItems.GREATER_FIRE_PROTECTION_POTION,
                },
            },
            {
                name = L.ROW_SHADOW_PROT,
                items = {
                    ns.mappedItems.SHADOW_PROTECTION_POTION,
                    ns.mappedItems.GREATER_SHADOW_PROTECTION_POTION,
                },
            },
            {
                name = L.ROW_NATURE_PROT,
                items = {
                    ns.mappedItems.NATURE_PROTECTION_POTION,
                    ns.mappedItems.GREATER_NATURE_PROTECTION_POTION,
                },
            },
            {
                name = L.ROW_ARCANE_PROT,
                items = {
                    -- no regular arcane protection potion exists
                    ns.mappedItems.GREATER_ARCANE_PROTECTION_POTION,
                },
            },
            {
                name = L.ROW_FROST_PROT,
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
            local healer = {
                manaOil("mainhand"),
                flask("healer"),
                elixir("mageblood"),
                zanza("caster"),
            }
            if ns.isForever then
                healer[#healer + 1] = elixir("cleric")
            end
            return healer
        end

        local rows = {}

        if classIndex == 1 then
            -- Warrior
            rows = concatTables(meleeRows(), { elixir("arthas") })
        elseif classIndex == 2 then
            -- Paladin (WoW Forever has no Blessing of Salvation)
            local salvationRow = {
                name = L.ROW_SALVATION,
                buffs = {
                    ns.mappedClassSpells.SALVATION,
                    ns.mappedClassSpells.GREATER_SALVATION,
                },
            }
            rows = concatTables(ns.isForever and {} or { salvationRow }, {
                {
                    name = L.ROW_AURA,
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
                    name = L.ROW_TRUESHOT,
                    buffs = {
                        ns.mappedClassSpells.TRUESHOT_AURA_3,
                    },
                },
                {
                    name = L.ROW_ASPECT,
                    buffs = {
                        -- AQ20 book for classic
                        ns.api.IsSpellKnown(ns.mappedClassSpells.ASPECT_HAWK_7) and ns.mappedClassSpells.ASPECT_HAWK_7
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
            -- Rogue
            local weaponRows = {
                sharpStone("mainhand", roguePoisons),
                sharpStone("offhand", roguePoisons),
            }
            if ns.isForever then
                -- Poisons stack with stones there, so each gets its own row.
                weaponRows = {
                    { name = L.ROW_POISON, enchants = roguePoisons, slot = "mainhand" },
                    { name = L.ROW_POISON, enchants = roguePoisons, slot = "offhand" },
                    sharpStone("mainhand"),
                    sharpStone("offhand"),
                }
            end
            rows = concatTables(weaponRows, {
                elixir("strength"),
                elixir("ap"),
                flask("physical"),
                elixir("mongoose"),
                zanza("melee"),
            })
        elseif classIndex == 5 then
            -- Priest
            rows = concatTables({
                {
                    name = L.ROW_INNER_FIRE,
                    buffs = {
                        ns.mappedClassSpells.INNER_FIRE_6,
                    },
                },
                {
                    name = L.ROW_DIVINE_SPIRIT,
                    buffs = {
                        ns.mappedClassSpells.DIVINE_SPIRIT_4,
                        ns.mappedClassSpells.PRAYER_SPIRIT_1,
                    },
                },
                {
                    name = L.ROW_PRAYER_FORT,
                    buffs = {
                        ns.mappedClassSpells.PW_FORTITUDE_6,
                        ns.mappedClassSpells.PRAYER_FORTITUDE_2,
                    },
                },
                {
                    name = L.ROW_SHADOW_PROT,
                    buffs = {
                        ns.mappedClassSpells.PRAYER_SHADOW_PROTECTION_2,
                        ns.mappedClassSpells.SHADOW_PROTECTION_3,
                        ns.mappedClassSpells.AURA_SHADOW_RESISTANCE_3, -- Pala Shadow protection; doesn't stack.
                    },
                },
            }, healerRows())
        elseif classIndex == 7 then
            -- Shaman
            local weaponRows = { manaOil("mainhand", L.ROW_MANA_OIL_IMBUE, shamanImbues) }
            if ns.isForever then
                -- Imbues stack with oils there, so each gets its own row.
                weaponRows = {
                    { name = L.ROW_IMBUE, enchants = shamanImbues, slot = "mainhand" },
                    manaOil("mainhand"),
                }
            end
            rows = concatTables(
                {
                    {
                        name = L.ROW_LIGHTNING_SHIELD,
                        buffs = {
                            ns.mappedClassSpells.LIGHTNING_SHIELD_7,
                        },
                    },
                },
                weaponRows,
                {
                    flask("healer"),
                    elixir("mageblood"),
                    zanza("caster"),
                }
            )
            if ns.isForever then
                rows[#rows + 1] = elixir("cleric")
            end
        elseif classIndex == 8 then
            -- Mage
            local mageScrollRows = {}
            if ns.isForever then
                -- Only one imbue can be active; it stacks with the wizard oil row.
                mageScrollRows[1] = {
                    name = L.ROW_IMBUE,
                    enchants = {
                        ns.mappedItems.SCROLL_OF_IMBUE_GREATER_FROST,
                        ns.mappedItems.SCROLL_OF_IMBUE_GREATER_FLAME,
                        ns.mappedItems.SCROLL_OF_IMBUE_PRECISION,
                        ns.mappedItems.SCROLL_OF_IMBUE_ACCURACY,
                        ns.mappedItems.SCROLL_OF_IMBUE_QUICKENING,
                        ns.mappedItems.SCROLL_OF_IMBUE_BALEFROST,
                        ns.mappedItems.SCROLL_OF_IMBUE_BALEFLAME,
                        ns.mappedItems.SCROLL_OF_IMBUE_STRIKING,
                        ns.mappedItems.SCROLL_OF_IMBUE_FROST,
                        ns.mappedItems.SCROLL_OF_IMBUE_FLAME,
                        ns.mappedItems.SCROLL_OF_IMBUE_SPELLBREAK,
                        ns.mappedItems.SCROLL_OF_IMBUE_LESSER_FLAME,
                        ns.mappedItems.SCROLL_OF_IMBUE_SPARK,
                        ns.mappedItems.SCROLL_OF_IMBUE_MANABLADE,
                        ns.mappedItems.SCROLL_OF_IMBUE_ICEKNIFE,
                        ns.mappedItems.SCROLL_OF_IMBUE_CHILLKNIFE,
                    },
                    slot = "mainhand",
                }
                mageScrollRows[2] = {
                    name = L.ROW_SCROLLS,
                    items = {
                        ns.mappedItems.SCROLL_OF_CAT_FAMILIAR,
                        ns.mappedItems.SCROLL_OF_FROG_FAMILIAR,
                        ns.mappedItems.SCROLL_OF_RAT_FAMILIAR,
                    },
                }
            end
            rows = concatTables({
                {
                    name = L.ROW_ARMOR,
                    buffs = {
                        ns.mappedClassSpells.MAGE_ARMOR_3,
                        ns.mappedClassSpells.ICE_ARMOR_4,
                        ns.mappedClassSpells.FROST_ARMOR_3,
                    },
                },
                {
                    name = L.ROW_ARCANE_INTELLECT,
                    buffs = {
                        ns.mappedClassSpells.ARCANE_INTELLECT_5,
                        ns.mappedClassSpells.ARCANE_BRILLIANCE_1,
                    },
                },
                elixir("frost"),
            }, mageScrollRows, casterRows())
        elseif classIndex == 9 then
            -- Warlock
            local warlockImbueRows = {}
            if ns.isForever then
                -- Highest-rank stones; they stack with the wizard oil row.
                warlockImbueRows[1] = {
                    name = L.ROW_IMBUE,
                    enchants = {
                        ns.mappedItems.MAJOR_SPELLSTONE,
                        ns.mappedItems.MAJOR_FIRESTONE,
                    },
                    slot = "mainhand",
                }
            end
            rows = concatTables({
                {
                    name = L.ROW_DEMON_ARMOR,
                    buffs = {
                        ns.mappedClassSpells.DEMON_ARMOR_5,
                    },
                },
                {
                    name = L.ROW_PET_SACRIFICE,
                    buffs = {
                        ns.mappedClassSpells.BLOOD_PACT_5,
                        ns.mappedClassSpells.SOUL_LINK,
                        ns.mappedClassSpells.DEMONIC_SACRIFICE,
                            -- WoW Forever has no Master Demonologist; trailing nil is dropped.
                        not ns.isForever and ns.mappedClassSpells.MASTER_DEMONOLOGIST or nil,
                    },
                },
                elixir("shadow"),
            }, warlockImbueRows, casterRows())
        elseif classIndex == 11 then
            -- Druid
            rows = concatTables({
                {
                    name = L.ROW_MARK_GOTW,
                    buffs = {
                        ns.mappedClassSpells.MARK_WILD_7,
                        ns.mappedClassSpells.GIFT_WILD_2,
                    },
                },
                { name = L.ROW_THORNS, buffs = {
                    ns.mappedClassSpells.THORNS_6,
                } },
                {
                    name = L.ROW_OMEN,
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
                ns.mappedItems.ROIDS,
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
            return { name = L.ROW_FLASK, items = pickSets(flaskSets, ...) }
        end
        ---@param ... string
        ---@return table
        local function battle(...)
            return { name = L.ROW_BATTLE_ELIXIR, items = pickSets(battleSets, ...) }
        end
        ---@param ... string
        ---@return table
        local function guardian(...)
            return { name = L.ROW_GUARDIAN_ELIXIR, items = pickSets(guardianSets, ...) }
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
            return { name = L.ROW_SHARP_WEIGHT, enchants = sharpStoneEnchants, slot = slot }
        end

        local wizardOilEnchants = {
            ns.mappedItems.SUPERIOR_WIZARD_OIL,
            ns.mappedItems.BRILLIANT_WIZARD_OIL,
        }
        ---@param slot WeaponSlot
        ---@return table
        local function wizardOil(slot)
            return { name = L.ROW_WIZARD_OIL, enchants = wizardOilEnchants, slot = slot }
        end

        local manaOilEnchants = {
            ns.mappedItems.SUPERIOR_MANA_OIL,
            ns.mappedItems.BRILLIANT_MANA_OIL,
        }
        ---@param slot WeaponSlot
        ---@return table
        local function manaOil(slot)
            return { name = L.ROW_MANA_OIL, enchants = manaOilEnchants, slot = slot }
        end

        -- Shaman imbues (mainhand).
        local shamanImbueEnchants = {
            ns.mappedImbues.WINDFURY_WEAPON_5,
            ns.mappedImbues.FLAMETONGUE_WEAPON_7,
            ns.mappedImbues.FROSTBRAND_WEAPON_6,
            ns.mappedImbues.ROCKBITER_WEAPON_7,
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
                name = L.ROW_FIRE_PROT,
                items = {
                    ns.mappedItems.GREATER_FIRE_PROTECTION_POTION,
                    ns.mappedItems.MAJOR_FIRE_PROTECTION_POTION,
                },
            },
            {
                name = L.ROW_SHADOW_PROT,
                items = {
                    ns.mappedItems.GREATER_SHADOW_PROTECTION_POTION,
                    ns.mappedItems.MAJOR_SHADOW_PROTECTION_POTION,
                },
            },
            {
                name = L.ROW_NATURE_PROT,
                items = {
                    ns.mappedItems.GREATER_NATURE_PROTECTION_POTION,
                    ns.mappedItems.MAJOR_NATURE_PROTECTION_POTION,
                },
            },
            {
                name = L.ROW_ARCANE_PROT,
                items = {
                    ns.mappedItems.GREATER_ARCANE_PROTECTION_POTION,
                    ns.mappedItems.MAJOR_ARCANE_PROTECTION_POTION,
                },
            },
            {
                name = L.ROW_FROST_PROT,
                items = {
                    ns.mappedItems.GREATER_FROST_PROTECTION_POTION,
                    ns.mappedItems.MAJOR_FROST_PROTECTION_POTION,
                },
            },
            {
                name = L.ROW_HOLY_PROT,
                items = {
                    ns.mappedItems.GREATER_HOLY_PROTECTION_POTION,
                    ns.mappedItems.MAJOR_HOLY_PROTECTION_POTION,
                },
            },
        }

        -- TBC food sets keyed by stat. Validator auto-groups items sharing the
        -- same well-fed buff (via ns.mappedItemBuffs) into one multi-item entry.
        local foodSets = {
            strength = { ns.mappedItems.ROASTED_CLEFTHOOF, ns.mappedItems.ORONOKS_TUBER_OF_STRENGTH },
            ap = { ns.mappedItems.RAVAGER_DOG },
            agility = {
                ns.mappedItems.WARP_BURGER,
                ns.mappedItems.GRILLED_MUDFISH,
                ns.mappedItems.ORONOKS_TUBER_OF_AGILITY,
            },
            spell = {
                ns.mappedItems.BLACKENED_BASILISK,
                ns.mappedItems.POACHED_BLUEFISH,
                ns.mappedItems.CRUNCHY_SERPENT,
                ns.mappedItems.ORONOKS_TUBER_OF_SPELL_POWER,
            },
            mp5 = { ns.mappedItems.BLACKENED_SPOREFISH },
            healing = { ns.mappedItems.GOLDEN_FISH_STICKS, ns.mappedItems.ORONOKS_TUBER_OF_HEALING },
            stamSpirit = { ns.mappedItems.SPICY_CRAWDAD, ns.mappedItems.FISHERMANS_FEAST },
            mp5Alt = {
                ns.mappedItems.BUZZARD_BITES,
                ns.mappedItems.FELTAIL_DELIGHT,
                ns.mappedItems.CLAM_BAR,
                ns.mappedItems.SPICY_SMOKED_SAUSAGE,
            },
            stam = {
                ns.mappedItems.TALBUK_STEAK,
                ns.mappedItems.MOKNATHAL_SHORTRIBS,
                ns.mappedItems.THE_GOLDEN_LINK,
                ns.mappedItems.HONEYED_HOLIDAY_HAM,
            },
            hit = { ns.mappedItems.SPICY_HOT_TALBUK },
        }

        ---@param ... string foodSets keys
        ---@return table
        local function food(...)
            return { name = L.ROW_FOOD, items = pickSets(foodSets, ...) }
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
                food("strength", "ap", "stamSpirit", "stam", "hit"),
            }
        elseif classIndex == 2 then
            -- Paladin (Holy/Ret/Prot)
            rows = {
                {
                    name = L.ROW_SALVATION,
                    buffs = {
                        ns.mappedClassSpells.GREATER_SALVATION,
                        ns.mappedClassSpells.SALVATION,
                    },
                },
                {
                    name = L.ROW_AURA,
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
                    name = L.ROW_MANA_OIL_SHARP,
                    enchants = concat(manaOilEnchants, sharpStoneEnchants),
                    slot = "mainhand",
                },
                food("healing", "strength", "ap", "stamSpirit", "mp5", "hit", "stam"),
            }
        elseif classIndex == 3 then
            -- Hunter (DPS)
            rows = {
                {
                    name = L.ROW_TRUESHOT,
                    buffs = {
                        ns.mappedClassSpells.TRUESHOT_AURA_4,
                    },
                },
                {
                    name = L.ROW_ASPECT,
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
                food("agility", "hit", "stam"),
            }
        elseif classIndex == 4 then
            -- Rogue (DPS)
            rows = {
                flask("physical"),
                battle("agility"),
                guardian("fortitude", "mana"),
                {
                    name = L.ROW_POISON_STONE,
                    enchants = concat(roguePoisonEnchants, sharpStoneEnchants),
                    slot = "mainhand",
                },
                {
                    name = L.ROW_POISON_STONE,
                    enchants = concat(roguePoisonEnchants, sharpStoneEnchants),
                    slot = "offhand",
                },
                food("agility", "hit", "stam"),
            }
        elseif classIndex == 5 then
            -- Priest (Holy/Disc/Shadow)
            rows = {
                {
                    name = L.ROW_INNER_FIRE,
                    buffs = {
                        ns.mappedClassSpells.INNER_FIRE_7,
                    },
                },
                {
                    name = L.ROW_DIVINE_SPIRIT,
                    buffs = {
                        ns.mappedClassSpells.DIVINE_SPIRIT_5,
                        ns.mappedClassSpells.PRAYER_SPIRIT_2,
                    },
                },
                {
                    name = L.ROW_PRAYER_FORT,
                    buffs = {
                        ns.mappedClassSpells.PW_FORTITUDE_7,
                        ns.mappedClassSpells.PRAYER_FORTITUDE_3,
                    },
                },
                {
                    name = L.ROW_SHADOW_PROT,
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
                    name = L.ROW_WIZARD_MANA_OIL,
                    enchants = concat(manaOilEnchants, wizardOilEnchants),
                    slot = "mainhand",
                },
                food("healing", "mp5", "spell", "mp5Alt", "stam"),
            }
        elseif classIndex == 7 then
            -- Shaman (Resto/Ele/Enh)
            rows = {
                {
                    name = L.ROW_LIGHTNING_SHIELD,
                    buffs = {
                        ns.mappedClassSpells.LIGHTNING_SHIELD_9,
                    },
                },
                flask("healer", "caster", "physical"),
                battle("healing", "spell", "strength"),
                guardian("mana", "wisdom"),
                {
                    name = L.ROW_MANA_OIL_IMBUE,
                    enchants = concat(manaOilEnchants, shamanImbueEnchants),
                    slot = "mainhand",
                },
                { name = L.ROW_IMBUE, enchants = shamanImbueEnchants, slot = "offhand" },
                food("healing", "mp5", "spell", "strength", "stam"),
            }
        elseif classIndex == 8 then
            -- Mage
            rows = {
                {
                    name = L.ROW_ARMOR,
                    buffs = {
                        ns.mappedClassSpells.MAGE_ARMOR_4,
                        ns.mappedClassSpells.ICE_ARMOR_5,
                        ns.mappedClassSpells.FROST_ARMOR_4,
                    },
                },
                {
                    name = L.ROW_ARCANE_INTELLECT,
                    buffs = {
                        ns.mappedClassSpells.ARCANE_INTELLECT_6,
                        ns.mappedClassSpells.ARCANE_BRILLIANCE_2,
                    },
                },
                flask("caster"),
                battle("fire", "frost", "spell"),
                guardian("mana", "wisdom"),
                wizardOil("mainhand"),
                food("spell", "mp5", "stam"),
            }
        elseif classIndex == 9 then
            -- Warlock
            rows = {
                {
                    name = L.ROW_DEMON_ARMOR,
                    buffs = {
                        ns.mappedClassSpells.DEMON_ARMOR_6,
                    },
                },
                {
                    name = L.ROW_PET_SACRIFICE,
                    buffs = {
                        ns.mappedClassSpells.BLOOD_PACT_6,
                        ns.mappedClassSpells.SOUL_LINK,
                        ns.mappedClassSpells.DEMONIC_SACRIFICE,
                        ns.mappedClassSpells.MASTER_DEMONOLOGIST,
                    },
                },
                flask("caster"),
                battle("shadow", "fire", "spell"),
                guardian("mana", "wisdom"),
                wizardOil("mainhand"),
                food("spell", "mp5", "stam"),
            }
        elseif classIndex == 11 then
            -- Druid (Resto/Boomkin/Feral DPS/Feral Tank)
            rows = {
                {
                    name = L.ROW_MARK_GOTW,
                    buffs = {
                        ns.mappedClassSpells.MARK_WILD_8,
                        ns.mappedClassSpells.GIFT_WILD_3,
                    },
                },
                { name = L.ROW_THORNS, buffs = {
                    ns.mappedClassSpells.THORNS_7,
                } },
                {
                    name = L.ROW_OMEN,
                    buffs = {
                        ns.mappedClassSpells.OMEN_CLARITY,
                    },
                },
                flask("healer", "caster", "physical", "tank"),
                battle("healing", "spell", "agility"),
                guardian("mana", "wisdom", "fortitude", "defense"),
                manaOil("mainhand"),
                food("healing", "mp5", "spell", "agility", "stam"),
            }
        end

        return concatTables(rows, protectionPotions)
    end

    if GetExpansionLevel() >= 1 then
        return buildTBC()
    end
    return buildClassic()
end
