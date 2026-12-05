# Module sources

If you know the name of the file in the Mac's Modules folder, look it up in
the [module catalog](../dev-newmodules.md) to find the Pascal that builds
it. The maintained code is in `ported/` and targets **v1.0b4d6**, the host
interface shared by Dev and Prod. Files ending in `.p` are UTF-8 Pascal
source units. Shared includes and units use `.inc` and `.pas`.

## Write a module of your own

From the repository root, try the starter with a new keyword.

```powershell
./cross-build/New-Module.ps1 -Name Welcome
```

Open `modules/ported/Welcome.p` and look at `MAIN`. When the BBS calls it
with the user-active event, it prints `Hello from Welcome.` on the caller's
terminal, adds a carriage return, and hands control back to the board.
Those few lines show how to use the same callbacks the stock modules use.
[Build and deploy a module](../docs/COMPILING.md)

The starter gets its classic Macintosh Toolbox declarations from
`ClassicSDK.pas`. Some of the original constants and callbacks still come
from `BBSHeaders.pas`, while `CurrentHost.inc` tells the module where
v1.0b4d6 keeps its signature, current event and callback table. If you need
more of the host's state, use the declarations recovered for that subsystem.
[Which host declarations should I use?](../docs/FAQ.md#is-bbsheaderspas-a-complete-v10b4d6-sdk)

## When two modules share a source file

In Finder, **Prompt** and **Main Menu** look like two different modules.
Both use `MainMenu.p`, but each has its own settings. **WelcomeChain** uses
`LogInChain.p` in much the same way. **Main menu text**, **Display Message**
and **MsgHelp** all use `ShowFile.p`. **WelcomeText** has its own Pascal
entry point so it can choose a numbered greeting for each caller. Both
entry points use `ShowFileCore.inc` for the file preferences and display.

The build reads those names and their templates from
`resources/packages.json` and `resources/configured/`. It compiles the
Pascal and adds its executable `XTRN` entry to the module's resources.
Templates must contain only non-executable resources. If a stock module
is missing from the guest, `resources/install-paths.json` gives its usual
place in the Modules folder.

The earlier **v0.9b9 Rev A** kit is here too, in its original encoding with
the copyright notices and project resources intact. It's the place to go
if you want to read the Pascal as it survived. For changes you intend to
build, work in `ported/`. [Original source kit](original/)
