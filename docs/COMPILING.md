# Public Address development on Windows

Open the workspace in Visual Studio Code and edit [Pause.p](../modules/ported/Pause.p) or [Quit.p](../modules/ported/Quit.p). The working copies use UTF-8 and the archived source lives in [modules/original](../modules/original/). FreePascal Toolkit runs the Pascal language server. The working copies declare MacPas mode for the editor. The Windows build defines `PA_CROSS` to use the Free Pascal embedded 68K build with the Public Address calling convention adapters.

## Prerequisites

- Windows with PowerShell 7. Install VS Code with `winget install --id Microsoft.VisualStudioCode --exact` and accept the workspace recommendation for FreePascal Toolkit.
- [GNU m68k-elf 9.2.1](https://github.com/ddraig68k/m68k-elf-toolchain/releases/tag/2020508) and a Free Pascal 3.3.1 Windows-hosted m68k cross-compiler with the embedded RTL. The workstation already has these under `%LOCALAPPDATA%/PublicAddressBBS/toolchains`. The build script accepts a different root through `-Toolchains`.
- Set FreePascal Toolkit’s user settings `fpctoolkit.env.PP` and `fpctoolkit.env.FPCDIR` to the compiler executable and Free Pascal source checkout. They are already configured on this PC.
- For automatic Dev installation, the classic Mac guest needs the [receiver applet](../cross-build/guest/PA%20Module%20Receiver.applescript), the v0.9b9 BBS, and the Dev Modules directory.

The toolchain root has this layout:

```text
gcc-9.2.1/m68k-elf/bin/
fpc-3.3.1/m68k-compiler/ppcross68k.exe
fpc-3.3.1/m68k-rtl/
fpc-3.3.1/source-main/
```

## Build targets

Press **Ctrl+Shift+B** to build and deploy. The task checks all registered modules, regardless of which file is open. It rebuilds modules whose saved inputs changed or whose output is missing, then transfers only binaries that differ from the last confirmed copy at that destination. The first run against a destination delivers its outstanding binaries. For a local build, run **Tasks: Run Task → Public Address: Build only**.

Edit [targets.json](../cross-build/targets.json) to select a destination using `activeTarget` or pass `-Target` to the script. Register a module by listing its name, build script, arguments, inputs, and artifact under `modules`. Put inputs used by every module under `sharedInputs`. The shared Pascal builder currently links modules that use the supplied Public Address callbacks. Add any additional callbacks and check the module in Dev as you bring it into the build.

| Target | Result |
| --- | --- |
| `local-dev` | The Mac OS 9 receiver downloads the MacBinary from the Windows loopback listener and installs it in the guest’s Dev Modules folder. A second guest can use a separate receiver endpoint with its own port. |
| `staging-folder` | Copies the MacBinary into the configured Windows folder for pickup. This target completes when the file is staged. |

From PowerShell:

```powershell
pwsh -NoProfile -File ./cross-build/Build-Deploy.ps1
pwsh -NoProfile -File ./cross-build/Build-Deploy.ps1 -Target staging-folder
pwsh -NoProfile -File ./cross-build/Build-Deploy.ps1 -BuildOnly
```

## Deploy and verify

The [Mac OS 9 receiver](../cross-build/guest/PA%20Module%20Receiver.applescript) runs as a stay-open AppleScript applet. For another guest, set its `broker` and Dev Modules path, save the applet with **Stay Open**, and match the broker port in the selected target. The Windows listener binds to loopback. The guest connects to it at `10.0.2.2`.

The receiver decodes MacBinary to preserve Finder metadata and the resource fork. It backs up the previous module under `Dev:Module Rollback` in a folder identified by the build ID. Reload Dev Public Address before testing a replaced module if the application already has the previous build loaded.

Use `git diff -- modules/ported` to review source changes before building. To verify a change in Dev, wait for deployment confirmation, reload Public Address, and test from a Telnet client at `127.0.0.1:2323`. Keep the previous module until that test passes.
