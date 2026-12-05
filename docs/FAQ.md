# Frequently asked questions

## Which version is supported?

This repository builds the modules for **Public Address 1.1**, the
preservation edition you can run on both Dev and Prod. If you're writing
a module, the version to look for in the Pascal is **v1.0b4d6**. That's
the newest classic host we recovered. Its module interface is the one
you'll find in `modules/ported`.

Callers will find a few additions in 1.1. ChatRoom lists its commands
when you type `/help`, the login can rotate through the sysop's welcome
screens, and the ANSI main menu shows the keys for ChatRoom, Hier Browser
and Feedback.

## How did older source become current Pascal?

The last source kit we have is v0.9b9 Rev A. The later v1.0b4d6 StuffIt
archive gave us something equally valuable for this job, a working board
with the actual modules it shipped. Where the older Pascal survived, we
compared it with the later module to find what had changed. Where the source
was missing, we followed the original 68k instructions and checked the
decompiled C against them. When a callback's purpose was unclear, we
followed it into Public Address itself to see what the host did for the module.

We reviewed the Pascal independently and ran the original and rebuilt
modules under matching conditions to compare their calls, output and state.
Some questions called for a running board, including what two callers see
in ChatRoom and what a module saves when you close its preferences dialog.
The work included terminal sessions, transfers and storage tests as applicable
to each module. If you want to make a comparison of your own, the source
repository includes the original StuffIt archive. [Stock distribution](../archives/README.md)

One limit matters if you're planning a dial-up board. We exercised UseModem's
serial exchanges with a scripted peer and its preference callbacks in tests.
A physical modem and a session in the native preferences dialog are still
untested.

## Is BBSHeaders.pas a complete v1.0b4d6 SDK?

No. The old header still has useful constants and callbacks. The difficulty
comes when you read a record the host owns. A field name in the v0.9b9
`AllGlobals`, `UserInfo` or terminal record can look perfectly sensible even
though v1.0b4d6 keeps that value somewhere else.

A new module starts with `CurrentHost.inc`, which describes the part of the
host record it needs to answer an event. It checks the signature
(`$0100B002`), reads the event at byte 152, and finds the callback table at
byte 274. The module generator puts this include in the starter for you.

If you need to go further into host state, look at the module that already
does that job. Navigation, the editor and ChatRoom use
`ProdNavigationTypes.inc`, `ProdEditorABI.inc` and `ChatRoomAPI.inc`
respectively, alongside their local declarations. Each describes the fields
recovered for that part of the board. Keep its packing when you use it.
Together these declarations cover the maintained modules. A complete
replacement SDK header remains outside what we've recovered.

## Why do 57 Pascal entry units produce 62 module files?

You'll see the reason in Finder. **Main Menu** and **Prompt** have their
own names and settings, but they both run code from `MainMenu.p`. The
build compiles that unit once and packages it with each set of resources.

The stock board shipped 52 distinct executable implementations. Some
variants have their own Pascal entry unit. In 1.1, **WelcomeText** has
one too, because the login can choose a numbered greeting. Five additional
configured packages bring the 57 entry units up to 62 installed module
files. The names and corresponding resource templates are in
`modules/resources/packages.json` and `modules/resources/configured`.
[Installed module list](../dev-newmodules.md)

## How does a fresh guest get the receiver?

On the prepared QEMU disk, look on the desktop for **PA Module Receiver**
(Dev) and **PA Prod Receiver**. If you set up your own guest, expand the
supplied MacBinary applets on the Mac. You can also use `Prepare-Guest.ps1`
to generate AppleScript for a different address, then compile it in Mac OS 9
Script Editor and save it as a stay-open application. [Receiver setup](COMPILING.md#fresh-mac-os-9-guest)

## Can an API remove the manual steps?

You still need someone at the Mac to open the receiver. The applet makes
the connection back to Windows, which is why you start Deploy first.
When you see `Host listening on port`, quit the BBS you're updating and
open its receiver. Keep the applets out of Startup Items.

From there the two sides use HTTP to agree on the target and confirm the BBS
is closed. The receiver locates the installed modules, downloads any packages
the board needs, saves the files it replaces and reports back to Windows.
It quits when the batch ends. To launch it remotely from cold, you'd need
control of the emulator or another program already running on the Mac.

## Where does the version on the splash screen come from?

The release number belongs to the Public Address application. The splash
keeps the original art and credits. Limping Ninja's preservation credit
appears between the copyright and acknowledgements. Finder's version
and the release on the splash come from `cross-build/host-release.json`.

For a new release, run `build.ps1 Host` with the original v1.0b4d6
application's data and resource forks. It checks the original artwork
and version fields, then updates the picture, both places that draw the
version, and the Finder version resources. The executable instructions
and the v1.0b4d6 module interface carry over from the original application.
The resulting MacBinary file is ready to expand on the Mac after you quit
the BBS and save the previous application. [Building a host release](COMPILING.md#host-release)
