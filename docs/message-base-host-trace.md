# Message Base host trace

Host: original Public Address (FAT) v1.0b4d6, CODE1, retained as
`cross-build/out/host-terminal/host.raw` and `host.asm`. Offsets below are
relative to CODE1. The procedure table starts at host A5+$199C; registration
around $1FF74–$2004C resolves the services absent from the older SDK.

## Shared context ownership

Slots $043C/$0440 are **PushUserDirVars** ($18BD2) and **PopUserDirVars**
($18C18), not start/end filtering. Each resolves the current caller from
A5+6454 and user table A5+6312. Push copies the four-byte shared context handle
at user+3736 into the stack handle at user+3740. Pop restores those four bytes.
The filter hook at user+2718 is saved and restored separately by Message Base.
This establishes nesting ownership: a child context temporarily replaces the
parent context, then the host stack restores the parent on return.

Generic PushData ($3BAD8, slot $0450) takes data pointer, LongInt byte count,
stack Handle; it grows the handle and appends the bytes. PopData ($3BB34,
slot $0454) takes the same arguments, copies the last count bytes to the
pointer and shrinks the handle, returning Boolean true. Underflow logs an
error and returns false without restoring bytes. These services are also used
for the one-byte conditional suppression stack at user+3044.

## Message index and quick-scan fields

BuildMsgNumIndex ($24872, SDK slot $01A8) takes ConfHand, threadID word,
var LongInt count; returns a Handle. It loads the conference, clears count,
seeks the index file (conference+132 reference) to zero, and reads 26-byte
records. Matching record+4 thread IDs append the **one-based physical record
ordinal** to the result. It returns nil when no records match, moves a nonnil
result high, and leaves handle ownership to the caller. A conference-load
error returns nil before count is initialized. Allocation/resize errors are
not handled in this release.

Consequently Message Base shared+592 is an array of physical message numbers,
+596 is the selected visible-list index, +600 is the selected physical message
number, and +604 is the matching count. Calling +600 a persistent unique ID
would imply a stronger identity guarantee than the host supplies.

LoadMsgQScan ($2169E, SDK slot $0118) takes conference, LongInt user number,
threadID. It obtains a cached thread scan-file reference through GetQScanRef
($215E4), seeks `(userNumber-1)*4`, reads a four-byte value and returns it.
Missing references and unsuccessful reads return the initialized zero.
SaveMsgQScan ($2174C, slot $011C) takes those arguments plus LongInt QScan,
creates a missing scan file when needed, extends gaps with zero bytes and
writes the four-byte user slot; its Boolean result reports successful write.

ReadMessageByNum ($20A54, slot $00E8) is the important consumer: it seeks
`(physicalMessageNumber-1)*26`, reads the index record and loads the text from
record+0. On successful text load, $20AF6–$20B00 raises var QScan to the maximum
of its old value and record+6. The same record+6 is copied to header+198.
Thus shared+588 is the highest-read quick-scan sequence, not a visible row or
physical index number. Header date is +202, corresponding to shared+210.
The SDK declarations in BBSHeaders.pas agree with these argument layouts.

## Message deletion contract

`ToggleDeleteMsg` (slot `$013C`, CODE1 `$23734–$2391E`) takes a conference
handle and a physical message number. It seeks to `(number-1)*26+4` in the
index and reads the two-byte thread field. Bit 15 marks deletion: the host
flips that bit, adjusts the thread's message count at +86 and conference's
count at +44, and writes the thread field back. This is a reversible index
marker, not immediate removal of message text. The Boolean return reports
successful index writing; errors are also passed to the host error logger.

The original DeleteMsg module captures that Boolean at XTRN `$0266` but
does not branch on it. It prints its deletion message, moves the visible
selection back one entry, and requests a reload even if the host reports
failure. This is observed original behavior to preserve in the conversion,
not evidence that deletion succeeded. The original module also rebuilds its
shared index before asking for confirmation and again when confirmation
returns, so the physical selection used for deletion is resolved after that
second rebuild.

## Variable filtering

- Slot $0448: AddStringToListText, $5394C. Takes a Pascal string, applies current
  width/alignment/truncation/indent state, appends synchronously to the active
  filter output. String-filter mode appends to A5+3812; output-handle mode
  appends to user+2776 and updates its used length at +2784.
- Slot $044C: $53AFC, pointer plus LongInt byte count. Appends text synchronously,
  handling lines and the same alignment/indent state. It does not retain the
  module's text pointer after return, so locking it only across this call is
  the original lifetime requirement.
- Slot $0458: HandleNumericIfVar, $54B00. Takes a string and LongInt value;
  returns whether it recognized a numeric comparison. On a false comparison
  it sets current filter user's +2769 suppression byte. A true return means
  recognized syntax, **not** that the comparison is true. The function does
  not push/pop the conditional stack itself.
- StandardVarFilter, $54E08–$5667E, takes no arguments and uses the active filter
  user at A5+3802. Token text is user+2788; suppression is +2769; conditional
  stack is +3044. An IF pushes the current suppression byte ($54E8E), including
  when the outer condition is already suppressed. ELSE restores/tests the
  enclosing state ($5535E onward), so forwarding tokens while suppressed is
  necessary for nested conditions to remain balanced.
- The streaming parser invokes user+2718 without arguments at $542AE after
  consuming a closing brace. It temporarily sets the current module context
  from user+902 and restores it after callback. Therefore a module callback
  must resolve its own saved module slot rather than assume host.moduleID
  still names the parent module.

These findings were sent directly to the runtime implementer for Pascal
names/comments and host-fixture corrections. This is source tracing, not a
claim that the whole host was reimplemented or exhaustively executed.
