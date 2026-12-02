# Public Address BBS

This repository contains the 28 recovered Pascal modules for Public Address BBS v0.9b9 Rev A, their original project resources, and a Windows build that produces classic Mac modules. The Mac OS 9 guest runs the Dev BBS.

## First build on Windows

From the repository root on x64 Windows, run this command. Setup uses WinGet for missing Windows tools, installs the Pascal development kit, and runs a local build. The first build can run with the guest powered off.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\cross-build\Install-DevEnvironment.ps1
```

## Everyday development

1. Open the repository root in VS Code. Edit and save a `.p` file under `modules/ported`. To create one, run **Tasks: Run Task → Public Address: New module** and enter a name such as `Welcome`.
2. With the local Mac OS 9 receiver running, press **Ctrl+Shift+B**. Build discovers modules from their source files, compiles changed inputs, and sends changed binaries to Dev. Wait for the installation confirmation in the task terminal.
3. Restart the Dev BBS application to load the new code. Use a Telnet client on Windows to connect to `127.0.0.1:2323`. On the configured Dev system, **H** at the Main Menu runs the [WinHello example](modules/ported/WinHello.p) and prints `Hello from WinHello.`

Build assigns a new module its BBS keyword automatically. To make it reachable by callers, assign that keyword to a menu choice or module chain in Public Address. See [Compiling and deploying](docs/COMPILING.md) for guest setup, destination settings, and handling menu edits.

| Directory | Contents |
| --- | --- |
| [modules/ported](modules/ported/) | Editable Pascal modules, complete BBS header and classic Toolbox imports |
| [modules/original](modules/original/) | Original MacRoman sources, project resources, programming notes, and C/C++ skeletons |
| [cross-build](cross-build/) | Toolchain installer, compiler and packaging scripts, deployment receiver and regression tests |
| [docs](docs/) | Build instructions and archive provenance |

The host application comes from the original BBS distribution. The recovered sources retain the terms in their copyright notices. See the [module source guide](modules/README.md) and [archive provenance](docs/ARCHIVES.md).
