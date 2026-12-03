# Compiling and deploying Public Address modules

## Set up a fresh Windows checkout

Open a terminal in the repository root, the folder containing `README.md` and `cross-build`. On x64 Windows, run the [development setup script](../cross-build/Install-DevEnvironment.ps1) from Windows PowerShell 5.1 or later.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\cross-build\Install-DevEnvironment.ps1
```

Setup reuses installed tools. It installs missing copies of Git, PowerShell 7.2 or later, and VS Code through WinGet, then checks for the FreePascal Toolkit extension. Windows App Installer supplies WinGet. The execution policy in the command applies to this process. [Microsoft WinGet documentation](https://learn.microsoft.com/en-us/windows/package-manager/winget/install)

The [Pascal toolchain installer](../cross-build/Install-PascalToolchain.ps1) downloads checksum-pinned archives for Apple's MPW Pascal 3.3.3, the Windows MPW runner, assembler, linker, Universal Interfaces, and packaging tools. Setup finishes by running **Build only** for the default target, currently `local-dev`. Source host-version annotations filter its catalog; the current Dev catalog contains four packages, not the historical 28-module restoration set. Compile the current Prod restorations with `./cross-build/Build-Deploy.ps1 -Target prod -BuildOnly`. Packages are written under `cross-build/out/`. You can rerun setup after an interrupted installation.

The build uses the compiler under `%LOCALAPPDATA%/PublicAddressBBS/toolchains/mpw-windows`. VS Code reports its errors in the Problems panel. For language-server navigation on a new PC, FreePascal Toolkit also uses a Free Pascal installation and its matching source tree. If automatic detection needs help, set `fpctoolkit.env.PP` to the Free Pascal compiler executable and `fpctoolkit.env.FPCDIR` to the source root in VS Code **User Settings**. These are already configured on the development PC.

## Edit, build, and run

1. Open the repository folder in VS Code. Edit a module under `modules/ported` and save it.
2. Press **Ctrl+Shift+B**. The default task discovers each `.p` file for its configured host version, builds changed modules, and deploys changed binaries. A change to a shared `.pas` or the compiler scripts causes the build to recheck all modules. Byte-identical outputs are skipped at deployment.
3. When the host reports that it is waiting to install, open **PA Module Receiver** in Mac OS 9. Wait for `local-dev confirmed installation of <name>` and the final deployment-completion message. The receiver installs decoded modules in `Desktop:PublicAddress:Dev:Public Address ƒ:Modules`, then exits with URL Access Scripting. If every module is already deployed, no receiver is needed.
4. Restart the Dev Public Address application to load the new code. Connect to the Dev BBS at `127.0.0.1:2323` on this PC. Run the menu entry or chain that calls the module's keyword.

To create a module, run **Tasks: Run Task → Public Address: New module**. Enter a name of 1 to 10 letters or digits starting with a letter. The command creates a Pascal source file whose default BBS keyword is the uppercase name. Press **Ctrl+Shift+B**. The starter handles `XUserActive`, prints a greeting, and calls `PopModule`. Assign the keyword to a menu choice or chain in the BBS to expose it to callers. On this workstation, press **H** at the Dev Main Menu to run [WinHello](../modules/ported/WinHello.p). The static menu artwork does not list the H shortcut.

The Pascal declaration for a module entry is `procedure MAIN(AllGlobals: AllGlobalsPtr);`. New ordinary interactive modules need only their source. To supply a different Finder filename or keyword, use a line such as `{PA filename: Welcome Screen}` or `{PA keyword: WELCOME}` in that file. The build rejects duplicate filenames and keywords. To subscribe to additional host events, add a line such as `{PA events: XInitialize, XUserActive, XDisconnect}`. For a custom module type or security flags, supply the classic `ModuleSpecsRec` as `modules/resources/<source-name>.xinf`. Recovered modules already have their original descriptors.


## Build and install on Prod

The same engine compiles each Pascal implementation once, then packages its
configured Finder instances from [instances.json](../modules/resources/instances.json).
MainMenu supplies Main Menu and Prompt; LogInChain supplies LoginChain and
WelcomeChain; ShowFile supplies ShowText, Main menu text, WelcomeText, Display
Message and MsgHelp. Instances share compiled code while retaining their own
passive resource templates and exact Finder names. No duplicate Pascal units or
separate build commands are needed. `-Module` can select a source unit or an
instance; `-BuildOnly` prepares packages without installation. The packager
rejects templates containing executable XTRN resources.

Use `-Module 'Main Menu'` to select that Finder instance alone;
`-Module MainMenu` selects both Main Menu and Prompt. The default VS Code task
uses `local-dev`, so supply `-Target prod` explicitly for Prod work.

All 52 stock Prod implementations, spanning 62 module files, now have Pascal
sources in the normal build. The first 51 passed paired executable and native
acceptance. UseModem's serial bridge passes original/rebuilt comparisons with
a modeled host and scripted peer; physical modem compatibility is untested.
The module index records native checks and installed-resource readback separately.

Run `./cross-build/Build-Deploy.ps1 -Target prod` with the Prod BBS stopped. When the host is waiting to install, open **PA Prod Receiver**. On another guest, save the current receiver source as a stay-open application named **PA Prod Receiver**. Do not run Dev and Prod receivers together or put either in Startup Items. The applet uses port 18083 and replaces files in their existing folders anywhere under `Desktop:PublicAddress:Prod:Modules`. It keeps the previous Finder files with both forks under `Prod:Module Rollback`. Restart the Prod BBS after installation and deployment completion are confirmed. See the [production module index](../dev-newmodules.md) for source and acceptance status.

The host keeps one listener open throughout a batch, then sends `DONE`. The
receiver stops on completion, malformed jobs, download failures or its
20-minute session limit; it does not retry indefinitely. Its last operation
is recorded in `Deploy Receiver:session.txt`, and failures in
`Deploy Receiver:receiver-error.txt`. An AppleEvent timeout does not cancel a
URL Access operation: after an error the receiver submits no further
downloads, attempts bounded helper shutdown and exits. If helper shutdown
fails, the log records that failure; do not launch another receiver over it.

## Connect the Mac OS 9 Dev guest

For another local QEMU guest, install Public Address v0.9b9 under `Desktop:PublicAddress:Dev:Public Address ƒ`. Open the [receiver script](../cross-build/guest/PA%20Module%20Receiver.applescript) in Mac OS 9 Script Editor, confirm its Dev folder and broker address, and save as a stay-open application named **PA Module Receiver**. Launch it only when the host is waiting to install. Remove old receiver aliases from Startup Items when upgrading.

| Connection | Purpose |
| --- | --- |
| Guest → `10.0.2.2:18082` | The receiver polls the Windows build for a package and confirms installation. |
| Windows → `127.0.0.1:2323` | The Telnet client connects to the BBS through a QEMU port forward to guest TCP port 23. |

On the first deployment to a destination, Build sends all outstanding modules. If the guest already has customized menu choices or module preferences, capture those edits before deploying. See [Keep site settings across code builds](#keep-site-settings-across-code-builds).

## Build from the command line

Run these commands in PowerShell 7 from the repository root.

| Task | Command |
| --- | --- |
| Create the editable source for `Welcome` | `./cross-build/New-Module.ps1 -Name Welcome` |
| Build changes and install in the active destination (VS Code default Build) | `./cross-build/Build-Deploy.ps1` |
| Build changes locally (VS Code **Public Address: Build only**) | `./cross-build/Build-Deploy.ps1 -BuildOnly` |
| Collect all MacBinary packages under `cross-build/out/staging/` | `./cross-build/Build-Deploy.ps1 -Target staging-folder` |
| Compile Login directly and write its MacBinary and link map under `cross-build/out/login/` | `./cross-build/Build-PascalModule.ps1 -Module Login` |

Each MacBinary carries the Finder name, type, creator and resource fork. In the default Build output, `Up to date` means the existing binary matches its saved build inputs. `Already deployed to local-dev` means that destination previously confirmed the same package. If Build times out, check the receiver logs and confirm both receiver and URL Access Scripting have exited. Rerun Build first, then launch the receiver when the host is waiting. A completion message establishes that the host sent `DONE`; verify the guest processes exited before restarting the BBS.

[targets.json](../cross-build/targets.json) configures the default destination and alternate destinations. Select another with `-Target` or change `activeTarget`. Each destination has its own delivery history. The receiver backs up a replaced file under `Dev:Module Rollback` and acknowledges the install. Public Address stores some sysop settings inside module resources, including Main Menu choices in `MNUK 0` and the login chain in `KEY#`. Replacing one of those module files installs the packaged settings. The backup retains the previous settings and code. After a failure, rerun Build to retry outstanding deliveries. If you restore a guest snapshot or replace the guest behind an existing endpoint, run `./cross-build/Build-Deploy.ps1 -Target local-dev -Redeploy` to reinstall every current binary. Build finishes compiling the full change set before starting any deliveries.

## Keep site settings across code builds

The local Dev target has a saved Main Menu resource containing its H shortcut. Build applies the saved resource after compilation. The standalone MacBinary in the staging folder retains the original menu. Site-specific resources stay on this workstation.

If you change a module's settings in the running BBS, capture the updated guest module before its next replacement. Export it as MacBinary, or use its extracted resource fork. For example, after staging the current sources, run the following in PowerShell 7, substituting your exported file path.

```powershell
$python = "$env:LOCALAPPDATA/PublicAddressBBS/toolchains/mpw-windows/python/python.exe"
& $python -B ./cross-build/mpw/site_resources.py capture './cross-build/out/staging/Main Menu.bin' './Main Menu from Dev.bin' './.pa-local/local-dev/Main Menu.json'
```

The tool records only resources that differ from the built package and always takes executable code from the build. Other modules need a settings file only when retaining a site-specific edit in their resource fork. The receiver's previous complete copy remains available in Dev's rollback folder.

## Compatibility and regression checks

The Windows build uses the recovered Pascal callback instructions for the BBS and Apple's classic interfaces for Toolbox calls. The compiler uses MPW's far code and far data modes so references to deferred Toolbox callbacks can be relocated alongside private variables. The packager adapts the linked segment for the BBS's movable `XTRN 42` resource while preserving the host's A5 register. Unsupported segment layouts and initializers produce a build error. The compiler emits a source-level error when a routine exceeds its branch range. For large routines, split logical sections into procedures as in [Transfers](../modules/ported/Trans.p).

UseModem builds with `./cross-build/Build-Deploy.ps1 -Target prod -Module UseModem -BuildOnly`.
Its [validation commands](usemodem-restoration.md#validation-status) compare the
original and rebuilt module against a modeled serial host and execute the
original host's terminal constructor and close paths. The tests cover byte
forwarding, competing callers, disconnect callbacks and preferences; they do
not require a physical modem. Actual serial-device compatibility remains a
hardware check. UseModem borrows an existing idle serial port, selected by its
port-number preference; a Telnet port cannot serve as that serial port.

A variable-length `STR ` resource holds a length byte followed by that many characters. When moving it into or out of a `Str255`, copy exactly the length byte and the text. MPW can generate a 256-byte copy for a whole-string assignment. [ShowText](../modules/ported/ShowFile.p) demonstrates the bounded read and write.

To reproduce the Windows checks, stage the modules as above and use a separate Windows Python 3.10+ environment with Unicorn 2.1.4 installed.

```powershell
python -m pip install unicorn==2.1.4
$kit = "$env:LOCALAPPDATA/PublicAddressBBS/toolchains/mpw-windows"
python cross-build/tests/check_modules.py $kit
```

For a differential run, append `--stock "<path to the extracted v0.9b9 Modules directory>"`. This directory contains the stock AppleDouble resource companions. The test compares the editable header with the archived declarations, compiles a reference to each of the 269 callbacks and checks its emitted 68K dispatch instructions, measures record layouts and packed ANSI flags, checks the resource forks, and executes the packaged 68K code through initialization, connection, two user-active calls, disconnect and shutdown. It moves the rebuilt resource between calls, invokes a saved Toolbox callback before and after relocation, and compares the BBS callbacks with the stock binary when one is available. File transfer with a peer, populated message bases and interactive dialogs require a configured BBS session for end-to-end testing.

### Historical Dev acceptance and current Prod validation

The Dev checks below describe the original Windows toolchain acceptance.
The retained sources have since gained Prod ABI and behavior changes and are
host-tagged accordingly; they are not automatically built for the older Dev
host. Current Prod acceptance, including actual transfer-peer tests, is recorded
in [dev-newmodules.md](../dev-newmodules.md). UseModem completes the stock Prod
Pascal set, with its serial validation boundary documented above.

The VS Code New module task created WinHello and the default Build compiled and delivered it alongside the 28 recovered modules. After a Dev restart, H at the main menu printed `Hello from WinHello.` and returned to the menu.

The disposable Dev copy exercised a sysop login, a Telnet login and new-user prompt, the login chain, menu navigation, caller statistics, user list, paging, chat and disconnect. Feedback, Send Mail and Editor wrote a message that Email read back. Messages posted and read a message in a configured public base. Transfers opened a configured area and its list and order prompts. The LoginChain preferences test opened the dialog, selected PAUSE, closed it and reopened it. ShowText saved new ASCII and ANSI filenames and displayed both after reopening. These checks use the BBS itself. The Windows differential test covers all 28 modules under its six specified host events. Upload and download with a transfer-protocol peer require a separate end-to-end test.
