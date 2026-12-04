local M = {}

M.MAX_PROFILE_SIZE = 1048576

function M.validFactor(value)
    return type(value) == "number"
        and value >= 0.05
        and value <= 2.0
end

function M.validClass(class)
    return type(class) == "string"
        and #class > 0
        and #class <= 256
        and not class:find("%c")
end

function M.validCategory(category)
    return category == "Chromium"
        or category == "Electron"
        or category == "Other"
end

function M.validate(data)
    if type(data) ~= "table" or data.version ~= 1 then
        return nil, "Unsupported profile format"
    end

    if type(data.defaults) ~= "table" then
        return nil, "Missing sensitivity defaults"
    end

    for _, category in ipairs({
        "Global", "Chromium", "Electron"
    }) do
        if not M.validFactor(data.defaults[category]) then
            return nil, "Invalid " .. category .. " sensitivity"
        end
    end

    if type(data.overrides) ~= "table"
        or type(data.categories) ~= "table"
    then
        return nil, "Invalid application profiles"
    end

    for class, value in pairs(data.overrides) do
        if not M.validClass(class)
            or not M.validFactor(value)
        then
            return nil, "Invalid application override"
        end
    end

    for class, category in pairs(data.categories) do
        if not M.validClass(class)
            or not M.validCategory(category)
        then
            return nil, "Invalid runtime category"
        end
    end

    return data
end

function M.decode(raw)
    if type(raw) ~= "string" then
        return nil, "Profile file unavailable"
    end

    if #raw > M.MAX_PROFILE_SIZE then
        return nil, "Profile file is too large"
    end

    local called, data = pcall(noctalia.json.decode, raw)

    if not called then
        return nil, "Invalid profile JSON"
    end

    return M.validate(data)
end

return M
