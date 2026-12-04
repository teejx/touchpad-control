
local M = {}
local validation = require("./validation.luau")

local function storagePath()
    local directory, err = noctalia.pluginDataDir()

    if not directory then
        return nil, err or "Data directory unavailable"
    end

    return directory .. "/profiles.json"
end

function M.save(profiles)
    local path, err = storagePath()
    if not path then return false, err end

    local data = {
        version = 1,
        defaults = profiles.defaults,
        overrides = profiles.overrides,
        categories = profiles.categories,
    }

    local validated, validationError = validation.validate(data)

    if not validated then
        return false, validationError
    end

    local encoded = noctalia.json.encode(data)

    if not encoded then
        return false, "Unable to encode profiles"
    end

    if #encoded > validation.MAX_PROFILE_SIZE then
        return false, "Profile file is too large"
    end

    local temporary = path .. ".tmp"

    local written, writeError =
        noctalia.writeFile(temporary, encoded)

    if not written then
        return false, writeError
    end

    local renamed, renameError =
        noctalia.renameFile(temporary, path)

    if not renamed then
        return false, renameError
    end

    return true
end

function M.load(profiles)
    local path, err = storagePath()
    if not path then return false, err end

    if not noctalia.fileExists(path) then
        local initial = {
            defaults = {
                Global = 1.0,
                Chromium = 1.0,
                Electron = 1.0,
            },
            overrides = {},
            categories = {},
        }

        local saved, saveError = M.save(initial)

        if not saved then
            return false, saveError
        end

        profiles.defaults = initial.defaults
        profiles.overrides = initial.overrides
        profiles.categories = initial.categories

        return true
    end

    local raw, readError = noctalia.readFile(path)

    if not raw then
        return false, readError
    end

    local data, validationError = validation.decode(raw)

    if not data then
        return false, validationError
    end

    profiles.defaults = {
        Global = data.defaults.Global,
        Chromium = data.defaults.Chromium,
        Electron = data.defaults.Electron,
    }

    profiles.overrides = data.overrides
    profiles.categories = data.categories

    return true
end


return M

