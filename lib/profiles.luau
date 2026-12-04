
local M = {}

M.defaults = {
    Global = 1.0,
    Chromium = 1.0,
    Electron = 1.0,
}

M.overrides = {}
M.categories = {}

function M.category(app)
    return M.categories[app.class] or app.runtime or "Unknown"
end

function M.inherited(app)
    local category = M.category(app)
    return M.defaults[category] or M.defaults.Global
end

function M.effective(app)
    return M.overrides[app.class] or M.inherited(app)
end

function M.setDefault(category, value)
    local number = tonumber(value)
    if not number then return end
    M.defaults[category] = math.clamp(number, 0.05, 2.0)
end

function M.setOverride(class, value)
    local number = tonumber(value)
    if not number then return end
    M.overrides[class] = math.clamp(number, 0.05, 2.0)
end

function M.resetApp(class)
    M.overrides[class] = nil
end

function M.resetAll()
    M.defaults.Global = 1.0
    M.defaults.Chromium = 1.0
    M.defaults.Electron = 1.0
    M.overrides = {}
    M.categories = {}
end

return M

