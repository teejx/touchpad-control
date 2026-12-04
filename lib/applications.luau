
local M = {}
local runtime = require("./runtime.luau")

function M.detect(callback)
    local accepted = noctalia.runAsync(
        {"hyprctl", "clients", "-j"},
        function(result)
            if result.exitCode ~= 0 or result.timedOut or result.stdoutTruncated then
                callback(nil, "Unable to read Hyprland clients")
                return
            end

            local clients, err = noctalia.json.decode(result.stdout)

            if type(clients) ~= "table" then
                callback(nil, err or "Invalid JSON response")
                return
            end

            local apps = {}
            local seen = {}

            for _, client in ipairs(clients) do
                local class = client.class

                if type(class) == "string" and class ~= "" then
                    if not seen[class] then
                        local app = {
                            class = class,
                            pid = client.pid,
                            runtime = "Unknown",
                            name = class:gsub("-", " "),
                            windows = 0,
                        }

                        app.name = app.name:gsub("^%l", string.upper)

                        seen[class] = app
                        table.insert(apps, app)
                    end

                    seen[class].windows += 1
                end
            end

            table.sort(apps, function(a, b)
                return a.name:lower() < b.name:lower()
            end)

            local remaining = #apps

            if remaining == 0 then
                callback(apps, nil)
                return
            end

            for _, app in ipairs(apps) do
                runtime.detect(app.pid, app.class, function(category)
                    app.runtime = category
                    remaining -= 1

                    if remaining == 0 then
                        callback(apps, nil)
                    end
                end)
            end
        end
    )

    if not accepted then
        callback(nil, "Unable to start hyprctl")
    end
end

return M

