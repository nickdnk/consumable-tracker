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