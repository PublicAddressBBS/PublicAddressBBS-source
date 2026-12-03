property prodPathFromDesktop : "PublicAddress:Prod:"

on run
    try
        set prodPath to ((path to desktop folder) as string) & prodPathFromDesktop
        set prodFolder to prodPath as alias
        set prodVersion to my hostVersion(prodFolder)
        set answer to button returned of (display dialog "Public Address production" buttons {"Cancel", "Roll Back", "Deploy"} default button "Cancel" cancel button "Cancel")
        if answer is "Deploy" then
            my deployRelease(prodFolder, prodVersion)
        else
            my rollBackRelease(prodFolder)
        end if
    on error reasonText number errorNumber
        if errorNumber is not -128 then display dialog reasonText buttons {"OK"} default button "OK" with icon stop
    end try
end run

on deployRelease(prodFolder, prodVersion)
    set releaseFolder to choose folder with prompt "Choose a tested release folder containing the Public Address host and Modules."
    set releasePath to releaseFolder as string
    my checkReleaseHost(releaseFolder, prodFolder, prodVersion)
    set releaseModules to (releasePath & "Modules:") as alias
    set moduleNames to my releaseNames(releaseModules)
    display dialog "Install " & (count of moduleNames) & " module files in Prod?" & return & return & prodVersion & return & return & "The release files supply their settings and code. The current Modules folder will be saved for rollback." buttons {"Cancel", "Install"} default button "Cancel" cancel button "Cancel"
    set jobFolder to my installModules(prodFolder, releaseModules, moduleNames)
    display dialog "Installed " & (count of moduleNames) & " modules. Start the Prod BBS when ready." & return & return & "Rollback: " & (jobFolder as string) buttons {"OK"} default button "OK"
end deployRelease

on rollBackRelease(prodFolder)
    set rollbackPath to (prodFolder as string) & "Module Rollback:"
    set priorJob to choose folder with prompt "Choose a Release folder from Prod's Module Rollback folder."
    set priorPath to priorJob as string
    tell application "Finder" to set parentPath to (container of folder priorJob as alias) as string
    if parentPath is not rollbackPath then error "Choose a Release folder directly under Prod's Module Rollback folder."
    set priorModules to (priorPath & "Previous:Modules:") as alias
    display dialog "Restore Modules from " & priorPath & "?" & return & return & "Any current Modules folder will be saved in a new rollback folder." buttons {"Cancel", "Restore"} default button "Cancel" cancel button "Cancel"
    my restoreModules(prodFolder, priorModules)
    display dialog "Modules restored. Start the Prod BBS when ready." buttons {"OK"} default button "OK"
end rollBackRelease

on checkReleaseHost(releaseFolder, prodFolder, prodVersion)
    if (releaseFolder as string) begins with (prodFolder as string) then error "Choose a release folder outside Prod."
    set releaseVersion to my hostVersion(releaseFolder)
    if releaseVersion is not prodVersion then error "Release host: " & releaseVersion & return & "Prod host: " & prodVersion & return & return & "Test this release on the Prod host version first."
end checkReleaseHost

on installModules(prodFolder, releaseModules, moduleNames)
    my requireStopped(prodFolder)
    set prodModules to ((prodFolder as string) & "Modules:") as alias
    set jobFolder to my newJob(prodFolder)
    set candidate to my copyModules(prodModules, jobFolder)
    tell application "Finder"
        repeat with moduleName in moduleNames
            set nameText to contents of moduleName
            duplicate file nameText of folder releaseModules to folder candidate with replacing
        end repeat
    end tell
    my activateModules(prodFolder, jobFolder, candidate)
    return jobFolder
end installModules

on restoreModules(prodFolder, priorModules)
    my requireStopped(prodFolder)
    set jobFolder to my newJob(prodFolder)
    set candidate to my copyModules(priorModules, jobFolder)
    my activateModules(prodFolder, jobFolder, candidate)
end restoreModules

on hostVersion(hostFolder)
    tell application "Finder"
        set hosts to every application file of folder hostFolder whose creator type is "PBAD"
        if (count of hosts) is not 1 then error "Expected one Public Address host in " & (hostFolder as string)
        set hostFile to (item 1 of hosts) as alias
    end tell
    set versionText to long version of (info for hostFile)
    if versionText is missing value or versionText is "" then error "Could not read the Public Address host version in " & (hostFolder as string)
    -- The short version on these hosts is just the product name.
    return paragraph 1 of versionText
end hostVersion

on releaseNames(releaseModules)
    set moduleNames to {}
    tell application "Finder"
        repeat with incoming in (get every item of folder releaseModules)
            set incomingFile to contents of incoming
            set nameText to name of incomingFile
            if class of incomingFile is folder or class of incomingFile is alias file then error "Expected a decoded module file: " & nameText
            if file type of incomingFile is not "MODU" or creator type of incomingFile is not "PBAD" then error "Expected a decoded Public Address module (MODU/PBAD): " & nameText
            set end of moduleNames to nameText
        end repeat
    end tell
    if (count of moduleNames) is 0 then error "The release Modules folder is empty."
    return moduleNames
end releaseNames

on requireStopped(prodFolder)
    set prodPath to prodFolder as string
    tell application "Finder"
        repeat with runningApp in (get every application process whose creator type is "PBAD")
            set runningPath to ((application file of runningApp) as alias) as string
            if runningPath begins with prodPath then error "Quit the Prod Public Address application before continuing."
        end repeat
    end tell
end requireStopped

on newJob(prodFolder)
    set rollbackPath to (prodFolder as string) & "Module Rollback:"
    tell application "Finder"
        if not (exists folder rollbackPath) then make new folder at prodFolder with properties {name:"Module Rollback"}
        set releaseNumber to 1
        repeat while exists item (rollbackPath & "Release " & releaseNumber)
            set releaseNumber to releaseNumber + 1
        end repeat
        set jobFolder to (make new folder at folder rollbackPath with properties {name:"Release " & releaseNumber}) as alias
        make new folder at jobFolder with properties {name:"Previous"}
        make new folder at jobFolder with properties {name:"Candidate"}
    end tell
    return jobFolder
end newJob

on copyModules(sourceModules, jobFolder)
    set candidatePath to (jobFolder as string) & "Candidate:"
    tell application "Finder" to duplicate folder sourceModules to folder candidatePath
    return (candidatePath & "Modules:") as alias
end copyModules

on activateModules(prodFolder, jobFolder, candidate)
    set prevPath to (jobFolder as string) & "Previous:"
    set activePath to (prodFolder as string) & "Modules:"
    my requireStopped(prodFolder)
    try
        tell application "Finder"
            if exists folder activePath then move folder activePath to folder prevPath
            move folder candidate to folder prodFolder
        end tell
    on error reasonText number errorNumber
        set recovered to false
        try
            tell application "Finder"
                if not (exists folder activePath) and (exists folder (prevPath & "Modules:")) then
                    move folder (prevPath & "Modules:") to folder prodFolder
                    set recovered to true
                end if
            end tell
        end try
        if recovered then error "The previous Modules folder was restored." & return & reasonText number errorNumber
        error "Check the current Modules folder before starting Prod. Release files are in " & (jobFolder as string) & return & reasonText number errorNumber
    end try
end activateModules
