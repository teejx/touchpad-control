
local applications = require("./lib/applications.luau")
local installed = require("./lib/installed.luau")
local profiles = require("./lib/profiles.luau")

local storage = require("./lib/storage.luau")
local backup = require("./lib/backup.luau")
local profilesLoaded = false
local storageReady = false

local applyStatus = "Ready"


local apps = {}
local installedApps = {}
local installedScanned = false
local panelOpen = false
local loading = false
local status = "Detecting applications..."
local query = ""
local filter = "All"
local confirmReset = false

local displayNames = {
    ["brave-browser"] = "Brave Browser",
    ["kitty"] = "Kitty",
    ["code"] = "Visual Studio Code",
    ["chatgpt"] = "ChatGPT",
    ["discord"] = "Discord",
    ["vesktop"] = "Vesktop",
}

local render
local managementOpen = false

local function applyProfiles()
    if not storageReady then
        applyStatus = "Profile storage unavailable"
        render()
        return
    end

    local saved, saveError = storage.save(profiles)

    if not saved then
        applyStatus = "Save failed: " .. tostring(saveError)
        render()
        return
    end

    applyStatus = "Applying..."
    noctalia.state.set("profilesChanged", noctalia.json.encode({
        defaults = profiles.defaults,
        overrides = profiles.overrides,
        categories = profiles.categories,
    }))
end

noctalia.state.watch("serviceStatus", function(value)
    applyStatus = tostring(value)
    if panelOpen and render then render() end
end)

local function slider(value, callback)
    return ui.slider({
        min = 0.05,
        max = 2.0,
        step = 0.05,
        value = value,
        controlSize = "sm",
        onChange = callback,
    })
end

local function defaultControl(category, label)
    return ui.column({
        key = "default-" .. category,
        gap = 2,
    }, {
        ui.row({ align = "center" }, {
            ui.label({
                text = label,
                flexGrow = 1,
                fontWeight = "medium",
            }),
            ui.label({
                text = string.format("%.2f", profiles.defaults[category]),
                color = "primary",
            }),
        }),
        slider(profiles.defaults[category], function(value)
            profiles.setDefault(category, value)
            applyProfiles()
            render()
        end),
    })
end

local function applicationRow(app)
    local class = app.class
    local category = profiles.category(app)
    local custom = profiles.overrides[class] ~= nil
    local iconPath = noctalia.appIconPath(class, 32)

    local icon = iconPath and ui.image({
        path = iconPath,
        width = 32,
        height = 32,
        fit = "contain",
    }) or ui.glyph({
        name = "apps",
        size = 28,
    })

    local categories = {
        "Automatic", "Chromium", "Electron", "Other"
    }

    local selectedIndex = 0

    for i, name in ipairs(categories) do
        if profiles.categories[class] == name then
            selectedIndex = i - 1
        end
    end

    return ui.column({
        key = class,
        gap = 6,
        padding = 10,
        radius = 8,
        fill = "surface_container",
    }, {
        ui.row({ gap = 10, align = "center" }, {
            icon,
            ui.column({ flexGrow = 1, gap = 2 }, {
                ui.label({
                    text = displayNames[class:lower()] or app.name,
                    fontWeight = "bold",
                    fontSize = 15,
                }),
                ui.label({
                    text = category .. " | " ..
                        (app.running and
                            (tostring(app.windows) .. " window(s)")
                            or "Closed"),
                    fontSize = 12,
                }),
            }),
            ui.label({
                text = string.format("%.2f", profiles.effective(app)),
                color = "primary",
                fontWeight = "bold",
            }),
            ui.button({
                glyph = "refresh",
                variant = "ghost",
                controlSize = "sm",
                tooltip = "Restore inherited sensitivity",
                enabled = custom,
                onClick = function()
                    profiles.resetApp(class)
                    applyProfiles()
                    render()
                end,
            }),
        }),

        slider(profiles.effective(app), function(value)
            profiles.setOverride(class, value)
            applyProfiles()
            render()
        end),

        ui.row({ gap = 8, align = "center" }, {
            ui.label({
                text = custom and "Custom sensitivity"
                    or "Inherited sensitivity",
                fontSize = 11,
                flexGrow = 1,
            }),
            ui.select({
                options = categories,
                selectedIndex = selectedIndex,
                controlSize = "sm",
                width = 132,
                onChange = function(value)
                    local index = tonumber(value)
                    if index == nil then return end

                    local name = categories[index + 1]

                    if name == "Automatic" then
                        profiles.categories[class] = nil
                    elseif name then
                        profiles.categories[class] = name
                    end

                    applyProfiles()
                    render()
                end,
            }),
        }),
    })
end


local backupStatus = "Ready"
local pickerBusy = false
local reopenManagement = false

local function createManualBackup()
    if pickerBusy then return end

    pickerBusy = true
    backupStatus = "Opening file picker..."
    render()

    local started = noctalia.runAsync({
        "sh",
        "-c",
        "dir=$(xdg-user-dir DOCUMENTS 2>/dev/null); [ -d \"$dir\" ] || dir=\"$HOME\"; exec zenity --file-selection --save --title=\"Save Touchpad Backup\" --filename=\"$dir/touchpad-backup-$(date +%Y-%m-%d-%H%M%S).json\" --file-filter=\"JSON files | *.json\""
    }, function(result)
        pickerBusy = false

        if result.exitCode == 0 then
            local path = (result.stdout or ""):gsub("[\r\n]+$", "")

            if path == "" then
                backupStatus = "No destination selected"
            else
                if path:sub(-5):lower() ~= ".json" then
                    path = path .. ".json"
                end

                local called, ok, err = pcall(backup.export, path)

                if called and ok then
                    backupStatus = "Backup saved successfully"
                else
                    backupStatus = "Backup failed: "
                        .. tostring(called and err or ok)
                end
            end
        elseif result.exitCode == 1 then
            backupStatus = "Backup cancelled"
        else
            backupStatus = "File picker failed: "
                .. tostring(result.stderr or result.exitCode)
        end

        if panelOpen then
            managementOpen = true
            render()
        else
            reopenManagement = true
            noctalia.togglePanel("teejx/touchpad-control:panel")
        end
    end)

    if not started then
        pickerBusy = false
        backupStatus = "Unable to launch file picker"
        render()
        return
    end

    panel.close()
end

render = function()
    if managementOpen then
        panel.render(ui.column({
            gap = 10,
            padding = 12,
            flexGrow = 1,
        }, {
            ui.label({
                text = "Profile Management",
                fontSize = 22,
                fontWeight = "bold",
                color = "primary",
            }),
            ui.label({
                text = "Manage your sensitivity backups.",
                fontSize = 12,
            }),
            ui.column({
                gap = 8,
                padding = 12,
                radius = 10,
                fill = "surface_container",
            }, {
                ui.label({
                    text = "Manual backups",
                    fontWeight = "bold",
                }),
                ui.label({
                    text = "Save and restore multiple profile backups.",
                    fontSize = 12,
                }),
                ui.button({
                    text = pickerBusy
                        and "File picker open..."
                        or "Create backup",
                    variant = "primary",
                    onClick = createManualBackup,
                }),
                ui.label({
                    text = backupStatus,
                    fontSize = 12,
                    color = "primary",
                }),
            }),
            ui.button({
                text = "Back",
                variant = "outline",
                onClick = function()
                    managementOpen = false
                    render()
                end,
            }),
            ui.button({
                text = "Close",
                onClick = "closePanel",
            }),
        }))
        return
    end

    local rows = {}
    local filters = {}

    for _, name in ipairs({
        "All", "Chromium", "Electron", "Other"
    }) do
        local filterName = name

        table.insert(filters, ui.button({
            key = name,
            text = name,
            variant = filter == name and "primary" or "outline",
            controlSize = "sm",
            flexGrow = 1,
            onClick = function()
                filter = filterName
                render()
            end,
        }))
    end

    for _, app in ipairs(apps) do
        local category = profiles.category(app)
        local name = displayNames[app.class:lower()] or app.name
        local searchable = (name .. " " .. app.class):lower()

        local matchesFilter =
            filter == "All"
            or filter == category
            or (filter == "Other"
                and category ~= "Chromium"
                and category ~= "Electron")

        if matchesFilter
            and searchable:find(query:lower(), 1, true)
        then
            table.insert(rows, applicationRow(app))
        end
    end

    if #rows == 0 then
        table.insert(rows, ui.label({
            text = "No matching applications",
            textAlign = "center",
        }))
    end

    panel.render(ui.column({
        gap = 10,
        padding = 12,
        flexGrow = 1,
    }, {
        ui.label({
            text = "Touchpad Control",
            fontSize = 22,
            fontWeight = "bold",
            color = "primary",
        }),

        ui.label({
            text = status .. " | " .. applyStatus,
            fontSize = 12,
        }),

        ui.column({
            gap = 8,
            padding = 12,
            radius = 10,
            fill = "surface_container",
        }, {
            defaultControl("Global", "Global default"),
            defaultControl("Chromium", "Chromium default"),
            defaultControl("Electron", "Electron default"),
        }),

        ui.button({
            text = "Manage profiles",
            variant = "outline",
            onClick = function()
                managementOpen = true
                render()
            end,
        }),

        ui.input({
            key = "application-search",
            value = query,
            placeholder = "Search applications...",
            controlSize = "sm",
            onChange = function(value)
                query = tostring(value)
                render()
            end,
        }),

        ui.row({ gap = 6 }, filters),

        ui.scroll({
            flexGrow = 1,
            gap = 8,
        }, rows),

        ui.separator({}),

        ui.row({ gap = 8 }, {
            ui.button({
                text = confirmReset and "Confirm reset" or "Reset all",
                variant = confirmReset and "destructive" or "outline",
                flexGrow = 1,
                onClick = function()
                    if confirmReset then
                        profiles.resetAll()
                        applyProfiles()
                        confirmReset = false
                    else
                        confirmReset = true
                    end
                    render()
                end,
            }),
            ui.button({
                text = confirmReset and "Cancel" or "Refresh",
                flexGrow = 1,
                onClick = function()
                    if confirmReset then
                        confirmReset = false
                        render()
                    else
                        installedScanned = false
                        refreshApps()
                    end
                end,
            }),
            ui.button({
                text = "Close",
                flexGrow = 1,
                onClick = "closePanel",
            }),
        }),
    }))
end

function refreshApps()
    if loading or not panelOpen then return end

    loading = true

    applications.detect(function(result, err)
        if not panelOpen then
            loading = false
            return
        end

        if err then
            loading = false
            status = tostring(err)
            render()
            return
        end

        local function finish()
            apps = installed.merge(result, installedApps)
            status = tostring(#result) .. " running | " ..
                tostring(#apps) .. " discovered"
            loading = false

            if panelOpen then
                render()


            end
        end

        if not installedScanned then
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
    end)
end

function onOpen(context)
    managementOpen = reopenManagement
    reopenManagement = false
    panelOpen = true


    if not profilesLoaded then
        local loaded, loadError = storage.load(profiles)
        storageReady = loaded
        profilesLoaded = true

        if not loaded then
            applyStatus = "Load failed: " .. tostring(loadError)
        end
    end
    installedScanned = false
    confirmReset = false
    applyStatus = noctalia.state.get("serviceStatus") or "Waiting for service"
    noctalia.setUpdateInterval(2000)
    render()
    refreshApps()
end

function update()
    if panelOpen then refreshApps() end
end

function onClose()
    panelOpen = false
end

function closePanel()
    panel.close()
end

