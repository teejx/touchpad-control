local installed = require("./lib/installed.luau")
local installedApps = {}
local installedScanned = false


local applications = require("./lib/applications.luau")

local apps = {}
local status = "Detecting applications..."
local loading = false
local panelOpen = false

local displayNames = {
    ["brave-browser"] = "Brave Browser",
    ["kitty"] = "Kitty",
    ["discord"] = "Discord",
    ["vesktop"] = "Vesktop",
    ["chatgpt"] = "ChatGPT",
    ["firefox"] = "Firefox",
    ["org.kde.dolphin"] = "Dolphin",
    ["thunar"] = "Thunar",
    ["code"] = "Visual Studio Code",
    ["chromium"] = "Chromium",
    ["google-chrome"] = "Google Chrome",
}

local function render()
    local rows = {}

    for _, app in ipairs(apps) do
        local iconPath = noctalia.appIconPath(app.class, 32)
        local appIcon

        if iconPath then
            appIcon = ui.image({
                path = iconPath,
                width = 32,
                height = 32,
                fit = "contain",
            })
        else
            appIcon = ui.glyph({
                name = "apps",
                size = 28,
            })
        end

        table.insert(rows, ui.row({
            key = app.class,
            gap = 12,
            padding = 10,
            radius = 8,
            fill = "surface_container",
            align = "center",
        }, {
            appIcon,
            ui.column({ gap = 4, flexGrow = 1 }, {
                ui.label({
                    text = displayNames[app.class:lower()] or app.name,
                    fontWeight = "bold",
                    fontSize = 15,
                }),
                ui.label({
                    text = (app.runtime or "Unknown") .. " | " ..
                        (app.running and
                            (tostring(app.windows) .. " window(s)")
                            or "Closed"),
                    fontSize = 12,
                }),
            }),
        }))
    end

    panel.render(ui.column({
        gap = 12,
        padding = 12,
        flexGrow = 1,
    }, {
        ui.label({
            text = "Touchpad Control",
            fontSize = 20,
            fontWeight = "bold",
            color = "primary",
        }),
        ui.label({ text = status, fontSize = 12 }),
        ui.scroll({
            flexGrow = 1,
            gap = 8,
        }, rows),
        ui.row({ gap = 8 }, {
            ui.button({
                text = "Refresh",
                enabled = not loading,
                onClick = "refreshApps",
                flexGrow = 1,
            }),
            ui.button({
                text = "Close",
                onClick = "closePanel",
                flexGrow = 1,
            }),
        }),
    }))
end

function refreshApps()
    if loading or not panelOpen then return end

    loading = true
    applications.detect(function(result, err)
        loading = false
        if not panelOpen then return end

        if err then
            status = tostring(err)
        else
            local function finish()
                apps = installed.merge(result, installedApps)
                status = tostring(#result) .. " running | " ..
                    tostring(#apps) .. " discovered"
                loading = false
                if panelOpen then render() end
            end

            if not installedScanned then
                loading = true
                installed.detect(function(discovered, scanError)
                    if discovered then
                        installedApps = discovered
                        installedScanned = true
                    end

                    finish()

                    if scanError then
                        status = tostring(scanError)
                        if panelOpen then render() end
                    end
                end)
            else
                finish()
            end
        end

        render()
    end)
end

function onOpen(context)
    panelOpen = true
    installedScanned = false
    noctalia.setUpdateInterval(2000)
    render()
    refreshApps()
end

function update()
    if panelOpen then
        refreshApps()
    end
end

function onClose()
    panelOpen = false
end

function closePanel()
    panel.close()
end

