property broker : "http://10.0.2.2:18082"
property pollSeconds : 5
property receiverBusy : false
property receiverFinished : false
property helperOwned : false
property transportFailed : false
property sessionDeadline : missing value
property sessionLog : ""
property errorLog : ""
property helperLog : ""
property operationStage : "starting"
property sessionStarted : false

on run
    -- Applet properties persist on normal quit. The quit handler clears this
    -- guard; a second run event during this session must not reset a timeout.
    if sessionStarted then return
    set sessionStarted to true
    set receiverBusy to false
    set receiverFinished to false
    set helperOwned to false
    set transportFailed to false
    set sessionLog to ""
    set errorLog to ""
    set helperLog to ""
    set operationStage to "starting"
    set sessionDeadline to (current date) + 1200
    my pollJob()
end run

on idle
    if receiverFinished then
        my finishSession()
        quit
        return 60
    end if
    my pollJob()
    return pollSeconds
end idle

on quit
    my finishSession()
    continue quit
end quit

on finishSession()
    set receiverFinished to true
    -- Native tests showed Finder missing a helper just launched by download.
    -- We own this session's helper, so deliver one bounded quit directly.
    -- Clear ownership first so an external quit cannot repeat cleanup.
    if helperOwned then
        set helperOwned to false
        try
            my recordHelper("requesting helper shutdown")
            with timeout of 5 seconds
                tell application "URL Access Scripting" to quit
            end timeout
            my recordHelper("helper shutdown request completed")
        on error reasonText number errorNumber
            my recordFailure("helper shutdown", reasonText, errorNumber)
        end try
    end if
    set sessionStarted to false
end finishSession

on recordHelper(statusText)
    if helperLog is not "" then
        try
            my writeText(helperLog, statusText)
        end try
    end if
end recordHelper

on pollJob()
    if receiverBusy or receiverFinished then return
    set receiverBusy to true
    try
        if (current date) > sessionDeadline then error "Deployment session exceeded 20 minutes."
        set prodReceiver to (name of (info for (path to me))) contains "Prod"
        set rootPath to ((path to desktop folder) as string) & "PublicAddress:"
        if prodReceiver then
            set broker to "http://10.0.2.2:18083"
            set devPath to rootPath & "Prod:"
            set modulesPath to devPath & "Modules:"
        else
            set devPath to rootPath & "Dev:"
            set modulesPath to devPath & "Public Address " & (ASCII character 196) & ":Modules:"
        end if
        set modulesFolder to modulesPath as alias
        set receiverFolder to my ensureFolder(devPath as alias, "Deploy Receiver")
        set sessionLog to (receiverFolder as string) & "session.txt"
        set errorLog to (receiverFolder as string) & "receiver-error.txt"
        set helperLog to (receiverFolder as string) & "helper-status.txt"
        -- Dev and Prod share one classic URL Access process.
        set ownName to name of (info for (path to me))
        tell application "Finder" to set processNames to name of every process
        repeat with receiverName in {"PA Module Receiver", "PA Prod Receiver"}
            if (receiverName as string) is not ownName and processNames contains (receiverName as string) then error "Quit the other PA receiver before deployment."
        end repeat
        set jobFile to my downloadTo("/job.txt", (receiverFolder as string) & "job.txt", false)
        if (get eof jobFile) > 64 then error "Oversized deployment job."
        set requestText to read jobFile
        if requestText is "DONE" or requestText is "NONE" then
            my writeText(sessionLog, "complete: host ended deployment session")
            set receiverFinished to true
            set receiverBusy to false
            my finishSession()
            quit
            return
        end if
        if (length of requestText) is less than 34 then error "Truncated deployment job."
        if character 33 of requestText is not "|" then error "Invalid deployment job delimiter."
        set buildID to text 1 thru 32 of requestText
        set moduleName to text 34 thru -1 of requestText
        if not my isSafe(buildID, "0123456789abcdef") then error "Invalid deployment identifier."
        if (length of moduleName) > 31 then error "Module name exceeds the classic filename limit."
        if not my isSafe(moduleName, "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 ()-") then error "Invalid module name."

        set stageRoot to my ensureFolder(receiverFolder, "Staging")
        set stageFolder to my jobFolder(stageRoot, buildID)
        set statusPath to (stageFolder as string) & "result.txt"
        set jobStatus to my readStatus(statusPath)

        if jobStatus is "" then
            try
                set backupRoot to my ensureFolder(devPath as alias, "Module Rollback")
                set backupFolder to my jobFolder(backupRoot, buildID)
                if prodReceiver then
                    my requireStopped(devPath)
                    set matches to my moduleFolders(modulesFolder, moduleName)
                    if (count of matches) is not 1 then error "Expected one installed Prod copy of " & moduleName
                    set modulesFolder to item 1 of matches
                end if
                my installModule(buildID, moduleName, stageFolder, modulesFolder, backupFolder)
                set jobStatus to "ok"
            on error reasonText number errorNumber
                my writeText((stageFolder as string) & "error.txt", (errorNumber as string) & ": " & reasonText)
                -- Never send an ACK after a transport timeout: the previous
                -- operation can still be active in URL Access Scripting.
                if transportFailed then error reasonText number errorNumber
                set jobStatus to "error"
            end try
            my writeText(statusPath, jobStatus)
        end if

        my downloadTo("/ack/" & buildID & "/" & jobStatus, (stageFolder as string) & "ack.txt", false)
        if jobStatus is "error" then error "Module installation failed; see the job's error.txt."
        my writeText(sessionLog, "installed: " & moduleName & " (" & buildID & ")")
    on error reasonText number errorNumber
        my recordFailure(operationStage, reasonText, errorNumber)
        set receiverFinished to true
    end try
    set receiverBusy to false
    if receiverFinished then
        my finishSession()
        quit
    end if
end pollJob

on recordFailure(stageName, reasonText, errorNumber)
    if errorLog is not "" then
        try
            my writeText(errorLog, ((current date) as string) & return & stageName & return & (errorNumber as string) & ": " & reasonText)
        end try
    end if
end recordFailure

on moduleFolders(parentFolder, moduleName)
    set matches to {}
    tell application "Finder"
        if exists file moduleName of folder parentFolder then set end of matches to parentFolder
        set children to every folder of folder parentFolder
    end tell
    repeat with child in children
        set matches to matches & my moduleFolders(child as alias, moduleName)
    end repeat
    return matches
end moduleFolders

on requireStopped(prodPath)
    tell application "Finder"
        repeat with appProcess in (get every application process whose creator type is "PBAD")
            set appPath to ((application file of appProcess) as alias) as string
            if appPath begins with prodPath then error "Quit the Prod BBS before replacing its modules."
        end repeat
    end tell
end requireStopped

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
    if transportFailed then error "Transport stopped after its previous failure."
    set operationStage to "download " & route
    if sessionLog is not "" then my writeText(sessionLog, operationStage)
    if not helperOwned then
        tell application "Finder" to set helperRunning to (name of every process) contains "URL Access Scripting"
        if helperRunning then error "Quit the existing URL Access Scripting process before starting this receiver."
    end if
    set helperOwned to true
    try
        with timeout of 15 seconds
            tell application "URL Access Scripting"
                if wantsUnpacking then
                    return download (my broker & route) to file destination replacing yes with unpacking
                else
                    return download (my broker & route) to file destination replacing yes without unpacking
                end if
            end tell
        end timeout
    on error reasonText number errorNumber
        set transportFailed to true
        error reasonText number errorNumber
    end try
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
