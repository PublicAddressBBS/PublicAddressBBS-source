# NewTCPTerminal: additional V1 Boolean

The first Boolean is **use Telnet protocol**, not a window or ownership flag.
`useTelnetProtocol` is a recovered descriptive name; the author's original
Pascal identifier is not available. Its behavior is established by the host.

Source: `extracted/PA-BBSv1.0b4d6/PA-BBSv1.0b4d6/Public Address (FAT).rsrc`,
`CODE 1`. All addresses below are offsets in that resource. Retained routine
names in the executable identify NewTCPTerminal, ParseTelnet and
PrepareToSendTelnet. Local full disassembly is in
`cross-build/out/host-terminal/host.asm`; that ignored output is not source.

## Parameter and state flow

`NewTCPTerminal` begins at `$44FBC`. Its Pascal frame has userTerm at A6+8,
windowOnTop at +10, hasWindow at +12, the additional Boolean at +14, socket
at +16, address pointer at +18 and Boolean result at +22. Booleans occupy
two-byte argument slots. Return cleanup removes 14 argument bytes.

| Host instruction | Effect |
| --- | --- |
| `$45030`: `move.b 14(a6),108(a2)` | Stores the additional flag in the terminal record. |
| `$455EC`: `move.b 14(a6),114(a2)` | Also preserves it in the asynchronous connection request. |
| `$455F2–$455FC` | Passes address, request and completion callback to hostname lookup. |
| `$41E0A`: `move.b 114(a2),108(a1)` | Successful TCP completion restores the flag to the terminal before clearing its busy flag. |

## Receive and send consumers

At `$46A4C`, the TCP terminal receive path tests terminal byte +108.
False branches to `$46ABC`, which copies received bytes directly into the
terminal input buffer. True calls `$6211A` (`ParseTelnet`) at `$46A72` and
copies the returned application data instead. That parser recognizes IAC
(`$FF`), escaped IAC, and option/subnegotiation commands; protocol bytes are
handled by the host rather than delivered as ordinary module input.

At `$14F40`, the output path tests the same terminal byte. When enabled it
calls `$628C8` (`PrepareToSendTelnet`) at `$14F7C` before the raw send.
That routine duplicates literal `$FF` bytes for Telnet transport. False
bypasses this preparation. Thus the flag selects Telnet-aware TCP versus
unprocessed TCP data at these host boundaries; it is unrelated to ANSI
screen-control parsing.

## Native UI cross-check

The native TCP-open dialog reads checkbox item 9 at `$420B0–$420BE` and
stores its Boolean into the same request byte +114 at `$420C0`.
Archived `DITL 140` item 9 references `CNTL 212`, which labels that control
**Use Telnet Protocol**.
This independently corroborates the meaning inferred from the two consumers.
The terminal menu also gates its Telnet-options item using byte +108 at
`$448EA–$44922`.

## Effect on the recovered module

Original TelnetOut and restored Pascal both pass
`true, false, false, false`: Telnet protocol processing enabled, no terminal
window, no bring-to-front request, and no SysOp typing terminal.
The recovery already passed the correct flag; resolving its meaning requires
only a parameter-name/comment clarification, not a behavior change.

An independent reviewer verified the argument mapping, asynchronous copy,
both consumers and the DITL-to-CNTL reference. The standard build after the
clarification produced exactly the already-deployed XTRN SHA-256
`2d58f67d058ece2953d785085dd7e56e7f6b53cdd528b26bbecf926b1affc535`.
The TelnetOut original/rebuilt regression suite passed again. No deployment
or restart was needed for this documentation-only clarification.
