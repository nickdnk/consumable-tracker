-- Register the German translator credit before the locale guard so it accumulates regardless of
-- the active client locale. The L key in langKey is resolved against the *active* locale at display
-- time, so the language name renders in whatever language the user is currently running.
local _, ns = ...
ns = ns or {}
ns.translators = ns.translators or {}
ns.translators[#ns.translators + 1] = { langKey = "LANG_GERMAN", names = "Snihi & Sethis", realm = "Nek'Rosh" }

local L = LibStub("AceLocale-3.0"):NewLocale("ConsumableTracker", "deDE")
if not L then
    return
end

L.CONFIG_TITLE = "Konfiguration"
L.CONFIG_DESC = "Öffnet die Einstellungen und den Konfigurationseditor."
L.COLLAPSE_TITLE = "Einklappen / Ausklappen"
L.COLLAPSE_DESC = "Alle verfolgten Zeilen auf einmal aus- oder einblenden."
L.EDIT_TITLE = "Bearbeitungsmodus"
L.EDIT_INTRO = "Anpassen, was verfolgt wird:"
L.EDIT_BULLET_DRAG = "• Gegenstand oder Zauber hineinziehen, um ihn hinzuzufügen."
L.EDIT_BULLET_DROP_ROW = "• Auf das + einer Zeile ablegen, um es dieser Zeile hinzuzufügen."
L.EDIT_BULLET_REMOVE = "• Klicke auf das rote X eines Symbols, um es zu entfernen."
L.EDIT_BULLET_TOGGLE = "• Sichtbarkeit und Klickbarkeit jeder Zeile umschalten."
L.EDIT_BULLET_REORDER = "• Zeilen mit den Hoch-/Runter-Pfeilen neu anordnen."

L.VISIBILITY_TOGGLE_DESC = "Blendet diese Zeile im Tracker aus oder ein."
L.CLICKABLE_TOGGLE_DESC =
    "Legt fest, ob die Symbole dieser Zeile vom Benutzen anklickbar sind.\nNützlich, um teure Verbrauchsgüter nicht versehentlich zu benutzen."
L.STATE_VISIBLE = "Sichtbar"
L.STATE_HIDDEN = "Versteckt"
L.STATE_CLICKABLE = "Anklickbar"
L.STATE_NOT_CLICKABLE = "Nicht anklickbar"

L.EMPTY_CONFIG_HINT =
    "Die Konfiguration ist leer. Aktiviere den Bearbeitungsmodus, um Gegenstände oder Zauber hineinzuziehen."
L.DROPZONE_LABEL = "Gegenstand oder Zauber ablegen zum Verfolgen"
L.DROPZONE_HOVER = "Hier ablegen zum Hinzufügen"
L.MAINHAND = "Waffenhand"
L.OFFHAND = "Schildhand"

L.NEW_PROFILE = "Neues Profil erstellen"
L.MANAGE_PROFILES = "Profile verwalten"
L.PROFILES = "Profile"
L.SELECT = "Auswählen"
L.MENU_SETTINGS = "Addon-Einstellungen"
L.MENU_ADVANCED = "Erweiterte Konfiguration"
L.DEFAULT_PROFILE = "Standard"
L.SPEC_PRIMARY = "Profil der primären Spezialisierung"
L.SPEC_SECONDARY = "Profil der sekundären Spezialisierung"
L.NO_PROFILE = "Kein Profil"
L.OPT_SPEC_DESC = "Beim Wechsel der Spezialisierung wird das dort hinterlegte Profil automatisch geladen."
L.NEW_PROFILE_PROMPT = "Name des neuen Profils"
L.SEED_LABEL = "Anfangsinhalt"
L.OPT_CREATE = "Erstellen"
L.OPT_COPY_FROM_CHAR = "Von Charakter kopieren"
L.OPT_COPY_FROM_CHAR_DESC =
    "Ersetzt die Profile dieses Charakters durch alle Profile eines anderen Charakters deines Accounts. Deine aktuellen Profile gehen verloren."
L.OPT_COPY = "Kopieren"
L.OPT_NO_OTHER_CHARS = "Keine anderen Charaktere mit gespeicherten Profilen."
L.OPT_DELETE_PROFILE_CONFIRM = "Profil '%s' dauerhaft löschen? Dies kann nicht rückgängig gemacht werden."
L.OPT_PROFILES_FOR = "Profile für %s (%d)"
L.OPT_SPEC_ASSIGNMENT = "Spezialisierungszuweisung"
L.OPT_AUTO_SWITCH_SPEC = "Spezialisierung beim Auswählen eines Profils automatisch wechseln"
L.SEED_COPY = "Aktuelles Profil kopieren"
L.SEED_DEFAULTS = "Aus Klassenstandard erstellen"
L.SEED_BLANK = "Leeres Profil"

L.ERR_SWITCH_PROFILE_COMBAT = "Profile können im Kampf nicht gewechselt werden."
L.ERR_COLLAPSE_COMBAT = "Einklappen ist im Kampf nicht möglich."
L.ERR_EDIT_COMBAT = "Bearbeitungsmodus kann im Kampf nicht umgeschaltet werden."
L.ERR_CONFIG_OPEN_EDIT = "Schließe das Konfigurationsfenster, bevor du den Bearbeitungsmodus aktivierst."
L.ERR_RESET_COMBAT = "Konfiguration kann im Kampf nicht zurückgesetzt werden."
L.ERR_SHOWHIDE_COMBAT = "Ein-/Ausblenden ist im Kampf nicht möglich."
L.ERR_PROFILE_EXISTS = "Ein Profil namens '%s' existiert bereits."
L.MSG_ACTIVE_PROFILE = "Aktives Profil: %s"
L.MSG_NOW_TRACKING = "Verfolge jetzt '%s'."
L.MSG_ADDED_TO_ROW = "'%s' zu Zeile %d hinzugefügt."
L.MSG_ALREADY_TRACKED = "'%s' wird bereits verfolgt (Zeile %d)."
L.MSG_INVALID_CONFIG = "ungültige Konfiguration."
L.MSG_CLICKABLE_DISABLED = "Klickbarkeit für Zeile %d deaktiviert."
L.MSG_CONFIG_RESET = "Konfiguration auf Standard für %s zurückgesetzt."
L.HELP_HEADER = "ConsumableTracker-Befehle:"
L.HELP_HELP = "Alle Befehle auflisten."
L.HELP_RESET = "Auf den Klassenstandard zurücksetzen. Betrifft nur das aktive Profil."
L.HELP_SHOW = "Das Tracker-Fenster anzeigen, falls es ausgeblendet ist."
L.HELP_SETTINGS = "Die Addon-Einstellungen öffnen."
L.HELP_CONFIG = "Den erweiterten Konfigurationseditor öffnen."
L.HELP_PROFILES = "Die Profilverwaltung öffnen."

L.TOOLTIP_ITEM_ID = "Gegenstands-ID: %d"
L.TOOLTIP_SPELL_ID = "Zauber-ID: %d"

L.MINIMAP_LEFT = "%s | Erweiterten Konfigurationseditor öffnen"
L.MINIMAP_RIGHT = "%s | Addon-Einstellungen öffnen"
L.CLICK_LEFT = "Linksklick"
L.CLICK_RIGHT = "Rechtsklick"

L.ENCHANT_MH = "Waffenhand-Verzauberung"
L.ENCHANT_OH = "Schildhand-Verzauberung"
L.TOTAL = "Gesamt: %d"

L.WARN_PREFIX = "[Warnung] "
L.WARN_CHARGES = "%s %s hat nur noch %s Aufladungen."
L.WARN_DAMAGE = "%s %s hat nur noch %s Schadensabsorption."
L.WARN_EXPIRING = "%s %s läuft in %s ab."

L.BTN_SAVE = "Speichern"
L.CFG_WAITING = "Warte auf Konfiguration..."
L.CFG_VALIDATING = "Überprüfe Gegenstände..."
L.CFG_PARSE_ERR = "Unbekannter Analysefehler"
L.CFG_UNKNOWN_ERR = "Unbekannter Fehler"
L.CFG_VALID_ONE = "Konfiguration ist gültig. Verfolge %d Buff."
L.CFG_VALID_MANY = "Konfiguration ist gültig. Verfolge %d Buffs."
L.CFG_SAVE_COMBAT = "Konfiguration kann im Kampf nicht gespeichert werden."

L.OPT_GENERAL = "Allgemein"
L.VAL_PROTMODE_AUTO = "Automatisch"
L.VAL_PROTMODE_AMOUNT = "Menge"
L.VAL_PROTMODE_BOTH = "Beides"
L.VAL_CHAN_MASTER = "Master"
L.VAL_CHAN_SFX = "Soundeffekte"
L.VAL_CHAN_MUSIC = "Musik"
L.VAL_CHAN_AMBIENCE = "Umgebung"
L.VAL_CHAN_DIALOG = "Dialog"
L.OPT_VERSION = "Version:"
L.OPT_AUTHORS = "Autoren:"
L.OPT_TRANSLATIONS_HEADER = "Übersetzungen von"
L.LANG_FRENCH = "Französisch"
L.LANG_GERMAN = "Deutsch"
L.OPT_ABOUT_DESC =
    "ConsumableTracker überwacht aktive Buffs, Verbrauchsgegenstände und Waffenverzauberungen und warnt, wenn sie fehlen oder bald ablaufen. Im Bearbeitungsmodus kannst du Gegenstände oder Zauber auf den Tracker ziehen; nutze die Unterkategorien links, um Aussehen und Warnungen einzustellen."
L.OPT_VISIBILITY_NAME = "Sichtbarkeit"
L.OPT_VISIBILITY_DESC =
    "Wann das Addon angezeigt wird. Ist das Addon ausgeblendet, werden auch keine Warnungen ausgelöst.\n\nGib '/ct show' ein, um das Addon ohne Gruppe wieder anzuzeigen.\n\nGib '/ct settings' ein, um die Einstellungen zu öffnen."
L.VAL_ALWAYS = "Immer anzeigen"
L.VAL_RAID_PARTY = "In Gruppe oder Schlachtzug anzeigen"
L.VAL_RAID = "Im Schlachtzug anzeigen"
L.OPT_HIDECOMBAT_NAME = "Im Kampf ausblenden"
L.OPT_HIDECOMBAT_DESC = "Ob der Buff-Behälter während des Kampfes ausgeblendet wird."
L.OPT_HIDEACTIVE_NAME = "Aktive Buffs ausblenden"
L.OPT_HIDEACTIVE_DESC =
    "Blendet Leisten für Buffs aus, die du bereits hast und die über ihrer Warnschwelle liegen. Diese Leisten werden im Kampf nicht ein- oder ausgeblendet; sie werden nach dem Kampf aktualisiert."
L.OPT_LOCK_NAME = "Fenster sperren"
L.OPT_LOCK_DESC = "Verhindert das Verschieben oder Verändern der Fenstergröße."
L.OPT_SHOWIDS_NAME = "IDs & Zauberrang im Tooltip anzeigen"
L.OPT_SHOWIDS_DESC = "Fügt dem Spiel-Tooltip beim Überfahren Gegenstands- und Zauber-IDs sowie den Zauberrang hinzu."
L.OPT_HDR_SIZE = "Größe & Verankerung"
L.OPT_ROWSIZE_NAME = "Zeilengröße"
L.OPT_ROWSIZE_DESC = "Die Größe der Symbole und die Höhe der Buff-Dauer-Leisten."
L.OPT_ICONSIZE_NAME = "Größe der Gegenstandssymbole"
L.OPT_ICONSIZE_DESC = "Die Größe der anklickbaren Gegenstandssymbole im Ausklappmenü."
L.OPT_ICONANCHOR_NAME = "Symbol-Verankerung"
L.OPT_ICONANCHOR_DESC = "Ob Symbole und Ausklappmenü links oder rechts von den Buff-Dauer-Leisten verankert werden."
L.VAL_LEFT = "Links"
L.VAL_RIGHT = "Rechts"
L.OPT_MAINANCHOR_NAME = "Hauptverankerung"
L.OPT_MAINANCHOR_DESC =
    "Ob der Hauptrahmen oben oder unten verankert wird.\n\nUnten verankert klappt der Rahmen nach unten ein und wächst nach oben.\n\nOben verankert klappt der Rahmen nach oben ein und wächst nach unten."
L.VAL_TOP = "Oben"
L.VAL_BOTTOM = "Unten"
L.OPT_HDR_PROT = "Schutztränke"
L.OPT_PROTVALUE_NAME = "Angenommener Wert des Schutztranks"
L.OPT_PROTVALUE_DESC =
    "Der angenommene Absorptionswert eines Schutztranks, der zur Anzeige der verbleibenden Menge dient. Der genaue Wert lässt sich nicht bestimmen; nur Minimum und Maximum sind bekannt."
L.VAL_MIN = "Minimum"
L.VAL_AVG = "Durchschnitt"
L.VAL_MAX = "Maximum"
L.OPT_PROTDISPLAY_NAME = "Anzeige der Schutztränke"
L.OPT_PROTDISPLAY_DESC =
    "Ob für Schutztränke die verbleibende Zeit, die geschätzte verbleibende Absorption oder eine Kombination angezeigt wird. Bei 'Automatisch' wird der anteilig niedrigere Wert zwischen Dauer und verbleibendem Schaden angezeigt."
L.OPT_HDR_SOUNDWARN = "Töne & Warnungen"
L.OPT_WARNLEVELS = "Warnstufen"
L.OPT_WARNCHAT_NAME = "Warnung in den Chat schreiben"
L.OPT_WARNCHAT_DESC =
    "Ob eine Warnung in den Chat geschrieben wird, wenn ein Buff die festgelegte Warnschwelle erreicht."
L.OPT_PROTWARN_NAME = "Schutztrank-Warnung %"
L.OPT_PROTWARN_DESC =
    "Der Prozentsatz, ab dem vor ablaufenden Schutztränken gewarnt wird, wenn die Menge statt der Dauer angezeigt wird."
L.OPT_DURWARN_NAME = "Warnschwelle für Dauer"
L.OPT_DURWARN_DESC =
    "Die Schwelle in verbleibenden Sekunden, ab der eine Zeile gelb gefärbt und optional ein Ton oder eine Textwarnung ausgegeben wird. 0 deaktiviert dies. Pro Buff über die Eigenschaft 'warning' in der Konfiguration überschreibbar."
L.OPT_SOUNDS = "Töne"
L.OPT_PLAYSOUND_NAME = "Warnton abspielen"
L.OPT_PLAYSOUND_DESC = "Spielt einen Ton, wenn ein Buff seine Warnschwelle überschreitet."
L.OPT_WARNSOUND_NAME = "Warnton"
L.OPT_WARNSOUND_DESC = "Der Ton, der ausgegeben wird, wenn ein Buff oder Verbrauchsgut die Warnstufe erreicht."
L.OPT_SOUNDCHANNEL_NAME = "Tonkanal"
L.OPT_SOUNDCHANNEL_DESC = "Der für den Warnton verwendete Audiokanal."
L.OPT_SOUND_FOOTER =
    "Der Warnton wird abgespielt, wenn ein Buff oder Verbrauchsgut die Warnschwelle überschreitet. Der Ton wird pro Buff nur einmal abgespielt."

L.ROW_FLASK = "Fläschchen"
L.ROW_BATTLE_ELIXIR = "Kampfelixier"
L.ROW_GUARDIAN_ELIXIR = "Wächterelixier"
L.ROW_BLASTED_ZANZA = "Verwüstete Lande/Zanza"
L.ROW_SHARP_WEIGHT = "Schleif-/Gewichtsstein"
L.ROW_WIZARD_OIL = "Magieröl"
L.ROW_MANA_OIL = "Manaöl"
L.ROW_MANA_OIL_SHARP = "Manaöl/Schleifstein"
L.ROW_WIZARD_MANA_OIL = "Magie-/Manaöl"
L.ROW_MANA_OIL_IMBUE = "Manaöl/Waffenverzauberung"
L.ROW_POISON_STONE = "Gift/Stein"
L.ROW_IMBUE = "Waffenverzauberung"
L.ROW_BEER = "Bier"
L.ROW_FOOD = "Essen"
L.ROW_FIRE_PROT = "Feuerschutz"
L.ROW_SHADOW_PROT = "Schattenschutz"
L.ROW_NATURE_PROT = "Naturschutz"
L.ROW_ARCANE_PROT = "Arkanschutz"
L.ROW_FROST_PROT = "Frostschutz"
L.ROW_HOLY_PROT = "Heiligschutz"
L.ROW_SALVATION = "Rettung"
L.ROW_AURA = "Aura"
L.ROW_TRUESHOT = "Aura des wahren Schusses"
L.ROW_ASPECT = "Aspekt"
L.ROW_INNER_FIRE = "Inneres Feuer"
L.ROW_DIVINE_SPIRIT = "Göttlicher Geist"
L.ROW_PRAYER_FORT = "Gebet/Seelenstärke"
L.ROW_LIGHTNING_SHIELD = "Blitzschlagschild"
L.ROW_ARMOR = "Rüstung"
L.ROW_ARCANE_INTELLECT = "Arkane Intelligenz"
L.ROW_DEMON_ARMOR = "Dämonenrüstung"
L.ROW_PET_SACRIFICE = "Begleiter/Opferung"
L.ROW_MARK_GOTW = "Mal/Gabe der Wildnis"
L.ROW_THORNS = "Dornen"
L.ROW_OMEN = "Omen der Klarsicht"

L.VERR_EMPTY_CONFIG = "Die Konfiguration muss eine Tabelle sein."
L.VERR_NOT_SEQUENCE = "Deine Konfiguration muss eine LUA-Sequenz sein, kein Schlüssel-Wert-Objekt."
L.VERR_NOT_TABLE = "Buff bei Index %d ist keine Tabelle."
L.VERR_NAME_REQUIRED = "Buff bei Index %d muss eine nicht-leere 'name'-Eigenschaft vom Typ String haben."
L.VERR_WARNING_INVALID =
    "Buff bei Index %d hat eine ungültige 'warning'-Eigenschaft. Muss eine nicht-negative Zahl sein."
L.VERR_CLICKABLE_INVALID = "Buff bei Index %d hat eine ungültige 'clickable'-Eigenschaft. Muss ein Wahrheitswert sein."
L.VERR_MINIMUM_INVALID =
    "Buff bei Index %d hat eine ungültige 'minimum'-Eigenschaft. Muss eine Zahl größer als 0 sein."
L.VERR_MINIMUM_NO_ITEMS =
    "Buff bei Index %d hat eine 'minimum'-Eigenschaft, aber keine 'items'-Liste. 'minimum' wird nur für Gegenstandszeilen unterstützt."
L.VERR_UNKNOWN_KEY =
    "Buff bei Index %d hat unbekannten Schlüssel '%s'.\nUnterstützte Schlüssel sind 'name', 'buffs', 'items', 'enchants', 'hidden', 'clickable', 'warning' und 'slot'."
L.VERR_NEED_LIST = "Buff bei Index %d muss eine 'buffs'-, 'enchants'- oder 'items'-Eigenschaft vom Typ Tabelle haben."
L.VERR_MUTUALLY_EXCLUSIVE =
    "Buff bei Index %d hat sowohl 'buffs', 'items' und/oder 'enchants' definiert.\nBuffs, items und enchants schließen sich gegenseitig aus."
L.VERR_EMPTY_LIST = "Buff bei Index %d (%s) hat eine leere '%s'-Liste."
L.VERR_MH_DUP =
    "Verzauberung bei Index %d (%s) ist als 'mainhand' gesetzt.\n'mainhand' wurde bereits bei Index %d definiert."
L.VERR_OH_DUP =
    "Verzauberung bei Index %d (%s) ist als 'offhand' gesetzt.\n'offhand' wurde bereits bei Index %d definiert."
L.VERR_SLOT_INVALID =
    "Verzauberung bei Index %d (%s) hat einen ungültigen Slot-Selektor '%s'.\nMuss 'mainhand' oder 'offhand' sein."
L.VERR_SLOT_NO_ENCHANTS =
    "Verzauberung bei Index %d (%s) ist als Verzauberung (über 'slot') definiert, hat aber keine 'enchants'-Liste."
L.VERR_ENCHANTS_NO_SLOT =
    "Buff bei Index %d (%s) ist als Verzauberung (über 'enchants') definiert, hat aber keine 'slot'-Eigenschaft."
L.VERR_ITEM_INVALID = "Buff bei Index %d (%s) hat einen ungültigen Gegenstand '%s' bei Index %d."
L.VERR_ENCHANT_AS_ITEM =
    "Buff bei Index %d (%s) hat Verzauberungsgegenstand '%d' bei Index %d. Verzauberungen/Gifte gehören in ein 'enchants'-Objekt."
L.VERR_ITEM_DUP = "Buff bei Index %d (%s) hat doppelten Gegenstand '%d', bereits bei Index %d definiert."
L.VERR_ITEM_NO_ONUSE = "Buff bei Index %d (%s) hat Gegenstand ('%s') bei Index %d ohne Benutzen-Fähigkeit."
L.VERR_PROT_SCHOOL =
    "Buff bei Index %d (%s) hat Schutzgegenstand '%s' für Schadensart '%s', bereits in Zeile %d zugeordnet. Alle Schutzgegenstände derselben Schadensart müssen in dieselbe Zeile."
L.VERR_SPELL_DUP = "Buff bei Index %d (%s) hat doppelten Zauber '%d', bereits bei Index %d definiert."
L.VERR_ITEMOBJ_NO_BUFF = "Buff bei Index %d (%s) fehlt die Eigenschaft 'buff' im Gegenstandsobjekt bei Index %d."
L.VERR_ITEMOBJ_SPELL_INVALID =
    "Buff bei Index %d (%s) hat einen ungültigen Zauber '%s' im Gegenstandsobjekt bei Index %d."
L.VERR_ITEMOBJ_IDS_INVALID =
    "Buff bei Index %d (%s) hat eine fehlende oder ungültige 'ids'-Eigenschaft im Gegenstandsobjekt bei Index %d. Muss eine nicht-leere Liste von Gegenstands-IDs sein."
L.VERR_ITEMOBJ_ID_DUP = "Buff bei Index %d (%s) hat doppelte Gegenstands-ID '%d' im Gegenstandsobjekt bei Index %d."
L.VERR_ITEMOBJ_ENCHANT =
    "Buff bei Index %d (%s) hat Verzauberungsgegenstand '%d' im Gegenstandsobjekt bei Index %d. Verzauberungen/Gifte gehören in ein 'enchants'-Objekt."
L.VERR_ITEMOBJ_ITEM_INVALID =
    "Buff bei Index %d (%s) hat einen ungültigen Gegenstand '%s' bei Index %d im Gegenstandsobjekt bei Index %d."
L.VERR_ENCHANT_ITEM_INVALID = "Buff bei Index %d (%s) hat einen ungültigen Verzauberungsgegenstand '%s' bei Index %d."
L.VERR_ENCHANT_SPELL_INVALID = "Buff bei Index %d (%s) hat einen ungültigen Zauber '%s' bei Index %d."
L.VERR_ENCHANT_ITEM_DUP = "Buff bei Index %d (%s) hat doppelten Verzauberungsgegenstand '%d' bei Index %d."
L.VERR_ENCHANT_SPELL_DUP = "Buff bei Index %d (%s) hat doppelten Verzauberungszauber '%d' bei Index %d."
L.VERR_NOT_ENCHANT =
    "Buff bei Index %d (%s) enthält Gegenstand/Zauber '%s' bei Index %d, der keiner bekannten Verzauberung, keinem Gift und keiner Waffenverzauberung entspricht."
