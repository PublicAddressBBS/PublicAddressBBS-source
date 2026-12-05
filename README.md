# Public Address 1.1 (Preservation of Apple 68k/Classic)

Colen Garoutte-Carson built Public Address out of modules. When a caller
checks for mail, pages the sysop, or opens ChatRoom, the Mac hands
that job to the appropriate module. That's a pleasant arrangement for a
sysop with a Pascal compiler. You can change how the chat room works
without rebuilding the rest of the board.

The surviving Pascal kit predates the last classic host we recovered,
**v1.0b4d6**. For Public Address 1.1 we brought those sources up to that
host and reconstructed the missing modules. You'll find the maintained
source in [`modules/ported`](modules/ported/) and the Windows build tools
here alongside it. If you'd like to run a board first, both the StuffIt download
and the prepared Mac come with the modules installed.
[Public Address 1.1 downloads](https://github.com/PublicAddressBBS/PublicAddressBBS/releases) · [About Public Address 1.1 and 2.0](https://github.com/PublicAddressBBS)

## Put a change on the air

Suppose you run the Night Owl BBS and somebody wanders into chat for the
first time. Typing `/help` gives them a page headed
`ChatRoom commands (standard bindings)`. That's accurate enough, though
you might prefer to greet them by telling them where they are and giving
them something to try.

In [ChatRoom.p](modules/ported/ChatRoom.p), find `procedure ShowHelp`.
Each call to `Line` writes one line to the caller's terminal. Replace the
line that prints the heading with this one, using your own board's name
if you like.

```pascal
    Line('Welcome to Night Owl chat! Try @grin to say hello.');
```

On Windows, run the setup script once from the top of this checkout. It
installs the MPW Pascal tools and does a local build. You can leave the Mac
off until you're ready to install your change.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\cross-build\Install-DevEnvironment.ps1
```

If you're working in **VS Code**, open this repository as a folder and save
your edit. When you're ready to try it on the board, boot the Mac and press
**Ctrl+Shift+B**. That runs the **Public Address: Build and deploy** task
(`./build.ps1 Deploy`) for the configured target, which defaults to Dev.
It checks the full module set, so other changed or missing modules can go
along with ChatRoom.

To send just ChatRoom to Dev, use the command below in PowerShell 7.
For a compile check while the Mac is off, use `./build.ps1 Build -Module ChatRoom`.

```powershell
./build.ps1 Deploy -Target local-dev -Module ChatRoom
```

When Windows prints `Host listening on port`, it's waiting for the Mac
to pick up the module.
Quit **Public Address Dev** and double-click **PA Module Receiver** on the
Mac desktop. The prepared image already has the receiver. If you set up
the Mac yourself, the build guide shows you how to install it.
[Guest setup](docs/COMPILING.md#fresh-mac-os-9-guest)

When Deploy has finished and the receiver has quit, open **Public Address
Dev** again. Call `127.0.0.1:5555`, enter ChatRoom, and type `/help`.
Your greeting should be right above the command list. If you still see the
stock heading, check the port in your dialing directory. It's remarkably
easy to spend an evening fixing Dev while calling Prod on 2323.

## Working on your own modules

The [module catalog](dev-newmodules.md) pairs the names you see in Finder
with their Pascal files. Shared interfaces live alongside them in
`modules/ported`, and the menus and preferences that ship with each module
are in `modules/resources`. The old **v0.9b9 Rev A** kit is in
`modules/original` for anyone who wants to follow the history.

For day-to-day work, `./build.ps1 Status` shows which modules need a build
or deployment. When you're ready to put a change on the
board your callers use, the build guide covers the Prod receiver and how to
keep your board's menu and preference settings.
[Building and deploying](docs/COMPILING.md) · [Module interfaces and recovery FAQ](docs/FAQ.md)

Original copyright notices remain with the recovered sources and distribution.
