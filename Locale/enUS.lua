-- Default locale: identifier -> English text. Other locales map the same identifiers; a
-- missing key falls back to this English value. Config-syntax keywords ('buffs','slot',
-- 'mainhand', ...) stay literal inside the messages.
local L = LibStub("AceLocale-3.0"):NewLocale("ConsumableTracker", "enUS", true)
if not L then
    return
end

-- Header / nav
L.CONFIG_TITLE = "Configuration"
L.CONFIG_DESC = "Open the settings panel and the raw config editor."
L.COLLAPSE_TITLE = "Collapse / Expand"
L.COLLAPSE_DESC = "Hide or show all tracked rows at once."
L.EDIT_TITLE = "Edit Mode"
L.EDIT_INTRO = "Customize what you track:"
L.EDIT_BULLET_DRAG = "• Drag an item or spell in to add it."
L.EDIT_BULLET_DROP_ROW = "• Drop onto a row's + to add it to that row."
L.EDIT_BULLET_REMOVE = "• Click the red X on an icon to remove it."
L.EDIT_BULLET_TOGGLE = "• Toggle each row's visibility and clickable state."
L.EDIT_BULLET_REORDER = "• Reorder rows with the up/down arrows."

-- Per-row toggles
L.VISIBILITY_TOGGLE_DESC = "Hides or shows this row in the tracker."
L.STATE_VISIBLE = "Visible"
L.STATE_HIDDEN = "Hidden"

-- Empty-config hint
L.EMPTY_CONFIG_HINT = "Configuration is empty. Enable edit mode to drag items or spells into your config."

-- Drop zones
L.DROPZONE_LABEL = "Drop item or spell to track"
L.DROPZONE_HOVER = "Drop here to add"
L.MAINHAND = "Main-hand"
L.OFFHAND = "Off-hand"

-- New-profile popup
L.NEW_PROFILE = "Create new profile"
L.MANAGE_PROFILES = "Manage profiles"
L.PROFILES = "Profiles"
L.SELECT = "Select"
L.MENU_SETTINGS = "Addon Settings"
L.MENU_ADVANCED = "Advanced Configuration"
L.DEFAULT_PROFILE = "Default"
L.SPEC_PRIMARY = "Primary spec profile"
L.SPEC_SECONDARY = "Secondary spec profile"
L.NO_PROFILE = "No profile"
L.OPT_SPEC_DESC = "When your spec changes, the profile bound to that spec loads automatically."
L.NEW_PROFILE_PROMPT = "New profile name"
L.SEED_LABEL = "Initial contents"
L.OPT_CREATE = "Create"
L.OPT_COPY_FROM_CHAR = "Copy from character"
L.OPT_COPY_FROM_CHAR_DESC =
    "Replace this character's profiles with all profiles from another character on your account. Your current profiles will be lost."
L.OPT_COPY = "Copy"
L.OPT_NO_OTHER_CHARS = "No other characters with saved profiles."
L.OPT_DELETE_PROFILE_CONFIRM = "Permanently delete profile '%s'? This cannot be undone."
L.OPT_PROFILES_FOR = "Profiles for %s (%d)"
L.OPT_SPEC_ASSIGNMENT = "Spec assignment"
L.OPT_AUTO_SWITCH_SPEC = "Auto-switch spec when selecting a profile"
L.EDIT_ROW_TITLE = "Edit row"
L.EDIT_ROW_NAME = "Row name"
L.EDIT_ROW_NAME_DESC = "Shown for this row when no active buff was detected."
L.EDIT_ROW_MINIMUM = "Minimum count"
L.EDIT_ROW_MINIMUM_DESC =
    "When the total stack of this row's items is at or above this value, the row is treated as healthy. Leave at 0 to disable."
L.EDIT_ROW_CLICKABLE = "Clickable"
L.EDIT_ROW_CLICKABLE_DESC =
    "When enabled, the icons in this row's foldout menu can be left-clicked to use the item or cast the spell."
L.EDIT_ROW_HIDDEN = "Hidden"
L.EDIT_ROW_HIDDEN_DESC = "When enabled, this row is hidden from the tracker even if its buff is missing."
L.EDIT_ROW_ICONS_HEADER = "Icon Order"
L.EDIT_ROW_ICONS_DESC = "Drag an icon onto another to reorder them."
L.EDIT_ROW_ADD_BY_ID = "Add by ID"
L.EDIT_ROW_SHIFT_DELETE = "Shift+left-click an icon to remove it. Remove all icons to delete the row."
L.ROW_TYPE_BUFF = "Buff"
L.ROW_TYPE_ITEM = "Item"
L.ROW_TYPE_ENCHANT = "Enchant"
L.SEED_COPY = "Copy current profile"
L.SEED_DEFAULTS = "Create from class defaults"
L.SEED_BLANK = "Blank profile"

-- Combat / state messages
L.ERR_SWITCH_PROFILE_COMBAT = "Cannot switch profiles in combat."
L.ERR_COLLAPSE_COMBAT = "Cannot toggle collapse in combat."
L.ERR_EDIT_COMBAT = "Cannot toggle edit mode in combat."
L.ERR_CONFIG_OPEN_EDIT = "Close the configuration window before entering edit mode."
L.ERR_RESET_COMBAT = "Cannot reset configuration in combat."
L.ERR_SHOWHIDE_COMBAT = "Cannot show or hide in combat."
L.ERR_PROFILE_EXISTS = "A profile named '%s' already exists."
L.MSG_ACTIVE_PROFILE = "Active profile: %s"
L.MSG_NOW_TRACKING = "Now tracking '%s'."
L.MSG_ADDED_TO_ROW = "Added '%s' to row %d."
L.MSG_ALREADY_TRACKED = "'%s' is already tracked (row %d)."
L.MSG_INVALID_CONFIG = "invalid configuration."
L.MSG_CLICKABLE_DISABLED = "Clickable disabled for '%s'."
L.MSG_DROP_TYPE_MISMATCH = "Wrong type for this row."
L.MSG_CONFIG_RESET = "Configuration reset to %s default."
L.HELP_HEADER = "ConsumableTracker commands:"
L.HELP_HELP = "List all commands."
L.HELP_RESET = "Reset to the class default. Only the active profile is affected."
L.HELP_SHOW = "Show the tracker window if it is hidden."
L.HELP_SETTINGS = "Open the addon settings panel."
L.HELP_CONFIG = "Open the advanced configuration editor."
L.HELP_PROFILES = "Open the profile manager."

-- Tooltip ID/rank lines
L.TOOLTIP_ITEM_ID = "Item ID: %d"
L.TOOLTIP_SPELL_ID = "Spell ID: %d"

-- Minimap launcher
L.MINIMAP_LEFT = "%s | Open advanced config editor"
L.MINIMAP_RIGHT = "%s | Open addon settings"
L.CLICK_LEFT = "Left-click"
L.CLICK_RIGHT = "Right-click"

-- Util display
L.ENCHANT_MH = "Main-hand Enchant"
L.ENCHANT_OH = "Off-hand Enchant"
L.TOTAL = "Total: %d"

-- Chat warnings (%s = icon, name, value)
L.WARN_PREFIX = "[Warning] "
L.WARN_CHARGES = "%s %s has only %s charges remaining."
L.WARN_DAMAGE = "%s %s has only %s damage remaining."
L.WARN_EXPIRING = "%s %s is running out in %s."

-- Settings panel chrome
L.BTN_SAVE = "Save"
L.BTN_CLOSE = "Close"
L.CFG_WAITING = "Waiting for config..."
L.CFG_VALIDATING = "Validating items..."
L.CFG_PARSE_ERR = "Unknown parse error"
L.CFG_UNKNOWN_ERR = "Unknown error"
L.CFG_VALID_ONE = "Configuration is valid. Tracking %d buff."
L.CFG_VALID_MANY = "Configuration is valid. Tracking %d buffs."
L.CFG_ADV_DESC =
    "You can manually edit the current profile's configuration. This is for advanced users and is typically not required for basic use."

-- ===== Options panel =====
L.OPT_GENERAL = "General"
L.VAL_PROTMODE_AUTO = "Automatic"
L.VAL_PROTMODE_AMOUNT = "Amount"
L.VAL_PROTMODE_BOTH = "Both"
L.VAL_CHAN_MASTER = "Master"
L.VAL_CHAN_SFX = "Sound Effects"
L.VAL_CHAN_MUSIC = "Music"
L.VAL_CHAN_AMBIENCE = "Ambience"
L.VAL_CHAN_DIALOG = "Dialog"
L.OPT_VERSION = "Version:"
L.OPT_AUTHORS = "Authors:"
L.OPT_TRANSLATIONS_HEADER = "Translations provided by"
L.LANG_FRENCH = "French"
L.LANG_GERMAN = "German"
L.OPT_ABOUT_DESC =
    "ConsumableTracker watches your active buffs, consumables and weapon enchants and warns you when they're missing or about to expire. Enter edit mode to drag items or spells onto the tracker; use the sub-categories on the left to configure how it looks and when it alerts you."
L.OPT_VISIBILITY_NAME = "Visibility"
L.OPT_VISIBILITY_DESC =
    "When to show the addon. If the addon is hidden, alerts will not fire either.\n\nType '/ct show' to bring the addon back without being in a group.\n\nType '/ct settings' to bring up the settings."
L.VAL_ALWAYS = "Always show"
L.VAL_RAID_PARTY = "Show in party or raid"
L.VAL_RAID = "Show in raid"
L.OPT_HIDECOMBAT_NAME = "Hide in Combat"
L.OPT_HIDECOMBAT_DESC = "Whether to hide the buff container during combat."
L.OPT_HIDEACTIVE_NAME = "Hide active buffs"
L.OPT_HIDEACTIVE_DESC =
    "Hides bars for buffs you already have that are above their warning threshold. Note that these bars will not show or hide during combat; the bars will update when you exit combat."
L.OPT_LOCK_NAME = "Lock Window"
L.OPT_LOCK_DESC = "Prevents the window from being moved or resized."
L.OPT_SHOWIDS_NAME = "Show IDs & Spell Rank on Tooltip"
L.OPT_SHOWIDS_DESC = "Adds item and spell IDs, and the spell rank, to the game tooltip on hover."
L.OPT_HDR_SIZE = "Size & Anchors"
L.OPT_ROWSIZE_NAME = "Row Size"
L.OPT_ROWSIZE_DESC = "The size of the icons and height of the buff duration bars."
L.OPT_ICONSIZE_NAME = "Item Icon Size"
L.OPT_ICONSIZE_DESC = "The size of the clickable item icons in the fold-out menu."
L.OPT_ICONANCHOR_NAME = "Icon Anchor"
L.OPT_ICONANCHOR_DESC = "Whether to anchor icons and the foldout-menu to the left or right of the buff duration bars."
L.VAL_LEFT = "Left"
L.VAL_RIGHT = "Right"
L.OPT_MAINANCHOR_NAME = "Main Anchor"
L.OPT_MAINANCHOR_DESC =
    "Whether to anchor the main container frame at its top or bottom.\n\nIf anchored at the bottom, the frame will collapse downwards and grow upwards.\n\nIf anchored at the top, the frame will collapse upwards and grow downwards."
L.VAL_TOP = "Top"
L.VAL_BOTTOM = "Bottom"
L.OPT_HDR_PROT = "Protection Potions"
L.OPT_PROTVALUE_NAME = "Assumed Protection Potion Value"
L.OPT_PROTVALUE_DESC =
    "The absorb value to assume a protection potion grants, which will used to indicate the amount remaining. There is no way to determine the value; we only know the minimum and maximum."
L.VAL_MIN = "Minimum"
L.VAL_AVG = "Average"
L.VAL_MAX = "Maximum"
L.OPT_PROTDISPLAY_NAME = "Protection Potion Display"
L.OPT_PROTDISPLAY_DESC =
    "Whether to display time remaining, estimated absorb remaining or a combination for protection potions. If you select automatic, the proportionally lower value between duration and remaining damage will be displayed."
L.OPT_HDR_SOUNDWARN = "Sounds & Warnings"
L.OPT_WARNLEVELS = "Warning Levels"
L.OPT_WARNCHAT_NAME = "Print Warning to Chat"
L.OPT_WARNCHAT_DESC = "Whether to print a warning in the chat when a buff reaches the defined warning threshold."
L.OPT_PROTWARN_NAME = "Protection Potion Warning %"
L.OPT_PROTWARN_DESC =
    "The percentage at which to warn about expiring protection potions when displaying amount instead of duration."
L.OPT_DURWARN_NAME = "Duration Warning Threshold"
L.OPT_DURWARN_DESC =
    "The threshold at which to color a row yellow and optionally emit a sound or text warning, given in remaining seconds. Set to 0 to disable. This can be overridden per buff by specifying a 'warning' property in the configuration."
L.OPT_SOUNDS = "Sounds"
L.OPT_PLAYSOUND_NAME = "Play Warning Sound"
L.OPT_PLAYSOUND_DESC = "Play a sound when a buff crosses its warning threshold."
L.OPT_WARNSOUND_NAME = "Warning Sound"
L.OPT_WARNSOUND_DESC = "The sound to emit whenever a buff or consumable reaches the warning level."
L.OPT_SOUNDCHANNEL_NAME = "Sound Channel"
L.OPT_SOUNDCHANNEL_DESC = "The audio channel to use for the warning sound."
L.OPT_SOUND_FOOTER =
    "The warning sound is played when a buff or consumable crosses the warning threshold. The sound is played only once per buff."

-- ===== Default configuration row names =====
L.ROW_FLASK = "Flask"
L.ROW_BATTLE_ELIXIR = "Battle Elixir"
L.ROW_GUARDIAN_ELIXIR = "Guardian Elixir"
L.ROW_BLASTED_ZANZA = "Blasted Lands/Zanza"
L.ROW_SHARP_WEIGHT = "Sharpening/Weight Stone"
L.ROW_WIZARD_OIL = "Wizard Oil"
L.ROW_MANA_OIL = "Mana Oil"
L.ROW_MANA_OIL_SHARP = "Mana Oil/Sharpening Stone"
L.ROW_WIZARD_MANA_OIL = "Wizard/Mana Oil"
L.ROW_MANA_OIL_IMBUE = "Mana Oil/Imbue"
L.ROW_POISON_STONE = "Poison/Stone"
L.ROW_IMBUE = "Imbue"
L.ROW_BEER = "Beer"
L.ROW_FOOD = "Food"
L.ROW_FIRE_PROT = "Fire Protection"
L.ROW_SHADOW_PROT = "Shadow Protection"
L.ROW_NATURE_PROT = "Nature Protection"
L.ROW_ARCANE_PROT = "Arcane Protection"
L.ROW_FROST_PROT = "Frost Protection"
L.ROW_HOLY_PROT = "Holy Protection"
L.ROW_SALVATION = "Salvation"
L.ROW_AURA = "Aura"
L.ROW_TRUESHOT = "Trueshot Aura"
L.ROW_ASPECT = "Aspect"
L.ROW_INNER_FIRE = "Inner Fire"
L.ROW_DIVINE_SPIRIT = "Divine Spirit"
L.ROW_PRAYER_FORT = "Prayer/PW Fortitude"
L.ROW_LIGHTNING_SHIELD = "Lightning Shield"
L.ROW_ARMOR = "Armor"
L.ROW_ARCANE_INTELLECT = "Arcane Intellect"
L.ROW_DEMON_ARMOR = "Demon Armor"
L.ROW_PET_SACRIFICE = "Pet/Sacrifice"
L.ROW_MARK_GOTW = "Mark/Gift of the Wild"
L.ROW_THORNS = "Thorns"
L.ROW_OMEN = "Omen of Clarity"

-- ===== Validator messages (config-syntax keywords stay literal) =====
L.VERR_EMPTY_CONFIG = "Configuration must be a table."
L.VERR_NOT_SEQUENCE = "Your configuration must be a LUA sequence, not a key-value object."
L.VERR_NOT_TABLE = "Buff at index %d is not a table."
L.VERR_NAME_REQUIRED = "Buff at index %d must have non-empty 'name' property of type string."
L.VERR_WARNING_INVALID = "Buff at index %d has invalid 'warning' property. Must be non-negative number."
L.VERR_CLICKABLE_INVALID = "Buff at index %d has invalid 'clickable' property. Must be boolean."
L.VERR_MINIMUM_INVALID = "Buff at index %d has invalid 'minimum' property. Must be a number greater than 0."
L.VERR_MINIMUM_NO_ITEMS =
    "Buff at index %d has a 'minimum' property but no 'items' list. 'minimum' is only supported for item rows."
L.VERR_UNKNOWN_KEY =
    "Buff at index %d has unknown key '%s'.\nSupported keys are 'name', 'buffs', 'items', 'enchants', 'hidden', 'clickable', 'warning' and 'slot'."
L.VERR_NEED_LIST = "Buff at index %d must have a 'buffs', 'enchants' or 'items' property of type table."
L.VERR_MUTUALLY_EXCLUSIVE =
    "Buff at index %d has both 'buffs', 'items' and/or 'enchants' defined.\nBuffs, items and enchants are mutually exclusive."
L.VERR_EMPTY_LIST = "Buff at index %d (%s) has empty '%s' list."
L.VERR_MH_DUP = "Enchant at index %d (%s) is set as mainhand.\nEnchant 'mainhand' was already defined at index %d."
L.VERR_OH_DUP = "Enchant at index %d (%s) is set as offhand.\nEnchant 'offhand' was already defined at index %d."
L.VERR_SLOT_INVALID =
    "Enchant at index %d (%s) has invalid enchant slot selector '%s'.\nMust be 'mainhand' or 'offhand'."
L.VERR_SLOT_NO_ENCHANTS =
    "Enchant at index %d (%s) is defined as an enchant (via 'slot'), but does not have 'enchants' list."
L.VERR_ENCHANTS_NO_SLOT =
    "Buff at index %d (%s) is defined as an enchant (via 'enchants'), but does not have a 'slot' property."
L.VERR_ITEM_INVALID = "Buff at index %d (%s) has invalid item '%s' at index %d."
L.VERR_ENCHANT_AS_ITEM =
    "Buff at index %d (%s) has enchant item '%d' at index %d. Enchants/poisons should go in an 'enchants' object."
L.VERR_ITEM_DUP = "Buff at index %d (%s) has duplicate item '%d' already defined at index %d."
L.VERR_ITEM_NO_ONUSE = "Buff at index %d (%s) has item ('%s') at index %d that does not have an on-use ability."
L.VERR_PROT_SCHOOL =
    "Buff at index %d (%s) has protection item '%s' for damage type '%s' already mapped in row %d. You must put all protection items for the same damage type on the same row."
L.VERR_SPELL_DUP = "Buff at index %d (%s) has duplicate spell '%d' already defined at index %d."
L.VERR_ITEMOBJ_NO_BUFF = "Buff at index %d (%s) is missing property 'buff' in item object at index %d."
L.VERR_ITEMOBJ_SPELL_INVALID = "Buff at index %d (%s) has invalid spell '%s' in item object at index %d."
L.VERR_ITEMOBJ_IDS_INVALID =
    "Buff at index %d (%s) has missing or invalid 'ids' property in item object at index %d. Must be a non-empty list of item IDs."
L.VERR_ITEMOBJ_ID_DUP = "Buff at index %d (%s) has duplicate item ID '%d' in item object at index %d."
L.VERR_ITEMOBJ_ENCHANT =
    "Buff at index %d (%s) has enchant item '%d' in item object at index %d. Enchants/poisons should go in an 'enchants' object."
L.VERR_ITEMOBJ_ITEM_INVALID = "Buff at index %d (%s) has invalid item '%s' at index %d in item object at index %d."
L.VERR_ENCHANT_ITEM_INVALID = "Buff at index %d (%s) has invalid enchant item '%s' at index %d."
L.VERR_ENCHANT_SPELL_INVALID = "Buff at index %d (%s) has invalid spell '%s' at index %d."
L.VERR_ENCHANT_ITEM_DUP = "Buff at index %d (%s) has duplicate enchant item '%d' at index %d."
L.VERR_ENCHANT_SPELL_DUP = "Buff at index %d (%s) has duplicate enchant spell '%d' at index %d."
L.VERR_NOT_ENCHANT =
    "Buff at index %d (%s) contains item/spell '%s' at index %d which does not map to a known enchant, poison or weapon imbue."
