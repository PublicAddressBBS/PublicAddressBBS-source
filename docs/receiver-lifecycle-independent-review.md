# Receiver lifecycle independent review

## Explicit cleanup follow-up

Root's first native DONE test observed one request, a completed session log,
and an exited applet, but URL Access Scripting remained running without an
error log. That test did not establish helper cleanup.

The revised source now calls `finishSession` explicitly before every internal
Quit, and also from the Quit handler for external termination. Independent
source review confirms DONE/NONE, finished idle, and handled failure paths all
reach cleanup. The helper ownership flag is cleared before its single bounded
shutdown attempt, so a subsequent or reentrant Quit handler does not repeat it.
Session initialization is re-enabled only at cleanup's end. Installer guards
and the transport failure latch are unchanged.

The helper-status logger catches write errors, so a logging failure does not
skip helper shutdown. It is best-effort synchronous filesystem logging, not an
asynchronous/nonblocking logger. A completed Quit AppleEvent is still not proof
that the helper process disappeared; the native retest must observe that.
The final delta passes source review. Root reports both receiver applets compile
natively. Final native malformed-job handling passed: one request, error -2700,
shutdown completion logged, and receiver/helper absent without manual quitting.
A real original-Hier restoration passed delivery, ACK ok, DONE, automatic exit
of both processes, and exact resource equality on readback (no differences).
The final-revision stalled-server retest also passed: exactly one GET over
75 seconds without retry, guest error -1712 at 00:53:14, and helper shutdown
completion logged. Process enumeration after 25 seconds showed both processes
absent without manual quitting. No identified cleanup gap remains from these
checks; the precise Type 10 trap instruction is still unproven.
These installer checks do not establish
acceptance of any restored module. See the [recovery record](receiver-deployment-recovery.md).

A subsequent malformed-job test exposed an additional concrete cleanup defect:
Finder's presence checks reported no helper immediately after a download, while
later enumeration showed the helper still running. The final source therefore
does not gate cleanup on Finder visibility. A claimed helper receives one direct
Quit AppleEvent, bounded to five seconds. If it already exited, addressing it
can launch it again to deliver Quit; this implementation does not promise never
to relaunch an exited helper. The session assumes URL Access is exclusively used
by these deployment operations. First-download preflight and the other-receiver
guard still enumerate all Finder processes, rather than application processes.
The direct cleanup does not depend on those snapshots reflecting a just-launched
helper. Root also reports both startup aliases disabled. Earlier DONE/stall tests
in which the helper eventually disappeared do not establish that receiver-driven
cleanup ran when their helper-status log said it was not running.

Reviewed 2026-12-03: `cross-build/guest/PA Module Receiver.applescript`
and the batch transport changes in `cross-build/Build-Deploy.ps1`. This is
source review, not evidence of a successful native compile or guest run.

Two findings were corrected during review:

- Repeated Run events previously reset the busy and transport-failure flags.
  `sessionStarted` now makes subsequent Run events inert until the Quit handler
  completes cleanup. Normal quit clears this property so a subsequent launch
  can initialize again. Forced termination and relaunch still require native
  observation; persistent applet properties must not be mistaken for volatile
  process state.
- `helperOwned` previously meant only that a download had been attempted. The
  receiver could therefore quit a helper that was already running before its
  session. The first download now rejects a pre-existing URL Access Scripting
  process before claiming ownership. This rejection does not quit that helper.

The final reviewed flow retains these protections:

- Every polling cycle checks for the other named receiver before downloading.
  A collision fails closed; it does not grant both receivers use of the helper.
- A transport exception latches failure, unwinds installation, suppresses the
  ACK, and exits. It does not retry an operation whose AppleEvent timeout may
  have left URL Access work in progress.
- DONE and NONE end the session. Malformed, truncated, oversized, or unsafe job
  values fail closed. The busy flag is cleared on handled success and failure.
- Explicit cleanup only attempts helper shutdown when ownership was claimed,
  without a Finder presence gate. The helper Quit AppleEvent has a
  five-second timeout; Finder and filesystem operations have their own bounds,
  so this is not a claim that the entire quit path takes at most five seconds.
- Prod's stopped-host check and unique recursive module-path resolution remain.
  Decoded Finder filename, MODU type and PBAD creator checks precede replacement;
  rollback on a failed final move remains present.
- The host opens one listener after builds and packaging finish, retains it
  between modules and state saves, sends DONE after the last acknowledged
  installation, and closes the listener in the same finally block that releases
  the build/deploy mutex. The job/artifact prerequisites on acknowledgements
  remain. Empty batches do not start a listener.

Sending DONE successfully is not proof that the guest consumed it or that the
receiver/helper exited. Native observation must establish those outcomes.
Likewise this review identifies avoidable overlapping/background receiver
activity; it does not establish the exact internal trap that caused Type 10.

Native checks should cover normal batch completion and helper exit, failed
transport with no subsequent request, malformed-job exit, rejection of an
already-running helper without quitting it, both receiver names present,
repeated Run/reopen events, and relaunch after normal failure cleanup. Compile
the actual source on Mac OS 9 to validate its installed scripting dictionaries.

Apple's 1999 [stay-open application documentation](https://dev.os9.ca/techpubs/new/AppleScriptLangGuide/AppleScript.e6.html)
states that idle handling occurs when the applet is not responding to other
events. Idle reentry itself is therefore not asserted as the crash cause.
Apple's [timeout reference](https://developer.apple.com/library/archive/documentation/AppleScript/Conceptual/AppleScriptLangGuide/reference/ASLR_control_statements.html)
also distinguishes the sender's timeout from completion of application work.
