# Module sources

Edit the UTF-8 Pascal in [ported](ported/). Each `.p` file is a module. Shared Pascal units have a `.pas` extension. The 28 recovered modules already have editable versions. [WinHello.p](ported/WinHello.p) is a minimal new module that prints a greeting and returns to its caller.

[BBSHeaders.pas](ported/BBSHeaders.pas) exposes the v0.9b9 Rev A constants, types, records and callbacks to module code. Its callback instructions come directly from the [original Pascal header](original/Module%20Headers.p). [ClassicSDK.pas](ported/ClassicSDK.pas) imports the Apple Toolbox declarations the original development environment supplied. For a feature such as a new ANSI formatting helper, put the implementation in a shared Pascal unit and import it in the modules that use it. A new callback supplied by the host itself also requires a host implementation and a compatible interface version.

The [original](original/) folder preserves the recovered MacRoman files and classic line endings. Each module's archived project companion ending in `.π.rsrc.rsrc` holds its original dialog, icon, menu or other resources where present. [resources](resources/) contains the recovered `XINF 0` module descriptors, including the BBS keyword and event mask. The builder preserves these resources and supplies the compiled `XTRN 42` entry point. A new source file gets a descriptor automatically.

See [Compiling and deploying](../docs/COMPILING.md) for creating and running a module, and [Archive provenance](../docs/ARCHIVES.md) for the recovered releases.
