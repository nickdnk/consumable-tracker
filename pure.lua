-- Pure helpers extracted for unit testing. No WoW API calls; all inputs are
-- explicit so each function can be invoked from a vanilla Lua process.
local _, ns = ...

ns.Pure = {}

---Parse the visible label of a profile-share chat link, returning the sender's character
---name and the profile name. Defensive against malformed inputs (missing brackets, empty
---fields, color codes mixed in). Returns nil + an error code on any failure.
---
---Expected text shape (after color-code stripping):
---     "[ConsumableTracker: <sender> - <profile>]"
---
---Where <sender> contains no whitespace (player names + realm-suffixes are OK because they
---use hyphens, not spaces) and <profile> may contain any non-bracket characters.
---@alias ShareLinkParseError "not_string"|"no_match"|"missing_sender"|"missing_profile"
---@param text string
---@return string? sender
---@return string? profileName
---@return ShareLinkParseError? err
function ns.Pure.ParseShareLinkText(text)
    if type(text) ~= "string" then
        return nil, nil, "not_string"
    end
    local stripped = text:gsub("|c[Ff][Ff]......", ""):gsub("|r", "")
    local sender, profileName = stripped:match("%[ConsumableTracker: ([^%s]+) %- (.-)%]")
    if not sender or not profileName then
        return nil, nil, "no_match"
    end
    if sender == "" then
        return nil, nil, "missing_sender"
    end
    if profileName == "" then
        return nil, nil, "missing_profile"
    end
    return sender, profileName
end

---@param isInRaid boolean
---@param isInGroup boolean
---@return 'raid'|'party'|'solo'
function ns.Pure.GetGroupType(isInRaid, isInGroup)
    if isInRaid then
        return "raid"
    end
    if isInGroup then
        return "party"
    end
    return "solo"
end

---@param mainVisibility 'always'|'raid'|'raid_party'|string
---@param groupType 'raid'|'party'|'solo'
---@return boolean
function ns.Pure.ShouldBeVisible(mainVisibility, groupType)
    if mainVisibility == "raid_party" and (groupType == "raid" or groupType == "party") then
        return true
    end
    if mainVisibility == "raid" and groupType == "raid" then
        return true
    end
    return mainVisibility == "always"
end

---@alias ItemWaitStatus "ignored"|"waiting"|"done"|"failed"

---Records one GET_ITEM_INFO_RECEIVED against the set of item IDs being waited on, removing
---the item from `pending`. "ignored": not an awaited item. "waiting": others still pending.
---"done": all answered. "failed": the server reports the item doesn't exist (success nil).
---success false means the item couldn't be queried right now; it counts as answered, so the
---reload that follows finds it still missing and waits again while retries remain.
---@param pending table<integer,true>
---@param itemID integer
---@param success boolean?
---@return ItemWaitStatus
function ns.Pure.ItemWaitReceive(pending, itemID, success)
    if not pending[itemID] then
        return "ignored"
    end
    pending[itemID] = nil
    if success == nil then
        return "failed"
    end
    if next(pending) then
        return "waiting"
    end
    return "done"
end

---@class ProtectionPotionLike
---@field min_value integer
---@field max_value integer

---@param potion ProtectionPotionLike
---@return integer
function ns.Pure.GetAverageForProtection(potion)
    return math.floor((potion.max_value + potion.min_value) / 2)
end

---@class ProtectionStateLike
---@field min integer
---@field max integer
---@field average integer
---@field absorbed integer

---@param state ProtectionStateLike
---@param initialProtectionValue 'min'|'avg'|'max'
---@return integer remaining
---@return integer maxValue
function ns.Pure.ResolveProtectionFromPotion(state, initialProtectionValue)
    local maxValue
    if initialProtectionValue == "min" then
        maxValue = state.min
    elseif initialProtectionValue == "avg" then
        maxValue = state.average
    elseif initialProtectionValue == "max" then
        maxValue = state.max
    end
    return maxValue - state.absorbed, maxValue
end

---@param resolvedRow ResolvedRow
---@return integer icon
---@return string name
---@return Color textColor
---@return boolean hasUseableSpell
function ns.Pure.DetermineIconForNonActiveSpell(resolvedRow)
    local warningColor = ns.utils.ActiveBarWarningColor
    local noItemColor = ns.utils.NoItemColor

    -- Name is always the user-configured row name (with the enchant-slot prefix if any).
    -- Old logic synthesized a name from buff entries; that's legacy from before rows had a
    -- required name field.
    local name = resolvedRow.name
    if resolvedRow.enchantSlot then
        name = ns.utils.AddEnchantPrefix(resolvedRow.enchantSlot, name)
    end

    -- Pick an icon: first useable spell, else first item with stock, else first item at all
    -- so the row always has something to render.
    local hasUseableSpell, iconOfFirstUsableSpell = false, nil
    local icon, iconIfNoCount
    for _, v in ipairs(resolvedRow.buffs) do
        if not hasUseableSpell and v.spell and v.spell.isUseable then
            hasUseableSpell = true
            iconOfFirstUsableSpell = v.spell.icon
        end
        if not icon then
            if not v.item then
                -- spell-only buff entry; defer to useable-spell icon below
            elseif v.isMultiItem then
                for _, item in ipairs(v.item) do
                    if item.count > 0 then
                        icon = item.icon
                        break
                    end
                    iconIfNoCount = iconIfNoCount or item.icon
                end
            elseif v.item.count > 0 then
                icon = v.item.icon
            else
                iconIfNoCount = iconIfNoCount or v.item.icon
            end
        end
    end
    -- Final fallback: first buff's spell icon if any spell exists, otherwise the first
    -- item icon. Items without an on-use ability skip the spell branch entirely.
    if not icon then
        local first = resolvedRow.buffs[1]
        icon = iconOfFirstUsableSpell
            or iconIfNoCount
            or (first.spell and first.spell.icon)
            or (first.item and (first.isMultiItem and first.item[1].icon or first.item.icon))
    end
    ---@cast icon integer

    local count = resolvedRow.totalItemCount
    local textColor
    -- Priority order:
    --  1. Tracked count of 0 → red. Wins over hasUseableSpell so ingredient-backed buff
    --     rows with no reagents read "out".
    --  2. count >= minimum → green (stocked-up).
    --  3. Useable spell or any tracked count > 0 → yellow.
    --  4. Otherwise red.
    if count ~= nil and count == 0 then
        textColor = noItemColor
    elseif resolvedRow.minimum and count and count >= resolvedRow.minimum then
        textColor = ns.utils.ActiveLabelColor
    elseif hasUseableSpell or (count ~= nil and count > 0) then
        textColor = warningColor
    else
        textColor = noItemColor
    end

    return icon, name, textColor, hasUseableSpell
end

---@class ComputedBuffState
---@field state StateUpdate
---@field shouldResetAbsorbed boolean
---@field absorbedAfter integer

---@param resolvedRow ResolvedRow
---@param resolvedBuff ResolvedBuff
---@param auraData AuraData
---@param currentAbsorbed integer? -- existing absorbed value for this spell, nil if untracked
---@param currentTime number
---@return ComputedBuffState
function ns.Pure.ComputeBuffState(resolvedRow, resolvedBuff, auraData, currentAbsorbed, currentTime)
    ---@type StateUpdate
    local state = {
        textColor = { r = 1, g = 1, b = 1 },
        desaturateIcon = false,
    }

    if not resolvedBuff.item then
        state.name = auraData.name
        state.icon = auraData.icon
    elseif not resolvedBuff.isMultiItem then
        state.name = resolvedBuff.item.name
        state.icon = resolvedBuff.item.icon
    else
        state.icon, state.name = ns.Pure.DetermineIconForNonActiveSpell(resolvedRow)
    end

    if auraData.duration == 0 then
        state.fullBar = true
    else
        state.duration = {
            duration = auraData.duration,
            expirationTime = auraData.expirationTime,
        }
        state.charges = {
            maximum = 0,
            remaining = 0,
        }
    end

    local potion = ns.protectionPots[resolvedBuff.spell.spellID]
    local shouldResetAbsorbed = false
    ---@type integer
    local absorbedAfter = 0
    if potion then
        -- Reset absorbed counter if this is a fresh application.
        -- 50ms grace covers GetTime() imprecision.
        if not currentAbsorbed or (auraData.expirationTime + 0.050) - currentTime >= auraData.duration then
            shouldResetAbsorbed = true
            absorbedAfter = 0
        else
            absorbedAfter = currentAbsorbed or 0
        end
        state.protection = {
            min = potion.min_value,
            max = potion.max_value,
            average = ns.Pure.GetAverageForProtection(potion),
            absorbed = absorbedAfter,
        }
    else
        state.protection = {
            min = 0,
            max = 0,
            average = 0,
            absorbed = 0,
        }
    end

    return {
        state = state,
        shouldResetAbsorbed = shouldResetAbsorbed,
        absorbedAfter = absorbedAfter,
    }
end

--- Auras that have not run out yet, ordered by instance ID. A duration of 0 never runs out.
---@param auras table<integer, AuraData> keyed by aura instance ID
---@param currentTime number
---@return AuraData[]
function ns.Pure.GetRunningAuras(auras, currentTime)
    local running = {}
    for _, auraData in pairs(auras) do
        if auraData.duration == 0 or auraData.expirationTime > currentTime then
            running[#running + 1] = auraData
        end
    end
    table.sort(running, function(a, b)
        return a.auraInstanceID < b.auraInstanceID
    end)
    return running
end

--- Recursively copy a table (numeric/string keys, no metatables/cycles — config data).
---@generic T
---@param value T
---@return T
function ns.Pure.DeepCopy(value)
    if type(value) ~= "table" then
        return value
    end
    local out = {}
    for k, v in pairs(value) do
        out[k] = ns.Pure.DeepCopy(v)
    end
    return out
end

---@alias DropPlacement
---| "duplicate"  # already tracked; config left unchanged
---| "merged"     # item appended to an existing row sharing its buff
---| "added"      # appended as a new row

--- Resolves the buff-spell an item grants: manual mapping wins, else the on-use ability.
---@alias ItemBuffResolver fun(itemID:integer):integer?
--- Resolves the protection damage-school an item absorbs (e.g. "fire"), or nil if it isn't a
--- protection consumable.
---@alias ItemSchoolResolver fun(itemID:integer):string?

--- Collect the item IDs, produced buff-spell IDs, and protection schools a config row covers.
---@param row BuffConfig
---@param resolveItemBuff ItemBuffResolver
---@param resolveItemSchool ItemSchoolResolver
---@return table<integer,boolean> itemIds
---@return table<integer,boolean> buffSpells
---@return table<string,boolean> schools
local function rowCoverage(row, resolveItemBuff, resolveItemSchool)
    ---@type table<integer,boolean>, table<integer,boolean>, table<string,boolean>
    local itemIds, buffSpells, schools = {}, {}, {}
    ---@param id integer
    local function noteItem(id)
        itemIds[id] = true
        local school = resolveItemSchool(id)
        if school then
            schools[school] = true
        end
    end
    if row.items then
        for _, entry in ipairs(row.items) do
            if type(entry) == "table" then
                ---@cast entry MultiItemBuff
                if entry.buff then
                    buffSpells[entry.buff] = true
                end
                for _, id in ipairs(entry.ids or {}) do
                    noteItem(id)
                end
            else
                ---@cast entry integer
                noteItem(entry)
                local buff = resolveItemBuff(entry)
                if buff then
                    buffSpells[buff] = true
                end
            end
        end
    end
    if row.buffs then
        for _, spellId in ipairs(row.buffs) do
            buffSpells[spellId] = true
        end
    end
    return itemIds, buffSpells, schools
end

--- Decide where a dropped item belongs and apply it to `config` in place.
---  - exact item already tracked anywhere → "duplicate"
---  - its buff already produced by an `items` row → append the bare ID (the validator
---    groups bare items sharing a buff into a multi-item entry) → "merged"
---  - its buff already tracked some other way (e.g. a spell-only row) → "duplicate"
---  - it's a protection consumable whose damage school is already on a row → append there,
---    since the validator requires one school per row → "merged"
---  - otherwise append a new single-item row → "added"
---@param config BuffConfig[]
---@param itemID integer
---@param newName string                -- row name to use when adding a new row
---@param resolveItemBuff ItemBuffResolver
---@param resolveItemSchool ItemSchoolResolver
---@param insertAtTop boolean            @when true, prepend new rows at index 1 instead of appending
---@return DropPlacement placement
---@return integer rowIndex
function ns.Pure.PlaceDroppedItem(config, itemID, newName, resolveItemBuff, resolveItemSchool, insertAtTop)
    local buffSpell = resolveItemBuff(itemID)
    local school = resolveItemSchool(itemID)
    for i, row in ipairs(config) do
        local itemIds = rowCoverage(row, resolveItemBuff, resolveItemSchool)
        if itemIds[itemID] then
            return "duplicate", i
        end
    end
    if buffSpell then
        for i, row in ipairs(config) do
            local _, buffSpells = rowCoverage(row, resolveItemBuff, resolveItemSchool)
            if buffSpells[buffSpell] then
                if row.items then
                    row.items[#row.items + 1] = itemID
                    return "merged", i
                end
                -- Buff already tracked (e.g. spell-only row); don't create a conflicting row.
                return "duplicate", i
            end
        end
    end
    if school then
        for i, row in ipairs(config) do
            local _, _, schools = rowCoverage(row, resolveItemBuff, resolveItemSchool)
            if schools[school] and row.items then
                row.items[#row.items + 1] = itemID
                return "merged", i
            end
        end
    end
    local newRow = { name = newName, items = { itemID } }
    if insertAtTop then
        table.insert(config, 1, newRow)
        return "added", 1
    end
    config[#config + 1] = newRow
    return "added", #config
end

--- Remove a single tracked id (item or spell) from a row, wherever it appears
--- (bare items, multi-item `ids`, spell-only `buffs`, or `enchants`). Drops the
--- whole row if nothing is left in it.
---@param config BuffConfig[]
---@param rowIndex integer
---@param id integer
---@return boolean removedRow
function ns.Pure.RemoveTrackedId(config, rowIndex, id)
    local row = config[rowIndex]
    if not row then
        return false
    end

    if row.items then
        for i = #row.items, 1, -1 do
            local entry = row.items[i]
            if type(entry) == "table" then
                ---@cast entry MultiItemBuff
                for j = #entry.ids, 1, -1 do
                    if entry.ids[j] == id then
                        table.remove(entry.ids, j)
                    end
                end
                if #entry.ids == 0 then
                    table.remove(row.items, i)
                end
            elseif entry == id then
                table.remove(row.items, i)
            end
        end
    end
    if row.buffs then
        for i = #row.buffs, 1, -1 do
            if row.buffs[i] == id then
                table.remove(row.buffs, i)
            end
        end
    end
    if row.enchants then
        for i = #row.enchants, 1, -1 do
            if row.enchants[i] == id then
                table.remove(row.enchants, i)
            end
        end
    end

    local empty = (not row.items or #row.items == 0)
        and (not row.buffs or #row.buffs == 0)
        and (not row.enchants or #row.enchants == 0)
    if empty then
        table.remove(config, rowIndex)
        return true
    end
    return false
end

--- Remove an entire row from the config.
---@param config BuffConfig[]
---@param rowIndex integer
function ns.Pure.RemoveRow(config, rowIndex)
    if config[rowIndex] ~= nil then
        table.remove(config, rowIndex)
    end
end

--- Tidy a config table before persisting it. For each `{buff = X, ids = {...}}` entry on
--- an items row, decide what to do based on whether we already know about that buff:
---  - **`X` is in `ns.mappedBuffItems`**: we have an authoritative set of items that
---    produce `X`. Keep only the ids in that set (anything else either maps to a different
---    buff or is unknown — neither belongs on a row labelled with `X`), then unwrap the
---    survivors into bare ids. The `buff` override becomes redundant; the validator
---    re-resolves the grouping from `mappedItemBuffs`.
---  - **`X` is unknown to us**: the entry is the user's only mapping for these items.
---    Preserve it untouched.
---@param config BuffConfig[]
function ns.Pure.NormalizeConfig(config)
    local mappedBuffItems = ns.mappedBuffItems or {}
    for r = #config, 1, -1 do
        local row = config[r]
        if row.items then
            local out = {}
            for _, entry in ipairs(row.items) do
                local validItems = type(entry) == "table" and entry.buff and entry.ids and mappedBuffItems[entry.buff]
                if validItems then
                    for _, id in ipairs(entry.ids) do
                        if validItems[id] then
                            out[#out + 1] = id
                        end
                    end
                else
                    out[#out + 1] = entry
                end
            end
            -- Replace contents in place so the table identity stays stable.
            for i = #row.items, 1, -1 do
                row.items[i] = nil
            end
            for i, v in ipairs(out) do
                row.items[i] = v
            end
        end
        -- If stripping (or the row already) leaves no items/buffs/enchants to track, the
        -- row has nothing left to show — drop it so the saver never persists empty rows.
        local empty = (not row.items or #row.items == 0)
            and (not row.buffs or #row.buffs == 0)
            and (not row.enchants or #row.enchants == 0)
        if empty then
            table.remove(config, r)
        end
    end
end

--- Move a row from `src` to `dst`.
---  - |dst - src| == 1: swap the two neighbours in place. Reads as "drop on neighbour = trade
---    places", which is what users expect for a single-step drag.
---  - |dst - src| > 1: lift the row out and re-insert it at the target's index. The moved
---    row lands on the destination row regardless of direction; intermediate rows shift to
---    fill the gap.
--- No-op when either index is out of bounds or they're equal.
---@param config BuffConfig[]
---@param src integer
---@param dst integer
---@return boolean moved
function ns.Pure.MoveRow(config, src, dst)
    if src == dst or config[src] == nil or config[dst] == nil then
        return false
    end
    if math.abs(dst - src) == 1 then
        config[src], config[dst] = config[dst], config[src]
        return true
    end
    local row = table.remove(config, src)
    table.insert(config, dst, row)
    return true
end

---@class RemovedEnchant
---@field id integer
---@field rowName string

--- Strips weapon enchant items from `items` lists, in place. They need an `enchants` row with a
--- weapon slot, and the validator rejects the whole config otherwise. An item ends up here when it
--- was added before the addon knew it as an enchant. Rows left without entries are removed.
---@param config BuffConfig[]
---@return RemovedEnchant[] removed
function ns.Pure.RemoveMisplacedEnchants(config)
    ---@type RemovedEnchant[]
    local removed = {}
    if type(config) ~= "table" then
        return removed
    end
    for rowIndex = #config, 1, -1 do
        local row = config[rowIndex]
        local items = type(row) == "table" and row.items
        if type(items) == "table" then
            ---@param list any[]
            ---@param index integer
            local function removeIfEnchant(list, index)
                local id = list[index]
                if ns.mappedEnchantItems[id] then
                    table.remove(list, index)
                    table.insert(removed, 1, { id = id, rowName = tostring(row.name) })
                    return true
                end
                return false
            end
            local changed = false
            for i = #items, 1, -1 do
                local entry = items[i]
                if type(entry) == "table" and type(entry.ids) == "table" then
                    local entryChanged = false
                    for j = #entry.ids, 1, -1 do
                        entryChanged = removeIfEnchant(entry.ids, j) or entryChanged
                    end
                    if entryChanged and #entry.ids == 0 then
                        table.remove(items, i)
                    end
                    changed = changed or entryChanged
                else
                    changed = removeIfEnchant(items, i) or changed
                end
            end
            if changed and #items == 0 then
                table.remove(config, rowIndex)
            end
        end
    end
    return removed
end

--- True when the enchant occupies the imbue slot, which stacks with temporary enchants (oils,
--- stones) on the same weapon. Only WoW Forever flags imbues; elsewhere every enchant is one type.
---@param id integer  -- enchant item ID or imbue spell ID
---@return boolean
function ns.Pure.IsImbue(id)
    local enchant = (ns.mappedEnchantItems or {})[id] or (ns.mappedEnchantSpells or {})[id]
    return enchant ~= nil and enchant.imbue == true
end

--- Decide where a dropped enchant (item or imbue spell) belongs for a given weapon slot.
---  - id already present on any row for that slot → "duplicate"
---  - a row for that slot holds only enchants of the same type → append to it → "merged"
---  - otherwise append a new enchant row with that slot → "added"
--- Types that stack get separate rows because a row displays a single active enchant.
---@param config BuffConfig[]
---@param id integer                   -- enchant item ID or imbue spell ID
---@param slot WeaponSlot              -- "mainhand" | "offhand"
---@param newName string
---@param insertAtTop boolean          @when true, prepend new rows at index 1 instead of appending
---@param merge boolean                 @when false, skip the merge-into-existing-slot step and always create a new row (duplicate detection still applies)
---@return DropPlacement placement
---@return integer rowIndex
function ns.Pure.PlaceDroppedEnchant(config, id, slot, newName, insertAtTop, merge)
    local imbue = ns.Pure.IsImbue(id)
    ---@type integer?
    local mergeIndex
    for i, row in ipairs(config) do
        if row.slot == slot and row.enchants then
            local sameType = true
            for _, existing in ipairs(row.enchants) do
                -- A duplicate id on the same slot would be silently ignored at validation; report
                -- it so the caller can show a useful error.
                if existing == id then
                    return "duplicate", i
                end
                sameType = sameType and ns.Pure.IsImbue(existing) == imbue
            end
            if sameType and not mergeIndex then
                mergeIndex = i
            end
        end
    end
    if merge and mergeIndex then
        local enchants = config[mergeIndex].enchants
        enchants[#enchants + 1] = id
        return "merged", mergeIndex
    end
    local newRow = { name = newName, enchants = { id }, slot = slot }
    if insertAtTop then
        table.insert(config, 1, newRow)
        return "added", 1
    end
    config[#config + 1] = newRow
    return "added", #config
end

-- ====================================================================================
-- Row-edit modal helpers. Pure so they can be tested without WoW API. The grid view in
-- the modal uses these to flatten a row's raw config into draggable cells, perform
-- in-group or cross-group block swaps, and pick a stable color per buff group.
-- ====================================================================================

---@class RowEditCell
---@field sourceArray (integer|MultiItemBuff)[]   @backing array for in-group slot swap; the entry at sourceIndex IS the cell's id
---@field sourceIndex integer                     @slot in sourceArray
---@field parentArray (integer|MultiItemBuff)[]?  @parent (rowConfig.items) for multi-sub cells; nil = same as sourceArray
---@field parentIndex integer?                    @index into parentArray for multi-sub cells; nil = same as sourceIndex
---@field groupKey integer?                       @buff spell ID identifying the group (nil = ungrouped)
---@field name string?                            @display label (decorated by the modal post-collect)
---@field icon integer?                           @icon texture id (decorated)
---@field rank string?                            @spell rank text (decorated, spells/imbues only)
---@field quality integer?                        @item quality 0..7 (decorated, items only)
---@field color number[]?                         @group tint as {r,g,b} (decorated when group has ≥2 cells)

--- Build a flat ordered list of cells from a row's raw config. Each row carries exactly
--- one of buffs / enchants / items (mutually exclusive); items entries may be bare
--- itemIDs or MultiItemBuff tables. Bare items inherit groupKey from the mapping table
--- so the modal can visually mirror the resolver's runtime auto-merge behavior.
---@param rowConfig BuffConfig
---@param mappedItemBuffs table<integer,integer>  @itemID → buff spell ID
---@return RowEditCell[]
function ns.Pure.RowEditCells(rowConfig, mappedItemBuffs)
    local cells = {}
    if type(rowConfig.buffs) == "table" and #rowConfig.buffs > 0 then
        for i in ipairs(rowConfig.buffs) do
            cells[#cells + 1] = { sourceArray = rowConfig.buffs, sourceIndex = i }
        end
        return cells
    end
    if type(rowConfig.enchants) == "table" and #rowConfig.enchants > 0 then
        for i in ipairs(rowConfig.enchants) do
            cells[#cells + 1] = { sourceArray = rowConfig.enchants, sourceIndex = i }
        end
        return cells
    end
    if type(rowConfig.items) == "table" then
        for i, value in ipairs(rowConfig.items) do
            if type(value) == "table" and type(value.ids) == "table" then
                for j in ipairs(value.ids) do
                    cells[#cells + 1] = {
                        sourceArray = value.ids,
                        sourceIndex = j,
                        parentArray = rowConfig.items,
                        parentIndex = i,
                        groupKey = value.buff,
                    }
                end
            else
                cells[#cells + 1] = {
                    sourceArray = rowConfig.items,
                    sourceIndex = i,
                    groupKey = mappedItemBuffs[value],
                }
            end
        end
    end
    return cells
end

--- Determine which key (buffs/items/enchants) + display label a raw id belongs to for a given
--- BuffConfig row. Reads `ns.rowKey` + the mapping tables + the WoW client APIs directly; the
--- test harness loads util.lua and stubs/wow.lua so all four are addressable in unit tests via
--- `WowMockFixtures` (items, spells, itemSpells) plus mutating `ns.mapped*` tables.
---
--- Returns the resolved (key, label) on success. On failure the 3rd return is one of:
--- Which kind of entry the row holds. The validator guarantees exactly one of
--- buffs/items/enchants is populated on any row the modal can open, so the answer is total
--- (never ambiguous, never absent) — items wins by elimination.
---@param rowConfig BuffConfig
---@return BuffConfigKind
function ns.Pure.RowKind(rowConfig)
    local rk = ns.rowKey
    if type(rowConfig.buffs) == "table" and #rowConfig.buffs > 0 then
        return rk.BUFFS
    elseif type(rowConfig.enchants) == "table" and #rowConfig.enchants > 0 then
        return rk.ENCHANTS
    end
    return rk.ITEMS
end

--- First row in `config` that already contains `id`. Callers compare the returned index to
--- the row they're editing to decide between the "same row" and "other row" duplicate
--- messages.
---
--- When `editingRow` is an enchant row, enchant rows on the OTHER slot are skipped: the
--- same item legitimately sits on both MH and OH (e.g. sharpening stones), so a cross-slot
--- match shouldn't be flagged as a duplicate.
---@param config BuffConfig[]
---@param id integer
---@param editingRow BuffConfig?
---@return integer? index
---@return string? rowName
function ns.Pure.FindRowContainingId(config, id, editingRow)
    local rk = ns.rowKey
    local editingEnchantSlot
    if editingRow and type(editingRow.enchants) == "table" and editingRow.slot then
        editingEnchantSlot = editingRow.slot
    end
    for i, row in ipairs(config) do
        local rowKind = ns.Pure.RowKind(row)
        if rowKind == rk.BUFFS then
            for _, entry in ipairs(row.buffs or {}) do
                if entry == id then
                    return i, row.name
                end
            end
        elseif rowKind == rk.ENCHANTS then
            -- Skip other-slot enchant rows when we're editing an enchant row: cross-slot
            -- collisions aren't real duplicates for weapon enchants.
            if not (editingEnchantSlot and row.slot and row.slot ~= editingEnchantSlot) then
                for _, entry in ipairs(row.enchants or {}) do
                    if entry == id then
                        return i, row.name
                    end
                end
            end
        else
            for _, entry in ipairs(row.items or {}) do
                if type(entry) == "number" then
                    if entry == id then
                        return i, row.name
                    end
                elseif type(entry) == "table" and entry.ids then
                    for _, sub in ipairs(entry.ids) do
                        if sub == id then
                            return i, row.name
                        end
                    end
                end
            end
        end
    end
    return nil, nil
end

--- Spell IDs and item IDs share the integer namespace, so each branch only checks its own
--- namespace; cross-namespace "but it could be the other kind" is never used as evidence.
---
---@param rowConfig BuffConfig
---@param id integer
---@return string? label
---@return boolean typeMismatch  @true when the id is the wrong kind for this row's kind
function ns.Pure.ResolveIdLookup(rowConfig, id)
    local rk = ns.rowKey
    local rowKind = ns.Pure.RowKind(rowConfig)

    if rowKind == rk.ENCHANTS then
        if ns.mappedEnchantItems[id] then
            -- Mapping table confirms validity; missing name means client cache hasn't
            -- populated yet → return nil so the caller retries instead of committing the
            -- bare numeric id as a "label".
            local name = ns.api.GetItemInfo(id)
            if name then
                return name, false
            end
            return nil, false
        elseif ns.mappedEnchantSpells[id] then
            local name = ns.api.GetSpellInfo(id)
            if name then
                return name, false
            end
            return nil, false
        end
        return nil, true
    end

    if rowKind == rk.BUFFS then
        local name = ns.api.GetSpellInfo(id)
        if name then
            return name, false
        end
        return nil, false
    end

    -- ITEMS
    if not ns.api.GetItemInfoInstant(id) then
        return nil, true
    end
    local name = ns.api.GetItemInfo(id)
    if not name then
        return nil, false
    end
    -- Items without an on-use ability are still allowed: when the row uses a minimum
    -- count, it functions as a checklist and the on-use is unnecessary.
    return name, false
end

--- Count cells per groupKey. Used by the modal to decide whether a group is worth tinting —
--- singleton groups (the only cell sharing that buff) stay uncolored since the tint conveys
--- "these belong together" and that's meaningless for a group of one.
---@param cells RowEditCell[]
---@return table<integer,integer>  groupKey → cell count (cells with no groupKey are ignored)
function ns.Pure.RowEditGroupSizes(cells)
    local sizes = {}
    for _, c in ipairs(cells) do
        if c.groupKey then
            sizes[c.groupKey] = (sizes[c.groupKey] or 0) + 1
        end
    end
    return sizes
end

--- Find the position to insert a new bare itemID into rowConfig.items so it lands adjacent
--- to any existing entries that share its mapped buff. Returns `#items + 1` (append) when no
--- existing entry matches. Caller does the actual `table.insert(items, pos, id)`.
---@param items (integer|MultiItemBuff)[]
---@param newItemId integer
---@param mappedItemBuffs table<integer,integer>
---@return integer
function ns.Pure.RowEditInsertPosition(items, newItemId, mappedItemBuffs)
    local newGroup = mappedItemBuffs[newItemId]
    if not newGroup then
        return #items + 1
    end
    local insertAt = #items + 1
    for i, entry in ipairs(items) do
        if ns.Pure.RowEditEntryKey(entry, mappedItemBuffs) == newGroup then
            insertAt = i + 1
        end
    end
    return insertAt
end

--- Resolve the id stored at a cell's source slot. Cells always point at bare integer slots
--- (multi sub-cells use the multi's own `ids[]` as sourceArray, which is `integer[]`).
---@param cell RowEditCell
---@return integer
function ns.Pure.RowEditCellId(cell)
    local v = cell.sourceArray[cell.sourceIndex]
    ---@cast v integer
    return v
end

--- Group key of a top-level entry in rowConfig.items. Mirrors the cell's groupKey logic
--- (explicit `.buff` on a multi, or mapped buff for bare integers).
---@param entry integer|MultiItemBuff
---@param mappedItemBuffs table<integer,integer>
---@return integer?
function ns.Pure.RowEditEntryKey(entry, mappedItemBuffs)
    if type(entry) == "table" and entry.buff then
        return entry.buff
    end
    return mappedItemBuffs[entry]
end

--- Swap two cells. Returns true when the parent array was mutated.
---  - Same sourceArray + same groupKey → in-place slot swap.
---  - Different group, same parentArray → directional insert. A's full group is lifted
---    out and re-inserted adjacent to B's group on the side A came from: dragging from
---    later to earlier (A's first index > B's first) inserts before B's first member;
---    dragging from earlier to later inserts after B's last member. Other groups stay
---    where they were; internal order preserved.
---  - Otherwise no-op.
---@param a RowEditCell
---@param b RowEditCell
---@param mappedItemBuffs table<integer,integer>
---@return boolean
function ns.Pure.RowEditSwap(a, b, mappedItemBuffs)
    if not a or not b or a == b then
        return false
    end
    if a.sourceArray == b.sourceArray and a.groupKey == b.groupKey then
        local arr = a.sourceArray
        arr[a.sourceIndex], arr[b.sourceIndex] = arr[b.sourceIndex], arr[a.sourceIndex]
        return true
    end
    local parentA = a.parentArray or a.sourceArray
    local parentAIdx = a.parentIndex or a.sourceIndex
    local parentB = b.parentArray or b.sourceArray
    local parentBIdx = b.parentIndex or b.sourceIndex
    if parentA ~= parentB then
        return false
    end
    local function inGroupOf(cell, idx, fallbackIdx, entry)
        if cell.groupKey then
            return ns.Pure.RowEditEntryKey(entry, mappedItemBuffs) == cell.groupKey
        end
        return idx == fallbackIdx
    end
    local aMembers, belongsA = {}, {}
    local aFirstIdx, bFirstIdx, bLastIdx
    for i, v in ipairs(parentA) do
        if inGroupOf(a, i, parentAIdx, v) then
            aMembers[#aMembers + 1] = v
            belongsA[i] = true
            if not aFirstIdx then
                aFirstIdx = i
            end
        end
        if inGroupOf(b, i, parentBIdx, v) then
            if not bFirstIdx then
                bFirstIdx = i
            end
            bLastIdx = i
        end
    end
    if #aMembers == 0 or not bFirstIdx or not bLastIdx or not aFirstIdx then
        return false
    end
    -- Direction: later→earlier inserts before B's first; earlier→later inserts after B's last.
    -- This gives "drag swap" intuition both ways.
    local insertBefore = aFirstIdx > bFirstIdx
    local out = {}
    for i, v in ipairs(parentA) do
        if not belongsA[i] then
            if insertBefore and i == bFirstIdx then
                for _, x in ipairs(aMembers) do
                    out[#out + 1] = x
                end
            end
            out[#out + 1] = v
            if not insertBefore and i == bLastIdx then
                for _, x in ipairs(aMembers) do
                    out[#out + 1] = x
                end
            end
        end
    end
    for i = 1, math.max(#out, #parentA) do
        parentA[i] = out[i]
    end
    return true
end

--- Deterministic 0-based palette index for a buff spell ID. Knuth multiplicative hash
--- modulo paletteSize. Same buff → same index regardless of what else is on the row.
---@param key any
---@param paletteSize integer
---@return integer?
function ns.Pure.RowEditColorIndex(key, paletteSize)
    if type(key) ~= "number" or paletteSize <= 0 then
        return nil
    end
    return (key * 2654435761) % paletteSize
end

--- Decide where a dropped spell belongs and apply it to `config` in place.
---  - spell already tracked (a bare-spell `buffs` entry, or the buff produced by a tracked item) → "duplicate"
---  - otherwise append a new spell-only row → "added"
---@param config BuffConfig[]
---@param spellID integer
---@param newName string
---@param resolveItemBuff ItemBuffResolver
---@param resolveItemSchool ItemSchoolResolver
---@param insertAtTop boolean          @when true, prepend new rows at index 1 instead of appending
---@return DropPlacement placement
---@return integer rowIndex
function ns.Pure.PlaceDroppedSpell(config, spellID, newName, resolveItemBuff, resolveItemSchool, insertAtTop)
    for i, row in ipairs(config) do
        local _, buffSpells = rowCoverage(row, resolveItemBuff, resolveItemSchool)
        if buffSpells[spellID] then
            return "duplicate", i
        end
    end
    local newRow = { name = newName, buffs = { spellID } }
    if insertAtTop then
        table.insert(config, 1, newRow)
        return "added", 1
    end
    config[#config + 1] = newRow
    return "added", #config
end

--- Walk a profile's `config` subtable through every per-version migration step up to
--- `targetVersion` and stamp the version field. Reads + mutates global state: pulls the
--- legacy SavedVariables (`ConsumableTrackerConfiguration`, `ConsumableTrackerWindowPosition`)
--- in on first migration and nils them, reads the active profile and all stored profiles
--- off `ConsumableTrackerAddon.db.profile` for v2 / v10 steps, prints a one-shot notice.
--- Tests can drive it by setting those globals before calling.
---
---@param profileConfig ConsumableTrackerConfiguration  -- AceDB profile.config (mutated)
---@param targetVersion integer    -- new value stamped onto profileConfig.version at the end
---@return boolean firstMigration  -- true when this run materialized the legacy globals into profileConfig
function ns.MigrateProfileConfig(profileConfig, targetVersion)
    -- Trigger: presence of either legacy SavedVariable global. A brand-new profile
    -- created from CONFIG_DEFAULTS is already at the latest schema and never enters
    -- this branch; only characters that still have raw `ConsumableTrackerConfiguration`
    -- or `ConsumableTrackerWindowPosition` need the one-shot fold-in.
    local firstMigration = type(ConsumableTrackerConfiguration) == "table"
        or type(ConsumableTrackerWindowPosition) == "table"
    if firstMigration then
        if type(ConsumableTrackerConfiguration) == "table" then
            for k, v in pairs(ConsumableTrackerConfiguration) do
                profileConfig[k] = v
            end
        end
        if type(ConsumableTrackerWindowPosition) == "table" then
            profileConfig.windowPosition = profileConfig.windowPosition or {}
            for k, v in pairs(ConsumableTrackerWindowPosition) do
                profileConfig.windowPosition[k] = v
            end
        end
        -- Migration is one-shot per character. Nil the legacy globals so WoW persists
        -- nothing further; TOC keeps the SavedVariablesPerCharacter declaration so a
        -- character logged in late still gets one migration on their first session.
        ConsumableTrackerConfiguration = nil
        ConsumableTrackerWindowPosition = nil
        if ConsumableTrackerAddon and ConsumableTrackerAddon.Print then
            ConsumableTrackerAddon:Print("Profile migration complete.")
        end
    end

    -- Width moved out of windowPosition. Keyed on the old field rather than the version: AceDB
    -- doesn't save values equal to their default, so a stored config can lack its version.
    local position = profileConfig.windowPosition
    if position and position.width then
        profileConfig.windowWidth = math.floor(position.width + 0.5)
        position.width = nil
    end

    local loadedConfigVersion = profileConfig.version or 1

    local prof = ConsumableTrackerAddon and ConsumableTrackerAddon.db and ConsumableTrackerAddon.db.profile
    if loadedConfigVersion < 2 and prof and type(prof.profiles) == "table" then
        for _, entry in ipairs(prof.profiles) do
            if entry.id == prof.active and type(entry.buffs) == "table" then
                for _, k in ipairs(entry.buffs) do
                    if k.enchant == "mainhand" then
                        k.slot = "mainhand"
                    elseif k.enchant == "offhand" then
                        k.slot = "offhand"
                    end
                    k.enchant = nil
                end
                break
            end
        end
    end

    if loadedConfigVersion < 3 then
        profileConfig.warnInChat = true
        profileConfig.alarmChannel = "SFX"
        profileConfig.rowSize = 17
        profileConfig.rightAlign = false
        profileConfig.playWarningAudio = #(profileConfig.alarmSound or "") > 0
    end
    if loadedConfigVersion < 5 then
        if profileConfig.showIdOnTooltip == nil then
            profileConfig.showIdOnTooltip = true
        end
        if not profileConfig.initialProtectionValue then
            profileConfig.initialProtectionValue = "avg"
        end
        if not profileConfig.protectionPotionMode then
            profileConfig.protectionPotionMode = "both"
        end
        if not profileConfig.protectionPortionWarning then
            profileConfig.protectionPortionWarning = 40
        end
        if not profileConfig.itemIconSize then
            profileConfig.itemIconSize = 30
        end
    end
    if loadedConfigVersion < 6 then
        if profileConfig.onlyShowMissingOrWarning == nil then
            profileConfig.onlyShowMissingOrWarning = false
        end
        if not profileConfig.mainAnchor then
            profileConfig.mainAnchor = "TOPLEFT"
        end
    end
    if loadedConfigVersion < 7 then
        if not profileConfig.mainVisibility then
            profileConfig.mainVisibility = "always"
        end
        if not profileConfig.minimap then
            profileConfig.minimap = { hide = false }
        end
    end
    if loadedConfigVersion < 8 then
        if profileConfig.lockTracker == nil then
            profileConfig.lockTracker = false
        end
    end
    if loadedConfigVersion < 9 then
        -- Fold-out icon min raised to 20; bump anything stored below it.
        if profileConfig.itemIconSize and profileConfig.itemIconSize < 20 then
            profileConfig.itemIconSize = 20
        end
    end
    if loadedConfigVersion < 10 and prof and type(prof.profiles) == "table" then
        for _, profile in ipairs(prof.profiles) do
            if type(profile.buffs) == "table" then
                ns.Pure.NormalizeConfig(profile.buffs)
            end
        end
    end
    if loadedConfigVersion < 12 then
        if not profileConfig.barFontSize then
            profileConfig.barFontSize = 8
        end
    end

    profileConfig.version = targetVersion
    return firstMigration
end

-- Reuse the resolved tracker state; warning consumes still count as present.
local function rowStatus(row, state, unknown, now, warning, aurasPending)
    if state.duration then
        local remaining = state.duration.expirationTime - now
        if remaining <= 0 then
            return aurasPending and not row.enchantSlot and "unknown" or "missing", 0
        end
        if state.belowThreshold or remaining <= warning then
            return "warning", remaining
        end
        return "ready", remaining
    end

    local tracksAura = false
    for _, buff in ipairs(row.buffs) do
        if buff.spell then
            tracksAura = true
            break
        end
    end
    if not row.enchantSlot and tracksAura and (unknown or aurasPending) then
        return "unknown"
    end

    -- Stock-only rows use their configured minimum, or one item by default.
    if not row.enchantSlot and not tracksAura and row.totalItemCount ~= nil then
        if row.totalItemCount == 0 then
            return "missing"
        end
        return row.totalItemCount < (row.minimum or 1) and "warning" or "ready"
    end
    return row.isMissingOrBelowWarning and "missing" or "ready"
end

---@param state ConsumableTrackerState?
---@param config ConsumableTrackerConfiguration
---@param now number
---@param aurasPending boolean
function ns.Pure.BuildBrokerSnapshot(state, config, now, aurasPending)
    local result = { rows = {}, present = 0, total = 0, status = "ready", hasUnknown = false }
    if not state or not state.didLoad or state.pendingItems or state.initAfterCombatEnds then
        result.loading = true
        result.status = "unknown"
        return result
    end

    for index, row in ipairs(state.resolvedConfiguration) do
        if row.isSelected then
            local wrapper = state.bars[index]
            local status, remaining
            if wrapper then
                status, remaining = rowStatus(
                    row,
                    wrapper.state,
                    state.unknownRows[index],
                    now,
                    row.warning or config.remainingTimeWarning,
                    aurasPending
                )
            else
                status = "unknown"
            end
            result.total = result.total + 1
            result.hasUnknown = result.hasUnknown or status == "unknown"
            if status == "ready" or status == "warning" then
                result.present = result.present + 1
            end
            if status == "missing" then
                result.status = "missing"
            elseif status == "unknown" and result.status ~= "missing" then
                result.status = "unknown"
            elseif status == "warning" and result.status == "ready" then
                result.status = "warning"
            end
            result.rows[#result.rows + 1] = {
                name = row.enchantSlot and ns.utils.AddEnchantPrefix(row.enchantSlot, row.name) or row.name,
                status = status,
                remaining = remaining,
                count = row.totalItemCount,
                charges = wrapper and wrapper.state.charges,
            }
        end
    end
    return result
end
