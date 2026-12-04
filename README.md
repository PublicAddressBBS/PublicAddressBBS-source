# Public Address BBS Source

You've made a call. Now give the board something new to say. Start with a
small change in Pascal, send it to Dev, and call in to see it for yourself.

These are the maintained modules and Windows build tools for Public Address
Redux. Both boards use the **v1.0b4d6** host interface. If you're setting up
your first board, start with the StuffIt download or prepared QEMU image.
[Public Address Redux downloads](https://github.com/PublicAddressBBS/PublicAddressBBS/releases)

## Build

Set up the Windows tools from the repository root:

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\cross-build\Install-DevEnvironment.ps1
```

Edit Pascal in `modules/ported`, then use the repository's terminal:

```powershell
./build.ps1 Status
./build.ps1 Build
./build.ps1 Deploy
```

Point Dev at your guest before deploying. Use `-Module ChatRoom` to try just
that module or **Ctrl+Shift+B** in VS Code to build and deploy to Dev. After
you've called Dev and tried the change, use `-Target prod` when you're ready
to send it to the caller-facing board.

Wait for Deploy to say it's listening. Quit the destination BBS, open its
receiver on the Mac, and restart the board when the install finishes.
Call back in to try your change.

## Start here

- [Running your BBS](https://github.com/PublicAddressBBS/PublicAddressBBS/blob/main/running-your-bbs.md) — installation and operation guide in the distribution repository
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
