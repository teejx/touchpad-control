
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
    if not storageReady then return end

    local nextStatus = tostring(value)
    if applyStatus == nextStatus then return end

    applyStatus = nextStatus

    if panelOpen and render and not managementOpen then
        render()
    end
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
            local number = tonumber(value)
            if not number then return end

            if math.abs(number - profiles.defaults[category]) < 0.0001 then
                return
            end

            profiles.setDefault(category, number)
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
            local number = tonumber(value)
            if not number then return end

            if math.abs(number - profiles.effective(app)) < 0.0001 then
                return
            end

            profiles.setOverride(class, number)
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
local browserOperation = nil
local panelSession = 0
local restoreCandidate = nil






local recoveryConfirm = false
local browserOpen = false
local browserMode = "save"
local browserConfirm = false
local overwriteTarget = nil
local restoreNativeBackup
local browserDirectory = ""
local browserPath = ""
local browserPathRevision = 0
local browserFilename = ""
local browserStatus = ""
local browserEntries = {}
local newFolderOpen = false
local newFolderName = ""


local function beginBrowserOperation(message)
    if browserOperation or not panelOpen then
        return nil
    end

    local operation = {
        session = panelSession,
        message = message,
    }

    browserOperation = operation
    render()

    return operation
end

local function finishBrowserOperation(operation)
    if browserOperation ~= operation then
        return false
    end

    browserOperation = nil

    if not panelOpen then
        return false
    end

    if operation.session ~= panelSession then
        render()
        return false
    end

    return true
end

local function joinPath(directory, name)
    return directory:gsub("/+$", "") .. "/" .. name
end

local function browseDirectory(path)
    path = noctalia.expandPath(path)

    if path:sub(1, 1) ~= "/" then
        browserStatus = "Enter an absolute directory path"
        render()
        return
    end

    local entries, err = noctalia.listDir(path)

    if not entries then
        browserStatus = "Cannot open directory: " .. tostring(err)
        render()
        return
    end

    browserDirectory = path:gsub("/+$", "")

    if browserDirectory == "" then
        browserDirectory = "/"
    end

    restoreCandidate = nil
    browserConfirm = false
    overwriteTarget = nil
    browserPath = browserDirectory
    browserPathRevision += 1
    newFolderOpen = false
    newFolderName = ""
    browserEntries = {}

    for _, name in ipairs(entries) do
        if name:sub(1, 1) ~= "." then
            local info = noctalia.fileInfo(
                joinPath(browserDirectory, name)
            )

            if info and (
                info.isDir or name:lower():sub(-5) == ".json"
            ) then
                table.insert(browserEntries, {
                    name = name,
                    isDir = info.isDir,
                })
            end
        end
    end

    table.sort(browserEntries, function(a, b)
        if a.isDir ~= b.isDir then
            return a.isDir
        end

        return a.name:lower() < b.name:lower()
    end)

    browserStatus = tostring(#browserEntries) .. " items"
    render()
end

local function createManualBackup()
    browserMode = "save"
    restoreCandidate = nil
    browserConfirm = false
    overwriteTarget = nil
    browserOpen = true
    browserFilename = "touchpad-backup-"
        .. tostring(os.time()) .. ".json"

    local documents = noctalia.expandPath("~/Documents")
    local info = noctalia.fileInfo(documents)

    if info and info.isDir then
        browseDirectory(documents)
    else
        browseDirectory("~/")
    end
end

local function saveNativeBackup()
    if browserOperation then return end

    local name = browserFilename

    if name == ""
        or name == "."
        or name == ".."
        or name:find("/")
        or name:find("%c")
    then
        browserStatus = "Invalid filename"
        render()
        return
    end

    if name:lower():sub(-5) ~= ".json" then
        name = name .. ".json"
    end

    local path = joinPath(browserDirectory, name)

    local exists = noctalia.fileExists(path)
    local info = noctalia.fileInfo(path)

    if info and info.isDir then
        browserStatus = "Destination is a directory"
        overwriteTarget = nil
        render()
        return
    end

    if exists and overwriteTarget ~= path then
        overwriteTarget = path
        browserStatus = "Backup already exists. Confirm overwrite: "
            .. name
        render()
        return
    end

    local overwrite = exists and overwriteTarget == path
    overwriteTarget = nil

    local operation =
        beginBrowserOperation("Saving backup...")

    if not operation then return end

    local function completed(destination, err)
        local current = finishBrowserOperation(operation)

        if not destination then
            if current then
                browserStatus = "Save failed: " .. tostring(err)
                render()
            end
            return
        end

        backupStatus = (overwrite
            and "Backup overwritten: "
            or "Backup saved: ") .. destination

        if current then
            browserOpen = false
            render()
        end
    end

    local called, err = pcall(
        backup.exportAsync,
        path,
        overwrite,
        completed
    )

    if not called and browserOperation == operation then
        completed(nil, err)
    end
end

local function createNativeFolder()
    local name = newFolderName

    if name == ""
        or name == "."
        or name == ".."
        or name:find("/")
        or name:find("%c")
    then
        browserStatus = "Invalid folder name"
        render()
        return
    end

    local path = joinPath(browserDirectory, name)

    if noctalia.fileExists(path) or noctalia.fileInfo(path) then
        browserStatus = "Destination already exists"
        render()
        return
    end

    local called, ok, err =
        pcall(noctalia.mkdirAll, path)

    if not called or not ok then
        browserStatus = "Cannot create folder: "
            .. tostring(called and err or ok)
        render()
        return
    end

    newFolderOpen = false
    newFolderName = ""
    overwriteTarget = nil
    restoreCandidate = nil
    browserConfirm = false
    browseDirectory(path)
end

local function renderNativeBrowser()
    local rows = {}

    for _, entry in ipairs(browserEntries) do
        local item = entry

        table.insert(rows, ui.button({
            key = "browser-" .. item.name,
            text = (item.isDir and "[DIR] "
                or (browserFilename == item.name
                    and "[SELECTED] " or "[JSON] "))
                .. item.name,
            variant = not item.isDir
                and browserFilename == item.name
                and "primary" or "outline",
            controlSize = "sm",
            onClick = function()
                if item.isDir then
                    browseDirectory(joinPath(
                        browserDirectory, item.name
                    ))
                else
                    browserFilename = item.name
                    restoreCandidate = nil
                    browserConfirm = false
                    overwriteTarget = nil
                    browserStatus = "Selected: " .. item.name
                    render()
                end
            end,
        }))
    end

    if #rows == 0 then
        table.insert(rows, ui.label({
            text = "No folders or JSON files",
            textAlign = "center",
        }))
    end

    local shortcuts = {}

    for _, name in ipairs({
        "Home", "Documents", "Downloads", "Desktop"
    }) do
        local location = name

        table.insert(shortcuts, ui.button({
            text = location,
            variant = "outline",
            controlSize = "sm",
            flexGrow = 1,
            onClick = function()
                browseDirectory(location == "Home"
                    and "~/" or "~/" .. location)
            end,
        }))
    end

    local children = {
        ui.label({
            text = browserMode == "save"
                and "Save Touchpad Backup"
                or "Restore Touchpad Backup",
            fontSize = 22,
            fontWeight = "bold",
            color = "primary",
        }),

        ui.row({ gap = 6 }, {
            ui.button({
                text = "Up",
                variant = "outline",
                onClick = function()
                    local parent =
                        browserDirectory:match("^(.*)/[^/]+$")

                    browseDirectory(
                        parent and parent ~= ""
                        and parent or "/"
                    )
                end,
            }),
            ui.input({
                key = "browser-directory-"
                    .. tostring(browserPathRevision),
                value = browserPath,
                flexGrow = 1,
                onChange = function(value)
                    browserPath = tostring(value)
                    overwriteTarget = nil
                    restoreCandidate = nil
                    browserConfirm = false
                end,
            }),
            ui.button({
                text = "Go",
                onClick = function()
                    browseDirectory(browserPath)
                end,
            }),
        }),

        ui.row({ gap = 4 }, shortcuts),

        ui.button({
            text = newFolderOpen
                and "Hide new folder"
                or "New folder",
            variant = "outline",
            controlSize = "sm",
            onClick = function()
                newFolderOpen = not newFolderOpen
                newFolderName = ""
                overwriteTarget = nil
                restoreCandidate = nil
                browserConfirm = false
                render()
            end,
        }),




        ui.label({
            text = browserStatus,
            fontSize = 12,
            color = "primary",
        }),

        ui.scroll({
            flexGrow = 1,
            gap = 4,
        }, rows),

        ui.separator({}),

        ui.label({
            text = browserMode == "save"
                and "Backup filename"
                or "Selected backup",
            fontWeight = "bold",
        }),

        ui.input({
            key = "browser-filename-" .. browserFilename,
            value = browserFilename,
            onChange = function(value)
                browserFilename = tostring(value)
                restoreCandidate = nil
                browserConfirm = false
                overwriteTarget = nil
            end,
        }),

        ui.row({ gap = 8 }, {
            ui.button({
                text = "Cancel",
                variant = "outline",
                flexGrow = 1,
                onClick = function()
                    overwriteTarget = nil
                    restoreCandidate = nil
                    browserConfirm = false
                    browserOpen = false
                    render()
                end,
            }),
            ui.button({
                text = browserMode == "save"
                    and (overwriteTarget
                        and "Confirm overwrite"
                        or "Save backup")
                    or (browserConfirm
                        and "Confirm restore"
                        or "Restore backup"),
                variant = (browserConfirm or overwriteTarget)
                    and "destructive" or "primary",
                flexGrow = 1,
                onClick = function()
                    if browserMode == "save" then
                        saveNativeBackup()
                    else
                        restoreNativeBackup()
                    end
                end,
            }),
        }),
    }

    if newFolderOpen then
        table.insert(children, 5,
        ui.column({
            gap = 8,
            padding = 10,
            radius = 8,
            fill = "surface_container",
        }, {
            ui.label({
                text = "Create new folder",
                fontWeight = "bold",
            }),
            ui.input({
                key = "new-folder-name",
                value = newFolderName,
                placeholder = "Folder name",
                onChange = function(value)
                    newFolderName = tostring(value)
                end,
            }),
            ui.row({ gap = 6 }, {
                ui.button({
                    text = "Cancel",
                    variant = "outline",
                    flexGrow = 1,
                    onClick = function()
                        newFolderOpen = false
                        newFolderName = ""
                        render()
                    end,
                }),
                ui.button({
                    text = "Create folder",
                    variant = "primary",
                    flexGrow = 1,
                    onClick = createNativeFolder,
                }),
            }),
        }))
    end

    panel.render(ui.column({
        gap = 10,
        padding = 12,
        flexGrow = 1,
    }, children))
end


local function finishRestore(message)
    backupStatus = message
    browserOpen = false
    recoveryConfirm = false

    if panelOpen then
        managementOpen = true
        render()
    end
end

local function applyRestoredProfiles(data)
    if not storageReady then
        finishRestore("Profile storage unavailable")
        return
    end

    local backedUp, backupError = backup.backup()

    if not backedUp then
        finishRestore("Recovery backup failed: "
            .. tostring(backupError))
        return
    end

    local saved, saveError = storage.save(data)

    if not saved then
        finishRestore("Restore failed: "
            .. tostring(saveError))
        return
    end

    profiles.defaults = data.defaults
    profiles.overrides = data.overrides
    profiles.categories = data.categories

    applyStatus = "Applying restored profiles..."

    noctalia.state.set(
        "profilesChanged",
        noctalia.json.encode({
            defaults = profiles.defaults,
            overrides = profiles.overrides,
            categories = profiles.categories,
        })
    )

    finishRestore("Profiles restored and saved")
end




local function restoreManualBackup()
    browserMode = "restore"
    restoreCandidate = nil
    browserConfirm = false
    overwriteTarget = nil
    browserFilename = ""
    browserOpen = true

    local documents = noctalia.expandPath("~/Documents")
    local info = noctalia.fileInfo(documents)

    if info and info.isDir then
        browseDirectory(documents)
    else
        browseDirectory("~/")
    end
end

restoreNativeBackup = function()
    if browserOperation then return end

    local name = browserFilename

    if name == ""
        or name:find("/")
        or name:find("%c")
        or name:lower():sub(-5) ~= ".json"
    then
        browserStatus = "Select a valid JSON backup"
        restoreCandidate = nil
        browserConfirm = false
        render()
        return
    end

    local path = joinPath(browserDirectory, name)

    if browserConfirm
        and restoreCandidate
        and restoreCandidate.path == path
    then
        local data = restoreCandidate.data

        restoreCandidate = nil
        browserConfirm = false
        browserOpen = false

        local ok, applyError =
            pcall(applyRestoredProfiles, data)

        if not ok then
            finishRestore("Restore error: "
                .. tostring(applyError))
        end

        return
    end

    restoreCandidate = nil
    browserConfirm = false

    local operation =
        beginBrowserOperation("Validating backup...")

    if not operation then return end

    local function completed(data, err)
        if not finishBrowserOperation(operation) then
            return
        end

        if not data then
            browserStatus = "Invalid backup: " .. tostring(err)
            render()
            return
        end

        restoreCandidate = {
            path = path,
            data = data,
        }

        browserConfirm = true
        browserStatus =
            "Backup validated. Confirm to restore: " .. path

        render()
    end

    local called, err = pcall(
        backup.importAsync,
        path,
        completed
    )

    if not called and browserOperation == operation then
        completed(nil, err)
    end
end


local function recoverLastSettings()
    if not recoveryConfirm then
        recoveryConfirm = true
        backupStatus = "Confirm recovery to replace current profiles"
        render()
        return
    end

    recoveryConfirm = false

    local called, data, err =
        pcall(backup.readBackup)

    if not called or not data then
        backupStatus = "Recovery failed: "
            .. tostring(called and err or data)
        render()
        return
    end

    local ok, applyError =
        pcall(applyRestoredProfiles, data)

    if not ok then
        finishRestore("Recovery error: "
            .. tostring(applyError))
    end
end

render = function()
    if browserOperation then
        panel.render(ui.column({
            gap = 12,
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
                text = browserOperation.message,
                fontSize = 14,
            }),
            ui.label({
                text = "Please wait for the current operation to complete.",
                fontSize = 12,
            }),
        }))

        return
    end

    if browserOpen then
        renderNativeBrowser()
        return
    end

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
                    text = "Create backup",
                    variant = "primary",
                    onClick = createManualBackup,
                }),
                ui.button({
                    text = "Restore backup",
                    variant = "outline",
                    onClick = restoreManualBackup,
                }),
                ui.label({
                    text = backupStatus,
                    fontSize = 12,
                    color = "primary",
                }),
            }),
            ui.column({
                gap = 8,
                padding = 12,
                radius = 10,
                fill = "surface_container",
            }, {
                ui.label({
                    text = "Automatic recovery",
                    fontWeight = "bold",
                }),
                ui.label({
                    text = backup.hasBackup()
                        and "Recovery snapshot available"
                        or "No recovery snapshot available",
                    fontSize = 12,
                }),
                ui.label({
                    text = "A snapshot is saved before reset or restore.",
                    fontSize = 12,
                }),
                ui.button({
                    text = recoveryConfirm
                        and "Confirm recovery"
                        or "Recover last settings",
                    variant = recoveryConfirm
                        and "destructive" or "outline",
                    onClick = function()
                        if backup.hasBackup() then
                            recoverLastSettings()
                        else
                            backupStatus = "No recovery snapshot available"
                            render()
                        end
                    end,
                }),
            }),
            ui.button({
                text = "Back",
                variant = "outline",
                onClick = function()
                    recoveryConfirm = false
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
                        local called, ok, err =
                            pcall(backup.backup)

                        if not called or not ok then
                            applyStatus = "Reset blocked: "
                                .. tostring(called and err or ok)
                            confirmReset = false
                            render()
                            return
                        end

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

local function applicationSignature(list)
    local entries = {}

    for _, app in ipairs(list) do
        table.insert(entries, noctalia.json.encode({
            tostring(app.class or ""),
            tostring(app.name or ""),
            tostring(app.runtime or ""),
            tostring(app.icon or ""),
            tostring(app.desktopFile or ""),
            app.running == true,
            tonumber(app.windows) or 0,
        }))
    end

    table.sort(entries)

    return noctalia.json.encode(entries)
end

function refreshApps()
    if loading or not panelOpen or managementOpen then return end

    loading = true

    applications.detect(function(result, err)
        if not panelOpen then
            loading = false
            return
        end

        if err then
            loading = false
            local nextStatus = tostring(err)

            if status ~= nextStatus then
                status = nextStatus
                if not managementOpen then render() end
            end

            return
        end

        local function finish(scanError)
            local nextApps = installed.merge(result, installedApps)
            local nextStatus = scanError and tostring(scanError)
                or (tostring(#result) .. " running | " ..
                    tostring(#nextApps) .. " discovered")

            local changed =
                applicationSignature(apps) ~= applicationSignature(nextApps)
                or status ~= nextStatus

            apps = nextApps
            status = nextStatus
            loading = false

            if changed and panelOpen and not managementOpen then
                render()
            end
        end

        if not installedScanned then
            installed.detect(function(discovered, scanError)
                if discovered then
                    installedApps = discovered
                    installedScanned = true
                end

                finish(scanError)
            end)
        else
            finish()
        end
    end)
end


function onOpen(context)
    panelSession += 1
    restoreCandidate = nil
    browserConfirm = false
    overwriteTarget = nil
    recoveryConfirm = false
    browserOpen = false
    newFolderOpen = false
    newFolderName = ""
    managementOpen = false
    panelOpen = true


    local loaded, loadError = storage.load(profiles)
    storageReady = loaded
    profilesLoaded = loaded

    if not loaded then
        applyStatus = "Load failed: " .. tostring(loadError)
    else
        applyStatus = noctalia.state.get("serviceStatus")
            or "Profiles loaded"
    end
    installedScanned = false
    confirmReset = false
    noctalia.setUpdateInterval(2000)
    render()
    refreshApps()
end

function update()
    if panelOpen and not managementOpen then
        refreshApps()
    end
end

function onClose()
    panelSession += 1
    restoreCandidate = nil
    browserConfirm = false
    overwriteTarget = nil
    panelOpen = false
end

function closePanel()
    panel.close()
end

