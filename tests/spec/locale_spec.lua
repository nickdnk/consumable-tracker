-- Locale integrity tests. No WoW API needed: the locale files are parsed as text,
-- so we never depend on the AceLocale stub (which only serves the default locale).
--
-- 1. Parity   - deDE and frFR define exactly the same keys as enUS (the default).
-- 2. No dead   - every key defined in enUS is referenced (L.KEY / ns.L.KEY) in source.
-- 3. No phantom - every L.KEY referenced in source is defined in enUS.

local function readFile(path)
    local f = assert(io.open(path, "r"), "could not open " .. path)
    local contents = f:read("*a")
    f:close()
    return contents
end

-- Keys assigned in a locale file: lines like `L.SOME_KEY = "..."`.
local function definedKeys(path)
    local keys = {}
    for key in readFile(path):gmatch("\nL%.([%w_]+)%s*=") do
        keys[key] = true
    end
    return keys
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
    "manageProfiles.lua",
    "options.lua",
    "pure.lua",
    "validator.lua",
    "defaults.lua",
    "util.lua",
    "settings.lua",
    "protections.lua",
    "undoEditBox.lua",
}

local LOCALES = { "deDE", "frFR", "esES", "itIT" }

describe("locales", function()
    local enUS = definedKeys("Locale/enUS.lua")

    it("enUS defines at least one key", function()
        assert.is_true(next(enUS) ~= nil)
    end)

    for _, locale in ipairs(LOCALES) do
        it(locale .. " defines exactly the enUS keys", function()
            local keys = definedKeys("Locale/" .. locale .. ".lua")
            local missing = sortedDiff(keys, enUS)
            local extra = sortedDiff(enUS, keys)
            assert.same({}, missing, locale .. " is missing keys: " .. table.concat(missing, ", "))
            assert.same({}, extra, locale .. " has keys not in enUS: " .. table.concat(extra, ", "))
        end)
    end

    it("has no unused keys (every enUS key is referenced in source)", function()
        local used = referencedKeys(SOURCE_FILES)
        local unused = sortedDiff(used, enUS)
        assert.same({}, unused, "unused locale keys: " .. table.concat(unused, ", "))
    end)

    it("has no phantom references (every referenced key exists in enUS)", function()
        local used = referencedKeys(SOURCE_FILES)
        local phantom = sortedDiff(enUS, used)
        assert.same({}, phantom, "referenced but undefined keys: " .. table.concat(phantom, ", "))
    end)
end)
