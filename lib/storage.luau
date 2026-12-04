
local M = {}

local function storagePath()
    local directory, err = noctalia.pluginDataDir()

    if not directory then
        return nil, err or "Data directory unavailable"
    end

    return directory .. "/profiles.json"
end

local function validFactor(value)
    return type(value) == "number"
        and value >= 0.05
        and value <= 2.0
end

local function validClass(class)
    return type(class) == "string"
        and #class > 0
        and #class <= 256
        and not class:find("%c")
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

    local encoded = noctalia.json.encode(data)

    if not encoded then
        return false, "Unable to encode profiles"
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
        return true
    end

    local raw, readError = noctalia.readFile(path)

    if not raw then
        return false, readError
    end

    local data = noctalia.json.decode(raw)

    if type(data) ~= "table" or data.version ~= 1 then
        return false, "Invalid profile data"
    end

    if type(data.defaults) == "table" then
        for _, category in ipairs({
            "Global", "Chromium", "Electron"
        }) do
            local value = data.defaults[category]

            if validFactor(value) then
                profiles.defaults[category] = value
            end
        end
    end

    profiles.overrides = {}
    profiles.categories = {}

    if type(data.overrides) == "table" then
        for class, value in pairs(data.overrides) do
            if validClass(class) and validFactor(value) then
                profiles.overrides[class] = value
            end
        end
    end

    if type(data.categories) == "table" then
        for class, category in pairs(data.categories) do
            if validClass(class) and (
                category == "Chromium"
                or category == "Electron"
                or category == "Other"
            ) then
                profiles.categories[class] = category
            end
        end
    end

    return true
end

function M.debug()
    local path, err = storagePath()

    if not path then
        return "Path error: " .. tostring(err)
    end

    local probe = path .. ".probe"
    local ok, writeError = noctalia.writeFile(probe, "test")

    if not ok then
        return "Write error: " .. tostring(writeError)
    end

    local renamed, renameError =
        noctalia.renameFile(probe, probe .. ".renamed")

    if not renamed then
        noctalia.removeFile(probe)
        return "Rename error: " .. tostring(renameError)
    end

    local content = noctalia.readFile(probe .. ".renamed")
    noctalia.removeFile(probe .. ".renamed")

    return path ..
        " | Read: " .. tostring(content == "test") ..
        " | Saved: " .. tostring(noctalia.fileExists(path))
end

return M

