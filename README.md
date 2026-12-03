# Public Address BBS

Pascal modules for **Public Address v1.0b4d6**, built on Windows for classic Mac
OS. This is the supported version for both development and production.
The source covers all 52 distinct stock implementations across 62 module files.
The original BBS host application is required separately.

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

The default destination is Dev. Add `-Target prod` for production or
`-Module ChatRoom` to select a module. **Ctrl+Shift+B** builds and deploys to Dev.
Saving a file alone does not deploy it.

Deploy checks the guest for missing modules and sends changed or missing files.
Stop the destination BBS first. Start its receiver when the build asks, wait for
completion, then restart the BBS. The receiver is started manually for each batch.

## Start here

- [Build, guest setup and deployment](docs/COMPILING.md)
- [Supported version, SDK and recovery FAQ](docs/FAQ.md)
- [Module source guide](modules/README.md)
- [Current module catalog](dev-newmodules.md)

`modules/ported` contains maintained Pascal and shared interfaces.
`modules/resources` supplies current module metadata and preferences.
`cross-build` contains compiler, packaging, deployment and regression tools.
`modules/original` preserves the older **v0.9b9 Rev A** source kit for reference;
it is not built or supported as a second version.

Original copyright notices remain with the recovered sources. Distribution
archives, VM disks and detailed preservation records stay outside this repository.
