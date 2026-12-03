# Module sources

The supported host is **Public Address v1.0b4d6** in both Dev and Prod.
Edit the UTF-8 Pascal in [ported](ported/). Each `.p` is a source unit;
`.inc` files and `.pas` units provide shared interfaces and implementation.

Create a module with `./cross-build/New-Module.ps1 -Name Welcome`.
The generated source imports `CurrentHost.inc`, the verified current host
signature, event and callback-table view. `ClassicSDK.pas` supplies classic
Macintosh Toolbox declarations. `BBSHeaders.pas` supplies inherited SDK
constants and callback declarations; its historical record layouts are not
a complete v1.0b4d6 SDK. Existing modules use recovered production views
in shared includes or local declarations. See the [FAQ](../docs/FAQ.md).

[resources](resources/) contains passive v1.0b4d6 resources. The builder compiles
Pascal, then adds its XTRN entry to those resources. It rejects templates
containing archived executable resources.

Some current modules share code but have separate names and settings: Prompt
uses MainMenu; WelcomeChain uses LogInChain; Main menu text, WelcomeText,
Display Message and MsgHelp use ShowFile. Their named resources live under
`resources/configured`; `resources/packages.json` describes the packages.
These are current BBS modules, not alternate historical implementations.
`resources/install-paths.json` records where missing stock modules belong.

[original](original/) is the outdated v0.9b9 Rev A source kit, retained with its
original encoding and notices. It is reference material, not a build dependency.
