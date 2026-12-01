set receiverFile to (((path to desktop folder) as string) & "PA Module Receiver") as alias
set startupFolder to path to startup items
tell application "Finder"
    make new alias file at startupFolder to receiverFile
end tell
