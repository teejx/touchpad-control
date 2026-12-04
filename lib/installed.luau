
local M = {}

function M.detect(callback)
    local directory = noctalia.pluginDir()

    if not directory then
        callback(nil, "Plugin directory unavailable")
        return
    end

    local accepted = noctalia.runAsync(
        {"python3", directory .. "/scripts/discover_apps.py"},
        function(result)
            if result.exitCode ~= 0 or result.timedOut or result.stdoutTruncated then
                callback(nil, "Installed application scan failed")
                return
            end

            local apps, err = noctalia.json.decode(result.stdout)

            if type(apps) ~= "table" then
                callback(nil, err or "Invalid scanner response")
                return
            end

            callback(apps, nil)
        end
    )

    if not accepted then
        callback(nil, "Unable to start application scanner")
    end
end

function M.merge(running, installed)
    local merged = {}
    local seen = {}

    for _, app in ipairs(running) do
        app.running = true
        seen[app.class:lower()] = app
        table.insert(merged, app)
    end

    for _, app in ipairs(installed) do
        local key = app.class:lower()
        local existing = seen[key]

        if existing then
            existing.name = app.name
            existing.icon = app.icon
            existing.desktopFile = app.desktopFile

            if existing.runtime == "Unknown" then
                existing.runtime = app.runtime
            end
        elseif app.runtime == "Chromium"
            or app.runtime == "Electron"
            or app.runtime == "Unknown Chromium-based"
        then
            seen[key] = app
            table.insert(merged, app)
        end
    end

    table.sort(merged, function(a, b)
        if a.running ~= b.running then
            return a.running == true
        end

        return a.name:lower() < b.name:lower()
    end)

    return merged
end

return M

