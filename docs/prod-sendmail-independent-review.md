# SendMail independent review

Reviewed original production disassembly against SendMail.p, SendMailSMTP.inc,
the scoped mail ABI, and check_prod_mail_sendmail.py. This review concerns code
fidelity and executable host fixtures; it is not native acceptance or deployment.

## Finding and regression

The main active event captures a caller, but newly added explicit
`OnlineUsers^^[ActiveEntry]` helper arguments in stages 10, 14, 15 and 16
reselected a caller after host callbacks. A stage-14 ClearPrompt callback that
changed ActiveEntry from 1 to 2 made rebuilt code write the protocol prompt
into caller 2; original code wrote caller 1. This was reproduced against both
executables and reported to the implementer for correction. The independent
fixture now retains regressions for local-file selection after output,
protocol prompt after ClearPrompt, and queue selection after ClearProtoInfo.

## SMTP review

The original terminal callback captures terminal data at $238E..$2392 and its
mail state at $239E..$23A4. It rereads the captured terminal's private handle
for final unlock at $2A16..$2A1E. It must not switch that unlock to the currently
selected terminal. Conversely, the failed-response EndTerminal calls select
the current terminal. The implementation preserves this distinction.

The terminal-open continuation uses captured caller/current ModuleID for the
new terminal's private handle ($2290..$22BC), but saves the then-current
ActiveEntry as savedCaller ($22DE..$22E2). Seven additional machine comparisons
pass for terminal callback context changes, terminal-private handle replacement,
and successful terminal opening with changed ActiveEntry/ModuleID. Assertions
ensure the callbacks ran, the expected phase advanced, and the correct private
handle was unlocked.

The response reader stops at LF or 254 bytes, refreshes its activity tick for
each consumed byte, and checks timeout only when the terminal buffer length is
nonpositive ($23A6..$247E). Response acceptance checks length >=3 and the first
two digits; it does not enforce full SMTP reply codes. Phase 12 marks delivery
but terminal-close event 15 separately clears active. Original framing at
$674..$782 duplicates a period immediately before CR/LF, and appends a final
dot only for an existing CRLF ending. The resize-before-terminator-write quirk
is documented and preserved; this review does not endorse redesigning it.

The fixture observes sent body bytes, terminal data/cursors, complete private
state, prompts/autoaccept records, write headers, daily counters, queued file
records, lock/unlock and disposal events. Real connect/disconnect events are
used. The upload transfer-info field accessed by the module is TransFailed byte
152; it does not use the old SDK queue-count/array offsets found incompatible
during the Trans review.

Independent additions: `cross-build/tests/check_prod_mail_sendmail_review.py`.
The implementer captured the active caller once and changed these helper
arguments to use it. Standard build produced 10,652 code bytes. All ten
independent comparisons now PASS, including the three previously missing
main-event reentry cases. This concrete finding is closed. The main fixture's
full rerun and native acceptance are tracked by the implementer/root agent.
