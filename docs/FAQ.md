# Frequently asked questions

## Which version is supported?

**Public Address Redux v1.1** is the download to run. Both Dev and Prod use
the **v1.0b4d6** host interface, the newest recovered version. If you're
writing a module, start in `modules/ported`. The older v0.9b9 Rev A source
in `modules/original` is there for historical reference.

## How did older source become current Pascal?

Surviving source was compared with the v1.0b4d6 module disassembly, decompiled
analysis and host implementation. Production differences were merged into the
Pascal. Missing modules were reconstructed from those same inputs, with host
tracing used to establish data layouts, callbacks, ownership and behavior.

Independent reviews and execution comparisons checked original and rebuilt
machine code. Applicable native tests checked terminal output, preferences,
multiple callers, transfers and storage. Finite tests are evidence, not a proof
of every possible behavior. UseModem's serial success paths were checked with
a modeled host and scripted peer; physical modem interoperability and its native
preference UI were not exercised. Its preference callbacks were executed in tests.

The build compiles the maintained Pascal against the current resources. The
stock archive gives you the original modules if you want to compare behaviour.

## Is BBSHeaders.pas a complete v1.0b4d6 SDK?

No. It retains compatible declarations from the surviving older SDK, including
callbacks still used by current modules. Its historical `AllGlobals`,
`UserInfo` and terminal records must not be assumed to describe current memory.

New modules use `CurrentHost.inc`, which declares the verified current
signature (`$0100B002`), event at byte 152 and callback table at byte 274.
The new-module command generates this form automatically.

Larger current layouts and callback details live in the relevant production
includes and local module declarations: for example `ProdNavigationTypes.inc`,
`ProdEditorABI.inc` and `ChatRoomAPI.inc`. These are recovered current
interfaces. They were not obtained by simply relabeling the old SDK. A single,
complete replacement SDK header has not been reconstructed. Use the matching
current view when accessing more host state; preserve its documented packing.

## Why are there 52 implementations, 56 source units and 62 files?

The stock distribution has 52 distinct executable implementations. Some
variants have separate Pascal entry units, producing 56 source units. Six
additional configured modules reuse those compiled units with different names,
keywords or resources. Examples include Prompt and WelcomeText.

These are modules required by the current BBS, not obsolete versions. Their
descriptively named templates are in `modules/resources/configured`, mapped
by `packages.json`. Each output is compiled through the same build engine.

## How does a fresh guest get the receiver?

The prepared QEMU guest has both receivers on its desktop. For your own
guest, use the ready-made MacBinary applets or generate matching source
with `Prepare-Guest.ps1`. If you generate source, transfer it into the Mac, then
compile/save it once in Mac OS 9 Script Editor as a stay-open application.
[Receiver setup](https://github.com/PublicAddressBBS/PublicAddressBBS/blob/main/environment/readme.md#deploying-modules)

The Windows host cannot start a receiver that is not running. The receiver
initiates HTTP requests; a readiness handshake confirms its version, selected
target and stopped-BBS check. Launch it manually after Deploy asks for it.
It exits at completion or failure and must not run automatically at boot.

## Can an API remove the manual steps?

The active receiver already provides the deployment transport: readiness,
inventory, package download, acknowledgement and completion use HTTP.
It does not expose a guest application-launch API while stopped.

Emulator-specific controls can send input or manage the VM, but those are not
a portable Mac OS file-installation service. We keep first installation and
receiver launch explicit rather than requiring an always-running guest agent.
Bootstrap source generation, change detection, missing-file recovery, packaging,
rollback and installation acknowledgements are automated.

## How is the Redux host version updated?

The application remains **Public Address**. The Redux release displays
`(2026) v1.1`, with `Redux by: Limping Ninja` and `2026` between the original
copyright and acknowledgements. Original credits and artwork remain intact.
These are intentional display and Finder metadata changes. The underlying
host and module ABI remain based on v1.0b4d6; the stock archive stays unchanged.

`cross-build/host-release.json` holds the release version. Run `build.ps1 Host`
with the original application's data and resource forks to produce a full
MacBinary application; see [the build instructions](COMPILING.md#host-release).
The build updates the picture, both original version-drawing paths, and Finder
version resources together. It validates the expected baseline fields and
rejects unrecognized artwork. It changes no machine instructions.

Always build from the preserved original forks, not a previously branded
output. Host installation is separate from module deployment and requires
the target BBS to be stopped. Keep the previous application for rollback.
