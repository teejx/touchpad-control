
local applications = require("./lib/applications.luau")
local installed = require("./lib/installed.luau")
local profiles = require("./lib/profiles.luau")
local storage = require("./lib/storage.luau")
local hyprland = require("./lib/hyprland.luau")

local busy = false
local dirty = true
local stopping = false
local ticks = 0
local installedApps = {}
local scanInstalled = true

local function finish(success, message)
    busy = false

    if stopping then return end

    noctalia.state.set("serviceStatus", message)

    if not success then
        dirty = true
        noctalia.log("Touchpad Control: " .. tostring(message))
    end
end

local function synchronize()
    if stopping or busy or not dirty then return end

    busy = true
    dirty = false

    local loaded, err = storage.load(profiles)

    if not loaded then
        finish(false, tostring(err))
        return
    end

    applications.detect(function(running, detectError)
        if not running then
            finish(false, tostring(detectError))
            return
        end

        local function apply()
            if stopping then return end

            local apps = installed.merge(running, installedApps)
            local seen = {}

            for _, app in ipairs(apps) do
                seen[app.class] = true
            end

            for class, _ in pairs(profiles.overrides) do
                if not seen[class] then
                    table.insert(apps, {
                        class = class,
                        runtime = profiles.categories[class] or "Unknown",
                    })
                    seen[class] = true
                end
            end

            for class, category in pairs(profiles.categories) do
                if not seen[class] then
                    table.insert(apps, {
                        class = class,
                        runtime = category,
                    })
                end
            end

            hyprland.apply(apps, profiles, finish)
        end

        if scanInstalled then
            scanInstalled = false

            installed.detect(function(discovered, scanError)
                if discovered then
                    installedApps = discovered
                else
                    scanInstalled = true
                    noctalia.log(tostring(scanError))
                end

                apply()
            end)
        else
            apply()
        end
    end)
end

noctalia.state.watch("profilesChanged", function()
    dirty = true
    synchronize()
end)

local subscription = noctalia.compositor.subscribe({}, function(event)
    if event == "openwindow"
        or event == "closewindow"
        or event == "configreloaded"
        or event == "reset"
    then
        dirty = true
    end
end)

noctalia.setUpdateInterval(1000)

function update()
    ticks += 1

    if ticks % 30 == 0 then
        scanInstalled = true
        dirty = true
    end

    synchronize()
end



function onExit(signal, reason)
    stopping = true
    dirty = false

    if reason == "disable"
        or reason == "uninstall"
        or reason == "shutdown"
    then
        hyprland.deactivate()
    end
end
