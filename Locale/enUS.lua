-- Default locale: identifier -> English text. Other locales map the same identifiers; a
-- missing key falls back to this English value.
--
-- ============================================================================
-- Translator guide
-- ============================================================================
-- 1. Each L.* string is preceded by a comment describing where it appears in the UI
--    and what it conveys. Read the comment before translating; literal back-translation
--    rarely produces the right register or length.
-- 2. Config-syntax keywords inside single-quotes ('buffs', 'items', 'enchants',
--    'mainhand', 'offhand', 'name', 'slot', 'minimum', 'warning', 'clickable',
--    'ingredient', 'buff', 'ids') are Lua property names. NEVER translate them.
--    Keep them literal inside the message.
-- 3. %d / %s / %.Nf placeholders MUST stay; preserve their order. WoW's string.format
--    fills them at runtime with addon-supplied values (counts, names, ids).
-- 4. \n is a literal newline. Keep where the source has it.
-- 5. Length budget: button + label strings should stay short (no longer than the
--    English original by more than ~30%) to avoid overflowing the UI element. Tooltip
--    + description strings can grow more freely.
-- 6. WoW class / spell / item names: when a string refers to a Bliz in-game name (e.g.
--    "Wizard Oil", "Trueshot Aura", "Off-hand"), use Bliz's localized name for that
--    object in your language so the user can recognize it in their game UI.
-- ============================================================================
local L = LibStub("AceLocale-3.0"):NewLocale("ConsumableTracker", "enUS", true)
if not L then
    return
end

-- ===== Header / nav =====
-- Title shown above the "settings" entry in the gear-icon dropdown menu.
L.CONFIG_TITLE = "Configuration"
-- One-line tooltip shown when hovering the "settings" entry; explains what it opens.
L.CONFIG_DESC = "Open the settings panel and the raw config editor."
-- Label for the collapse/expand action (chevron button on the header row).
L.COLLAPSE_TITLE = "Collapse / Expand"
-- Hover tooltip explaining what the collapse button does.
L.COLLAPSE_DESC = "Hide or show all tracked rows at once."
-- Label for the edit-mode toggle (pencil/glow button on the header row).
L.EDIT_TITLE = "Edit Mode"
-- Bullet lines shown in the tracker's header tooltip when edit mode is active.
-- Bullets explain what the user can do. Keep them short, one screen line each.
-- Drag = pulling an item/spell icon from bags/spellbook into the tracker.
-- Subtitle under the edit-mode tooltip title, telling the user the button is clickable.
L.EDIT_ENTER_HINT = "Click to enter Edit Mode"
L.EDIT_BULLET_DRAG = "• Drag an item or spell in to add it."
-- Click anywhere on the row's icon area in edit mode to open the row-edit modal.
L.EDIT_BULLET_CONFIGURE = "• Click any row in edit mode to configure it."
-- Drag-to-reorder gesture: drop one row onto another to swap their positions.
L.EDIT_BULLET_REORDER = "• Drag a row onto another to swap their order."

-- ===== Per-row toggles (edit mode) =====
-- Tooltip for the eye/looking-glass button beside each row in edit mode.
L.VISIBILITY_TOGGLE_DESC = "Hides or shows this row in the tracker."
-- Status word shown in the toggle's tooltip when the row is currently visible. Short.
L.STATE_VISIBLE = "Visible"
-- Same as above, but for when the row is hidden.
L.STATE_HIDDEN = "Hidden"

-- ===== Empty-config hint =====
-- Centered placeholder text shown inside the tracker frame when no rows are configured.
-- Tells the user how to start populating it.
L.EMPTY_CONFIG_HINT = "Configuration is empty. Enable edit mode to drag items or spells into your config."

-- ===== Drop zones =====
-- Default label inside the dotted drop zone shown below/above the tracker in edit mode.
L.DROPZONE_LABEL = "Click or drop item/spell to add"
-- Hover state of the same drop zone (when the user is mid-drag with a cursor item).
L.DROPZONE_HOVER = "Drop here to add"
-- Weapon-slot names used in the enchant drop zone halves (left/right boxes).
-- "Main-hand" and "Off-hand" are WoW weapon slot terms.
L.MAINHAND = "Main-hand"
L.OFFHAND = "Off-hand"

-- ===== Profile management (Settings → Profiles panel) =====
-- Each character has multiple named "profiles" (configurations). Users switch between
-- them, copy from other characters, share via chat, etc. Profile = a saved config.

-- Section header above the "create new profile" form on the Profiles panel.
L.NEW_PROFILE = "Create new profile"
-- Menu entry in the gear dropdown that opens the Profiles panel directly.
L.MANAGE_PROFILES = "Manage profiles"
-- Tab/category name "Profiles" shown in the addon's settings panel.
L.PROFILES = "Profiles"
-- Greyed-out hint row shown at the top of the profile dropdown. Explains the click gestures.
L.PROFILES_DROPDOWN_HINT = "Shift-click to share a profile via chat."
-- Button text on each profile row in the profile list. Clicking activates that profile.
L.SELECT = "Select"
-- Submenu entry in the gear-icon dropdown that opens the Bliz settings panel.
L.MENU_SETTINGS = "Addon Settings"
-- Submenu entry in the gear-icon dropdown that opens the advanced text editor.
L.MENU_ADVANCED = "Advanced Configuration"
-- Title of the manual-add panel (item or spell by ID).
L.ADD_MANUAL_SPELL_TITLE = "Add Item or Spell"
-- Short help text under the title. Explains why it exists alongside the drop-zone.
L.ADD_MANUAL_SPELL_DESC = "Pick a type and enter the item or spell ID."
-- Type-dropdown options inside the manual-add panel.
L.ADD_MANUAL_TYPE_SPELL = "Spell"
L.ADD_MANUAL_TYPE_ITEM = "Item"
L.ADD_MANUAL_TYPE_ENCHANT = "Enchant"
-- Header above the type-dropdown.
L.TYPE = "Type"
-- Label above the ID input inside the manual-add panel. Swaps to match the type-dropdown.
L.SPELL_ID = "Spell ID"
L.ITEM_ID = "Item ID"
L.ENCHANT_ID = "Enchant Item/Spell"
-- Manual-add panel: shown when the enchant type is selected but no MH/OH slot picked.
L.ADD_MANUAL_NEEDS_SLOT = "Pick Mainhand or Offhand."
-- Manual-add panel: shown when the Enchant type is picked but the ID isn't a known enchant.
L.ADD_MANUAL_NOT_ENCHANT = "Not a known enchant or imbue."
-- Manual-add panel: shown when the Spell/Item type is picked but the ID maps to an enchant.
L.ADD_MANUAL_IS_ENCHANT = "This ID is a known enchant. Select Enchant type."
-- Checkbox label inside the manual-add panel's enchant section. When checked, the new
-- enchant is merged into an existing row for the same slot if one exists; when unchecked,
-- a brand-new row is always created.
L.ADD_MANUAL_MERGE = "Merge with existing"
-- Tooltip shown on hover of the merge checkbox.
L.ADD_MANUAL_MERGE_TOOLTIP = "If checked the enchant will be merged into any existing rows for the selected slot."
-- Fallback name shown when a profile has no class/realm metadata to parse from its key.
L.DEFAULT_PROFILE = "Default"
-- Labels on the two spec-binding dropdowns (Spec Assignment section).
-- "Primary spec" / "Secondary spec" refer to WoW's dual-spec system.
L.SPEC_PRIMARY = "Primary spec profile"
L.SPEC_SECONDARY = "Secondary spec profile"
-- Placeholder text shown in the spec dropdown when no profile is bound to that spec.
L.NO_PROFILE = "No profile"
-- Body text under the Spec Assignment section, explaining how the auto-switch works.
L.OPT_SPEC_DESC = "When your spec changes, the profile bound to that spec loads automatically."
-- Placeholder inside the "new profile name" text field on the Profiles panel.
L.NEW_PROFILE_PROMPT = "New profile name"
-- Label for the dropdown picking the initial contents of a new profile.
-- Options below (SEED_COPY / SEED_DEFAULTS / SEED_BLANK).
L.SEED_LABEL = "Initial contents"
-- Button text for "create the new profile now" on the Profiles panel.
L.OPT_CREATE = "Create"
-- Section header above the cross-character copy controls.
L.OPT_COPY_FROM_CHAR = "Copy from character"
-- Subheader explaining the destructive nature of the copy operation. Read carefully:
-- copy REPLACES the current character's entire profile list with the source character's.
L.OPT_COPY_FROM_CHAR_DESC =
    "Replace this character's profiles with all profiles from another character on your account. Your profiles on the current character will be lost."
-- Checkbox next to the cross-character copy dropdown. When ON, the source character's
-- entire settings block (sound, warnings, positions, sizes, anchoring, visibility, etc.)
-- overwrites this character's; when OFF, only the profile list + active profile + spec
-- bindings transfer, leaving this character's settings intact.
L.OPT_COPY_INCLUDE_SETTINGS = "Include all settings"
-- Button next to the cross-character dropdown that performs the copy.
L.OPT_COPY = "Copy"
-- Placeholder text shown in the cross-character dropdown if no other character has saved.
L.OPT_NO_OTHER_CHARS = "No other characters with saved profiles."
-- Confirmation popup body when the user clicks Delete on a profile row. %s = profile name.
L.OPT_DELETE_PROFILE_CONFIRM = "Permanently delete profile '%s'? This cannot be undone."
-- Confirmation popup body when the user clicks the row-edit modal's "Delete row" button.
-- %s = row name.
L.OPT_DELETE_ROW_CONFIRM = "Delete row '%s'? This cannot be undone."
-- Confirmation popup body when the user clicks Copy from another character.
-- %s = source character display name. Emphasize "ALL profiles will be replaced".
L.OPT_COPY_PROFILE_CONFIRM =
    "Replace ALL of this character's profiles with those from '%s'? Your profiles on the current character will be lost. This cannot be undone."
-- Confirmation popup body when receiving a shared profile via chat link from another
-- player. Multi-line layout with three labeled fields:
--   %s = sender's character name
--   %s = original profile name
--   %d = number of rows the shared profile contains
-- Each label MUST stay short enough to fit on its own line; preserve the \n separators.
L.OPT_RECEIVE_PROFILE_CONFIRM = "Player: %s\nProfile name: %s\nRows in config: %d"
-- Third-button label on the receive-profile popup. Adds the sender to a session
-- ignore list so further shares from them are auto-suppressed.
L.OPT_IGNORE_SENDER = "Ignore sender"
-- Chat confirmation printed after the user accepts a shared profile import.
-- %s = the final profile name after dedupe (may include " <from sender>" suffix).
-- Template used when storing an imported profile. %s = original name, %s = sender. Kept
-- intentionally compact (no parentheses) so it nests cleanly inside the dedupe "(n)" suffix.
L.PROFILE_FROM_FORMAT = "%s <from %s>"
L.MSG_PROFILE_IMPORTED = "Profile imported as '%s'."
-- Printed when an incoming shared profile fails validation. %s = the proposed import name,
-- %s = validator error / fallback (`MSG_INVALID_CONFIG`).
L.MSG_PROFILE_IMPORT_FAILED = "Could not import profile '%s': %s"
-- Printed when a share link click can't be parsed. %s = an internal error code (no_match,
-- missing_sender, missing_profile, not_string) — used for debugging malformed links.
L.SHARE_LINK_INVALID = "Could not read share link (%s)."
-- Printed when an incoming shared profile fails our schema validation. The most likely
-- cause is that sender and receiver are on different addon versions. %s = sender name.
L.MSG_SHARE_VERSION_MISMATCH =
    "Could not read profile from '%s'. Make sure both of you are running the latest version of ConsumableTracker."
-- Header above the profile list. %s = colored player name, %d = profile count.
L.OPT_PROFILES_FOR = "Profiles for %s (%d)"
-- Section header for the dual-spec binding controls on the Profiles panel.
L.OPT_SPEC_ASSIGNMENT = "Spec assignment"
-- Checkbox label: when checked, picking a profile auto-changes the player's WoW spec
-- to whichever spec is bound to that profile.
L.OPT_AUTO_SWITCH_SPEC = "Auto-switch spec when selecting a profile"
-- ===== Row-edit modal =====
-- Modal opened by clicking a row's pencil/glow icon in edit mode. Lets the user rename
-- the row, tweak per-row settings, and reorder/remove the icons inside the row.

-- Title of the row-edit modal window.
L.EDIT_ROW_TITLE = "Edit row"
-- Label above the row's display-name input.
L.EDIT_ROW_NAME = "Row name"
-- Help text under the row-name input. Tells the user the name is the fallback label
-- shown on the bar when no active buff has been detected on the player.
L.EDIT_ROW_NAME_DESC = "Shown for this row when no active buff was detected."
-- Label above the minimum-stack input. When the player's total count of this row's
-- items reaches "Minimum count", the row turns green (treated as stocked-up).
L.EDIT_ROW_MINIMUM = "Minimum count"
-- Label above the "ingredient" input (only shown on buff-type rows). The ingredient is
-- the item consumed when casting the spell (e.g. a reagent for a buff). Letting the
-- user point to it makes the addon count remaining casts.
L.EDIT_ROW_INGREDIENT = "Ingredient item ID"
-- Help text under the ingredient input. Mentions the drop-an-item gesture.
L.EDIT_ROW_INGREDIENT_DESC = "Item consumed when this buff is applied. Drop an item onto the input field to set it."
-- Help text under the minimum-count input. Explains the green-row threshold semantic.
-- "treated as healthy" = the row goes green / no warning.
L.EDIT_ROW_MINIMUM_DESC =
    "When the total stack of this row's items is at or above this value, the row is treated as healthy."
-- Checkbox label: when checked, the row's foldout menu opens on hover and its icons can be used.
L.EDIT_ROW_CLICKABLE = "Clickable"
-- Help text under the Clickable checkbox.
L.EDIT_ROW_CLICKABLE_DESC = "When disabled, the row is not clickable and its foldout menu is disabled."
-- Checkbox label: hides the row entirely from the tracker, even when the buff is missing.
L.EDIT_ROW_HIDDEN = "Hidden"
-- Help text under the Hidden checkbox.
L.EDIT_ROW_HIDDEN_DESC = "When enabled, this row is hidden from the tracker even if its buff is missing."
-- Checkbox + slider section: per-row warning threshold override.
-- Global threshold is the duration in seconds at which buffs turn yellow / play sound.
L.EDIT_ROW_WARNING = "Custom warning"
-- Help text under the custom-warning slider. "0 to disable" means setting the slider
-- to zero turns off the audible/visual alert for this specific row only.
L.EDIT_ROW_WARNING_DESC = "Override the global warning threshold for this row. Set to 0 to disable the alert."
-- Header above the icon-grid section in the row-edit modal.
L.EDIT_ROW_ICONS_HEADER = "Row Content"
-- Help text below the icon grid. Explains drag-to-reorder.
L.EDIT_ROW_ICONS_DESC = "Drag an icon onto another to reorder them."
-- Section header above the "Add by ID" input.
L.EDIT_ROW_ADD_BY_ID = "Add by ID"
-- Help text shown below the Add-by-ID input on ITEMS / ENCHANTS rows. Mentions both
-- typing-an-ID and drag-dropping-an-item gestures.
L.EDIT_ROW_ADD_BY_ID_DESC_ITEMS = "Type an item ID, or drop an item onto the input."
-- Same as above but on BUFFS rows: spells, not items.
L.EDIT_ROW_ADD_BY_ID_DESC_BUFFS = "Type a spell ID, or drop a spell onto the input."
-- Transient feedback shown under the Add-by-ID input while the client cache resolves
-- the item/spell metadata. Replaced by either success (clears) or one of the errors below.
L.EDIT_ROW_ID_LOOKING = "Looking up..."
-- Error: the typed ID couldn't be resolved to any known item or spell.
L.EDIT_ROW_ID_INVALID = "Invalid ID."
-- Error: same item/spell is already present in the row being edited.
L.EDIT_ROW_ID_DUPLICATE = "Already in this row."
-- Error: item/spell is already in a DIFFERENT row. %s = that row's name.
L.EDIT_ROW_ID_DUPLICATE_OTHER = "Already added to '%s'."
-- Row-kind label shown above the icon grid in the row-edit modal. Tells the user what
-- kind of tracked entity the row holds: a spell-buff, a generic item, or a weapon enchant.
L.ROW_TYPE_BUFF = "Buff"
L.ROW_TYPE_ITEM = "Item"
L.ROW_TYPE_ENCHANT = "Enchant"
-- Options inside the SEED_LABEL dropdown when creating a new profile:
-- "Copy current": clone the active profile.
L.SEED_COPY = "Copy current profile"
-- "Create from class defaults": populate with the seeded class-specific defaults shipped with the addon.
L.SEED_DEFAULTS = "Create from class defaults"
-- "Blank": start with an empty profile.
L.SEED_BLANK = "Blank profile"

-- ===== Combat / state messages =====
-- Printed in chat when the user tries to do something blocked by being in combat.
-- "in combat" = WoW's InCombatLockdown state (secure UI changes blocked by Bliz).
L.ERR_SWITCH_PROFILE_COMBAT = "Cannot switch profiles in combat."
L.ERR_COLLAPSE_COMBAT = "Cannot toggle collapse in combat."
L.ERR_EDIT_COMBAT = "Cannot toggle edit mode in combat."
-- Printed when the user tries to enter edit mode while the advanced config window is open.
-- Both surfaces can't coexist because edit mode mutates the same config.
L.ERR_CONFIG_OPEN_EDIT = "Close the configuration window before entering edit mode."
L.ERR_RESET_COMBAT = "Cannot reset configuration in combat."
L.ERR_SHOWHIDE_COMBAT = "Cannot show or hide in combat."
-- Printed when the user tries to create a profile with a name that already exists.
L.ERR_PROFILE_EXISTS = "A profile named '%s' already exists."
-- Printed when the active profile changes. %s = the new profile's name.
L.MSG_ACTIVE_PROFILE = "Active profile: %s"
-- Printed when the user tries to drag-add an item/spell that's already tracked.
-- %s = item/spell name, %d = the row index where it was already present.
L.MSG_ALREADY_TRACKED = "'%s' is already tracked (row %d)."
-- Bare-fragment used inside other error messages when validator returns no detail.
-- Appended after a "Could not add 'X': " prefix.
L.MSG_INVALID_CONFIG = "Invalid configuration."
-- Chat warning when a weapon enchant tracked as a plain item is dropped from the config.
-- First %s = item link, second %s = row name.
L.MSG_REMOVED_ENCHANT =
    "Removed %s from row '%s': weapon enchants need a weapon slot. To track it again, open edit mode and drop it on the main-hand or off-hand area."
-- Printed when a drop / manual-add commit fails validation. %s = entry label, %s = reason
-- (a validator error message, or the bare MSG_INVALID_CONFIG fallback above).
L.MSG_COULD_NOT_ADD = "Could not add '%s': %s"
-- Error label shown when the user drops something of the wrong kind on a row
-- (e.g. a spell onto an items-only row). Shown in the modal's id-status surface.
L.MSG_DROP_TYPE_MISMATCH = "Wrong type for this row."
-- Printed after /ct reset. %s = the class name used for the default seed.
L.MSG_CONFIG_RESET = "Configuration reset to %s default."
-- Header line for the /ct help command listing. Followed by command rows below.
L.HELP_HEADER = "ConsumableTracker commands:"
L.HELP_HELP = "List all commands."
-- Description for /ct reset. "Active profile" = the currently selected profile only.
L.HELP_RESET = "Reset to the class default. Only the active profile is affected."
-- Description for /ct show.
L.HELP_SHOW = "Show the tracker window if it is hidden."
-- Description for /ct settings.
L.HELP_SETTINGS = "Open the addon settings panel."
-- Description for /ct config (advanced text editor).
L.HELP_CONFIG = "Open the advanced configuration editor."
-- Description for /ct profiles.
L.HELP_PROFILES = "Open the profile manager."

-- ===== Tooltip ID/rank lines =====
-- Appended to the item / spell tooltip when "Show IDs" option is enabled.
-- %d = the numeric ID.
L.TOOLTIP_ITEM_ID = "Item ID: %d"
-- Tooltip line shown on a row-edit cell when the item has no on-use ability. Tells the
-- user the row tracks it as a pure checklist entry (count vs minimum), no clickable use.
L.TOOLTIP_ITEM_NO_ONUSE = "This item has no on-use effect and will only be counted."
L.TOOLTIP_SPELL_ID = "Spell ID: %d"

-- ===== Minimap launcher =====
-- Second line of the LDB minimap-icon tooltip, telling the user what left-click does.
L.MINIMAP_OPEN_HINT = "Left click to open options"

-- ===== Util display =====
-- Default row-label prefix for an enchant row whose slot is mainhand (e.g. when no
-- name is configured, the bar reads "Main-hand Enchant").
L.ENCHANT_MH = "Main-hand Enchant"
L.ENCHANT_OH = "Off-hand Enchant"
-- Tooltip line summing the total count across all items in a row. %d = total.
L.TOTAL = "Total: %d"

-- ===== Chat warnings =====
-- Printed in chat when a buff crosses its warning threshold. %s placeholders are:
--   1. icon (texture markup)
--   2. buff / item name
--   3. value (count, absorb remaining, time remaining)
-- Sentence ordering is up to the translator as long as all three %s remain in order.
L.WARN_PREFIX = "[Warning] "
-- Charges remaining (e.g. potions/items with stack counts).
L.WARN_CHARGES = "%s %s has only %s charges remaining."
-- Absorb remaining (protection-potion damage absorption left).
L.WARN_DAMAGE = "%s %s has only %s damage remaining."
-- Duration left until the buff falls off.
L.WARN_EXPIRING = "%s %s is running out in %s."

-- ===== Settings panel chrome =====
-- Generic buttons.
L.BTN_SAVE = "Save"
L.BTN_CLOSE = "Close"
-- Bottom-left button on the row-edit modal: deletes the current row entirely.
L.BTN_DELETE_ROW = "Delete row"
-- Transient status text shown below the advanced editor while validation is pending.
L.CFG_WAITING = "Waiting for config..."
-- Status: validator is currently waiting for the client item cache to populate.
L.CFG_VALIDATING = "Validating items..."
-- Fallback text shown if Lua's loadstring returned no specific error message.
L.CFG_PARSE_ERR = "Unknown parse error"
L.CFG_UNKNOWN_ERR = "Unknown error"
-- Success messages shown below the advanced editor. %d = number of tracked buff rows.
-- _ONE used when count is exactly 1 (English uses singular "buff"); _MANY for any other.
L.CFG_VALID_ONE = "Configuration is valid. Tracking %d buff."
L.CFG_VALID_MANY = "Configuration is valid. Tracking %d buffs."
-- Subheader text shown beneath the advanced-editor title. Two roles described:
-- (1) advanced editing of your own profile, (2) importing someone else's pasted profile.
L.CFG_ADV_DESC =
    "Raw editor for the active profile. Useful for advanced tweaks or for sharing outside of the game — paste another player's profile here to import it."

-- ===== Options panel =====
-- Strings shown inside the Bliz Settings panel, under the addon's category tree.

-- Tab/category name shown in the Bliz settings tree.
L.OPT_GENERAL = "General"
-- Values for the "Protection Potion Display" dropdown.
-- Auto: pick whichever metric (duration vs absorb) is proportionally lower.
L.VAL_PROTMODE_AUTO = "Automatic"
-- Show only the remaining absorb amount (in shield points).
L.VAL_PROTMODE_AMOUNT = "Remaining Absorb"
-- Show both metrics side-by-side.
L.VAL_PROTMODE_BOTH = "Both"
-- WoW sound channel names. Match Bliz's localized names for each language.
L.VAL_CHAN_MASTER = "Master"
L.VAL_CHAN_SFX = "Sound Effects"
L.VAL_CHAN_MUSIC = "Music"
L.VAL_CHAN_AMBIENCE = "Ambience"
L.VAL_CHAN_DIALOG = "Dialog"
-- About-section header line in the Options panel. "Version:" is followed by the version string.
L.OPT_VERSION = "Version:"
-- About-section: who wrote the addon. Followed by the author name.
L.OPT_AUTHORS = "Author:"
-- About-section: who else contributed (testing + feature design). Followed by their name.
L.OPT_CONTRIBUTOR = "Co-design & Testing:"
-- About-section: header above the translator credits list.
L.OPT_TRANSLATIONS_HEADER = "Translations provided by"
-- Localized language names shown in the translator credits list. Each language uses its
-- own native form when rendering the entry — translators may localize these.
L.LANG_FRENCH = "French"
L.LANG_GERMAN = "German"
-- One-paragraph addon description shown at the top of the Options panel.
L.OPT_ABOUT_DESC = "Tracks active buffs, consumables and weapon enchants, and alerts when they're missing or expiring."
-- Dropdown label for the visibility rule (always / in party-raid / in raid).
L.OPT_VISIBILITY_NAME = "Visibility"
L.OPT_VISIBILITY_DESC =
    "When to show the main tracker. Data Bar only hides the tracker while keeping the broker counter and tooltip active."
-- Bliz binding-name shown in the keybindings UI (Esc → Key Bindings).
L.BINDING_TOGGLE_COLLAPSE = "Collapse buff tracker"
-- In-options keybind capture row: label + help text.
L.OPT_KEYBIND_TOGGLE_NAME = "Toggle collapse keybind"
L.OPT_KEYBIND_TOGGLE_DESC = "Press a key to bind it to collapsing/expanding the tracker. Press Escape to clear."
-- Live state shown on the keybind capture button while waiting for the user to press a key.
L.OPT_KEYBIND_PRESS = "Press a key..."
-- Live state shown on the keybind button when no key is currently bound.
L.OPT_KEYBIND_NONE = "Not bound"
-- Values for the OPT_VISIBILITY_NAME dropdown.
L.VAL_ALWAYS = "Always show"
L.VAL_RAID_PARTY = "Show in party or raid"
L.VAL_RAID = "Show in raid"
-- Hide-in-combat checkbox + help text. If checked, the buff container hides during fights.
L.OPT_HIDECOMBAT_NAME = "Hide in Combat"
L.OPT_HIDECOMBAT_DESC = "Whether to hide the buff tracker during combat."
-- "Hide active buffs" checkbox label + help text. When enabled, rows for buffs you
-- already have (and are well above their warning) collapse to zero height to declutter.
-- The note about not updating during combat is a Bliz secure-frame limitation.
L.OPT_HIDEACTIVE_NAME = "Hide active buffs"
L.OPT_HIDEACTIVE_DESC =
    "Hides bars for buffs you already have that are above their warning threshold. Note that these bars will not show or hide during combat; the bars will update when you exit combat."
-- Lock-window checkbox: prevents drag-move + drag-resize.
L.OPT_LOCK_NAME = "Lock Window"
L.OPT_LOCK_DESC = "Prevents the window from being moved or resized."
-- Tooltip-debug checkbox.
L.OPT_SHOWIDS_NAME = "Show IDs & Spell Rank on Tooltip"
L.OPT_SHOWIDS_DESC = "Adds item and spell IDs, and the spell rank, to the game tooltip on hover."
-- Section header above the Size & Anchors group of settings.
L.OPT_HDR_SIZE = "Size & Anchors"
-- Row height slider (the height of each tracked bar).
L.OPT_ROWSIZE_NAME = "Row Size"
L.OPT_ROWSIZE_DESC = "The size of the icons and height of the buff duration bars."
-- Icon-grid icon size slider (size of icons inside the fold-out menu).
L.OPT_ICONSIZE_NAME = "Item Icon Size"
L.OPT_ICONSIZE_DESC = "The size of the clickable item icons in the fold-out menu."
-- Main window width slider.
L.OPT_WINDOWWIDTH_NAME = "Window Width"
L.OPT_WINDOWWIDTH_DESC = "Width of the main window. It never gets too narrow for the timer text."
-- Bar font size slider (text + duration on each bar + profile label).
L.OPT_BARFONTSIZE_NAME = "Font Size"
L.OPT_BARFONTSIZE_DESC = "Font size for text in the main window."
-- "Icon Anchor" dropdown: left or right side. Determines which side the row icon sits.
L.OPT_ICONANCHOR_NAME = "Icon Anchor"
L.OPT_ICONANCHOR_DESC = "Whether to anchor icons and the foldout-menu to the left or right of the buff duration bars."
-- Values for the OPT_ICONANCHOR_NAME dropdown.
L.VAL_LEFT = "Left"
L.VAL_RIGHT = "Right"
-- "Main Anchor" dropdown: whether the tracker anchors its frame from the top or the bottom.
-- Affects which direction the row stack grows + collapses.
L.OPT_MAINANCHOR_NAME = "Main Anchor"
L.OPT_MAINANCHOR_DESC =
    "Whether to anchor the main container frame at its top or bottom.\n\nIf anchored at the bottom, the window will collapse downwards and grow upwards.\n\nIf anchored at the top, the window will collapse upwards and grow downwards."
-- Values for the OPT_MAINANCHOR_NAME dropdown.
L.VAL_TOP = "Top"
L.VAL_BOTTOM = "Bottom"
-- Checkbox: which clickable item icons each row's fold-out shows.
L.OPT_POPOUTOWNED_NAME = "Only show items you currently have in popout"
L.OPT_POPOUTOWNED_DESC = "Hides consumables you don't have in your inventory from each row's popout."
-- Section header above the protection-potion settings (absorb-based potions like
-- Greater Fire Protection etc.).
L.OPT_HDR_PROT = "Protection Potions"
-- "Assumed Protection Potion Value" dropdown + help text.
-- WoW doesn't expose a potion's exact absorb amount; only the min/max from the spell.
-- The dropdown picks which value to display as "absorb remaining".
L.OPT_PROTVALUE_NAME = "Assumed Protection Potion Value"
L.OPT_PROTVALUE_DESC =
    "The absorb value to assume a protection potion grants, which will used to indicate the amount remaining. There is no way to determine the value because it is random; we only know the minimum and maximum."
-- Values for the OPT_PROTVALUE_NAME dropdown (min/avg/max of the potion's range).
L.VAL_MIN = "Minimum"
L.VAL_AVG = "Average"
L.VAL_MAX = "Maximum"
-- "Protection Potion Display" dropdown + help text. Picks which metric to show on the bar.
L.OPT_PROTDISPLAY_NAME = "Protection Potion Display"
L.OPT_PROTDISPLAY_DESC =
    "Whether to display time remaining, estimated absorb remaining or a combination for protection potions. If you select automatic, the proportionally lower value between duration and remaining damage will be displayed."
-- Section header above the sounds + warnings settings.
L.OPT_HDR_SOUNDWARN = "Sounds & Warnings"
-- Subgroup header above the warning-threshold sliders.
L.OPT_WARNLEVELS = "Warning Levels"
-- "Print Warning to Chat" checkbox: emits the WARN_* chat lines.
L.OPT_WARNCHAT_NAME = "Print Warning to Chat"
L.OPT_WARNCHAT_DESC = "Whether to print a warning in the chat when a buff reaches the defined warning threshold."
-- Protection-potion warning percentage slider (%).
L.OPT_PROTWARN_NAME = "Protection Potion Warning %"
L.OPT_PROTWARN_DESC =
    "The percentage at which to warn about expiring protection potions when displaying amount instead of duration."
-- Duration warning threshold slider (seconds remaining). Yellow tint + alert trigger.
L.OPT_DURWARN_NAME = "Duration Warning Threshold"
L.OPT_DURWARN_DESC =
    "The threshold at which to color a row yellow and optionally emit a sound or text warning, given in remaining seconds. Set to 0 to disable. Can be overridden per row from its edit modal."
-- Subgroup header above the sound controls.
L.OPT_SOUNDS = "Sounds"
-- Master toggle: whether to play any sound at all on warning crossing.
L.OPT_PLAYSOUND_NAME = "Play Warning Sound"
L.OPT_PLAYSOUND_DESC = "Play a sound when a buff crosses its warning threshold."
-- Picks WHICH sound to play (dropdown of bundled sounds).
L.OPT_WARNSOUND_NAME = "Warning Sound"
L.OPT_WARNSOUND_DESC = "The sound to emit whenever a buff or consumable reaches the warning level."
-- Dropdown of WoW's audio mixer channels (Master / SFX / Music / Ambience / Dialog).
L.OPT_SOUNDCHANNEL_NAME = "Sound Channel"
L.OPT_SOUNDCHANNEL_DESC = "The audio channel to use for the warning sound."
-- Footer text under the sound section explaining "once per buff".
L.OPT_SOUND_FOOTER =
    "The warning sound is played when a buff or consumable crosses the warning threshold. The sound is played only once per buff."

-- ===== Default configuration row names =====
-- Names used as the default display label for rows in the per-class seed configs (shown
-- as the bar's text when the corresponding buff isn't currently active).
-- These should match Bliz's localized in-game names for the corresponding consumables /
-- spells when possible, so the user can recognize them at a glance.
-- "X/Y" formats mean the row tracks multiple items grouped together (e.g. all flasks,
-- both sharpening + weight stones). Translators may pick the most idiomatic separator.

-- Alchemy consumables.
L.ROW_FLASK = "Flask"
L.ROW_BATTLE_ELIXIR = "Battle Elixir"
L.ROW_GUARDIAN_ELIXIR = "Guardian Elixir"
-- "Blasted Lands" and "Zanza" are types of Alterac Valley / Zul'Gurub potions in Classic;
-- proper-noun spell-source names — keep recognizable.
L.ROW_BLASTED_ZANZA = "Blasted Lands/Zanza"
-- Weapon enchantments / consumable enchants.
-- Sharpening stone / weight stone are weapon-buff items.
L.ROW_SHARP_WEIGHT = "Sharpening/Weight Stone"
-- Wizard Oil = spell-power oil; Mana Oil = mana-regen oil.
L.ROW_WIZARD_OIL = "Wizard Oil"
L.ROW_MANA_OIL = "Mana Oil"
L.ROW_MANA_OIL_SHARP = "Mana Oil/Sharpening Stone"
L.ROW_WIZARD_MANA_OIL = "Wizard/Mana Oil"
L.ROW_MANA_OIL_IMBUE = "Mana Oil/Imbue"
-- Poison vs sharpening stone (rogue vs warrior off-hand options grouped).
L.ROW_POISON_STONE = "Poison/Stone"
L.ROW_POISON = "Poison"
-- Imbue = weapon imbue spell (shaman/paladin/etc.). Keep as in-game term.
L.ROW_IMBUE = "Imbue"
-- Generic food/drink consumables (placeholder label for a food row).
L.ROW_BEER = "Beer"
L.ROW_FOOD = "Food"
-- Magic-school protection potions (absorb shields).
L.ROW_FIRE_PROT = "Fire Protection"
L.ROW_SHADOW_PROT = "Shadow Protection"
L.ROW_NATURE_PROT = "Nature Protection"
L.ROW_ARCANE_PROT = "Arcane Protection"
L.ROW_FROST_PROT = "Frost Protection"
L.ROW_HOLY_PROT = "Holy Protection"
-- Paladin spells / class buffs.
L.ROW_SALVATION = "Salvation"
L.ROW_AURA = "Aura" -- generic aura row label (paladin auras grouped)
L.ROW_TRUESHOT = "Trueshot Aura" -- hunter group aura
L.ROW_ASPECT = "Aspect" -- hunter aspect (cheetah/hawk/etc.) grouped
-- Priest spells.
L.ROW_INNER_FIRE = "Inner Fire"
L.ROW_DIVINE_SPIRIT = "Divine Spirit"
-- "PW" = Power Word. "Prayer/PW Fortitude" groups Power Word: Fortitude + Prayer of Fortitude.
L.ROW_PRAYER_FORT = "Prayer/PW Fortitude"
-- Shaman spells.
L.ROW_LIGHTNING_SHIELD = "Lightning Shield"
-- Mage spells.
L.ROW_ARMOR = "Armor" -- mage armor (Frost/Ice/Mage Armor) grouped
L.ROW_ARCANE_INTELLECT = "Arcane Intellect"
L.ROW_SCROLLS = "Scrolls"
-- Warlock spells.
L.ROW_DEMON_ARMOR = "Demon Armor"
L.ROW_PET_SACRIFICE = "Pet/Sacrifice"
-- Druid spells.
L.ROW_MARK_GOTW = "Mark/Gift of the Wild"
L.ROW_THORNS = "Thorns"
L.ROW_OMEN = "Omen of Clarity"

-- ===== Validator messages =====
-- Error strings shown in the advanced editor's status area (and in chat for /ct reset
-- failures). They guide a power user who's hand-editing config in the raw Lua editor.
--
-- IMPORTANT for translators:
--   * Config keywords inside single-quotes ('name', 'buffs', 'items', 'enchants',
--     'slot', 'mainhand', 'offhand', 'minimum', 'warning', 'clickable', 'ingredient',
--     'buff', 'ids') are Lua property names — keep them literal, do NOT translate.
--   * "LUA sequence" / "LUA table" are technical terms; keep "LUA" capitalized.
--   * %d / %s placeholders preserve their original order.
--   * Messages tend to be long sentences; split into two with \n where the source does.

-- Top-level shape errors (whole config).
L.VERR_EMPTY_CONFIG = "Configuration must be a table."
L.VERR_NOT_SEQUENCE = "Your configuration must be a LUA sequence, not a key-value object."
-- Per-row shape errors. %d = row index (1-based).
L.VERR_NOT_TABLE = "Buff at index %d is not a table."
L.VERR_NAME_REQUIRED = "Buff at index %d must have non-empty 'name' property of type string."
L.VERR_WARNING_INVALID = "Buff at index %d has invalid 'warning' property. Must be non-negative number."
L.VERR_CLICKABLE_INVALID = "Buff at index %d has invalid 'clickable' property. Must be boolean."
L.VERR_MINIMUM_INVALID = "Buff at index %d has invalid 'minimum' property. Must be a number greater than 0."
-- The 'minimum' property only works on rows that actually count items (items/enchants
-- rows, or buffs rows that have an 'ingredient' to count). This error explains why.
L.VERR_MINIMUM_NO_ITEMS =
    "Buff at index %d has a 'minimum' property but no 'items', 'enchants', or 'buffs' (with 'ingredient') context. 'minimum' is only supported on item, enchant, or ingredient-backed spell rows."
L.VERR_INGREDIENT_INVALID = "Buff at index %d has invalid 'ingredient' property. Must be a positive integer item ID."
-- 'ingredient' is only valid on buffs (spell) rows.
L.VERR_INGREDIENT_NO_BUFFS =
    "Buff at index %d has an 'ingredient' property but no 'buffs' list. 'ingredient' is only supported on spell rows."
-- Resolved-item failure: %d = row index, %s = row name, %s = the bad ingredient ID/string.
L.VERR_INGREDIENT_ITEM_INVALID = "Buff at index %d (%s): 'ingredient' item %s could not be resolved."
-- %d = row index, %s = the unknown key the user supplied, %s = comma-joined list of allowed keys.
L.VERR_UNKNOWN_KEY = "Buff at index %d has unknown key '%s'.\nSupported keys are: %s."
-- Each row must declare exactly one of 'buffs' / 'enchants' / 'items'.
L.VERR_NEED_LIST = "Buff at index %d must have a 'buffs', 'enchants' or 'items' property of type table."
L.VERR_MUTUALLY_EXCLUSIVE =
    "Buff at index %d has both 'buffs', 'items' and/or 'enchants' defined.\nBuffs, items and enchants are mutually exclusive."
-- %d = row index, %s = row name, %s = which list field is empty.
L.VERR_EMPTY_LIST = "Buff at index %d (%s) has empty '%s' list."
-- Slot value must be 'mainhand' or 'offhand' (literal strings).
L.VERR_SLOT_INVALID =
    "Enchant at index %d (%s) has invalid enchant slot selector '%s'.\nMust be 'mainhand' or 'offhand'."
-- Row with 'slot' must also have 'enchants' list.
L.VERR_SLOT_NO_ENCHANTS =
    "Enchant at index %d (%s) is defined as an enchant (via 'slot'), but does not have 'enchants' list."
-- Inverse: row with 'enchants' must also have 'slot'.
L.VERR_ENCHANTS_NO_SLOT =
    "Buff at index %d (%s) is defined as an enchant (via 'enchants'), but does not have a 'slot' property."
-- Item-list element errors. %d = row index, %s = row name, %s = bad item ID/string, %d = position in list.
L.VERR_ITEM_INVALID = "Buff at index %d (%s) has invalid item '%s' at index %d."
-- Enchant items should NOT appear in a plain 'items' list — they belong in 'enchants'.
L.VERR_ENCHANT_AS_ITEM =
    "Buff at index %d (%s) has enchant item '%d' at index %d. Enchants/poisons should go in an 'enchants' object."
L.VERR_ITEM_DUP = "Buff at index %d (%s) has duplicate item '%d' already defined at index %d."
-- All protection items of the same damage type must live on one row (so totals + warnings
-- aggregate correctly). %d = current row, %s = current row name, %s = item, %s = damage type,
-- %d = the OTHER row already claiming that damage type.
L.VERR_PROT_SCHOOL =
    "Buff at index %d (%s) has protection item '%s' for damage type '%s' already mapped in row %d. You must put all protection items for the same damage type on the same row."
L.VERR_SPELL_DUP = "Buff at index %d (%s) has duplicate spell '%d' already defined at index %d."
-- "item object" = a nested table within an items list that wraps multiple itemIDs under
-- a shared 'buff' spell. Used for multi-item rows. The validator checks its inner shape.
-- %d = row index, %s = row name, %d = position of the item object inside the items list.
L.VERR_ITEMOBJ_NO_BUFF = "Buff at index %d (%s) is missing property 'buff' in item object at index %d."
L.VERR_ITEMOBJ_SPELL_INVALID = "Buff at index %d (%s) has invalid spell '%s' in item object at index %d."
L.VERR_ITEMOBJ_IDS_INVALID =
    "Buff at index %d (%s) has missing or invalid 'ids' property in item object at index %d. Must be a non-empty list of item IDs."
L.VERR_ITEMOBJ_ID_DUP = "Buff at index %d (%s) has duplicate item ID '%d' in item object at index %d."
L.VERR_ITEMOBJ_ENCHANT =
    "Buff at index %d (%s) has enchant item '%d' in item object at index %d. Enchants/poisons should go in an 'enchants' object."
L.VERR_ITEMOBJ_ITEM_INVALID = "Buff at index %d (%s) has invalid item '%s' at index %d in item object at index %d."
-- Enchant-list element errors. %s = bad ID/string, %d = position in list.
L.VERR_ENCHANT_ITEM_INVALID = "Buff at index %d (%s) has invalid enchant item '%s' at index %d."
L.VERR_ENCHANT_SPELL_INVALID = "Buff at index %d (%s) has invalid spell '%s' at index %d."
L.VERR_ENCHANT_ITEM_DUP = "Buff at index %d (%s) has duplicate enchant item '%d' at index %d."
L.VERR_ENCHANT_SPELL_DUP = "Buff at index %d (%s) has duplicate enchant spell '%d' at index %d."
-- Item/spell in an 'enchants' list isn't recognized as any known enchant/poison/imbue
-- in the addon's mapping tables.
L.VERR_NOT_ENCHANT =
    "Buff at index %d (%s) contains item/spell '%s' at index %d which does not map to a known enchant, poison or weapon imbue."

-- DataBroker status source and Data Bar only visibility.
L.BROKER_TITLE = "ConsumableTracker Status"
L.BROKER_SUMMARY = "Consumes: %d/%d"
L.BROKER_LOADING = "Consumes: loading"
L.BROKER_EMPTY = "Consumes: none tracked"
L.BROKER_READY = "Ready"
L.BROKER_WARNING = "Warning"
L.BROKER_MISSING = "Missing"
L.BROKER_UNKNOWN = "Unknown"
L.BROKER_STOCK = " - bags: %d"
L.VAL_DATABAR = "Data Bar only"
-- Mouse actions on the status broker block.
L.BROKER_CLICK_HINT = "Left click to show/hide the tracker. Right click to open options."
