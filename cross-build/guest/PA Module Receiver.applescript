property broker : "http://10.0.2.2:18082"
property configuredBroker : ""
property receiverReady : false
property inventoryEntries : missing value
property pollSeconds : 1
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
    set receiverReady to false
    set inventoryEntries to missing value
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
            set targetName to "prod"
            set broker to "http://10.0.2.2:18083"
            set devPath to rootPath & "Prod:"
            set modulesPath to devPath & "Modules:"
        else
            set targetName to "local-dev"
            set broker to "http://10.0.2.2:18082"
            set devPath to rootPath & "Dev:"
            set modulesPath to devPath & "Modules:"
        end if
        if configuredBroker is not "" then set broker to configuredBroker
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
        my requireStopped(devPath)
        if not receiverReady then
            set readyFile to my downloadTo("/ready/v2/" & targetName & "/stopped", (receiverFolder as string) & "ready.txt", false)
            if (read readyFile) is not "READY|2" then error "Host does not support receiver protocol 2 or the selected target."
            set receiverReady to true
        end if
        set jobFile to my downloadTo("/job.txt", (receiverFolder as string) & "job.txt", false)
        if (get eof jobFile) > 1024 then error "Oversized deployment job."
        set requestText to read jobFile
        if requestText is "DONE" or requestText is "NONE" then
            my writeText(sessionLog, "complete: host ended deployment session")
            set receiverFinished to true
            set receiverBusy to false
            my finishSession()
            quit
            return
        end if
        set fields to my splitText(requestText, "|")
        if (count of fields) is not 4 then error "Invalid protocol-2 deployment job."
        set jobKind to item 1 of fields
        if jobKind is not "CHECK" and jobKind is not "INSTALL" then error "Unknown deployment operation."
        set buildID to item 2 of fields
        set moduleName to item 3 of fields
        set relativePath to item 4 of fields
        if (length of buildID) is not 32 then error "Invalid deployment identifier length."
        if not my isSafe(buildID, "0123456789abcdef") then error "Invalid deployment identifier."
        if (length of moduleName) > 31 then error "Module name exceeds the classic filename limit."
        if not my isSafe(moduleName, "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 ()-") then error "Invalid module name."

        if jobKind is "CHECK" then
            -- Snapshot the tree once, at the first CHECK of this session.
            -- INSTALL deliberately does a fresh walk before changing anything.
            set matches to my inventoryModuleFolders(modulesFolder, moduleName)
            set inventoryStatus to "missing"
            if (count of matches) is 1 then set inventoryStatus to "present"
            if (count of matches) > 1 then set inventoryStatus to "ambiguous"
            my downloadTo("/inventory/" & buildID & "/" & inventoryStatus, (receiverFolder as string) & "inventory-ack.txt", false)
            set receiverBusy to false
            return
        end if
        set matches to my moduleFolders(modulesFolder, moduleName)
        if (count of matches) > 1 then error "Multiple installed copies of " & moduleName
        if (count of matches) is 1 then
            set modulesFolder to item 1 of matches
        else
            set modulesFolder to my missingModuleFolder(modulesFolder, relativePath, moduleName)
        end if

        set stageRoot to my ensureFolder(receiverFolder, "Staging")
        set stageFolder to my jobFolder(stageRoot, buildID)
        set statusPath to (stageFolder as string) & "result.txt"
        set jobStatus to my readStatus(statusPath)
        -- Reconcile a removed file even if this job previously completed.
        tell application "Finder"
            if not (exists file ((modulesFolder as string) & moduleName)) then set jobStatus to ""
        end tell

        if jobStatus is "" then
            try
                set backupRoot to my ensureFolder(devPath as alias, "Module Rollback")
                set backupFolder to my jobFolder(backupRoot, buildID)
                my requireStopped(devPath)
                my installModule(buildID, moduleName, stageFolder, modulesFolder, backupFolder, devPath)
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

on inventoryModuleFolders(modulesFolder, moduleName)
    if inventoryEntries is missing value then set inventoryEntries to my collectInventory(modulesFolder)
    set matches to {}
    repeat with inventoryEntry in inventoryEntries
        if (item 1 of inventoryEntry) is moduleName then set end of matches to item 2 of inventoryEntry
    end repeat
    return matches
end inventoryModuleFolders

on collectInventory(parentFolder)
    set entries to {}
    tell application "Finder"
        set fileNames to name of every file of folder parentFolder
        set children to every folder of folder parentFolder
    end tell
    repeat with fileName in fileNames
        set end of entries to {fileName as string, parentFolder}
    end repeat
    repeat with child in children
        set entries to entries & my collectInventory(child as alias)
    end repeat
    return entries
end collectInventory

on requireStopped(targetPath)
    tell application "Finder"
        repeat with appProcess in (get every application process whose creator type is "PBAD")
            set appPath to ((application file of appProcess) as alias) as string
            if appPath begins with targetPath then error "Quit the target BBS before inspecting or replacing its modules."
        end repeat
    end tell
end requireStopped

on splitText(inputText, delimiter)
    set previousDelimiters to AppleScript's text item delimiters
    set AppleScript's text item delimiters to delimiter
    set parts to text items of inputText
    set AppleScript's text item delimiters to previousDelimiters
    return parts
end splitText

on missingModuleFolder(modulesFolder, relativePath, moduleName)
    -- A missing module has no installed path to follow. Require the archive's
    -- explicit route and validate every component before creating directories.
    if relativePath is "" then error "Missing module has no catalog installation path: " & moduleName
    set components to my splitText(relativePath, ":")
    if (last item of components) is not moduleName then error "Installation path does not match module name."
    repeat with component in components
        if (length of (component as string)) > 31 then error "Installation path component too long."
        if not my isSafe(component as string, "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 ()-") then error "Unsafe installation path."
    end repeat
    set destinationFolder to modulesFolder
    repeat with i from 1 to ((count of components) - 1)
        set destinationFolder to my ensureFolder(destinationFolder, item i of components)
    end repeat
    return destinationFolder
end missingModuleFolder

on installModule(buildID, moduleName, stageFolder, modulesFolder, backupFolder, targetPath)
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
        -- Download/unpacking can take time. Recheck immediately before changing
        -- installed files, in case the target was launched while waiting.
        my requireStopped(targetPath)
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
