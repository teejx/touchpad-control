
local M = {}
local cache = {}

local chromiumNames = {
    ["brave"] = true,
    ["brave-browser"] = true,
    ["chromium"] = true,
    ["chrome"] = true,
    ["google-chrome"] = true,
    ["vivaldi"] = true,
    ["msedge"] = true,
    ["opera"] = true,
}

function M.detect(pid, class, callback)
    local key = tostring(pid) .. ":" .. class

    if cache[key] then
        callback(cache[key])
        return
    end

    local function finish(runtime)
        cache[key] = runtime
        callback(runtime)
    end

    local accepted = noctalia.runAsync(
        {"readlink", "/proc/" .. tostring(pid) .. "/exe"},
        function(result)
            if result.exitCode ~= 0 then
                finish("Unknown")
                return
            end

            local exe = result.stdout:gsub("%s+$", "")
            local dir = exe:match("^(.*)/[^/]+$")
            local binary = exe:match("([^/]+)$") or ""

            if not dir then
                finish("Unknown")
                return
            end

            if binary:lower():match("^electron%d*$")
                or dir:lower():match("/electron%d*/")
                or dir:lower():match("/electron%d*$")
                or noctalia.fileExists(dir .. "/resources/app.asar")
                or noctalia.fileExists(dir .. "/resources/app/package.json")
                or noctalia.fileExists(dir .. "/resources/electron.asar")
            then
                finish("Electron")
                return
            end

            if chromiumNames[binary:lower()]
                or chromiumNames[class:lower()]
            then
                finish("Chromium")
                return
            end

            if noctalia.fileExists(dir .. "/resources.pak")
                and noctalia.fileExists(dir .. "/icudtl.dat")
            then
                finish("Unknown Chromium-based")
                return
            end

            finish("Other")
        end
    )

    if not accepted then
        finish("Unknown")
    end
end

return M

