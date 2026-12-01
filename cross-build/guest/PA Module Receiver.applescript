property broker : "http://10.0.2.2:18082"
property pollSeconds : 5

on run
    my pollJob()
end run

on idle
    my pollJob()
    return pollSeconds
end idle

on pollJob()
    try
        set devPath to ((path to desktop folder) as string) & "PublicAddress:Dev:"
        set modulesPath to devPath & "Public Address " & (ASCII character 196) & ":Modules:"
        set modulesFolder to modulesPath as alias
        set receiverFolder to my ensureFolder(devPath as alias, "Deploy Receiver")
        set jobFile to my downloadTo("/job.txt", (receiverFolder as string) & "job.txt", false)
        if (get eof jobFile) > 64 then return
        set requestText to read jobFile
        if requestText is "NONE" then return
        if (length of requestText) is less than 34 then return
        if character 33 of requestText is not "|" then return
        set buildID to text 1 thru 32 of requestText
        set moduleName to text 34 thru -1 of requestText
        if not my isSafe(buildID, "0123456789abcdef") then return
        if (length of moduleName) > 31 then return
        if not my isSafe(moduleName, "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 -") then return

        set stageRoot to my ensureFolder(receiverFolder, "Staging")
        set stageFolder to my jobFolder(stageRoot, buildID)
        set statusPath to (stageFolder as string) & "result.txt"
        set jobStatus to my readStatus(statusPath)

        if jobStatus is "" then
            try
                set backupRoot to my ensureFolder(devPath as alias, "Module Rollback")
                set backupFolder to my jobFolder(backupRoot, buildID)
                my installModule(buildID, moduleName, stageFolder, modulesFolder, backupFolder)
                set jobStatus to "ok"
            on error reasonText number errorNumber
                my writeText((stageFolder as string) & "error.txt", (errorNumber as string) & ": " & reasonText)
                set jobStatus to "error"
            end try
            my writeText(statusPath, jobStatus)
        end if

        my downloadTo("/ack/" & buildID & "/" & jobStatus, (stageFolder as string) & "ack.txt", false)
    end try
end pollJob

on installModule(buildID, moduleName, stageFolder, modulesFolder, backupFolder)
    set stagePath to stageFolder as string
    set modulesPath to modulesFolder as string
    set backupPath to backupFolder as string
    tell application "Finder"
        -- An interrupted successful replacement leaves both files in place.
        if (exists file (backupPath & moduleName)) and (exists file (modulesPath & moduleName)) then return
    end tell

    set incomingFile to my downloadTo("/artifact/" & buildID & ".bin", stagePath & "payload.bin", true)
    tell application "Finder"
        if (name of incomingFile) is not moduleName then error "The decoded filename differs from the requested module."
        if (file type of incomingFile) is not "MODU" then error "The decoded file is missing Finder type MODU."
        if (creator type of incomingFile) is not "PBAD" then error "The decoded file is missing Finder creator PBAD."

        if exists file (modulesPath & moduleName) then
            move file (modulesPath & moduleName) to folder backupPath
        end if
        try
            move incomingFile to folder modulesPath
        on error reasonText number errorNumber
            if (exists file (backupPath & moduleName)) and not (exists file (modulesPath & moduleName)) then
                move file (backupPath & moduleName) to folder modulesPath
            end if
            error reasonText number errorNumber
        end try
    end tell
end installModule

on downloadTo(route, destination, wantsUnpacking)
    with timeout of 15 seconds
        tell application "URL Access Scripting"
            if wantsUnpacking then
                return download (my broker & route) to file destination replacing yes with unpacking
            else
                return download (my broker & route) to file destination replacing yes without unpacking
            end if
        end tell
    end timeout
end downloadTo

on ensureFolder(parentFolder, folderName)
    set parentPath to parentFolder as string
    set folderPath to parentPath & folderName & ":"
    tell application "Finder"
        if not (exists folder folderPath) then make new folder at folder parentPath with properties {name:folderName}
    end tell
    return folderPath as alias
end ensureFolder

on jobFolder(parentFolder, buildID)
    -- Split the identifier to stay within the classic 31-character filename limit.
    set firstFolder to my ensureFolder(parentFolder, text 1 thru 16 of buildID)
    return my ensureFolder(firstFolder, text 17 thru 32 of buildID)
end jobFolder

on isSafe(inputText, validCharacters)
    if inputText is "" then return false
    considering case
        repeat with letterValue in characters of inputText
            if validCharacters does not contain (letterValue as string) then return false
        end repeat
    end considering
    return true
end isSafe

on readStatus(statusPath)
    try
        set statusText to read file statusPath
        if statusText is "ok" or statusText is "error" then return statusText
    end try
    return ""
end readStatus

on writeText(filePath, textValue)
    set fileID to open for access file filePath with write permission
    try
        set eof fileID to 0
        write textValue to fileID
        close access fileID
    on error reasonText number errorNumber
        try
            close access fileID
        end try
        error reasonText number errorNumber
    end try
end writeText
