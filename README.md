# <span style="color:#E03E2D;">ConsumableTracker</span>
A nifty little tool that helps you keep track of your active buffs and consumables, which is especially useful when you go raiding with a lot of stuff to always keep up.

Each row can contain items, enchants (temporary weapon enchants, such as poisons, oils, imbues or sharpening stones) or buffs that you simply click to reapply (even in combat). You can easily customize which items or buffs to track, set different warning levels and various other options.

Aside from displaying active buffs, it also indexes all the items you track so you can easily get an overview of your current _preparation level_.

_Note: This addon will add a line to your game tooltip that displays Item and Spell IDs on hover. If you already have this presented by another addon (such as ElvUI), you can disable this in the addon options._

### Normal List
![Buff list](https://media.forgecdn.net/attachments/1170/344/wowscrnshot_042725_021559-jpg.jpg)
### Compressed
![Buff list](https://media.forgecdn.net/attachments/1176/815/wowscrnshot_050325_181036-jpg.jpg)
### Hover for item status
![Item status](https://media.forgecdn.net/attachments/1176/820/wowscrnshot_050325_181740-jpg.jpg)

The configuration is LUA-based and hence portable, so sharing a debuff config with your friends is fairly convenient.

# Defaults
The addon ships with some reasonable defaults for each class, which you can customize to your liking. You can reset your configuration to the class default using `/consumabletracker reset`. **Note that this will wipe your current configuration.**

# Sample Configuration
```lua
{
  {
    name = "Demon Armor",
    buffs = {
      11735 -- rank 5
    },
    warning = 120
  },
  -- Comma-separate each row
  {
    name = "Defense Elixirs",
    items = {
      13445, -- Superior Defense
      8951, -- Greater Defense
      5997 -- Minor Defense
    }
  }
}
```

# Configuration Rules

1. Every "row" in the configuration should represent one set of buffs, consumables or enchants that either don't stack at all or that you don't expect to have at the same time. Some examples could be:
    
    1.  The Blasted Lands consumables (Lung Juice, ROIDS etc.).
    2.  Elixir of Superior Defense and Elixir of Greater Defense.
    3.  Arcane Elixir and Greater Arcane Elixir.
2.  Each row must have one of three keys: `items`, `enchants` or `buffs`. These are mutually exclusive. The `name` property is also required.
    

# Reference

## <span style="color:#236FA1;">`name`</span>
The name of the buff row. This is used only when no item, enchant or buff is active for the row and the row contains more than one element. If you put only a single buff or item on the row, the name of that item or buff will always be used. A name is required.

## <span style="color:#236FA1;">`warning`</span>
The global warning threshold (see options) can be overridden for each row. This is useful if you want different thresholds. You can set this to zero to disable a warning entirely for that row. This parameter is optional.

## <span style="color:#236FA1;">`hidden`</span>
Hides the row if `true`. This can be easily toggled in the UI by selecting the row in row selection mode. This parameter is optional.

## <span style="color:#236FA1;">`clickable`</span>
If set to `false`, the items/spells on the row cannot be clicked to be consumed. This is useful for very expensive consumes as it makes you less likely to click by mistake.

## <span style="color:#236FA1;">`items`</span>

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

**\--or** if an item does not map to a buff directly and the addon does not know about it, you provide objects instead with a list of `ids` (items) and a `buff` property that indicates which buff the items give. Since none of these stack, they all go on the same row.

You do not need to map foods manually as of version 2.0; the addon knows about all of them.
```lua
{
  name = "Example mapping",
  items = {
    { ids = { 16971, 12215, 12218, 12216, 17222, 18045 }, buff = 19710 }, -- Wolf Steak, Giant Omelet etc.
    { ids = { 21023 }, buff = 25661 }, -- Chimera Chops
    { ids = { 20452 }, buff = 24799 }  -- Desert Dumplings
  }
}
```

## <span style="color:#236FA1;">`buffs`</span>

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

## <span style="color:#236FA1;">`enchants`</span>

`enchants` must be a list of item IDs that provide a temporary weapon enchant, such as Wizard Oils, Sharpening Stones, Rogue poisons or Shaman imbues. The IDs in this list **must** be a valid item for a temporary enchant or a Shaman imbue spell. You are allowed to mix poisons and imbues with regular enchant items for the same slot.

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

## <span style="color:#236FA1;">`slot`</span>
Only used for rows containing `enchants`. Must be either `"mainhand"` or `"offhand"`. You can only provide a row for each enchant slot **once** in your configuration.