# UseModem restoration

UseModem lets a caller take an idle, configured serial port and use it as a
terminal. It reads the port number from `STR ` 0, asks the host to create a
terminal, and forwards data in both directions until either side disconnects.
It does not parse Hayes commands or implement a serial driver itself. The
caller can send modem commands through the terminal that it opens.

The complete implementation is [UseModem.p](../modules/ported/UseModem.p),
built through `Build-Deploy.ps1 -Target prod -Module UseModem -BuildOnly`.
Its passive resource template preserves the original dialog, edit-item list,
icon, default port string and XINF metadata. No archived executable is used
as its implementation.

## Provenance and routine map

The input is the stock v1.0b4d6 `Modules:UseModem` AppleDouble resource
companion. Its 3,002-byte XTRN 42 has SHA-256
`7c353b63afcff2d592ff1238c7a7dda678fa86ae49ead926ec2b15280d1ae13e`.
The final Pascal XTRN 42 contains 3,090 bytes, SHA-256
`aba7582aa4944c633b232f9c6c42e0f4e8d8ea4e3c338e0cf65d9e5f0b1bf724`.
Its containing MacBinary artifact `cross-build/out/usemodem/UseModem.bin`
has SHA-256
`ca7f5b6e83c417781bacab3a03c4bbe67b27ec04a3496700774ecd629f35282e`.
The MacBinary hash identifies the complete package, not just its executable.

| Original offset | Recovered responsibility |
| --- | --- |
| `$0280` | Read the optional port-number string. Copy only its length byte and occupied characters; leave resource ownership with the Resource Manager. |
| `$02C6` | Create or resize STR 0, copy the selected string, mark it changed, write it, and release it. |
| `$035A` | Dispose preferences; unlock the module and clear the visible flag only for its own dialog. |
| `$0398` | Read edit item 2, save the port preference, and ask the host to remove the dialog. |
| `$03EC` | Main event dispatcher and serial-terminal bridge. |
| `$0422` | Preferences: reuse an existing window or create DLOG 128, register actual close/disposal callbacks, and populate its edit field. |
| `$04F0` | Allocate the zeroed 264-byte caller-private state on connection. |
| `$0526` | Caller disconnect: clear the terminal's private owner before EndTerminal, then dispose the caller-private handle. |
| `$05DC` | Active caller dispatch and state-handle lock/unlock. |
| `$0654` | Phase zero: parse port preference; validate range, kind and availability; create the terminal or print the original error. |
| `$08A6` | Phase one: forward caller input to an active terminal and acknowledge the consumed bytes. |
| `$094C` | Terminal input: switch to the owning caller, send data without ANSI filtering, acknowledge consumption, and restore context. |
| `$09D6` | Terminal end: notify the owning caller, reset its phase/terminal link, pop the module, and restore context. |

Raw code, full instruction listing and Ghidra C analysis are retained locally
under `cross-build/out/usemodem-recovery`. The analysis-only Ghidra copy replaces
unsupported A-line traps with NOPs to expose control flow. Its synthesized
stack parameters and apparent Resource Manager results are therefore not
authoritative. The original instruction listing controls trap semantics,
Pascal cleanup and callback ABI. Main event branches, signed port bounds,
byte tests and exact constructor-result tests were cross-checked against both.

## Caller and terminal state

The private allocation retains the original 264-byte layout: owner word at 0,
phase word at 2, terminal handle at 4, and an unused Str255 at 8. Phase 0 attempts
to open the configured port. Phase 1 forwards input. Other phase values do
nothing. The phase remains zero when opening fails; popping the module does
not dispose its connection-owned private state.

Port bounds are checked as a signed LongInt against 1 and the host's signed
port count. PortPrefs kind byte 256 must equal exactly Serial (1); PortData
mode byte 23 must equal exactly Waiting (6). The constructor is the legacy
`NewTerminal` callback at `$02F0`, with all three visible Boolean arguments
false (`HasWindow`, `WindowOnTop`, `UserTerm`). Only return byte 1 is success, preserving the original treatment of
other nonzero values. This is not interchangeable with the newer serial-only
constructor: its hidden legacy flag sends the modem driver's Terminal
initialization string. See the [host trace](usemodem-host-trace.md) for
constructor evidence and port ownership.

After construction, UseModem takes the last terminal in the host's current
terminal array and puts its caller-private handle into terminal offset 98.
It records the current caller index as owner. The array/count and caller's
private slot are read after host calls, matching the original reentry order.

Forwarding tests positive available-byte counts and requires terminal TermMode
byte 43 to be TermActive (0). PushMode/SwitchToEntry/PopMode temporarily change
ActiveEntry from a caller index to a terminal index, or the reverse. The
original cached record pointers are retained through that switch. Caller input
uses SendTextPtr with `TEXT`; terminal input uses SendANSIPtr with
`botherToFilter=false`, which bypasses the host's FilterOutANSI and copies the
bytes unchanged (host `$15666`, false branch `$1569A`–`$156BE`).
Both pass the low word of the available LongInt as the byte count, but copy the
complete available LongInt into the consumed count afterward. This potentially
surprising width difference is preserved rather than redesigned.

Caller disconnect clears terminal ownership before invoking EndTerminal with
HoldConnection=false. Terminal-end notification leaves disposal to the host,
clears the caller's terminal link and phase, and exits the module. Private
slots are not silently nulled after disposal; the host owns their removal.

## Output and preferences

The four opening errors are `Invalid port!`, `Not a serial port!`,
`That port is busy...` and `Unable to open port...`. Each has the original
CR/LF/LF prefix and suffix. Success prints `Modem ready : ` with CR/LF/LF before
and CR/LF after. Connection loss preserves the original color tokens, spacing
and line endings.

The preference window uses Geneva 9, edit item 2 and the original resources.
After filling the edit field, it calls ShowWindow, DrawDialog and ValidRect
in that order. The original final trap is `$A92A` (ValidRect); InvalRect is
`$A928`. Independent review checked the actual MPW MacWindows interface to
resolve this distinction.
It has no module-specific event handler and does not register Return-as-OK.
The real registered close callback saves the string; the real disposal callback
handles unlock and visible state. A missing preference reads as an empty string;
the saving path creates it. Allocation/resource errors are not silently repaired
with new behavior absent from the original.

## Validation status

The source compiles through the normal engine, and all five passive resource
objects compare exactly to the original, including names and attributes.
The [independent source/SDK and fixture review](usemodem-independent-review.md)
is complete, with no identified fidelity finding remaining. Its final
**541 original/rebuilt executable comparisons pass**. These cover all 256
constructor-result bytes, all 256 terminal-mode bytes, signed input counts,
handle/code relocation, changing host context, real registered preference
callbacks and memory ownership.

The main suite passes **379 original/rebuilt comparisons**, including competing callers,
two interleaved bridges and a scripted peer with all 256 byte values. The
fixture invokes the actual nested module terminal-end event during teardown.
The report is `cross-build/out/usemodem/comparison.json`.

The [host trace](usemodem-host-trace.md) resolves the constructor flags, modem
initialization, port ownership, terminal mode, filtering and teardown. Its
**10 actual-host executions pass**, running original host instructions with
mocked OS, UI and serial-driver boundaries. These are separate from the
original/rebuilt module comparisons.

From the project root, reproduce the build and comparisons with Python 3.10+
and Unicorn 2.1.4 installed. The original v1.0b4d6 archive must be extracted
under `extracted/PA-BBSv1.0b4d6`, as described in the archive index; originals
are analysis inputs and are not included in the Git repository.

```powershell
& ./cross-build/Build-Deploy.ps1 -Target prod -Module UseModem -BuildOnly
python -B cross-build/tests/check_usemodem.py
python -B cross-build/tests/check_usemodem_independent.py
python -B cross-build/tests/check_usemodem_host.py
```

Source conversion, independent review and the executed mock comparisons are
complete. The normal receiver installed the tested build. The native TCP-port
rejection matches all 76 original bytes, including ANSI and line endings;
installed code matches the tested XTRN hash. See the separate
[native record](usemodem-native-acceptance.md) for readback and cleanup.
Native preference UI was not exercised because guest mouse control was
unreliable. Its actual registered save/disposal callbacks passed executable
comparisons, and the installed setting remains unchanged.

The user explicitly authorized mocked serial validation where hardware
cannot be exercised. No physical UART, modem,
telephone line or network was tested; the mocked peer establishes callback,
byte-flow and state behavior, not physical-device compatibility. This hardware
boundary does not hide an identified unresolved Pascal or host-ABI question.
