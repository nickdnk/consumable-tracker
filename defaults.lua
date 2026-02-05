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

    local sharedDefaults = {
        {
            name = "Elixir of Fortitude",
            items = {
                3825
            }
        },
        {
            name = "Elixir of Defense",
            items = {
                13445, -- Superior
                8951   -- Greater
            }
        },
        {
            name = "Troll's Blood",
            items = {
                20004, -- Major
                3826   -- Mighty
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

    local mongoose = {
        name = "Elixir of The Mongoose",
        items = {
            13452
        }
    }

    local arthas = {
        name = "Gift of Arthas",
        items = {
            9088
        }
    }

    local titans = {
        name = "Flask of the Titans",
        items = {
            13510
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
                18262,
                12404,
                12643
            },
            slot = "mainhand"
        },
        {
            name = "Sharpening/Weight Stone",
            enchants = {
                18262,
                12404,
                12643
            },
            slot = "offhand"
        },
        {
            name = "Juju Power/Giants",
            items = {
                12451,
                9206
            }
        },
        {
            name = "Juju Might/Winterfall Firewater",
            items = {
                12820,
                12460
            }
        },
        titans,
        mongoose,
        meleeBLZanza
    }

    local casterShared = {
        {
            name = "Wizard Oil",
            enchants = {
                20749,
                20750,
                20746
            },
            slot = "mainhand"
        },
        {
            name = "Flasks",
            items = {
                13510,
                13512
            }
        },
        {
            name = "Arcane Elixir",
            items = {
                13454,
                9155
            }
        },
        {
            name = "Elixir of Greater Firepower",
            items = {
                21546
            }
        },
        {
            name = "Mageblood Potion",
            items = {
                20007
            }
        },
        casterBLZanza,
    }

    local healerShared = {
        {
            name = "Mana Oil",
            enchants = {
                20748,
                20747
            },
            slot = "mainhand"
        },
        {
            name = "Flasks",
            items = {
                13510,
                13511,
            }
        },
        {
            name = "Mageblood Potion",
            items = {
                20007
            }
        },
        casterBLZanza,
    }

    local protectionPotions = {
        {
            name = "Fire Protection",
            items = {
                13457,
                6049
            }
        },
        {
            name = "Shadow Protection",
            items = {
                13459,
                6048
            }
        },
        {
            name = "Nature Protection",
            items = {
                13458,
                6052
            }
        },
        {
            name = "Arcane Protection",
            items = {
                13461
            }
        },
        {
            name = "Frost Protection",
            items = {
                13456,
                6050
            }
        }
    }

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
                            25895,
                            1038
                        }
                    },
                    {
                        name = "Aura",
                        buffs = {
                            10293,
                            10301,
                            19746,
                            19896,
                            19898,
                            19900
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
                        20906
                    }
                },
                {
                    name = "Aspect",
                    buffs = {
                        -- AQ20 book
                        IsSpellKnown(25296) and 25296 or 14322,
                        13163,
                        20190,
                        13159,
                        5118
                    }
                },
                {
                    name = "Juju Might",
                    items = {
                        12460,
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
            local poisons = { 8928, 20844 }

            concatTables(meleeShared[1].enchants, poisons)
            concatTables(meleeShared[2].enchants, poisons)
            return meleeShared
        elseif classIndex == 5 then
            -- Priest
            return concatTables({
                    {
                        name = "Inner Fire",
                        buffs = {
                            10952
                        }
                    },
                    {
                        name = "Divine Spirit",
                        buffs = {
                            27841,
                            27681
                        }
                    },
                    {
                        name = "Prayer/PW Fortitude",
                        buffs = {
                            10938,
                            21564
                        }
                    },
                    {
                        name = "Shadow Protection",
                        buffs = {
                            27683,
                            10958,
                            19896 -- Pala Shadow protection; doesn't stack.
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
                            10432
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
                        buffs = {
                            22783,
                            10220,
                            7301
                        }
                    },
                    {
                        name = "Arcane Intellect",
                        buffs = {
                            10157,
                            23028
                        }
                    },
                    {
                        name = "Elixir of Frost Power",
                        items = {
                            17708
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
                            11735
                        }
                    },
                    {
                        name = "Pet/Sacrifice",
                        buffs = {
                            18789,
                            18790,
                            18791,
                            11767,
                            19028,
                            23825
                        }
                    },
                    {
                        name = "Elixir of Shadow Power",
                        items = {
                            9264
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
                        buffs = {
                            21850,
                            9885
                        }
                    },
                    {
                        name = "Thorns",
                        buffs = {
                            9910
                        }
                    },
                    {
                        name = "Omen of Clarity",
                        buffs = {
                            16864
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
