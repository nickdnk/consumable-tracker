-- Serves both Spanish clients: only one NewLocale returns a table (the active locale), the other
-- is nil, so the `or` picks whichever applies. One source, no duplicate esMX file.
local L = LibStub("AceLocale-3.0"):NewLocale("ConsumableTracker", "esES")
    or LibStub("AceLocale-3.0"):NewLocale("ConsumableTracker", "esMX")
if not L then
    return
end

L.CONFIG_TITLE = "Configuración"
L.CONFIG_DESC = "Abre el panel de ajustes y el editor de configuración."
L.COLLAPSE_TITLE = "Contraer / Expandir"
L.COLLAPSE_DESC = "Oculta o muestra todas las filas seguidas a la vez."
L.EDIT_TITLE = "Modo edición"
L.EDIT_BULLET_DRAG = "• Arrastra un objeto o hechizo para añadirlo."
L.EDIT_BULLET_TOGGLE = "• Alterna la visibilidad y si se puede hacer clic en cada fila."
L.EDIT_BULLET_REORDER = "• Reordena las filas con las flechas arriba/abajo."

L.VISIBILITY_TOGGLE_DESC = "Oculta o muestra esta fila en el seguidor."
L.STATE_VISIBLE = "Visible"
L.STATE_HIDDEN = "Oculto"

L.EMPTY_CONFIG_HINT =
    "La configuración está vacía. Activa el modo edición para arrastrar objetos o hechizos a tu configuración."

L.DROPZONE_LABEL = "Suelta un objeto o hechizo para seguirlo"
L.DROPZONE_HOVER = "Suelta aquí para añadir"
L.MAINHAND = "Mano derecha"
L.OFFHAND = "Mano izquierda"

L.NEW_PROFILE = "Crear nuevo perfil"
L.MANAGE_PROFILES = "Gestionar perfiles"
L.PROFILES = "Perfiles"
L.SELECT = "Seleccionar"
L.MENU_SETTINGS = "Ajustes del addon"
L.MENU_ADVANCED = "Configuración avanzada"
L.DEFAULT_PROFILE = "Predeterminado"
L.SPEC_PRIMARY = "Perfil de especialización principal"
L.SPEC_SECONDARY = "Perfil de especialización secundaria"
L.NO_PROFILE = "Sin perfil"
L.OPT_SPEC_DESC = "Cuando cambias de especialización, se carga automáticamente el perfil asignado."
L.NEW_PROFILE_PROMPT = "Nombre del nuevo perfil"
L.SEED_LABEL = "Contenido inicial"
L.OPT_CREATE = "Crear"
L.OPT_COPY_FROM_CHAR = "Copiar de personaje"
L.OPT_COPY_FROM_CHAR_DESC =
    "Reemplaza los perfiles de este personaje con todos los perfiles de otro personaje de tu cuenta. Se perderán los perfiles actuales."
L.OPT_COPY = "Copiar"
L.OPT_NO_OTHER_CHARS = "Ningún otro personaje con perfiles guardados."
L.OPT_DELETE_PROFILE_CONFIRM = "¿Eliminar definitivamente el perfil '%s'? Esta acción no se puede deshacer."
L.OPT_PROFILES_FOR = "Perfiles de %s (%d)"
L.OPT_SPEC_ASSIGNMENT = "Asignación de especialización"
L.OPT_AUTO_SWITCH_SPEC = "Cambiar de especialización automáticamente al seleccionar un perfil"
L.EDIT_ROW_TITLE = "Editar fila"
L.EDIT_ROW_NAME = "Nombre de la fila"
L.EDIT_ROW_NAME_DESC = "Se muestra para esta fila cuando no se detecta ningún buff activo."
L.EDIT_ROW_MINIMUM = "Cantidad mínima"
L.EDIT_ROW_INGREDIENT = "ID de objeto ingrediente"
L.EDIT_ROW_MINIMUM_DESC =
    "Cuando el total de objetos de esta fila alcanza o supera este valor, la fila se considera correcta. Deja 0 para desactivar."
L.EDIT_ROW_CLICKABLE = "Clicable"
L.EDIT_ROW_CLICKABLE_DESC =
    "Cuando está activado, se puede hacer clic izquierdo en los iconos del menú desplegable de esta fila para usar el objeto o lanzar el hechizo."
L.EDIT_ROW_HIDDEN = "Oculto"
L.EDIT_ROW_HIDDEN_DESC = "Cuando está activado, esta fila se oculta del seguidor incluso si falta su buff."
L.EDIT_ROW_WARNING = "Aviso personalizado"
L.EDIT_ROW_WARNING_DESC = "Sustituye el umbral de aviso global para esta fila (10–600 segundos)."
L.EDIT_ROW_ICONS_HEADER = "Orden de iconos"
L.EDIT_ROW_ICONS_DESC =
    "Arrastra un icono sobre otro para reordenarlos. Mayús+clic izquierdo en un icono para quitarlo. Quita todos los iconos para eliminar la fila."
L.EDIT_ROW_ADD_BY_ID = "Añadir por ID"
L.EDIT_ROW_ID_LOOKING = "Buscando..."
L.EDIT_ROW_ID_INVALID = "ID no válido."
L.EDIT_ROW_ID_NO_USE = "El objeto no tiene un efecto utilizable."
L.ROW_TYPE_BUFF = "Buff"
L.ROW_TYPE_ITEM = "Objeto"
L.ROW_TYPE_ENCHANT = "Encantamiento"
L.SEED_COPY = "Copiar el perfil actual"
L.SEED_DEFAULTS = "Crear desde valores de clase"
L.SEED_BLANK = "Perfil vacío"

L.ERR_SWITCH_PROFILE_COMBAT = "No se puede cambiar de perfil en combate."
L.ERR_COLLAPSE_COMBAT = "No se puede contraer en combate."
L.ERR_EDIT_COMBAT = "No se puede alternar el modo edición en combate."
L.ERR_CONFIG_OPEN_EDIT = "Cierra la ventana de configuración antes de entrar en modo edición."
L.ERR_RESET_COMBAT = "No se puede restablecer la configuración en combate."
L.ERR_SHOWHIDE_COMBAT = "No se puede mostrar ni ocultar en combate."
L.ERR_PROFILE_EXISTS = "Ya existe un perfil llamado '%s'."
L.MSG_ACTIVE_PROFILE = "Perfil activo: %s"
L.MSG_NOW_TRACKING = "Siguiendo ahora '%s'."
L.MSG_ADDED_TO_ROW = "'%s' añadido a la fila %d."
L.MSG_ALREADY_TRACKED = "'%s' ya se está siguiendo (fila %d)."
L.MSG_INVALID_CONFIG = "configuración no válida."
L.MSG_CLICKABLE_DISABLED = "Clic desactivado para «%s»."
L.MSG_DROP_TYPE_MISMATCH = "Tipo incorrecto para esta fila."
L.MSG_CONFIG_RESET = "Configuración restablecida a los valores de %s."
L.HELP_HEADER = "Comandos de ConsumableTracker:"
L.HELP_HELP = "Listar todos los comandos."
L.HELP_RESET = "Restablecer a los valores de clase. Solo afecta al perfil activo."
L.HELP_SHOW = "Mostrar la ventana del seguidor si está oculta."
L.HELP_SETTINGS = "Abrir el panel de ajustes del addon."
L.HELP_CONFIG = "Abrir el editor de configuración avanzado."
L.HELP_PROFILES = "Abrir el gestor de perfiles."

L.TOOLTIP_ITEM_ID = "ID de objeto: %d"
L.TOOLTIP_SPELL_ID = "ID de hechizo: %d"

L.MINIMAP_LEFT = "%s | Abrir el editor de configuración avanzado"
L.MINIMAP_RIGHT = "%s | Abrir los ajustes del addon"
L.CLICK_LEFT = "Clic izquierdo"
L.CLICK_RIGHT = "Clic derecho"

L.ENCHANT_MH = "Encantamiento de mano derecha"
L.ENCHANT_OH = "Encantamiento de mano izquierda"
L.TOTAL = "Total: %d"

L.WARN_PREFIX = "[Aviso] "
L.WARN_CHARGES = "%s %s solo tiene %s cargas restantes."
L.WARN_DAMAGE = "%s %s solo tiene %s de absorción restante."
L.WARN_EXPIRING = "%s %s se acaba en %s."

L.BTN_SAVE = "Guardar"
L.BTN_CLOSE = "Cerrar"
L.CFG_WAITING = "Esperando la configuración..."
L.CFG_VALIDATING = "Validando objetos..."
L.CFG_PARSE_ERR = "Error de análisis desconocido"
L.CFG_UNKNOWN_ERR = "Error desconocido"
L.CFG_VALID_ONE = "La configuración es válida. Siguiendo %d buff."
L.CFG_VALID_MANY = "La configuración es válida. Siguiendo %d buffs."
L.CFG_ADV_DESC =
    "Puedes editar manualmente la configuración del perfil activo. Esto es para usuarios avanzados y normalmente no es necesario para el uso básico."

L.OPT_GENERAL = "General"
L.VAL_PROTMODE_AUTO = "Automático"
L.VAL_PROTMODE_AMOUNT = "Cantidad"
L.VAL_PROTMODE_BOTH = "Ambos"
L.VAL_CHAN_MASTER = "Master"
L.VAL_CHAN_SFX = "Efectos de sonido"
L.VAL_CHAN_MUSIC = "Música"
L.VAL_CHAN_AMBIENCE = "Ambiente"
L.VAL_CHAN_DIALOG = "Diálogo"
L.OPT_VERSION = "Versión:"
L.OPT_AUTHORS = "Autor:"
L.OPT_TRANSLATIONS_HEADER = "Traducciones por"
L.LANG_FRENCH = "Francés"
L.LANG_GERMAN = "Alemán"
L.OPT_ABOUT_DESC =
    "Sigue los buffs activos, consumibles y encantamientos de arma, y avisa cuando faltan o están a punto de expirar."
L.OPT_VISIBILITY_NAME = "Visibilidad"
L.OPT_VISIBILITY_DESC = "Cuándo mostrar el addon. Si el addon está oculto, las alertas tampoco se activan."
L.BINDING_TOGGLE_COLLAPSE = "Contraer contenedor de buffs"
L.OPT_KEYBIND_TOGGLE_NAME = "Atajo: contraer/expandir"
L.OPT_KEYBIND_TOGGLE_DESC = "Pulsa una tecla para asignarla a contraer/expandir el seguidor. Esc borra la asignación."
L.OPT_KEYBIND_PRESS = "Pulsa una tecla..."
L.OPT_KEYBIND_NONE = "Sin asignar"
L.VAL_ALWAYS = "Mostrar siempre"
L.VAL_RAID_PARTY = "Mostrar en grupo o banda"
L.VAL_RAID = "Mostrar en banda"
L.OPT_HIDECOMBAT_NAME = "Ocultar en combate"
L.OPT_HIDECOMBAT_DESC = "Si ocultar el contenedor de buffs durante el combate."
L.OPT_HIDEACTIVE_NAME = "Ocultar buffs activos"
L.OPT_HIDEACTIVE_DESC =
    "Oculta las barras de los buffs que ya tienes y que están por encima de su umbral de aviso. Estas barras no se muestran ni se ocultan durante el combate; se actualizan al salir del combate."
L.OPT_LOCK_NAME = "Bloquear ventana"
L.OPT_LOCK_DESC = "Impide mover o redimensionar la ventana."
L.OPT_SHOWIDS_NAME = "Mostrar ID y rango del hechizo en la información"
L.OPT_SHOWIDS_DESC =
    "Añade los ID de objeto y hechizo, y el rango del hechizo, a la información de juego al pasar el cursor."
L.OPT_HDR_SIZE = "Tamaño y anclajes"
L.OPT_ROWSIZE_NAME = "Tamaño de fila"
L.OPT_ROWSIZE_DESC = "El tamaño de los iconos y la altura de las barras de duración de los buffs."
L.OPT_ICONSIZE_NAME = "Tamaño de icono de objeto"
L.OPT_ICONSIZE_DESC = "El tamaño de los iconos de objeto clicables en el menú desplegable."
L.OPT_ICONANCHOR_NAME = "Anclaje de iconos"
L.OPT_ICONANCHOR_DESC =
    "Si anclar los iconos y el menú desplegable a la izquierda o a la derecha de las barras de duración de los buffs."
L.VAL_LEFT = "Izquierda"
L.VAL_RIGHT = "Derecha"
L.OPT_MAINANCHOR_NAME = "Anclaje principal"
L.OPT_MAINANCHOR_DESC =
    "Si anclar el marco principal por su parte superior o inferior.\n\nAnclado abajo, el marco se contrae hacia abajo y crece hacia arriba.\n\nAnclado arriba, el marco se contrae hacia arriba y crece hacia abajo."
L.VAL_TOP = "Arriba"
L.VAL_BOTTOM = "Abajo"
L.OPT_HDR_PROT = "Pociones de protección"
L.OPT_PROTVALUE_NAME = "Valor supuesto de la poción de protección"
L.OPT_PROTVALUE_DESC =
    "El valor de absorción que se supone que otorga una poción de protección, usado para indicar la cantidad restante. No hay forma de determinar el valor exacto; solo se conocen el mínimo y el máximo."
L.VAL_MIN = "Mínimo"
L.VAL_AVG = "Media"
L.VAL_MAX = "Máximo"
L.OPT_PROTDISPLAY_NAME = "Visualización de pociones de protección"
L.OPT_PROTDISPLAY_DESC =
    "Si mostrar el tiempo restante, la absorción restante estimada o una combinación para las pociones de protección. Si eliges automático, se muestra el valor proporcionalmente más bajo entre la duración y el daño restante."
L.OPT_HDR_SOUNDWARN = "Sonidos y avisos"
L.OPT_WARNLEVELS = "Niveles de aviso"
L.OPT_WARNCHAT_NAME = "Mostrar aviso en el chat"
L.OPT_WARNCHAT_DESC = "Si mostrar un aviso en el chat cuando un buff alcanza el umbral de aviso definido."
L.OPT_PROTWARN_NAME = "Aviso de poción de protección %"
L.OPT_PROTWARN_DESC =
    "El porcentaje a partir del cual avisar de la expiración de las pociones de protección cuando se muestra la cantidad en lugar de la duración."
L.OPT_DURWARN_NAME = "Umbral de aviso de duración"
L.OPT_DURWARN_DESC =
    "El umbral, en segundos restantes, a partir del cual una fila se vuelve amarilla y opcionalmente emite un sonido o aviso de texto. 0 para desactivar. Se puede anular por fila desde su ventana de edición."
L.OPT_SOUNDS = "Sonidos"
L.OPT_PLAYSOUND_NAME = "Reproducir sonido de aviso"
L.OPT_PLAYSOUND_DESC = "Reproduce un sonido cuando un buff cruza su umbral de aviso."
L.OPT_WARNSOUND_NAME = "Sonido de aviso"
L.OPT_WARNSOUND_DESC = "El sonido que se emite cuando un buff o consumible alcanza el nivel de aviso."
L.OPT_SOUNDCHANNEL_NAME = "Canal de sonido"
L.OPT_SOUNDCHANNEL_DESC = "El canal de audio que se usa para el sonido de aviso."
L.OPT_SOUND_FOOTER =
    "El sonido de aviso se reproduce cuando un buff o consumible cruza el umbral de aviso. El sonido se reproduce solo una vez por buff."

L.ROW_FLASK = "Frasco"
L.ROW_BATTLE_ELIXIR = "Elixir de batalla"
L.ROW_GUARDIAN_ELIXIR = "Elixir de guardián"
L.ROW_BLASTED_ZANZA = "Tierras Devastadas/Zanza"
L.ROW_SHARP_WEIGHT = "Piedra de afilar/equilibrado"
L.ROW_WIZARD_OIL = "Aceite de hechicero"
L.ROW_MANA_OIL = "Aceite de maná"
L.ROW_MANA_OIL_SHARP = "Aceite de maná/Piedra de afilar"
L.ROW_WIZARD_MANA_OIL = "Aceite de hechicero/maná"
L.ROW_MANA_OIL_IMBUE = "Aceite de maná/Imbuir"
L.ROW_POISON_STONE = "Veneno/Piedra"
L.ROW_IMBUE = "Imbuir"
L.ROW_BEER = "Cerveza"
L.ROW_FOOD = "Comida"
L.ROW_FIRE_PROT = "Protección contra Fuego"
L.ROW_SHADOW_PROT = "Protección contra Sombra"
L.ROW_NATURE_PROT = "Protección contra Naturaleza"
L.ROW_ARCANE_PROT = "Protección contra Arcano"
L.ROW_FROST_PROT = "Protección contra Escarcha"
L.ROW_HOLY_PROT = "Protección contra Sagrado"
L.ROW_SALVATION = "Salvación"
L.ROW_AURA = "Aura"
L.ROW_TRUESHOT = "Aura de puntería"
L.ROW_ASPECT = "Aspecto"
L.ROW_INNER_FIRE = "Fuego interior"
L.ROW_DIVINE_SPIRIT = "Espíritu divino"
L.ROW_PRAYER_FORT = "Plegaria/Fortaleza"
L.ROW_LIGHTNING_SHIELD = "Escudo de Rayos"
L.ROW_ARMOR = "Armadura"
L.ROW_ARCANE_INTELLECT = "Intelecto arcano"
L.ROW_DEMON_ARMOR = "Armadura demoníaca"
L.ROW_PET_SACRIFICE = "Mascota/Sacrificio"
L.ROW_MARK_GOTW = "Marca/Don de lo Salvaje"
L.ROW_THORNS = "Espinas"
L.ROW_OMEN = "Presagio de claridad"

L.VERR_EMPTY_CONFIG = "La configuración debe ser una tabla."
L.VERR_NOT_SEQUENCE = "Tu configuración debe ser una secuencia LUA, no un objeto clave-valor."
L.VERR_NOT_TABLE = "El buff en el índice %d no es una tabla."
L.VERR_NAME_REQUIRED = "El buff en el índice %d debe tener una propiedad 'name' no vacía de tipo cadena."
L.VERR_WARNING_INVALID =
    "El buff en el índice %d tiene una propiedad 'warning' no válida. Debe ser un número no negativo."
L.VERR_CLICKABLE_INVALID = "El buff en el índice %d tiene una propiedad 'clickable' no válida. Debe ser un booleano."
L.VERR_MINIMUM_INVALID =
    "El buff en el índice %d tiene una propiedad 'minimum' no válida. Debe ser un número mayor que 0."
L.VERR_MINIMUM_NO_ITEMS =
    "El buff en el índice %d tiene una propiedad 'minimum' pero ninguna lista 'items', 'enchants' o 'buffs' con 'ingredient'. 'minimum' solo se admite en filas de objetos, encantamientos o hechizos con ingrediente."
L.VERR_INGREDIENT_INVALID =
    "El buff en el índice %d tiene una propiedad 'ingredient' no válida. Debe ser un ID de objeto positivo."
L.VERR_INGREDIENT_NO_BUFFS =
    "El buff en el índice %d tiene una propiedad 'ingredient' pero ninguna lista 'buffs'. 'ingredient' solo se admite en filas de hechizos."
L.VERR_INGREDIENT_ITEM_INVALID = "Buff en el índice %d (%s): el objeto 'ingredient' %s no se pudo resolver."
L.VERR_UNKNOWN_KEY = "El buff en el índice %d tiene una clave desconocida '%s'.\nLas claves admitidas son: %s."
L.VERR_NEED_LIST = "El buff en el índice %d debe tener una propiedad 'buffs', 'enchants' o 'items' de tipo tabla."
L.VERR_MUTUALLY_EXCLUSIVE =
    "El buff en el índice %d tiene definidos 'buffs', 'items' o 'enchants' a la vez.\nBuffs, items y enchants son mutuamente excluyentes."
L.VERR_EMPTY_LIST = "El buff en el índice %d (%s) tiene la lista '%s' vacía."
L.VERR_MH_DUP =
    "El encantamiento en el índice %d (%s) está definido como mainhand.\nEl encantamiento 'mainhand' ya se definió en el índice %d."
L.VERR_OH_DUP =
    "El encantamiento en el índice %d (%s) está definido como offhand.\nEl encantamiento 'offhand' ya se definió en el índice %d."
L.VERR_SLOT_INVALID =
    "El encantamiento en el índice %d (%s) tiene un selector de ranura no válido '%s'.\nDebe ser 'mainhand' o 'offhand'."
L.VERR_SLOT_NO_ENCHANTS =
    "El encantamiento en el índice %d (%s) está definido como encantamiento (vía 'slot'), pero no tiene una lista 'enchants'."
L.VERR_ENCHANTS_NO_SLOT =
    "El buff en el índice %d (%s) está definido como encantamiento (vía 'enchants'), pero no tiene una propiedad 'slot'."
L.VERR_ITEM_INVALID = "El buff en el índice %d (%s) tiene un objeto no válido '%s' en el índice %d."
L.VERR_ENCHANT_AS_ITEM =
    "El buff en el índice %d (%s) tiene el objeto de encantamiento '%d' en el índice %d. Los encantamientos/venenos deben ir en un objeto 'enchants'."
L.VERR_ITEM_DUP = "El buff en el índice %d (%s) tiene el objeto duplicado '%d', ya definido en el índice %d."
L.VERR_ITEM_NO_ONUSE =
    "El buff en el índice %d (%s) tiene el objeto ('%s') en el índice %d que no tiene una habilidad de uso."
L.VERR_PROT_SCHOOL =
    "El buff en el índice %d (%s) tiene el objeto de protección '%s' para el tipo de daño '%s', ya asignado en la fila %d. Debes poner todos los objetos de protección del mismo tipo de daño en la misma fila."
L.VERR_SPELL_DUP = "El buff en el índice %d (%s) tiene el hechizo duplicado '%d', ya definido en el índice %d."
L.VERR_ITEMOBJ_NO_BUFF =
    "Al buff en el índice %d (%s) le falta la propiedad 'buff' en el objeto de ítem en el índice %d."
L.VERR_ITEMOBJ_SPELL_INVALID =
    "El buff en el índice %d (%s) tiene un hechizo no válido '%s' en el objeto de ítem en el índice %d."
L.VERR_ITEMOBJ_IDS_INVALID =
    "El buff en el índice %d (%s) tiene una propiedad 'ids' ausente o no válida en el objeto de ítem en el índice %d. Debe ser una lista no vacía de ID de objeto."
L.VERR_ITEMOBJ_ID_DUP =
    "El buff en el índice %d (%s) tiene el ID de objeto duplicado '%d' en el objeto de ítem en el índice %d."
L.VERR_ITEMOBJ_ENCHANT =
    "El buff en el índice %d (%s) tiene el objeto de encantamiento '%d' en el objeto de ítem en el índice %d. Los encantamientos/venenos deben ir en un objeto 'enchants'."
L.VERR_ITEMOBJ_ITEM_INVALID =
    "El buff en el índice %d (%s) tiene un objeto no válido '%s' en el índice %d dentro del objeto de ítem en el índice %d."
L.VERR_ENCHANT_ITEM_INVALID =
    "El buff en el índice %d (%s) tiene un objeto de encantamiento no válido '%s' en el índice %d."
L.VERR_ENCHANT_SPELL_INVALID = "El buff en el índice %d (%s) tiene un hechizo no válido '%s' en el índice %d."
L.VERR_ENCHANT_ITEM_DUP =
    "El buff en el índice %d (%s) tiene el objeto de encantamiento duplicado '%d' en el índice %d."
L.VERR_ENCHANT_SPELL_DUP =
    "El buff en el índice %d (%s) tiene el hechizo de encantamiento duplicado '%d' en el índice %d."
L.VERR_NOT_ENCHANT =
    "El buff en el índice %d (%s) contiene el objeto/hechizo '%s' en el índice %d que no corresponde a ningún encantamiento, veneno o imbuir de arma conocido."
