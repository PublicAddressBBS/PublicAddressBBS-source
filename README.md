# Public Address BBS

The project's [standing restoration requirements](AGENTS.md) define the goal:
complete, documented Pascal replacements with like-for-like legacy behavior,
built through one engine and validated against the originals and the live BBS.
Pseudocode and original-only tests are intermediate recovery work.

This repository contains recovered Pascal modules for Public Address BBS v0.9b9 Rev A and v1.0b4d6, their original project resources, and a Windows build that produces classic Mac modules. The local Mac OS 9 guest contains both the Dev BBS and the v1.0b4d6 Prod BBS.

Use `./cross-build/Build-Deploy.ps1 -Target prod -BuildOnly` to compile the v1.0b4d6 Pascal ports. Omit `-BuildOnly` to deploy through the guest receiver; select a validated batch with `-Module`. The [development module index](dev-newmodules.md) distinguishes accepted, installed restorations from work still under validation and records filenames, sources and test evidence.

The accepted Prod inventory is **45 implementations across 55 installed files**.
FileScan, Hier, MsgNewScan, SetUserDirectory, SetUserFile and Text File have
Pascal builds but remain under validation. UseModem is deferred until its serial
path can be tested. A successful build alone does not establish acceptance.

## First build on Windows

From the repository root on x64 Windows, run this command. Setup uses WinGet for missing Windows tools, installs the Pascal development kit, and runs a local build. The first build can run with the guest powered off.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\cross-build\Install-DevEnvironment.ps1
```

## Everyday development

1. Open the repository root in VS Code. Edit and save a `.p` file under `modules/ported`. To create one, run **Tasks: Run Task → Public Address: New module** and enter a name such as `Welcome`.
2. Press **Ctrl+Shift+B**. When the host reports that it is waiting to install, open **PA Module Receiver** in Mac OS 9. Run only one receiver, and keep receivers out of Startup Items. The receiver exits after the batch completes or encounters an error. Wait for installation and deployment-completion confirmations in the task terminal.
3. Restart the Dev BBS application to load the new code. Use a Telnet client on Windows to connect to `127.0.0.1:2323`. On the configured Dev system, **H** at the Main Menu runs the [WinHello example](modules/ported/WinHello.p) and prints `Hello from WinHello.`

The default VS Code task targets `local-dev`; it is not a Prod deployment.
The current restored sources target v1.0b4d6, so use the explicit Prod command
above for restoration work. Source-unit selection may include multiple Finder
instances: `-Module MainMenu` builds/deploys Main Menu and Prompt, whereas
`-Module 'Main Menu'` selects just Main Menu. Confirm that the receiver and
URL Access Scripting have exited before restarting the BBS.

Build assigns a new module its BBS keyword automatically. To make it reachable by callers, assign that keyword to a menu choice or module chain in Public Address. See [Compiling and deploying](docs/COMPILING.md) for guest setup, destination settings, and handling menu edits.

| Directory | Contents |
| --- | --- |
| [modules/ported](modules/ported/) | Editable Pascal modules, complete BBS header and classic Toolbox imports |
| [modules/original](modules/original/) | Original MacRoman sources, project resources, programming notes, and C/C++ skeletons |
| [cross-build](cross-build/) | Toolchain installer, compiler and packaging scripts, deployment receiver and regression tests |
| [docs](docs/) | Build instructions and archive provenance |

The host application comes from the original BBS distribution. The recovered sources retain the terms in their copyright notices. See the [module source guide](modules/README.md) and [archive provenance](docs/ARCHIVES.md).
