local M = {}

local function execute(arguments, callback)
    local directory, err = noctalia.pluginDir()

    if not directory then
        callback(nil, err or "Plugin directory unavailable")
        return
    end

    local command = {
        "python3",
        directory .. "/scripts/profile_files.py",
    }

    for _, argument in ipairs(arguments) do
        table.insert(command, argument)
    end

    local accepted = noctalia.runAsync(
        command,
        function(result)
            if result.timedOut then
                callback(nil, "Filesystem operation timed out")
                return
            end

            if result.stdoutTruncated then
                callback(nil, "Filesystem response exceeded output limit")
                return
            end

            local called, response = pcall(
                noctalia.json.decode,
                result.stdout or ""
            )

            if not called or type(response) ~= "table" then
                callback(nil, "Invalid filesystem response")
                return
            end

            if response.ok ~= true then
                callback(nil, tostring(
                    response.error or "Filesystem operation failed"
                ))
                return
            end

            if result.exitCode ~= 0 then
                callback(nil, "Filesystem process failed")
                return
            end

            callback(response, nil)
        end
    )

    if not accepted then
        callback(nil, "Unable to start filesystem helper")
    end
end

function M.read(path, callback)
    local chunks = {}
    local offset = 0
    local digest = nil
    local totalSize = nil
    local finished = false
    local chunkCount = 0

    local function finish(raw, err, fingerprint)
        if finished then return end
        finished = true
        callback(raw, err, fingerprint)
    end

    local function readNext()
        if finished then return end

        chunkCount += 1

        if chunkCount > 40 then
            finish(nil, "Profile transfer exceeded chunk limit")
            return
        end

        local arguments = {
            "read",
            path,
            "--offset",
            tostring(offset),
        }

        if digest then
            table.insert(arguments, "--expected-digest")
            table.insert(arguments, digest)
        end

        execute(arguments, function(response, err)
            if finished then return end

            if not response then
                finish(nil, err)
                return
            end

            if type(response.content) ~= "string"
                or type(response.digest) ~= "string"
                or #response.digest ~= 64
                or not response.digest:match("^[0-9a-f]+$")
            then
                finish(nil, "Invalid profile chunk")
                return
            end

            if type(response.totalSize) ~= "number"
                or response.totalSize < 0
                or response.totalSize > 1048576
                or response.totalSize % 1 ~= 0
                or response.offset ~= offset
                or type(response.nextOffset) ~= "number"
                or response.nextOffset ~= offset + #response.content
                or response.nextOffset > response.totalSize
                or #response.content > 32768
                or type(response.complete) ~= "boolean"
                or response.complete ~=
                    (response.nextOffset == response.totalSize)
            then
                finish(nil, "Invalid profile chunk metadata")
                return
            end

            if digest and digest ~= response.digest then
                finish(nil, "Profile changed during transfer")
                return
            end

            if totalSize and totalSize ~= response.totalSize then
                finish(nil, "Profile size changed during transfer")
                return
            end

            digest = response.digest
            totalSize = response.totalSize

            table.insert(chunks, response.content)

            if response.complete then
                local raw = table.concat(chunks)

                if #raw ~= totalSize then
                    finish(nil, "Incomplete profile transfer")
                    return
                end

                finish(raw, nil, digest)
                return
            end

            if response.nextOffset <= offset then
                finish(nil, "Profile transfer made no progress")
                return
            end

            offset = response.nextOffset
            readNext()
        end)
    end

    readNext()
end

function M.export(source, destination, protectedDirectory,
                  overwrite, expectedDigest, callback)
    local arguments = {
        "export",
        source,
        destination,
        protectedDirectory,
    }

    if overwrite == true then
        table.insert(arguments, "--overwrite")
    end

    if type(expectedDigest) ~= "string"
        or #expectedDigest ~= 64
        or not expectedDigest:match("^[0-9a-f]+$")
    then
        callback(nil, "Validated profile fingerprint unavailable")
        return
    end

    table.insert(arguments, "--expected-digest")
    table.insert(arguments, expectedDigest)

    execute(arguments, function(response, err)
        if not response then
            callback(nil, err)
            return
        end

        if type(response.path) ~= "string" then
            callback(nil, "Invalid backup destination response")
            return
        end

        callback(response.path, nil)
    end)
end

return M
