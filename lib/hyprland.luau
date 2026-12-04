
local M = {}

local busy = false
local pending = nil
local stopped = false

local function validFactor(value)
    return math.clamp(tonumber(value) or 1.0, 0.05, 2.0)
end

local function literal(value)
    local bytes = {}

    for i = 1, #value do
        bytes[i] = string.char(92) ..
            string.format("%03d", string.byte(value, i))
    end

    return string.char(34) ..
        table.concat(bytes) ..
        string.char(34)
end

local function escapeRegex(value)
    local special = {
        [string.char(92)] = true,
        ["^"] = true,
        ["$"] = true,
        ["."] = true,
        ["|"] = true,
        ["?"] = true,
        ["*"] = true,
        ["+"] = true,
        ["("] = true,
        [")"] = true,
        ["["] = true,
        ["]"] = true,
        ["{"] = true,
        ["}"] = true,
    }

    local result = {}

    for i = 1, #value do
        local char = value:sub(i, i)

        if special[char] then
            table.insert(result, string.char(92))
        end

        table.insert(result, char)
    end

    return table.concat(result)
end

local function ruleName(class)
    local parts = {}

    for i = 1, #class do
        parts[i] = string.format("%02x", string.byte(class, i))
    end

    return "teejx_touchpad_" .. table.concat(parts)
end

local function execute()
    if stopped or busy or not pending then return end

    local request = pending
    pending = nil
    busy = true

    local code = {
        [[
            if teejx_touchpad_baseline == nil then
                local baseline =
                    hl.get_config("input.touchpad.scroll_factor")

                assert(type(baseline) == "number",
                    "Cannot capture touchpad baseline")

                teejx_touchpad_baseline = baseline
            end
        ]],
        "teejx_touchpad_rules = teejx_touchpad_rules or {}",
        string.format(
            "hl.config({input = {touchpad = {scroll_factor = %.2f}}})",
            request.global
        ),
    }

    table.insert(code, "local desired = {}")

    for _, rule in ipairs(request.rules) do
        local key = literal(rule.class)
        local name = literal(ruleName(rule.class))
        local pattern = literal("^" .. escapeRegex(rule.class) .. "$")
        local factor = string.format("%.2f", rule.factor)

        table.insert(code, "desired[" .. key .. "] = true")

        table.insert(code,
            "if not teejx_touchpad_rules[" .. key .. "] or " ..
            "teejx_touchpad_rules[" .. key .. "].factor ~= " .. factor ..
            " then"
        )

        table.insert(code,
            "if teejx_touchpad_rules[" .. key .. "] then " ..
            "teejx_touchpad_rules[" .. key .. "].handle:set_enabled(false) end"
        )

        table.insert(code,
            "teejx_touchpad_rules[" .. key .. "] = {factor = " ..
            factor .. ", handle = hl.window_rule({name = " ..
            name .. ", match = {class = " .. pattern ..
            "}, scroll_touchpad = " .. factor .. "})}"
        )

        table.insert(code, "end")
    end

    table.insert(code, [[
        for class, rule in pairs(teejx_touchpad_rules) do
            if not desired[class] then
                rule.handle:set_enabled(false)
                teejx_touchpad_rules[class] = nil
            end
        end
    ]])

    local accepted = noctalia.runAsync(
        {"hyprctl", "eval", table.concat(code, "\n")},
        function(result)
            busy = false

            local success =
                result.exitCode == 0
                and not result.timedOut
                and result.stdout:match("^%s*ok%s*$") ~= nil

            if request.callback then
                request.callback(
                    success,
                    success and "Applied" or
                        ("Hyprland error: " .. result.stdout ..
                            (result.stderr or ""))
                )
            end

            execute()
        end
    )

    if not accepted then
        busy = false

        if request.callback then
            request.callback(false, "Unable to start hyprctl")
        end

        execute()
    end
end

function M.apply(apps, profiles, callback)
    if stopped then return end

    local rules = {}
    local global = validFactor(profiles.defaults.Global)

    for _, app in ipairs(apps) do
        if type(app.class) == "string"
            and #app.class > 0
            and #app.class <= 256
            and not app.class:find("%c")
        then
            local factor = validFactor(profiles.effective(app))

            if factor ~= global then
                table.insert(rules, {
                    class = app.class,
                    factor = factor,
                })
            end
        end
    end

    pending = {
        global = global,
        rules = rules,
        callback = callback,
    }

    execute()
end

function M.deactivate()
    stopped = true
    pending = nil

    local code = [[
        local failures = 0

        for class, rule in pairs(teejx_touchpad_rules or {}) do
            local ok = pcall(function()
                rule.handle:set_enabled(false)
            end)

            if ok then
                teejx_touchpad_rules[class] = nil
            else
                failures = failures + 1
            end
        end

        if type(teejx_touchpad_baseline) == "number" then
            hl.config({
                input = {
                    touchpad = {
                        scroll_factor = teejx_touchpad_baseline
                    }
                }
            })

            teejx_touchpad_baseline = nil
        end

        assert(failures == 0,
            "Some touchpad rules could not be disabled")
    ]]

    return noctalia.runAsync({
        "hyprctl", "eval", code
    })
end

return M

