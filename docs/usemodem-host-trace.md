# UseModem host and serial ownership trace

This trace uses the archived Public Address 1.0b4d6 FAT host, CODE 1,
`cross-build/out/host-terminal/host.raw`, and the 3,002-byte UseModem XTRN
from the same archive. Host offsets below are CODE-relative; module offsets
are XTRN-relative. The older SDK supplies names, but the production host
instructions establish actual field offsets. Its driver record is a handle
at PortData+18, unlike the older SDK's inline record.

SHA-256: host CODE 1
`7e16bce30833c0fddd711562bfd9de66b164a4812f579da177ecf4af248fc5b3`;
original UseModem XTRN
`7c353b63afcff2d592ff1238c7a7dda678fa86ae49ead926ec2b15280d1ae13e`.

## Selecting the port

UseModem reads STR 0 as a signed LongInt port index. Module $66C–682 rejects
values outside 1..NumPorts; it does not truncate the selection to an Integer
before validating. $6EA requires PortPrefs+256 = Serial (1), and $752 requires
PortData+23 = Waiting (6). It captures an already opened, idle serial port;
it does not open a new Macintosh serial device or dial a destination itself.

| Production field | Meaning and evidence |
| --- | --- |
| PortData+6 | PortPrefs handle |
| PortData+12 | EntryNum, passed to port-status refresh |
| PortData+18 | Loaded modem-driver handle |
| PortData+23 = 6 | Waiting, accepted by UseModem |
| PortData+23 = 8 | Terminal, written by constructor $45FD2 |
| PortData+23 = 14 | HangingUp2, cleanup when carrier is absent |
| PortData+23 = 16 | HangingUp4, cleanup when carrier is present |
| PortData+25 | initPort, set by lower terminal cleanup $445DA |

UseModem $7A8–7CC calls SDK slot $2F0, legacy NewTerminal, with
HasWindow=false, WindowOnTop=false, UserTerm=false. It accepts only Boolean
byte 1 as success, not every nonzero value.

Legacy NewTerminal at host $45EE4 forwards a fourth, hidden Boolean TRUE to
LLNewTerminal $45F22. NewSerialTerminal at $44F7A forwards FALSE instead.
That flag has a concrete purpose: $468BA–468D0 sends the modem driver's
**Terminal initialization string** through INITSTRING $13BE0. Driver editor
$FE06–FE18 binds driver+260 to DITL 255 edit item 5, labeled `Terminal:`;
the separate `Initialize:` string is driver+4, edit item 3. Changing the API
to NewSerialTerminal would therefore change the original behavior even with
identical visible arguments.

LLNewTerminal allocates a cleared 110-byte terminal and an 18-byte completion
record, captures the PortData handle at Terminal+20, changes port state to 8,
allocates its input/parser buffers and appends the new terminal to the host
terminal list. Terminal+38 is its one-based entry, +40 its owning ModuleID,
+43 its TermMode (TermActive=0, AskingADSP=1, OpeningADSP=2), and +51 its
UserTerminal flag. UseModem links its own 264-byte caller context through
Terminal+98 only after constructor success.

## Context and byte flow

The module saves the originating caller entry at context+0, phase at +2 and
terminal handle at +4. A caller and terminal entry are different indices in
different arrays. Tests must switch real context instead of pretending both
callbacks run as the caller.

Host pushMode $3BBAA saves mode, all 18 routing bytes, active entry, module ID
and current resource file. popMode $3BBFE restores those, including the derived
zero-based indices. SwitchToEntry $3BC66 selects routing from terminal+18 for
mode 2, caller+266 for mode 1, or the selected PortData for mode 4. The constructor
uses these routines around initialization and restores its caller's context.

UseModem $8A6 forwards caller input only with a live terminal, positive signed
available length, and Terminal.TermMode=TermActive. It switches to terminal
mode, calls SendTextPtr (slot $08, `TEXT`, offset zero), records the full caller
available count as consumed, then restores context. The host SendTextPtr
$14FAA copies caller bytes into owned output storage ($15118–15138) and passes
them through SendSerialLL $14F12 to SendSerialIOPB $149E8. The module does not
retain or free the caller input pointer. The Integer transfer length is the
low word of the available LongInt; this original limitation is retained.

On XTermIdle, module $94C switches to the saved caller and forwards terminal
input through SendANSIPtr (slot $54), then sets Terminal.BufUsed+12 to the
available count+4. The last Boolean is **botherToFilter=false**, not an ANSI
reset flag. Host $15666 tests it: true calls FilterOutANSI $1541A; false takes
$1569A–156BE, allocates output and copies the bytes without that filter. Common
output handling follows. Incoming ANSI/control bytes must therefore reach the
caller intact at this module/host boundary. Native transport and the caller's
other host output settings remain host responsibilities.

## Shutdown, callback reentry and deferred hangup

UseModem disconnect $526 clears Terminal+98 **before** EndTerminal(false),
then disposes its own context. The false is DontDisconnect, not a request to
suppress hangup. Host EndTerminal $440EA writes DontDisconnect+42 first,
marks deallocate+36, selects terminal context, and calls the owning module
with XTermEnd=15 at $4421C–4422A. An already marked terminal does not dispatch
the event again. Clearing the backlink before this synchronous callback keeps
UseModem's callback from following its retiring caller context.

A terminal-originated XTermEnd follows the other ownership path: module $9D6
locks the linked context, switches to its saved caller, emits the original
closure text, clears phase and terminal handle, calls PopModule, restores host
context, and unlocks the terminal's backlink. It does not dispose the terminal.
PopModule may change current ModuleID; tests must model that reentry.

Actual serial cleanup is deferred to LLENDTERMINAL $443A0. With
DontDisconnect=false, its serial branch $4453A calls output completion,
queries HasCarrier $1406E, sets PortMode 16 when carrier remains and 14 when
absent, refreshes port status, and sets initPort. HasCarrier reads the selected
serial PortPrefs carrier-detection selector at +1038 and obtains the configured
CTS/GPI/driver status ($1415A–14292); it is not a module-private flag. Cleanup
waits for outstanding completions, releases terminal storage and removes its
list entry. Thus a mock must not instantly return the port to Waiting or claim
EndTerminal itself has already completed serial hangup.

## Executed host probes and limits

`cross-build/tests/check_usemodem_host.py` passes **10 actual-host executions**:
legacy/new constructor success, their distinct initialization-string behavior,
terminal field/port transitions and context restoration, EndTerminal callback
ordering with nil backlink, repeated-close suppression, terminal/completion
allocation failure, and lower cleanup for carrier absent/present. Constructor,
SwitchToEntry, EndTerminal and lower cleanup run original machine code.

Memory Manager traps, status drawing, parser initialization, log setup,
push/pop storage, owner dispatch, INITSTRING's device boundary, output drain,
carrier query and terminal-list compaction are fixture boundaries. The context
snapshot preserves the production routing fields; SwitchToEntry itself runs.
Owner dispatch records event 15, owner, backlink and deallocation state; it
does not execute UseModem here. The separate original/rebuilt module harness
must execute that reentrant callback against both module binaries. These probes
are host-semantic evidence, not original/rebuilt module parity or a physical
serial/modem acceptance test. No guest or production state was changed.

Required module comparisons include invalid/boundary port selections,
nonserial and occupied ports, false/noncanonical constructor results, empty
and signed/boundary input lengths, both input directions and ANSI bytes,
multiple caller/terminal indices, callback-induced ModuleID changes,
disconnect reentry, terminal-end without a backlink, preference save/dispose,
and allocation failure. Match output, SDK arguments, context and ownership,
not merely return values.
