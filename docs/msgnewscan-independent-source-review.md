# Independent MsgNewScan source review

Reviewed `modules/ported/MsgNewScan.p` against original Main $010A–$0720,
`cross-build/out/message-navigation/MsgNewScan.asm`, the Ghidra C input and SDK
callback declarations, independently of the implementer's conclusions.

No unresolved source mismatch was found. Verified initial attach/error returns,
NEWM PushModule-before-caller-lookup, reader-owned outer state, locked outer and
unlocked inner context, every phase0/1/2/3/100/101/666/999, signed thread IDs,
security level and wrapped flag-bit indexing, cached caller across callbacks,
numeric/pointer widths and the distinct stop/exhausted cleanup paths. The
length+1 thread-name copy matches original $0624–$0630 and retains unused bytes.

The fixture originally used one shared saved-context stack for all callers while
its alternating-caller test never exited. Review requested per-caller stacks and
complete interleaved exits, plus representative malformed flag IDs. The
implementer addressed those controls. The comparison snapshots include caller
records, shared state, inner context, private slots, memory effects and host calls;
they are suitable for detecting state/lifetime differences rather than merely
checking visible strings. Native acceptance remains a separate batch stage.
