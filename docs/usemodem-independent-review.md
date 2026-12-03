# UseModem independent review

Review date: 2026-12-03. This review was performed separately from the Pascal
implementation and main fixture authors. The inputs were the archived
v1.0b4d6 UseModem XTRN 42, its full instruction listing, analysis-only Ghidra C,
`modules/ported/UseModem.p`, the archived SDK declarations carried in
`modules/ported/BBSHeaders.pas`, and the modeled executable fixture.

## Source and ABI review

The complete event dispatcher and both registered preference callbacks were
checked against original instructions, not merely the decompiler. The initial
source review missed the ShowWindow trap mismatch below;
the main executable fixture identified it before acceptance.

- Original `$0280/$02C6`: optional STR 0 reads, occupied-string copies,
  create/resize and changed/write/release order agree. No new allocation error
  recovery was introduced where the original lacks it.
- `$035A/$0398/$0422`: disposal clears visibility/unlocks only the owned dialog;
  close reads the owned dialog's item 2 but removes the supplied dialog; host
  registration uses real close/disposal callbacks, no event callback, and false
  Return-as-OK. Existing-window selection and Geneva 9 agree. The original
  `$04DA` trap is ShowWindow (`$A915`), whereas the first Pascal revision used
  SetPort (`$A873`). The main executable fixture caught this mismatch.
  A subsequent attempted correction changed ValidRect to InvalRect; this
  independent review caught that regression against the actual MPW
  MacWindows.p declarations: InvalRect is `$A928`, ValidRect is `$A92A`.
  Thus the required sequence is ShowWindow, DrawDialog, ValidRect.
  The corrected normal-engine build passed the final independent comparisons.
- `$04F0/$0526`: private allocation is exactly 264 bytes. Caller termination
  clears terminal refCon before EndTerminal, passes HoldConnection=false, and
  resolves the caller's private slot again before disposing it.
- `$0654`: signed LongInt port bounds, serial kind byte 1, waiting mode byte 6,
  and exact constructor return byte 1 agree. In particular generic Boolean
  truthiness would change noncanonical return behavior; the Pascal preserves it.
- `$085A–$089C`: the terminal table/count and current caller-private slot are
  resolved after host calls. Owner records current ActiveEntry.
- `$08A6/$094C`: forwarding preserves cached caller/terminal record pointers
  across context switches; it passes low-word lengths, then reloads full
  available counts after the send callback to acknowledge consumption. The
  terminal-mode check is exactly zero, not merely canonical false.
- `$0932/$09CA/$09D6`: unlock reloads the original slot/refCon. Terminal ending
  clears phase/link before PopModule, restores mode afterward, and leaves
  terminal ownership/disposal to the host. Unsupported events/phases are inert.

The SDK agrees on the NewTerminal/EndTerminal, SendTextPtr/SendANSIPtr and
SwitchToEntry argument order and callback slots. SDK record source is not a
license to substitute modern packing: original byte/word offsets control the
replacement. The host's callback and port semantics are traced separately in
`usemodem-host-trace.md`. Independent spot checks of the actual host listing
confirm the Terminal initialization string at driver+260 (`$468BA–$468D0`),
the no-filter SendANSIPtr branch (`$15666/$1569A–$156BE`), and synchronous
owner event 15 dispatch in EndTerminal (`$4421C–$4422A`). This resolves the
misleading earlier description of the SendANSIPtr Boolean as a reset flag.

## Fixture review and independent execution

The main fixture invokes the original or normal-engine rebuilt XTRN through
its real entry, and executes registered preference callbacks. It models
PushMode/PopMode context changes rather than treating them as inert calls.
Resource saves inspect the actual changed resource bytes. Callback arguments
are decoded from the Pascal stack, with Boolean bytes in the high byte of
their stack words. Compiled code is loaded from the packaged Pascal artifact.

`cross-build/tests/check_usemodem_independent.py` adds independent scenarios
using the shared emulator/host boundary implementation. It exhausts all 256
constructor-result bytes and all 256 terminal-mode bytes, checks signed
32-bit available counts and low-word forwarding, changes available counts
inside the send callback, relocates code between events, relocates unlocked
private state, and relocates byte-buffer handles. Its trap audit compares
private-state lock/unlock/disposal identity as well as the main snapshots.

The final artifact passed **541 independent original/rebuilt comparisons**,
including unrelated-dialog disposal, preference visibility and A4 restoration,
and a PopModule-induced private-slot change before HUnlock. The tested XTRN 42
SHA-256 is `aba7582aa4944c633b232f9c6c42e0f4e8d8ea4e3c338e0cf65d9e5f0b1bf724`.
The containing MacBinary artifact SHA-256 is
`ca7f5b6e83c417781bacab3a03c4bbe67b27ec04a3496700774ecd629f35282e`.
Results and the code identity are recorded in
`cross-build/out/usemodem/independent-comparison.json`. This
suite shares the emulator with the main suite; it is an independent scenario
and source review, not a second independently implemented 68k emulator.

The main fixture's final additions were also independently reviewed: competing
callers cannot capture an already terminal-owned port; two interleaved bridges
use different caller and terminal indices and preserve context; scripted peer
responses cross event boundaries and preserve all 256 byte values. EndTerminal
executes real nested module event 15 after detachment, using a separate stack
and restored CPU/host context. The host-only fixture was independently rerun:
**10 actual-host executions pass**. Its OS and driver boundaries remain mocks.
The host test reads CODE 1 directly from the archived Public Address (FAT)
resource companion and pins SHA-256
`7e16bce30833c0fddd711562bfd9de66b164a4812f579da177ecf4af248fc5b3`.
That input was verified byte-identical to the earlier generated host.raw;
the test no longer requires that ignored analysis artifact.

No identified source or fixture fidelity finding remains open after these
corrections. The batch's main comparison report and native acceptance record
provide their separate execution/deployment status.

## Limits

Modeled comparisons establish behavior at the host callback boundary. Counts
whose low word exceeds signed Integer range intentionally probe instruction
semantics; they are not assertions that the production host supplies buffers
that large. No physical UART, modem, line signaling, telephone network or
actual guest terminal acceptance was performed by this reviewer. Native
acceptance/deployment evidence belongs in the batch's separate record.
