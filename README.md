# <span style="color:#E03E2D;">ConsumableTracker</span>

### <img src="https://raw.githubusercontent.com/nickdnk/consumable-tracker/main/screenshots/forever_logo.png" height="72" align="absmiddle" alt="World of Warcraft Forever" /> <img src="https://raw.githubusercontent.com/nickdnk/consumable-tracker/main/screenshots/tbc_logo.png" height="48" align="absmiddle" />

*NEWS: Version 2.4 adds support for WoW Forever. Version 2.x supports The Burning Crusade.*

A nifty little tool that helps you keep track of your active buffs and consumables. Especially handy when you're raiding
and have a lot to keep up.

Each row tracks one of three things:

- **Items**: consumables that grant a buff. Potions, elixirs, foods, flasks.
- **Enchants**: temporary weapon enchants. Poisons, oils, imbues, sharpening stones. Clicking an enchant applies it to
  the bound weapon slot.
- **Buffs**: spell IDs to track, whether you cast them yourself or receive them from someone (Power Word: Fortitude,
  Mark of the Wild). If you can cast it, click the icon to recast even in combat.

Each row has its own warning threshold and an optional stock target for raid prep. Buffs that consume a reagent (Holy
Candles, Soul Shards) can be linked to that reagent, so the row counts it the same way an items row counts potions.

| Compressed                                                                                | Expanded                                                                              |
|-------------------------------------------------------------------------------------------|---------------------------------------------------------------------------------------|
| ![Compressed bar list](https://raw.githubusercontent.com/nickdnk/consumable-tracker/main/screenshots/compressed.png) | ![Expanded bar list](https://raw.githubusercontent.com/nickdnk/consumable-tracker/main/screenshots/expanded.png) |

## Edit mode

In Edit Mode, drag items and spells from your bags or spellbook to add them. Per-row options cover renaming, reordering,
hiding, warning threshold, stock target, and linking a reagent for buffs that consume one.

![Edit mode with row modal](https://raw.githubusercontent.com/nickdnk/consumable-tracker/main/screenshots/edit_row.png)

## DataBroker / Ellesmere UI

Select **ConsumableTracker Status** in an Ellesmere **Broker Plugin** block. Enable **Show Text** and disable
**Strip Colors**. The counter shows `Consumes: active/total`: green when ready, orange when present but at a
warning threshold, and red when any are missing. Hover for the enabled consumes, durations, charges and bag
counts. Unknown aura states are marked `(?)` and are not counted as ready.

To hide the main list, open ConsumableTracker settings and choose **General > Visibility > Data Bar only**.
The broker counter and tooltip keep updating once per second while the main list is hidden.
Left-click the Data Bar block to show or hide the main list; right-click it to open settings. Showing or
hiding the list is unavailable during combat. Automatic visibility rules still apply when group/combat
state changes or the configuration reloads.

## Warnings

When a tracked buff is about to expire, the row turns yellow and plays a sound or prints a line in chat.
The threshold is configured globally and can be overridden per row. Setting a row's threshold to zero silences it.

Rows that track charges (rogue poisons) also warn when the charges-remaining hit a low limit.
Sound and chat warnings can be turned off entirely in the addon options, and the warning sound itself is configurable.

![Warnings](https://raw.githubusercontent.com/nickdnk/consumable-tracker/main/screenshots/warning.png)

## Profiles

Each character can have multiple profiles and switch between them in the addon options. You can also bind a profile to
your primary and secondary talent spec, in which case the addon swaps when you change spec. Handy if your raid and 5-man
setups differ, or if you want different consumables for AoE vs. single-target on a hybrid.

![Profile switching and spec assignment](https://raw.githubusercontent.com/nickdnk/consumable-tracker/main/screenshots/profile_switch.png)

## Share profiles via chat

Profiles can be shared from the addon options. Sharing drops a clickable link into chat. Anyone on the other end who has
ConsumableTracker sees a clickable link, gets a confirmation popup, and the profile imports.

![Share link in chat](https://raw.githubusercontent.com/nickdnk/consumable-tracker/main/screenshots/share_link.png)

## Stock overview

The addon also indexes every tracked item, so you can see how stocked you are. Hover the bar to get a tooltip with
counts. Any row you've stocked above its target turns green, which makes the list quick to scan before raid.

![Item status tooltip](https://raw.githubusercontent.com/nickdnk/consumable-tracker/main/screenshots/item_count.png)

_Note: this addon adds a line to the game tooltip showing Item and Spell IDs on hover. If another addon (such as ElvUI)
already shows these, you can turn it off in the addon options._

# Supported game versions

- **Classic Era** (including Season of Discovery)
- **The Burning Crusade Classic**
- **WoW Forever**

## WoW Forever

Forever runs on the modern game client, and a few things work differently there:

- **Food.** Forever reworked cooked food: each food grants a single stat (Stamina, Agility, Intellect, Strength,
  Attack Power, Spell Damage, Critical Strike and so on) with its own Well Fed buff. The addon knows these, including
  Forever's new foods, teas and smoothies, so food rows track the right buff.
- **Weapon enchants.** Shaman imbues last an hour and rogue poisons carry more charges.
- **Defaults.** Class defaults use Forever's foods and elixirs, matched to the stats each class uses. Spells that do not
  exist on Forever, such as Blessing of Salvation, are left out.
- **Protection potions.** These last 2 minutes on Forever, and the combat log is not available to addons, so protection
  potion rows show the estimated absorb without draining as damage is absorbed.
- **In combat.** Forever hides some aura details from addons while combat restrictions are active. When that happens,
  rows keep their last known state instead of updating, and catch up once the details are readable again.

# Defaults

The addon ships with reasonable defaults for each class. You can customize them freely, and `/ct reset` puts the current
profile back to the class default. **This wipes whatever was in the profile.**

# Manual Configuration

A profile is a LUA table. Normal setup is done in the UI, but editing the table by hand is there if you need it, such as
if creating a manual buff-to-item mapping or pasting in a profile someone shared outside the game.

Two ways to work with the table:

- **Edit in-game.** Open the Advanced Configuration editor from the addon options (or `/ct config`). The editor
  validates as you type. If the table is invalid, you get an error pointing at the bad row instead of broken bars.
- **Share as plain text.** Copy the table out of the in-game editor and paste anywhere. Good for publishing a fixed
  list, like a class' "Naxx consumes" template.

![Advanced configuration editor](https://raw.githubusercontent.com/nickdnk/consumable-tracker/main/screenshots/advanced_config.png)

## Sample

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

## Rules

1. Each "row" represents one set of buffs, consumables or enchants that either don't stack at all or that you don't
   expect to have at the same time. Examples:

    1. Blasted Lands consumables (Lung Juice, ROIDS, ...).
    2. Elixir of Superior Defense and Elixir of Greater Defense.
    3. Arcane Elixir and Greater Arcane Elixir.
2. Each row must have exactly one of `items`, `enchants` or `buffs` (mutually exclusive). The `name` property is also
   required. See the table below for the rest.
3. Each item and each buff can only be tracked once in the whole table. Enchants can be repeated, but only once per
   weapon slot.
4. Protection potions of the same school (such as Fire Protection and Greater Fire Protection) must share one row.
5. Any property not listed below is rejected with an error.

## Reference

| Property     | Type                        | Allowed on                                        | Default                | Description |
|--------------|-----------------------------|---------------------------------------------------|------------------------|-------------|
| `name`       | text                        | all rows                                          | required               | Row name, shown when no buff on the row is active. |
| `items`      | list of item IDs            | -                                                 | one of these three     | Items to track. Items without a use effect work as a stock checklist with `minimum`. If the addon doesn't know which buff an item gives, use `{ ids = { 184938 }, buff = 22888 }` in place of the item ID. |
| `buffs`      | list of spell IDs           | -                                                 | one of these three     | Buffs to track. Use the ID of the right rank; you can list several ranks. |
| `enchants`   | list of item or spell IDs   | -                                                 | one of these three     | Temporary weapon enchants to track: oils, stones, poisons and imbues. On WoW Forever, imbues and poisons stack with oils and stones, so track those in separate rows. |
| `slot`       | `"mainhand"` or `"offhand"` | `enchants`                                        | required on `enchants` | Weapon the enchants go on. Several rows can use the same slot. |
| `warning`    | seconds, 0 or more          | all rows                                          | global setting         | Time left at which the row warns. 0 turns the warning off. |
| `hidden`     | `true` or `false`           | all rows                                          | `false`                | Hides the row. |
| `clickable`  | `true` or `false`           | all rows                                          | `true`                 | Set to `false` to prevent using items or casting spells from the row by mistake. |
| `minimum`    | number above 0              | `items`, `enchants`, or `buffs` with `ingredient` | none                   | Stock target. An inactive row turns green when you have at least this many. |
| `ingredient` | item ID                     | `buffs`                                           | none                   | Reagent the spell uses, such as Holy Candle. The row shows how many you have. |
