# Frequently asked questions

## Which version is supported?

**Public Address v1.0b4d6**, the newest recovered distribution in this project.
Both Dev and Prod use it. The older v0.9b9 Rev A source in `modules/original`
is retained as an explicitly outdated reference, not a supported build target.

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

Detailed archaeology, intermediate pseudocode and deployment transcripts are
kept locally. Git contains maintained Pascal, current resources and useful
regression tools. It does not package archived executable modules as replacements.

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

Run `Prepare-Guest.ps1`, transfer its generated source into the Mac, then
compile/save it once in Mac OS 9 Script Editor as a stay-open application.
The [build guide](COMPILING.md) gives the exact names and paths.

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

## What is the Redux splash credit?

The optional host artwork update adds `Redux by: Limping Ninja` and `2026`
between the original copyright and acknowledgements. Original credits and
artwork remain intact. This is an intentional cosmetic addition, not recovered
original behavior. The stock distribution archive remains unchanged.

Maintainers can reproduce the picture-resource change with
`cross-build/mpw/brand_host.py <original-resource-fork> <new-resource-fork>`.
It also accepts an AppleDouble resource companion. The output is a resource
fork, not an application: host installation must preserve the application's
data fork and all other resources, with the target BBS stopped. Normal module
deployment does not replace the host application.

## What stays historical?

`modules/original` preserves the older source kit and notices. Local archives
retain former helpers, analysis, full restoration notes and the previous Dev
environment. Only current tools and interfaces belong in the active build tree.
Removing historical files from the working tree does not rewrite Git history.
