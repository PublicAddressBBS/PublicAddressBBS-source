# Public Address BBS Source

The Pascal modules here handle what your callers see and do in Public Address
Redux, from the login prompt to the chat room. The Windows build tools let you
change those modules and try them out on your Dev board before putting them
into service on Prod. Both boards use the **v1.0b4d6** host interface.

If you're setting up your first board, the releases have a StuffIt archive
for an existing Mac OS 9 installation and a prepared QEMU image for Windows.
[Public Address Redux downloads](https://github.com/PublicAddressBBS/PublicAddressBBS/releases)

## Build and try a module

From the repository root, run the Windows setup script to install the Pascal
toolchain and check that it can build the modules.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\cross-build\Install-DevEnvironment.ps1
```

For a first change, try editing a line in `ShowHelp` in
[`ChatRoom.p`](modules/ported/ChatRoom.p). It's easy to check from a terminal
because you can open ChatRoom and type `/help` as soon as you're logged in.
From PowerShell 7, you can see what's changed, build the selected module on
its own, or build and send it to Dev.

```powershell
./build.ps1 Status
./build.ps1 Build -Module ChatRoom
./build.ps1 Deploy -Target local-dev -Module ChatRoom
```

If you're using the prepared QEMU image, the Dev receiver is already on the
Mac desktop. For your own guest, set up the receiver to match the Dev target
before running Deploy. In VS Code, **Ctrl+Shift+B** runs Deploy for the
configured default target, which is Dev in a fresh checkout.
[Build and deployment setup](docs/COMPILING.md#fresh-mac-os-9-guest)

When PowerShell reports `Host listening on port`, quit **Public Address Dev**
and open **PA Module Receiver** on the Mac. The receiver connects to the
waiting Windows process and installs the module while the board is closed.
Once Deploy finishes and the receiver has quit, reopen Dev and check
`/help` over Telnet. If you're happy with what you see there, use
`-Target prod` and **PA Prod Receiver** to install the same module on Prod.

## Start here

- [Running Your BBS](https://github.com/PublicAddressBBS/PublicAddressBBS/blob/main/running-your-bbs.md)
- [Build, guest setup and deployment](docs/COMPILING.md)
- [Supported version, SDK and recovery FAQ](docs/FAQ.md)
- [Module source guide](modules/README.md)
- [Current module catalog](dev-newmodules.md)

`modules/ported` contains maintained Pascal and shared interfaces.
`modules/resources` supplies current module metadata and preferences.
`cross-build` contains compiler, packaging, deployment and regression tools.
`modules/original` preserves the older **v0.9b9 Rev A** source kit for reference;
it is not built or supported as a second version.

Original copyright notices remain with the recovered sources and distribution.
