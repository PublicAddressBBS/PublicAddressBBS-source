# Public Address BBS Source

Pascal modules for **Public Address v1.0b4d6**, built on Windows for classic Mac
OS. This is the supported version for both development and production.
The source covers all 52 distinct stock implementations across 62 module files.
No configured guest image is distributed with this repository. To run the BBS,
set up your own Mac OS 9 guest and install the included
[v1.0b4d6 distribution](archives/README.md).

## Build

Set up the Windows tools once:

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\cross-build\Install-DevEnvironment.ps1
```

Edit Pascal in `modules/ported`, then use the repository's terminal:

```powershell
./build.ps1 Status
./build.ps1 Build
./build.ps1 Deploy
```

The build configuration defaults to a destination named Dev. Configure that
destination for your own guest before deploying. Add `-Target prod` for production or
`-Module ChatRoom` to select a module. **Ctrl+Shift+B** builds and deploys to Dev.
Saving a file alone does not deploy it.

Deploy checks your configured guest for missing modules and sends changed or missing files.
Wait for Deploy to start its listener, then stop the destination BBS and start
its matching receiver. Wait for completion, then restart the BBS. The receiver
is started manually for each batch.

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
VM disks, personal BBS data and detailed preservation records stay outside this
repository.
