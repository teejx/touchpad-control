
local M = {}

local function directory()
    return noctalia.pluginDataDir()
end

local function validate(raw)
    if type(raw) ~= "string" then
        return nil, "Profile file unavailable"
    end

    if #raw > 1048576 then
        return nil, "Profile file is too large"
    end

    local data = noctalia.json.decode(raw)

    if type(data) ~= "table" or data.version ~= 1 then
        return nil, "Unsupported profile format"
    end

    local function validFactor(value)
        return type(value) == "number"
            and value >= 0.05
            and value <= 2.0
    end

    if type(data.defaults) ~= "table" then
        return nil, "Missing sensitivity defaults"
    end

    for _, category in ipairs({
        "Global", "Chromium", "Electron"
    }) do
        if not validFactor(data.defaults[category]) then
            return nil, "Invalid " .. category .. " sensitivity"
        end
    end

    if type(data.overrides) ~= "table"
        or type(data.categories) ~= "table"
    then
        return nil, "Invalid application profiles"
    end

    local function validClass(class)
        return type(class) == "string"
            and #class > 0
            and #class <= 256
            and not class:find("%c")
    end

    for class, value in pairs(data.overrides) do
        if not validClass(class) or not validFactor(value) then
            return nil, "Invalid application override"
        end
    end

    for class, category in pairs(data.categories) do
        if not validClass(class) then
            return nil, "Invalid application class"
        end

        if category ~= "Chromium"
            and category ~= "Electron"
            and category ~= "Other"
        then
            return nil, "Invalid runtime category"
        end
    end

    return data
end

local function atomicWrite(path, raw)
    local temporary = path .. ".tmp"

    local ok, err = noctalia.writeFile(temporary, raw)

    if not ok then
        return false, err
    end

    return noctalia.renameFile(temporary, path)
end

function M.backup()
    local dir = directory()

    if not dir then
        return false, "Data directory unavailable"
    end

    local raw = noctalia.readFile(dir .. "/profiles.json")
    local data, err = validate(raw)

    if not data then
        return false, err
    end

    return atomicWrite(dir .. "/profiles.backup.json", raw)
end

function M.hasBackup()
    local dir = directory()

    return dir ~= nil
        and noctalia.fileExists(dir .. "/profiles.backup.json")
end

function M.readBackup()
    local dir = directory()

    if not dir then
        return nil, "Data directory unavailable"
    end

    return validate(
        noctalia.readFile(dir .. "/profiles.backup.json")
    )
end

function M.export(path, overwrite)
    if type(path) ~= "string" or path:sub(1, 1) ~= "/" then
        return false, "Enter an absolute file path"
    end

    if noctalia.fileExists(path) and overwrite ~= true then
        return false, "Destination already exists"
    end

    local dir = directory()

    if not dir then
        return false, "Data directory unavailable"
    end

    local raw = noctalia.readFile(dir .. "/profiles.json")
    local data, err = validate(raw)

    if not data then
        return false, err
    end

    if overwrite == true then
        return atomicWrite(path, raw)
    end

    return noctalia.writeFile(path, raw)
end

function M.import(path)
    if type(path) ~= "string" or path:sub(1, 1) ~= "/" then
        return nil, "Enter an absolute file path"
    end

    return validate(noctalia.readFile(path))
end

return M

