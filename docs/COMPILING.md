# Building and deploying

You can work on a Public Address module in your Windows editor and build
it there with MPW Pascal. The build produces a MacBinary package with the
code and resources the Mac needs. Install it on your Dev board to see the
change in a caller session. Redux uses the **v1.0b4d6** host interface.

## Windows setup

Run from the repository root:

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\cross-build\Install-DevEnvironment.ps1
```

Setup installs missing Windows tools and the checksum-pinned MPW toolchain,
then builds locally. The guest need not be running. Generated files go under
`cross-build/out`, which is excluded from Git.

## Fresh Mac OS 9 guest

The prepared QEMU environment comes with both boards and receivers. If you
already have a Mac OS 9 guest, expand the Redux StuffIt download inside it.
[Public Address Redux downloads](https://github.com/PublicAddressBBS/PublicAddressBBS/releases)

Put the board you want to deploy to in one of these locations:

- `Desktop:PublicAddress:Dev:`
- `Desktop:PublicAddress:Prod:`

The host application and `Modules` folder must be directly inside that folder.
Configure a MacTCP/Telnet port in Public Address for terminal access. Dev and
Prod must use distinct listening ports if you run both simultaneously.
The reference Windows launcher forwards `localhost:5555` to guest port 5555 for
Dev and `localhost:2323` to guest port 23 for Prod. Configure those guest ports
with matching QEMU forwards. For the Windows launcher and service setup, see
[Running Your BBS](https://github.com/PublicAddressBBS/PublicAddressBBS/blob/main/running-your-bbs.md).

Use the matching receiver included with the QEMU image. If you're setting up
your own guest or changing broker addresses, generate receiver source on
Windows:

```powershell
./cross-build/Prepare-Guest.ps1 -Target local-dev
```

Use `-Target prod` to generate the Prod receiver's endpoint instead.

Copy `cross-build/out/bootstrap/Receiver.txt` into the guest using a transfer
disk or a shared-folder method your emulator supports. Open the text in Mac OS
9 Script Editor, compile, and save as an **Application**, with **Stay Open**
selected. Name it exactly **PA Module Receiver** for Dev or **PA Prod Receiver**
for Prod. Keep it on the Desktop or in the corresponding BBS folder.

Alternatively, use `-Serve` and open `http://10.0.2.2:18084/` in the guest's
browser. Stop that bootstrap server with Ctrl+C after copying the source.
It serves setup files only; it neither installs the BBS nor starts the receiver.

The default guest address `10.0.2.2` is intended for QEMU user-mode networking
on the same Windows host. Check your emulator's networking configuration.
For a guest on another machine, supply
`-BrokerAddress <Windows-address>`. Configure the destination's
`listenAddress` to the Windows interface reachable by that guest, and use the
same address for the optional bootstrap server's `-ListenAddress`. The default
listener is loopback. Permit the selected ports through the firewall only for
your intended guest network. This local deployment protocol has no authentication
and should not be exposed to the Internet.

**Do not put receivers in Startup Items.** They run for one deployment session
and quit. The host checks their protocol-2 readiness handshake. A protocol-1
receiver must be replaced using the setup steps above.

## Everyday commands

```powershell
./build.ps1 Status
./build.ps1 Build
./build.ps1 Deploy
./build.ps1 Deploy -Target prod -Module ChatRoom
```

`Status` shows what needs a build and what the receiver last acknowledged.
`Build` compiles and packages your modules, so you can do either from Windows
while the Mac is off. When you're ready to install, `Deploy` builds the selected
modules and asks the receiver what's installed. It sends packages that have
changed, are missing from the guest, or haven't been acknowledged before.
If two installed files share a module name, resolve the duplicate before
retrying the deployment.

1. Save your Pascal changes.
2. Run Deploy and wait for `Host listening on port` in the Windows terminal.
3. Quit the BBS you're updating, then open **PA Module Receiver** for Dev
   or **PA Prod Receiver** for Prod. The receiver connects to Windows and
   needs the BBS closed while it replaces files.
4. Once Deploy finishes and the receiver and URL Access Scripting have exited,
   reopen the BBS and call in to check the change.

In VS Code, Ctrl+Shift+B runs Deploy for the default Dev target. Build only and
Status are also tasks. Saving a file does not deploy it. Compiler diagnostics
appear in the Problems panel.

Use `-Module` to select a source unit or installed name. For example,
`-Module MainMenu` selects Main Menu and Prompt; `-Module 'Main Menu'`
selects only that configured module. `-Redeploy` deliberately resends selected
packages even when their hashes were previously acknowledged.

The wrapper calls `cross-build/Build-Deploy.ps1`; there is one compiler and
deployment engine. Direct engine commands remain available, including
`-BuildOnly`. Targets are defined in `cross-build/targets.json`.

## What is checked

Content hashes cover source, shared includes, resources and build tools.
A local manifest tracks build artifacts and acknowledged destination packages.
Each receiver session takes one inventory snapshot on its first CHECK, so a
full deployment does not repeatedly walk the entire Finder folder tree.
A missing stock module is restored to its catalogued relative folder. INSTALL
checks current paths again before replacing files. Leave the module folder
alone during a deployment; a later manual change requires a new session.

The guest check establishes **presence**, not a cryptographic comparison of
installed contents. If a guest file was replaced manually or a VM restored from
a snapshot, use `-Redeploy`. Status does not claim that the guest is online.

The receiver verifies the target BBS is stopped, downloads and unpacks each
package, checks its filename/type/creator, rechecks the BBS before replacement,
backs up the previous Finder file with both forks, installs and acknowledges.
A single host listener spans checks, installations and DONE. Errors/timeouts
stop the session; the receiver attempts bounded helper shutdown. Investigate
`Deploy Receiver:receiver-error.txt` and `session.txt` before retrying.

## Keep local settings

Module resources can contain menus and preferences. Deploy installs the
packaged settings unless destination overrides have been captured. Rollback
copies preserve the old file, but do not automatically merge its settings.

After editing a module's preferences in the guest, export its MacBinary or
resource fork and capture its differences before another deployment:

```powershell
$paPython = "$env:LOCALAPPDATA/PublicAddressBBS/toolchains/mpw-windows/python/python.exe"
& $paPython -B cross-build/mpw/site_resources.py capture <built.bin> <guest-export.bin> <settings-directory/module.json>
```

Use the target's `settingsDirectory` from targets.json. Dev and Prod overrides
are separate and excluded from Git. Overrides affect passive resources only;
executable code always comes from the Pascal build.

## Host release

The release settings are in `cross-build/host-release.json`. To build the
Public Address Redux application from preserved v1.0b4d6 forks:

```powershell
.\build.ps1 Host -HostDataFork <original.data> -HostResourceFork <original.rsrc>
```

The resource input can also be an AppleDouble companion. The result is
`cross-build/out/host/Public Address.bin`, containing both executable forks,
the release splash and Finder version metadata. Extract the original forks
from your preserved application; do not use the output of an earlier release
as input. The current artwork is for 2026 with the Limping Ninja Redux credit.
For another minor release, change `version` in the JSON and rebuild; `year`
controls both the splash date and the year below the Redux credit.

This packages the original host with authorized branding changes; it does
not compile recovered host source. Module Pascal compilation is unchanged.
Stop the target BBS, preserve its previous application, and unpack the complete
MacBinary file into its application directory. Keep Files and Modules intact.
Normal `Deploy` installs modules and does not replace the host application.

On a local VM with the optional Windows watchdog installed, guest deployment
holds a maintenance lease until it finishes, so intentional BBS downtime does
not trigger recovery. Receivers still launch manually after the host listener.

The default watchdog runtime directory is `%ProgramData%\PublicAddressVM`.
For a separately named VM service, add `watchdogDirectory` to its target in
`cross-build/targets.json`, using that service's runtime directory (for example,
`"watchdogDirectory": "%ProgramData%\\PAReduxTest"`). Environment variables
are expanded before acquiring the lease. Give every separate VM its own ports,
disk and watchdog directory so a test deployment cannot pause the production
watchdog.

## Tests

Use Python 3.10+ with Unicorn 2.1.4 for module execution comparisons.
`cross-build/tests` contains current regression fixtures; original/rebuilt
tests need the corresponding locally extracted v1.0b4d6 distribution.
Packaging and deployment protocol tests use temporary fixtures and do not
require a running Mac. See [the test guide](../cross-build/tests/README.md).
