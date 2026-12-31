-- Locale integrity tests. No WoW API needed: the locale files are parsed as text,
-- so we never depend on the AceLocale stub (which only serves the default locale).
--
-- 1. Parity     - every non-default locale defines exactly the enUS keys.
-- 2. Specifiers - printf-style format specifiers in each translation match enUS by
--                 type and position (positional args cannot be reordered).
-- 3. No dead    - every key defined in enUS is referenced (L.KEY / ns.L.KEY) in source.
-- 4. No phantom - every L.KEY referenced in source is defined in enUS.

local function readFile(path)
    local f = assert(io.open(path, "r"), "could not open " .. path)
    local contents = f:read("*a")
    f:close()
    return contents
end

-- Map of key -> string value for single-line `L.KEY = "..."` assignments.
-- We must NOT consume the trailing newline — gmatch would then eat the boundary
-- newline that anchors the next iteration, silently dropping every other entry.
local function definedValues(path)
    local values = {}
    for key, val in readFile(path):gmatch('\nL%.([%w_]+)%s*=%s*"([^"]*)"') do
        values[key] = val
    end
    return values
end

local function keySet(values)
    local keys = {}
    for k in pairs(values) do
        keys[k] = true
    end
    return keys
end

-- Extract printf-style format specifiers (%s, %d, %.2f, %-5s, ...) in order of appearance.
-- Returns sequence like { "%s", "%s", "%d" } — positional, so order matters. Literal "%%" ignored.
local function formatSpecSequence(text)
    local seq = {}
    local i, n = 1, #text
    while i <= n do
        local c = text:sub(i, i)
        if c == "%" then
            local nxt = text:sub(i + 1, i + 1)
            if nxt == "%" then
                i = i + 2
            else
                local j = i + 1
                while j <= n and text:sub(j, j):match("[%-%+0 #%d%.]") do
                    j = j + 1
                end
                local typeChar = text:sub(j, j)
                if typeChar:match("[diouxXeEfgGcsq]") then
                    table.insert(seq, "%" .. typeChar)
                end
                i = j + 1
            end
        else
            i = i + 1
        end
    end
    return seq
end

local function sequencesEqual(a, b)
    if #a ~= #b then
        return false
    end
    for i = 1, #a do
        if a[i] ~= b[i] then
            return false
        end
    end
    return true
end

local function sequenceToString(seq)
    if #seq == 0 then
        return "[]"
    end
    return "[" .. table.concat(seq, ", ") .. "]"
end

-- Keys referenced in source: any `L.KEY` (also matches the tail of `ns.L.KEY`).
local function referencedKeys(paths)
    local keys = {}
    for _, path in ipairs(paths) do
        for key in readFile(path):gmatch("L%.([%w_]+)") do
            keys[key] = true
        end
    end
    return keys
end

local function sortedDiff(have, want)
    local missing = {}
    for key in pairs(want) do
        if not have[key] then
            table.insert(missing, key)
        end
    end
    table.sort(missing)
    return missing
end

-- Source files that consume the locale (TOC modules, minus the locale files themselves).
local SOURCE_FILES = {
    "core.lua",
    "broker.lua",
    "options.lua",
    "pure.lua",
    "validator.lua",
    "defaults.lua",
    "util.lua",
    "settings.lua",
    "protections.lua",
    "undoEditBox.lua",
}

local LOCALES = { "deDE", "frFR", "esES" }

describe("locales", function()
    local enUSValues = definedValues("Locale/enUS.lua")
    local enUSKeys = keySet(enUSValues)

    it("enUS defines at least one key", function()
        assert.is_true(next(enUSKeys) ~= nil)
    end)

    for _, locale in ipairs(LOCALES) do
        local values = definedValues("Locale/" .. locale .. ".lua")
        local keys = keySet(values)

        it(locale .. " defines exactly the enUS keys", function()
            local missing = sortedDiff(keys, enUSKeys)
            local extra = sortedDiff(enUSKeys, keys)
            assert.same({}, missing, locale .. " is missing keys: " .. table.concat(missing, ", "))
            assert.same({}, extra, locale .. " has keys not in enUS: " .. table.concat(extra, ", "))
        end)

        it(locale .. " preserves format specifiers from enUS (positional, order matters)", function()
            local mismatches = {}
            for key, enVal in pairs(enUSValues) do
                local enSeq = formatSpecSequence(enVal)
                local locVal = values[key]
                if locVal and (#enSeq > 0 or locVal:find("%%[^%%]")) then
                    local locSeq = formatSpecSequence(locVal)
                    if not sequencesEqual(enSeq, locSeq) then
                        table.insert(
                            mismatches,
                            key
                                .. ": enUS "
                                .. sequenceToString(enSeq)
                                .. " vs "
                                .. locale
                                .. " "
                                .. sequenceToString(locSeq)
                        )
                    end
                end
            end
            table.sort(mismatches)
            assert.same(
                {},
                mismatches,
                locale .. " format specifier mismatches:\n  " .. table.concat(mismatches, "\n  ")
            )
        end)
    end

    it("has no unused keys (every enUS key is referenced in source)", function()
        local used = referencedKeys(SOURCE_FILES)
        local unused = sortedDiff(used, enUSKeys)
        assert.same({}, unused, "unused locale keys: " .. table.concat(unused, ", "))
    end)

    it("has no phantom references (every referenced key exists in enUS)", function()
        local used = referencedKeys(SOURCE_FILES)
        local phantom = sortedDiff(enUSKeys, used)
        assert.same({}, phantom, "referenced but undefined keys: " .. table.concat(phantom, ", "))
    end)
end)

-- Self-tests for the format-specifier validator. If this block ever passes when it
-- shouldn't, the locale spec tests above would silently let through real mismatches.
describe("format specifier validator", function()
    it("extracts %s and %d in order", function()
        assert.same({ "%s", "%s", "%d" }, formatSpecSequence("Player: %s\nName: %s\nRows: %d"))
    end)

    it("extracts width/precision variants by canonical type", function()
        assert.same({ "%f", "%d", "%s" }, formatSpecSequence("%.2f then %05d then %-10s"))
    end)

    it("ignores literal %% sequences", function()
        assert.same({ "%s" }, formatSpecSequence("100%% done by %s"))
    end)

    it("rejects different counts", function()
        local en = formatSpecSequence("Player %s rows %d")
        local bad = formatSpecSequence("Spieler %s")
        assert.is_false(sequencesEqual(en, bad))
    end)

    it("rejects positional swap (%d <-> %s)", function()
        local en = formatSpecSequence("%s has %d charges")
        local swapped = formatSpecSequence("%d hat %s Ladungen")
        assert.is_false(sequencesEqual(en, swapped))
    end)

    it("accepts identical sequence regardless of surrounding text", function()
        local en = formatSpecSequence("Player: %s, rows: %d")
        local de = formatSpecSequence("Joueur %s — lignes %d")
        assert.is_true(sequencesEqual(en, de))
    end)
end)
