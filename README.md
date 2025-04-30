ConsumableTracker is a nifty little tool that helps you keep track of your active buffs and consumables, which is especially useful when you go raiding with a lot of stuff to always keep up.  
  
The configuration is LUA-based and hence portable, so sharing a debuff config with your friends is fairly convenient.  
  
# Configuration Rules

1.  Your configuration must consist of plain LUA sequences. Please see the configuration the addon ships with for an example.

2.  Every "row" in the configuration should represent one set of buffs, consumables or enchants that either don't stack at all or that you don't expect to have at the same time. Some examples could be:

    1.  The Blasted Lands consumables (Lung Juice, ROIDS etc.).
    2.  Elixir of Superior Defense and Elixir of Greater Defense.
    3.  Arcane Elixir and Greater Arcane Elixir.

3.  Each row must have one of three keys: `items`, `enchants` or `buffs`. These are mutually exclusive.   

# Reference

## `items`
`items` must be a list of consumable items that grant a buff. For instance, if you wanted to track your defense potions:

```lua
{
  name = "Defense Elixirs",
  items = {
    13445, -- Superior Defense
    8951,  -- Greater Defense
    5997   -- Minor Defense
  }
}
```

**--or** if an item does not map to a buff directly, such as with foods, you provide objects instead with a list of `ids` (items) and a `buff` property that indicates which buffs the foods give. This example maps all the +12 Stamina foods to the [Well Fed](https://www.wowhead.com/classic/spell=19710/well-fed) buff (19710) and the Chimera Chops and the Desert Dumplings to their respective buffs. Since none of these stack, they all go on the same row (which we called "Food").

```lua
{
  name = "Food",
  items = {
    { ids = { 16971, 12215, 12218, 12216, 17222, 18045 }, buff = 19710 }, -- Wolf Steak, Giant Omelet etc.
    { ids = { 21023 }, buff = 25661 }, -- Chimera Chops
    { ids = { 20452 }, buff = 24799 }  -- Desert Dumplings
  }
}
```

## `buffs`
`buffs` must be a simple array/list of spell IDs that you want to keep track of on that row. This example tracks the three warlock pet sacrifice buffs and Blood Pact. Since the first three override each other, and you rarely have blood pact at the same time (you'd have to be 2 warlocks in the group), you could put these on the same row.

**Be sure to use the ID for the correct rank of the spell you want to track - you can add multiple ranks of course, as they would not stack.**

```lua
{
  name = "Blood Pact/Sacrifice",
  buffs = {
    18789, -- Burning Wish
    18790, -- Fel Stamina
    18791, -- Touch of Shadow
    11767  -- Blood Pact
  }
}
```

## `enchants`
`enchants` must be a list of item IDs that provide a temporary weapon enchant, such as Wizard Oils, Sharpening Stones or rogue poisons. The items in this list **must** be a valid item for a temporary enchant.

You must also provide a property called `slot`, which must be either `"mainhand"` or `"offhand"` (as a string). You can only provide a row for an enchant slot **once** in your configuration.

If you click any of the items in the fold-out menu, they will automatically apply to the slot they are mapped to (i.e. mainhand or offhand.)

Rogue poisons will track either the remaining charges or the remaining duration, whichever is lower (percentage-wise).

```lua
{
  name = "Wizard Oil",
  enchants = {
    20749, -- Brilliant Wizard Oil
    20750, -- Wizard Oil
    20744  -- Minor Wizard Oil
  },
  slot = "mainhand"
}
 ```