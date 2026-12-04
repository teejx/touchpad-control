
local M = {}
local validation = require("./validation.luau")
local filesystem = require("./filesystem.luau")

local function directory()
    return noctalia.pluginDataDir()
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
    local data, err = validation.decode(raw)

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

    return validation.decode(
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
    local data, err = validation.decode(raw)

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

    return validation.decode(noctalia.readFile(path))
end

function M.exportAsync(path, overwrite, callback)
    if type(path) ~= "string"
        or path:sub(1, 1) ~= "/"
    then
        callback(nil, "Enter an absolute file path")
        return
    end

    local dir = directory()

    if not dir then
        callback(nil, "Data directory unavailable")
        return
    end

    local source = dir .. "/profiles.json"

    filesystem.read(source, function(raw, readError, digest)
        if not raw then
            callback(nil, readError)
            return
        end

        local data, validationError =
            validation.decode(raw)

        if not data then
            callback(nil, validationError)
            return
        end

        filesystem.export(
            source,
            path,
            dir,
            overwrite,
            digest,
            callback
        )
    end)
end

function M.importAsync(path, callback)
    if type(path) ~= "string"
        or path:sub(1, 1) ~= "/"
    then
        callback(nil, "Enter an absolute file path")
        return
    end

    filesystem.read(path, function(raw, readError)
        if not raw then
            callback(nil, readError)
            return
        end

        local data, validationError =
            validation.decode(raw)

        if not data then
            callback(nil, validationError)
            return
        end

        callback(data, nil)
    end)
end

return M

