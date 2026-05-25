local _, ns = ...
function ConsumableTrackerAddon:BuildDefaultConfig()
    --- @param t1 table
    --- @param ... table
    --- @return table
    local function concatTables(t1, ...)
        local tables = { ... } -- Pack the variable arguments into a table
        for _, t2 in ipairs(tables) do
            for i = 1, #t2 do
                t1[#t1 + 1] = t2[i]
            end
        end
        return t1
    end

    local expansionLevel = GetExpansionLevel()

    local sharedDefaults = {
        {
            name = "Elixir of Fortitude",
            items = {
                ns.mappedItems.ELIXIR_OF_FORTITUDE,
            }
        },
        {
            name = "Elixir of Defense",
            items = {
                ns.mappedItems.ELIXIR_OF_GREATER_DEFENSE,
                ns.mappedItems.ELIXIR_OF_SUPERIOR_DEFENSE,
            }
        },
        {
            name = "Troll's Blood",
            items = {
                ns.mappedItems.MIGHTY_TROLLS_BLOOD_POTION,
                ns.mappedItems.MAJOR_TROLLS_BLOOD_POTION,
            }
        },
        {
            name = "Beer",
            items = {
                17048,
                21151,
                18269
            }
        },
        {
            name = "Food",
            items = {
                -- Well Fed +12
                {
                    ids = { 16971, 12215, 12218, 12216, 17222, 18045 },
                    buff = 19710
                },
                -- Agility Squid
                {
                    ids = { 13928 },
                    buff = 18192
                },
                -- Chimera
                {
                    ids = { 21023 },
                    buff = 25661
                },
                -- Desert Dumplings
                {
                    ids = { 20452 },
                    buff = 24799
                },
                -- Nightfin Soup
                {
                    ids = { 13931 },
                    buff = 18194
                },
                -- Blessed Sunfruit
                {
                    ids = { 13810 },
                    buff = 18125

                },
                -- Blessed Sunfruit Juice
                {
                    ids = { 13813 },
                    buff = 18141
                }
            }
        },
    }

    if (expansionLevel >= 1) then
        table.insert(sharedDefaults[1].items, ns.mappedItems.ELIXIR_OF_MAJOR_FORTITUDE);
        table.insert(sharedDefaults[2].items, ns.mappedItems.ELIXIR_OF_MAJOR_DEFENSE);
    end

    local mongoose = {
        name = expansionLevel >= 1 and "Agility/Crit" or "Elixir of The Mongoose",
        items = expansionLevel >= 1 and {
            ns.mappedItems.ELIXIR_OF_THE_MONGOOSE,
            ns.mappedItems.ELIXIR_OF_MAJOR_AGILITY
        } or {
            ns.mappedItems.ELIXIR_OF_THE_MONGOOSE
        }
    }

    local arthas = {
        name = "Gift of Arthas",
        items = {
            ns.mappedItems.GIFT_OF_ARTHAS
        }
    }

    local mageblood = {
        name = "Mageblood",
        items = {
            ns.mappedItems.MAGEBLOOD_POTION
        }
    }

    if expansionLevel >= 1 then
        table.insert(mageblood.items, ns.mappedItems.ELIXIR_OF_MAJOR_MAGEBLOOD);
    end

    local titans = {
        name = expansionLevel >= 1 and "Flask of Fortification" or "Flask of the Titans",
        items = expansionLevel >= 1 and {
            ns.mappedItems.FLASK_OF_FORTIFICATION,
            ns.mappedItems.SHATTRATH_FLASK_OF_FORTIFICATION,
        } or {
            ns.mappedItems.FLASK_OF_THE_TITANS,
        }
    }

    local meleeBLZanza = {
        name = "Blasted Lands/Zanza",
        items = {
            8411,
            8410,
            8412,
            20079
        }
    }

    local casterBLZanza = {
        name = "Blasted Lands/Zanza",
        items = {
            8411,
            8423,
            8424,
            20079
        }
    }

    local meleeShared = {
        {
            name = "Sharpening/Weight Stone",
            enchants = {
                ns.mappedItems.DENSE_SHARPENING_STONE,
                ns.mappedItems.DENSE_WEIGHTSTONE,
                ns.mappedItems.ELEMENTAL_SHARPENING_STONE,
            },
            slot = "mainhand"
        },
        {
            name = "Sharpening/Weight Stone",
            enchants = {
                ns.mappedItems.DENSE_SHARPENING_STONE,
                ns.mappedItems.DENSE_WEIGHTSTONE,
                ns.mappedItems.ELEMENTAL_SHARPENING_STONE,
            },
            slot = "offhand"
        },
        {
            name = "Strength",
            items = {
                ns.mappedItems.JUJU_POWER,
                ns.mappedItems.ELIXIR_OF_GIANTS,
            }
        },
        {
            name = "Attack Power",
            items = {
                ns.mappedItems.JUJU_MIGHT,
                ns.mappedItems.WINTERFALL_FIREWATER,
            }
        },
        titans,
        mongoose,
        meleeBLZanza
    }

    if (expansionLevel >= 1) then
        table.insert(meleeShared[1].enchants, ns.mappedItems.ADAMANTITE_WEIGHTSTONE);
        table.insert(meleeShared[2].enchants, ns.mappedItems.ADAMANTITE_WEIGHTSTONE);
        table.insert(meleeShared[1].enchants, ns.mappedItems.ADAMANTITE_SHARPENING_STONE);
        table.insert(meleeShared[2].enchants, ns.mappedItems.ADAMANTITE_SHARPENING_STONE);
        table.insert(meleeShared[3].items, ns.mappedItems.ELIXIR_OF_MAJOR_STRENGTH);
        table.insert(meleeShared[4].items, ns.mappedItems.ONSLAUGHT_ELIXIR);
    end

    local casterShared = {
        {
            name = "Wizard Oil",
            enchants = {
                ns.mappedItems.LESSER_WIZARD_OIL,
                ns.mappedItems.WIZARD_OIL,
                ns.mappedItems.BRILLIANT_WIZARD_OIL,
            },
            slot = "mainhand"
        },
        {
            name = "Flasks",
            items = expansionLevel >= 1 and {
                ns.mappedItems.FLASK_OF_PURE_DEATH,
                ns.mappedItems.FLASK_OF_BLINDING_LIGHT,
                ns.mappedItems.FLASK_OF_FORTIFICATION,
                ns.mappedItems.SHATTRATH_FLASK_OF_PURE_DEATH,
                ns.mappedItems.SHATTRATH_FLASK_OF_BLINDING_LIGHT,
                ns.mappedItems.SHATTRATH_FLASK_OF_SUPREME_POWER,
            } or {
                ns.mappedItems.FLASK_OF_THE_TITANS,
                ns.mappedItems.FLASK_OF_SUPREME_POWER,
            }
        },
        {
            name = "Spell Power",
            items = {
                ns.mappedItems.ARCANE_ELIXIR,
                ns.mappedItems.GREATER_ARCANE_ELIXIR,
            }
        },
        {
            name = "Elixir of Firepower",
            items = {
                ns.mappedItems.ELIXIR_OF_GREATER_FIREPOWER,
            }
        },
        mageblood,
        casterBLZanza,
    }

    if (expansionLevel >= 1) then
        table.insert(casterShared[1].enchants, ns.mappedItems.SUPERIOR_WIZARD_OIL);
        table.insert(casterShared[3].items, ns.mappedItems.ADEPTS_ELIXIR);
        table.insert(casterShared[4].items, ns.mappedItems.ELIXIR_OF_MAJOR_FIREPOWER);
    end

    local healerShared = {
        {
            name = "Mana Oil",
            enchants = {
                ns.mappedItems.LESSER_MANA_OIL,
                ns.mappedItems.BRILLIANT_MANA_OIL,
            },
            slot = "mainhand"
        },
        {
            name = "Flasks",
            items = expansionLevel >= 1 and {
                ns.mappedItems.FLASK_OF_PURE_DEATH,
                ns.mappedItems.FLASK_OF_BLINDING_LIGHT,
                ns.mappedItems.FLASK_OF_FORTIFICATION,
                ns.mappedItems.SHATTRATH_FLASK_OF_PURE_DEATH,
                ns.mappedItems.SHATTRATH_FLASK_OF_BLINDING_LIGHT,
                ns.mappedItems.SHATTRATH_FLASK_OF_SUPREME_POWER,
                ns.mappedItems.FLASK_OF_DISTILLED_WISDOM,
            } or {
                ns.mappedItems.FLASK_OF_THE_TITANS,
                ns.mappedItems.FLASK_OF_DISTILLED_WISDOM,
            }
        },
        mageblood,
        casterBLZanza,
    }

    if (expansionLevel >= 1) then
        table.insert(healerShared[1].enchants, ns.mappedItems.SUPERIOR_MANA_OIL);
    end

    local protectionPotions = {
        {
            name = "Fire Protection",
            items = expansionLevel >= 1 and {
                ns.mappedItems.GREATER_FIRE_PROTECTION_POTION,
                ns.mappedItems.MAJOR_FIRE_PROTECTION_POTION,
            } or {
                ns.mappedItems.FIRE_PROTECTION_POTION,
                ns.mappedItems.GREATER_FIRE_PROTECTION_POTION,
            }
        },
        {
            name = "Shadow Protection",
            items = expansionLevel >= 1 and {
                ns.mappedItems.GREATER_SHADOW_PROTECTION_POTION,
                ns.mappedItems.MAJOR_SHADOW_PROTECTION_POTION,
            } or {
                ns.mappedItems.SHADOW_PROTECTION_POTION,
                ns.mappedItems.GREATER_SHADOW_PROTECTION_POTION,
            }
        },
        {
            name = "Nature Protection",
            items = expansionLevel >= 1 and {
                ns.mappedItems.GREATER_NATURE_PROTECTION_POTION,
                ns.mappedItems.MAJOR_NATURE_PROTECTION_POTION,
            } or {
                ns.mappedItems.NATURE_PROTECTION_POTION,
                ns.mappedItems.GREATER_NATURE_PROTECTION_POTION,
            }
        },
        {
            name = "Arcane Protection",
            items = expansionLevel >= 1 and {
                ns.mappedItems.GREATER_ARCANE_PROTECTION_POTION,
                ns.mappedItems.MAJOR_ARCANE_PROTECTION_POTION,
            } or {
                -- no regular arcane protection potion exists
                ns.mappedItems.GREATER_ARCANE_PROTECTION_POTION,
            }
        },
        {
            name = "Frost Protection",
            items = expansionLevel >= 1 and {
                ns.mappedItems.GREATER_FROST_PROTECTION_POTION,
                ns.mappedItems.MAJOR_FROST_PROTECTION_POTION,
            } or {
                ns.mappedItems.FROST_PROTECTION_POTION,
                ns.mappedItems.GREATER_FROST_PROTECTION_POTION,
            }
        }
    }

    if expansionLevel >= 1 then
         table.insert(protectionPotions, {
            name = "Holy Protection",
            items = {
                ns.mappedItems.GREATER_HOLY_PROTECTION_POTION,
                ns.mappedItems.MAJOR_HOLY_PROTECTION_POTION,
            }
         });
    end

    local function buildClassDefaults()
        local _, _, classIndex = UnitClass("player")

        if classIndex == 1 then
            -- Warrior
            return concatTables(
                meleeShared,
                titans,
                {
                    arthas
                }
            )
        elseif classIndex == 2 then
            -- Paladin
            return concatTables({
                    {
                        name = "Salvation",
                        buffs = {
                            ns.mappedClassSpells.SALVATION,
                            ns.mappedClassSpells.GREATER_SALVATION,
                        }
                    },
                    {
                        name = "Aura",
                        buffs = expansionLevel >= 1 and {
                            ns.mappedClassSpells.AURA_SHADOW_RESISTANCE_4,
                            ns.mappedClassSpells.AURA_RETRIBUTION_6,
                            ns.mappedClassSpells.AURA_DEVOTION_8,
                            ns.mappedClassSpells.AURA_FIRE_RESISTANCE_4,
                            ns.mappedClassSpells.AURA_FROST_RESISTANCE_4,
                            ns.mappedClassSpells.AURA_CONCENTRATION,
                            ns.mappedClassSpells.AURA_CRUSADER,
                        } or {
                            ns.mappedClassSpells.AURA_SHADOW_RESISTANCE_3,
                            ns.mappedClassSpells.AURA_RETRIBUTION_5,
                            ns.mappedClassSpells.AURA_DEVOTION_7,
                            ns.mappedClassSpells.AURA_FIRE_RESISTANCE_3,
                            ns.mappedClassSpells.AURA_FROST_RESISTANCE_3,
                            ns.mappedClassSpells.AURA_CONCENTRATION
                        }
                    },
                },
                healerShared
            )
        elseif classIndex == 3 then
            -- Hunter
            return concatTables({
                {
                    name = "Trueshot Aura",
                    buffs = {
                        expansionLevel >= 1 and ns.mappedClassSpells.TRUESHOT_AURA_4 or ns.mappedClassSpells.TRUESHOT_AURA_3
                    }
                },
                {
                    name = "Aspect",
                    buffs = {
                        -- AQ20 book for classic
                        expansionLevel >= 1 and ns.mappedClassSpells.ASPECT_HAWK_8 or (IsSpellKnown(ns.mappedClassSpells.ASPECT_HAWK_7) and ns.mappedClassSpells.ASPECT_HAWK_7 or ns.mappedClassSpells.ASPECT_HAWK_6),
                        ns.mappedClassSpells.ASPECT_MONKEY,
                        ns.mappedClassSpells.ASPECT_WILD,
                        ns.mappedClassSpells.ASPECT_PACK,
                        ns.mappedClassSpells.ASPECT_CHEETAH,
                    }
                },
                {
                    name = "Juju Might",
                    items = {
                        ns.mappedItems.JUJU_MIGHT,
                    }
                },
                titans,
                mongoose,
                meleeBLZanza
            }
            )
        elseif classIndex == 4 then
            -- Rogue
            -- instant poison, deadly poison
            local poisons = expansionLevel >= 1 and {
                ns.mappedItems.INSTANT_POISON_7,
                ns.mappedItems.DEADLY_POISON_7,
            } or {
                ns.mappedItems.INSTANT_POISON_6,
                ns.mappedItems.DEADLY_POISON_6,
            }

            concatTables(meleeShared[1].enchants, poisons)
            concatTables(meleeShared[2].enchants, poisons)
            return meleeShared
        elseif classIndex == 5 then
            -- Priest
            return concatTables({
                    {
                        name = "Inner Fire",
                        buffs = {
                            expansionLevel >= 1 and ns.mappedClassSpells.INNER_FIRE_7 or ns.mappedClassSpells.INNER_FIRE_6
                        }
                    },
                    {
                        name = "Divine Spirit",
                        buffs = expansionLevel >= 1 and {
                            ns.mappedClassSpells.DIVINE_SPIRIT_5,
                            ns.mappedClassSpells.PRAYER_SPIRIT_2,
                        } or {
                            ns.mappedClassSpells.DIVINE_SPIRIT_4,
                            ns.mappedClassSpells.PRAYER_SPIRIT_1,
                        }
                    },
                    {
                        name = "Prayer/PW Fortitude",
                        buffs = expansionLevel >= 1 and {
                            ns.mappedClassSpells.PW_FORTITUDE_7,
                            ns.mappedClassSpells.PRAYER_FORTITUDE_3,
                        } or {
                            ns.mappedClassSpells.PW_FORTITUDE_6,
                            ns.mappedClassSpells.PRAYER_FORTITUDE_2,
                        }
                    },
                    {
                        name = "Shadow Protection",
                        buffs = expansionLevel >= 1 and {
                            ns.mappedClassSpells.PRAYER_SHADOW_PROTECTION_3,
                            ns.mappedClassSpells.SHADOW_PROTECTION_4,
                            ns.mappedClassSpells.AURA_SHADOW_RESISTANCE_4, -- Pala Shadow protection; doesn't stack.
                        } or {
                            ns.mappedClassSpells.PRAYER_SHADOW_PROTECTION_2,
                            ns.mappedClassSpells.SHADOW_PROTECTION_3,
                            ns.mappedClassSpells.AURA_SHADOW_RESISTANCE_3 -- Pala Shadow protection; doesn't stack.
                        }
                    }
                },
                healerShared
            )
        elseif classIndex == 7 then
            -- Shaman

            -- Rockbiter, Windfury
            local imbues = { 16316, 16362 }
            healerShared[1].name = "Mana Oil/Imbue"
            concatTables(healerShared[1].enchants, imbues)

            return concatTables({
                    {
                        name = "Lightning Shield",
                        buffs = {
                            expansionLevel >= 1 and ns.mappedClassSpells.LIGHTNING_SHIELD_9 or ns.mappedClassSpells.LIGHTNING_SHIELD_7
                        }
                    }
                },
                healerShared
            )
        elseif classIndex == 8 then
            -- Mage
            return concatTables({
                    {
                        name = "Armor",
                        buffs = expansionLevel >= 1 and {
                            ns.mappedClassSpells.MAGE_ARMOR_4,
                            ns.mappedClassSpells.ICE_ARMOR_5,
                            ns.mappedClassSpells.FROST_ARMOR_4,
                        } or {
                            ns.mappedClassSpells.MAGE_ARMOR_3,
                            ns.mappedClassSpells.ICE_ARMOR_4,
                            ns.mappedClassSpells.FROST_ARMOR_3,
                        }
                    },
                    {
                        name = "Arcane Intellect",
                        buffs = expansionLevel >= 1 and {
                            ns.mappedClassSpells.ARCANE_INTELLECT_6,
                            ns.mappedClassSpells.ARCANE_BRILLIANCE_2,
                        } or {
                            ns.mappedClassSpells.ARCANE_INTELLECT_5,
                            ns.mappedClassSpells.ARCANE_BRILLIANCE_1,
                        }
                    },
                    {
                        name = "Elixir of Frost Power",
                        items = expansionLevel >= 1 and {
                            ns.mappedItems.ELIXIR_OF_FROST_POWER,
                            ns.mappedItems.ELIXIR_OF_MAJOR_FROST_POWER,
                        } or {
                            ns.mappedItems.ELIXIR_OF_FROST_POWER,
                        }
                    }
                },
                casterShared
            )
        elseif classIndex == 9 then
            -- Warlock
            return concatTables({
                    {
                        name = "Demon Armor",
                        buffs = {
                            expansionLevel >= 1 and ns.mappedClassSpells.DEMON_ARMOR_6 or ns.mappedClassSpells.DEMON_ARMOR_5
                        }
                    },
                    {
                        name = "Pet/Sacrifice",
                        buffs = expansionLevel >= 1 and {
                            ns.mappedClassSpells.BURNING_WISH,
                            ns.mappedClassSpells.FEL_STAMINA,
                            ns.mappedClassSpells.TOUCH_OF_SHADOW_SUCCUBUS,
                            ns.mappedClassSpells.TOUCH_OF_SHADOW_FELGUARD,
                            ns.mappedClassSpells.FEL_ENERGY,
                            ns.mappedClassSpells.BLOOD_PACT_6,
                            ns.mappedClassSpells.SOUL_LINK,
                            ns.mappedClassSpells.MASTER_DEMONOLOGIST,
                        } or {
                            ns.mappedClassSpells.BURNING_WISH,
                            ns.mappedClassSpells.FEL_STAMINA,
                            ns.mappedClassSpells.TOUCH_OF_SHADOW_SUCCUBUS,
                            ns.mappedClassSpells.BLOOD_PACT_5,
                            ns.mappedClassSpells.SOUL_LINK,
                            ns.mappedClassSpells.MASTER_DEMONOLOGIST,
                        }
                    },
                    {
                        name = "Elixir of Shadow Power",
                        items = expansionLevel >= 1 and {
                            ns.mappedItems.ELIXIR_OF_SHADOW_POWER,
                            ns.mappedItems.ELIXIR_OF_MAJOR_SHADOW_POWER,
                        } or {
                            ns.mappedItems.ELIXIR_OF_SHADOW_POWER
                        }
                    }
                },
                casterShared
            )
        elseif classIndex == 11 then
            -- Druid
            return concatTables({
                    {
                        name = "Mark/Gift of the Wild",
                        buffs = expansionLevel >= 1 and {
                            ns.mappedClassSpells.MARK_WILD_8,
                            ns.mappedClassSpells.GIFT_WILD_3,
                        } or {
                            ns.mappedClassSpells.MARK_WILD_7,
                            ns.mappedClassSpells.GIFT_WILD_2,
                        }
                    },
                    {
                        name = "Thorns",
                        buffs = {
                            expansionLevel >= 1 and ns.mappedClassSpells.THORNS_7 or ns.mappedClassSpells.THORNS_6
                        }
                    },
                    {
                        name = "Omen of Clarity",
                        buffs = {
                            ns.mappedClassSpells.OMEN_CLARITY
                        }
                    },
                    mongoose,
                    arthas,
                },
                healerShared
            )
        else
            return {}
        end
    end

    return concatTables(
        buildClassDefaults(),
        sharedDefaults,
        protectionPotions
    )
end
