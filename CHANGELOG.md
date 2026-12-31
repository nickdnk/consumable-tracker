# 2.4.8
- Added a LibDataBroker status source with a colored active/total consumable counter and a tooltip listing durations, charges and bag counts
- Added Data Bar only visibility to hide the main tracker while retaining broker status
- Left-click the broker block to show/hide the main list; right-click to open settings

# 2.4.7
- WoW Forever: track the mage Cat, Frog and Rat Familiar scrolls, and add them and all imbue scrolls to the mage defaults
- Demonic Sacrifice is now detected for every demon, and replaces the separate buffs in the warlock defaults
- Added Flametongue and Frostbrand to the shaman defaults on Classic Era and WoW Forever

# 2.4.6
- WoW Forever: fixed a Lua error when one addon restriction ended while another still hid buffs
- WoW Forever: changing settings, switching profile or reloading while buffs are hidden (e.g. in a battleground) keeps known timers running and shows ?? for buffs that can't be read, instead of showing them as missing

# 2.4.5
- Soul Link is now detected when active, in all game versions
- Developer tools are no longer included in the download

# 2.4.4
- WoW Forever: buff timers no longer get stuck at 00:01 in dungeons; buffs hidden during a fight are picked up when it ends
- WoW Forever: a timer that runs out while buffs are hidden shows ?? until they can be read again
- Added a Window Width slider under Size & Anchors
- Added an option to only show items you currently have in the popout
- Popout buttons work with "Cast action keybinds on key down" turned off
- Drop zones move to the other side of the window when they would be off screen
- Loading waits for item data from the server, and items that don't exist are reported by ID
- Settings and profile changes made during combat or loading are applied afterwards

# 2.4.3
- Track Warlock Firestones and Spellstones as weapon imbues on WoW Forever (all ranks)
- Add a Spellstone/Firestone row to the WoW Forever Warlock defaults
- Track the account-bound Lesser Wizard Oil on WoW Forever
- TBC: poisons no longer show charges, shaman imbues last 30 minutes, Aquadynamic Fish Attractor lasts 10 minutes

# 2.4.2
- Track mage imbue scrolls on WoW Forever
- Track imbues/poisons and oils/stones on the same weapon on WoW Forever
- Keep stacking enchant types in separate rows
- Remove enchants saved as plain items with a warning instead of failing to load
- Refresh rows when a weapon enchant changes

# 2.4.1
- ID tooltip lines work on WoW Forever
- Skip the combat log on WoW Forever, where it is restricted
- Defer aura updates hidden by combat restrictions until they are readable

# 2.4.0

## Game versions
- Now supports WoW Forever

## WoW Forever
- Forever food maps to its per-stat Well Fed buffs, plus new foods
- Forever imbue durations, poison charges and duplicate stone items
- Class defaults built from Forever food and elixirs

## Other
- Map Winter Veil Cookie in Classic Era

# 2.3.2
- Fixed lock toggle getting out of sync with options
- Fixed error when toggling lock in combat
- No below-threshold warning when saving or editing config
- Updated Ace libraries

# 2.3.0
- Added font size option

# 2.2.2
- Fixed foldout menu hover
- Fixed resize/anchor error in combat

# 2.2.1
- Fixed duplicate profiles in profile list

# 2.2.0
- Fixed icons and text not resizing on row height change
- Copying a profile copies all addon options

# 2.1.2
- New rows are positioned according to anchoring

# 2.1.1
- Fixed bug that prevented enchant-rows from expanding on hover.

# 2.1.0
- Added support for non-use items
- Correctly flatten custom mappings of buff -> items for known items
- Defensively parse shared profiles and warn if addon is outdated
- Fixed edge-case bug where swapping main-hand and off-hand directly would not update enchant status
- Adjusted German translations

# 2.0.0

## Game versions
- Now supports The Burning Crusade Anniversary

## Profiles
- Save and switch between multiple named profiles per character
- Profiles can auto-switch when you change spec
- Share a profile with other players by shift-clicking a profile to chat

## Edit mode
- Manual LUA editing no longer required
- Drag items and spells straight from your bags or spellbook into a row
- Reorder rows by simple drag-and-drop
- Click any row to edit its properties

## New features
- Track multiple enchant rows on the same weapon slot (e.g. Frost Oil alongside Sharpening Stones)
- Track ingredient count for spells (e.g. Holy Candle for Prayer of Fortitude)
- Mark rows non-clickable to avoid misclicks for expensive items
- Set a minimum stock count so you can see your raid preparation at a glance

## Localization
- Now available in German, French and Spanish; thanks to Lynel and Snihi.