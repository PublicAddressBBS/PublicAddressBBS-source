# Building and deploying

You can do a whole evening's Pascal work on Windows with the Mac switched
off. The point where you need the board is when you want to see what a caller
sees. The same build command that compiles a module can send it to Dev, where
you can try it over Telnet before you put it on Prod.

## Windows setup

Open PowerShell in the folder that contains `build.ps1` and run the installer.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\cross-build\Install-DevEnvironment.ps1
```

It installs any missing Windows tools, checks the downloaded MPW toolchain
against its checksum, and runs a local build. You'll find the generated files
in `cross-build/out`. Use PowerShell 7 for the build commands below.

## Fresh Mac OS 9 guest

If you're using the prepared QEMU disk, both boards and their receivers
are already in place. You can go straight to [Everyday commands](#everyday-commands).

For your own guest, expand the Public Address 1.1 StuffIt archive inside Mac OS 9.
Put the host application and its `Modules` folder directly inside the
appropriate board folder on the Mac desktop. Each board gets its own
copy of the files. These are the defaults in the Windows launcher.

| Board folder on the Mac | Guest Telnet socket | Where to call from Windows |
| --- | --- | --- |
| `Desktop:PublicAddress:Dev:` | `5555` | `localhost:5555` |
| `Desktop:PublicAddress:Prod:` | `23` | `localhost:2323` |

Set the socket in the board's MacTCP/Telnet port preferences and make sure
the QEMU forwarding rule connects it to the Windows port in the same row.
The operator's guide covers the first call and Windows service setup.
[Public Address 1.1 downloads](https://github.com/PublicAddressBBS/PublicAddressBBS/releases) · [Running Your BBS](https://github.com/PublicAddressBBS/PublicAddressBBS/blob/main/running-your-bbs.md)

### Set up the receivers

The receiver is a little Mac application that installs the module you're
building on Windows. For the default QEMU setup you can expand the supplied
receiver applets on the Mac. If your guest needs a different address or port,
build a receiver with those settings. [Supplied applets](https://github.com/PublicAddressBBS/PublicAddressBBS/blob/main/environment/readme.md#deploying-modules)

```powershell
./cross-build/Prepare-Guest.ps1 -Target local-dev
```

That writes the Dev receiver's AppleScript to
`cross-build/out/bootstrap/Receiver.txt`. Copy it to the Mac using a transfer
disk or shared folder. If you'd rather fetch it in the Mac's browser, add
`-Serve` to the command and open `http://10.0.2.2:18084/` in the guest.
Once you've copied the source, Ctrl+C closes the temporary web server.

Open the source in Mac OS 9 Script Editor, compile it, and save it as an
**Application** with **Stay Open** selected. Name the Dev app **PA Module
Receiver**. For Prod, run the same command with `-Target prod` and save that
app as **PA Prod Receiver**. Both commands write `Receiver.txt` in the same
place, so finish saving the first app before you generate the second.

Keep the applets on the desktop or with their respective boards. Each runs
only when you've got an install waiting on Windows, then quits. **Keep both
out of Startup Items.** If you have an older protocol-1 receiver, replace it
with the current applet so it can identify its target to the build tools.

On a local QEMU guest, `10.0.2.2` is how the Mac reaches Windows. If the
guest runs on another machine, pass the Windows address as `-BrokerAddress`
when generating the script. Set that target's `listenAddress` in
`cross-build/targets.json` to a Windows interface the guest can reach.
The temporary source server takes the same address via `-ListenAddress`.
Both listeners default to loopback. Limit access to your guest network if
you change that, since the deployment connection has no authentication.

## Everyday commands

From the root of the source checkout, `Status` tells you which modules need
a build. `Build` compiles them with MPW Pascal and packs their code and Mac
resources into MacBinary files. Both commands work offline.

```powershell
./build.ps1 Status
./build.ps1 Build
```

When you're ready to put a change on Dev, run Deploy. With a fresh checkout
the default target is `local-dev`. You can use `-Module` to pick one module
or leave it out to check the whole set.

```powershell
./build.ps1 Deploy -Target local-dev -Module ChatRoom
```

Let Windows do the build while Dev is still running. When the terminal says
`Host listening on port`, quit **Public Address Dev** on the Mac and open
**PA Module Receiver**. The receiver connects back to Windows to ask what
needs installing. Once Deploy finishes and the receiver and **URL Access
Scripting** have quit, start Dev again and call it on port 5555.

In VS Code, **Ctrl+Shift+B** runs Deploy for the configured default target.
The other tasks let you run Build or Status on its own. Compiler errors
show up in the Problems panel, so you can go straight back to the Pascal
line that needs attention.

After you've tried the module on Dev, the corresponding command for the
live board is below. Wait for the listener, quit the Prod application,
and open **PA Prod Receiver** this time. When the install finishes and the
receiver and helper have quit, bring Prod back up and call port 2323.

```powershell
./build.ps1 Deploy -Target prod -Module ChatRoom
```

Module names have one wrinkle. `MainMenu` is a Pascal source unit that
supplies both **Main Menu** and **Prompt**. Use `-Module MainMenu` if you
want both installed, or `-Module 'Main Menu'` for just the one that Finder
lists under that name. Target settings live in `cross-build/targets.json`.
The command-line wrapper and VS Code tasks both use
`cross-build/Build-Deploy.ps1`, which also accepts `-BuildOnly` directly.

## What is checked

Suppose you took a snapshot on Monday, updated a module on Tuesday and
restored Monday's disk on Wednesday. Windows still remembers Tuesday's
successful install, and Finder still has a file with the right name. To put
the version you built back on the restored board, add `-Redeploy` to the
deployment command. Use it for the same reason if you've replaced a module
by hand in Finder.

Ordinarily the build tracks changes to Pascal, shared includes, resources
and build tools by checksum. It records each package a destination has
acknowledged. For a deployment, the receiver also looks through the Mac's
module folders for the installed names. This catches a missing module even
when Windows remembers installing it. The receiver checks file presence
without reading back the installed file's contents.

Leave Finder's module folders alone during the install. The receiver lists
them once per session and rechecks the destination path before replacing
each file. If it finds two copies with the same name, the batch stops so
you can sort them out in Finder. A missing stock module goes back in
its usual folder.

The receiver checks that the BBS is closed, unpacks the download and checks
the Mac filename, type and creator. It checks the BBS again just before it
moves the old Finder file, both forks intact, into **Module Rollback**.
If the replacement move fails and the old file is available there, the
receiver moves it back. Windows records the new package after the receiver
confirms installation.
If a job fails or times out, the batch stops. Check `receiver-error.txt`
and `session.txt` inside the guest's **Deploy Receiver** folder before trying
again, and make sure URL Access Scripting has quit.

### If the watchdog is running

Deploy holds the local watchdog's maintenance lock until the command ends,
so you can close the BBS while the receiver has work to do. By default,
the lock goes in `%ProgramData%\PublicAddressVM`. If you installed a
second VM service for testing, give it its own ports and disk, then set
`watchdogDirectory` in each corresponding target to that service's runtime
directory. For a service named `PATest`, the JSON entry is
`"watchdogDirectory": "%ProgramData%\\PATest"`. The wrapper expands
the environment variable when it opens the lock.

## Keep local settings

If you've spent an evening getting your menus just right, capture the module's
settings before the next install. Public Address keeps some menus and
preferences in the module's resource fork, so replacing that file also
replaces those settings. The rollback copy keeps the previous file handy,
but a new build needs its own copy of your changes.

Export the customized module from the Mac as MacBinary, or export its resource
fork. In the command below, substitute the paths to the stock package from
your build and the export from the guest. For the last argument, use the
target's `settingsDirectory` and the installed module's name followed by
`.json`.

```powershell
$paPython = "$env:LOCALAPPDATA/PublicAddressBBS/toolchains/mpw-windows/python/python.exe"
& $paPython -B cross-build/mpw/site_resources.py capture <built.bin> <guest-export.bin> <settings-directory/module.json>
```

On the next deployment the wrapper applies those resource changes to that
board's package. Dev and Prod can have different menus even when they run
the same compiled Pascal. Their saved settings stay in their separate local
directories outside Git.

## Host release

Use `Deploy` when the change lives in a module. To update the version on
the Public Address splash, edit `version` in `cross-build/host-release.json`.
The `year` field sets the splash date and the year under Limping Ninja's credit.
Build the application from the preserved **v1.0b4d6** data and resource
forks each time. The resource argument can also be its AppleDouble companion.

```powershell
.\build.ps1 Host -HostDataFork <original.data> -HostResourceFork <original.rsrc>
```

The output is `cross-build/out/host/Public Address.bin`, a MacBinary copy
of the original host with the updated splash and Finder version. Quit the
target BBS, save its current application somewhere you can find it again,
and expand the new one into its place. Its existing `Files` and `Modules`
folders belong to the board and stay where they are.

## Tests

Packaging and receiver tests use temporary fixtures and run without a Mac.
To compare rebuilt modules with the originals, you'll need the extracted
v1.0b4d6 distribution, Python 3.10 or later, and Unicorn 2.1.4.
[Running the tests](../cross-build/tests/README.md)
