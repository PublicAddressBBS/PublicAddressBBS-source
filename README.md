# Public Address BBS

Module development for Public Address BBS on classic Macintosh. The recovered module kit targets Public Address v0.9b9 Rev A. The BBS host is supplied separately by the original distribution.

| Directory | Contents |
| --- | --- |
| [modules](modules/) | Recovered module sources, classic project and resource data, and editable Windows ports |
| [cross-build](cross-build/) | 68K build tools, MacBinary packaging, incremental deployment, and the Mac OS 9 receiver |
| [docs](docs/) | Toolchain setup, compiling, and the provenance of the recovered sources |
| [.vscode](.vscode/) | Build tasks and Pascal editor settings |

On the configured Windows workstation, open the repository in VS Code, edit a source file under `modules/ported`, and press **Ctrl+Shift+B**. The task rebuilds affected modules and deploys changed binaries to Dev. `Pause` and `Quit` are currently registered.

See [Compiling and deploying](docs/COMPILING.md) for prerequisites, commands, and target configuration. See [the module inventory](modules/README.md) before porting another recovered module.

The recovered sources retain their original copyright notices and terms. Consult those notices before distributing them.
