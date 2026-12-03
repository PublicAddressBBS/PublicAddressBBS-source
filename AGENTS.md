# Public Address restoration requirements

## Project objective

Maintain and restore the legacy Public Address BBS. Recover missing module
source as readable, documented Pascal with 100% like-for-like behavior and
logical fidelity to the original module's intent. Partial reconstructions are
work in progress, not completed restorations.

These are standing user requirements, recorded on 2026-12-02.

## Required deliverable

- Put complete, compile-ready Pascal units and their shared includes in
  `modules/ported`, using the existing single build engine and normal resource
  packaging and deployment paths.
- Assembly listings, decompiled C and Pascal pseudocode are analysis inputs.
  None is a substitute for the finished Pascal implementation. Do not report a
  missing module as restored while its implementation remains pseudocode or
  while the build merely packages its original executable.
- Preserve original resources, host ABI, calling conventions, data layouts,
  callbacks, state transitions, command parsing, output, preferences and
  multi-user behavior. Cover the whole module, not just its main entry or a
  selection of happy paths.
- Add human-readable comments explaining intent, ownership, host interactions
  and non-obvious recovered behavior. Maintain `dev-newmodules.md` with source
  provenance, original routine offsets, validation, deviations and open work.

## Recovery and validation workflow

1. Map original disassembly and resources to routines, data layouts, events,
   callbacks and control flow. Use decompiled C as a cross-check; resolve
   decompiler artifacts against the instructions and executable behavior.
2. Implement the complete Pascal flow. Compare it in multiple passes against
   both the disassembly/decompiled output and SDK/module documentation. Check
   its logic as a BBS module, including simultaneous callers and host reentry.
3. Have an independent subagent review the Pascal and SDK expectations in
   isolation from the implementer's conclusions. Resolve concrete findings,
   then validate the resulting implementation again.
4. Build with the standard engine. Execute original and rebuilt machine code
   under equivalent host conditions and compare calls, output and state.
   Exercise commands, lifecycle, callbacks, preferences, failure paths and
   memory ownership. Stubs must model the real ABI and changing host context;
   tests that bypass important callbacks do not establish their correctness.
5. Validate applicable behavior in the actual BBS, including multiple callers
   and terminal interaction. Record what was executed, what matched, and any
   remaining uncertainty. Original-only tests inform recovery but do not
   establish parity of a replacement.

## Fidelity and completion

Host tracing is a first-class restoration action. This applies to every
converted file, including previously accepted modules, as well as new recovery
work. When a parameter, flag, record field, callback, ownership rule or side
effect has unresolved meaning, trace the corresponding original host code and
its consumers. Missing SDK documentation is a reason to investigate the host,
not a stopping point. Preserving a numeric value and ABI alone does not resolve
its meaning.

Follow the value through host calls, asynchronous callbacks and state changes;
cross-check surviving symbols, resources, dialogs and SDK documentation. Record
the original host version, routine/resource offsets and evidence in the module
index or a linked trace document. Update Pascal names and human-readable
comments when the meaning is established, and correct implementation or tests
if the trace exposes a mismatch. Apply the independent-review and validation
workflow above to those findings. Preserve original behavior unless a separate
correction is explicitly authorized.

Revisit outstanding semantic uncertainties in existing conversions under this
rule. If available evidence still cannot resolve one, record the precise
question, tracing already performed and missing evidence; do not disguise it
as merely an unknown historical identifier or silently mark it resolved.

100% fidelity is the acceptance target, not a percentage to assert from a
finite test suite. Do not promise proof that the available evidence does not
support. Unresolved code paths or ABI questions mean work remains; identify
them concretely and continue working rather than treating disclosure as task
completion.

Distinguish observed original behavior from inferred intent. If they conflict
(for example, an original defect), document the conflict and any deliberate
correction. Do not silently redesign behavior or call a deviation identical.
Keep requested extensions such as ChatRoom `/help` explicit and separate from
claims of recovered behavior.

Finding a defect is not the final deliverable: complete the implementation and
validation needed to address it. Reports must distinguish source review,
original-only execution, original/rebuilt comparisons, live acceptance and
deployment. Follow the user's current deployment instructions; use the normal
receiver/restart workflow when deployment is authorized.

## Outstanding restoration

ANSISysOpChat now has a compiled Pascal implementation in
`modules/ported/ANSISysOpChat.p` and `ANSISysOpChatPrefs.inc`, installed in Prod
on 2026-12-02. Original/rebuilt machine-code tests cover keyboard callbacks,
context restoration, file operations, preferences, scrolling and lifecycle.
Live local and remote SysOp entry, typing in both directions, scrolling both
panes, native preference save/disposal and exit have been exercised with two
callers logged in. Final live readback preserves original non-code resources.
The older `docs/ANSISysOpChat.pas.txt` is historical analysis, not the current
implementation. The subsequent ChatRoom preferences pass closed the identified
editor gaps, passed independent review and original/rebuilt comparisons, and
passed native drag/autoscroll, cancellation, action save/export and two-caller
acceptance after preferences reload. The final ChatRoom Pascal build is deployed
and all prior non-code resources are preserved. See `dev-newmodules.md` for
the current batch's PASS status, exact evidence and deliberate corrections to
original defects. Broader operational testing is not unfinished restoration;
do not claim mathematical proof of exhaustive parity from finite scenarios.

SenseANSI and TelnetOut are restored in complete Pascal, independently reviewed,
and deployed in Prod on 2026-12-02. Original/rebuilt executable comparisons and
native terminal acceptance pass, with unchanged non-code resources. The module
index records original quirks retained, exact installed hashes and live evidence.
No identified fidelity gaps remain in this pair. UseModem is explicitly deferred
until last, when its serial path can be tested; do not substitute an untested
reconstruction for restoration acceptance.

Message Base / Message Base (MAIL), FlatMail / FlatMessages and
SelectFolderByType are restored in complete Pascal and deployed in Prod on
2026-12-02. Independent reviews, host semantic traces and original/rebuilt
executable comparisons pass. Native public message selection/read/help/exit
matches the original's 1,081 output bytes, with two callers exercising the
shared implementation. Native preference editing, drag reordering, cancellation
and unchanged saves were exercised; installed code matches the Pascal artifacts
and all prior non-code resources remain identical. See dev-newmodules.md and
the linked recovery documents for exact evidence, variant coverage and retained
original quirks. This batch restores the container and selectors, not the other
message command modules. UseModem remains deferred until last.

NextMsg, PrevMsg, NextNewMsg, PickThread, Post, Post Reply and DeleteMsg are
restored in complete Pascal and deployed in Prod on 2026-12-02. Independent
source/fixture reviews and 2,114 original/rebuilt execution comparisons pass.
Execution found and corrected MPW packed-Byte context layout and short-string
Copy differences; both corrections were independently reviewed and rebuilt.
Native original/rebuilt tests exercised message-base/thread creation, posting,
replying, navigation, help, message/thread deletion, nonpurge and cancellation,
with two callers. Installed readback matches compiled Pascal code and preserves
all prior non-code resources. Three normalized full message renderings and
reader help match original bytes. No identified fidelity gap remains in this
batch. See dev-newmodules.md and docs/message-command-native-acceptance.md.
Prod remains running; excess temporary windows were closed as requested.

The 25 retained-source Prod implementations (31 installed instances) now have
their production deltas merged into complete Pascal and are accepted/deployed.
Independent source/fixture review, original/rebuilt executable comparisons,
native registration/navigation/preferences, mail/editor/news, real transfers,
SMTP and durable storage checks pass. Three earlier Message Base/ChatRoom
preference-drawing corrections also pass and are deployed. Final readback of
all 34 affected files matches tested compiled code, exact Finder paths/types
and every original passive resource. Comparison reports preserve ANSI and
spacing and explicitly list dynamic-field substitutions and boundaries.
The original WriteNews uninitialized-header defect remains deliberately
preserved; its actual consumer gates are traced and verified, not dismissed
as generic padding. See dev-newmodules.md and
.pa-local/prod-restoration/validation-report.md for evidence.

Prod is running; a final level-1 Test User login and clean logout passed after
cleanup. Temporary security level 241 was removed. The user-approved daily
call limit of 200 (formerly 20) remains for manual testing; do not revert it
while that testing continues. Test accounts/mail and the isolated transfer
area remain available. Original empty News files were restored and test news
backed up; temporary services and extra windows were closed. No Git commit
or push was performed for this batch.

FileScan, Hier, MsgNewScan, SetUserDirectory, SetUserFile and Text File are
restored in complete Pascal, independently reviewed, accepted and deployed.
The final offline run passed 1,855 original/rebuilt comparisons, 35 actual-host
executions and eight packaging tests. Native comparison passes 35 captures /
11,777 exact bytes without normalization, including two callers. Native setter
choosers/save, Hier edit/drag cancellation and translated live-RAM filename
comparisons also pass. Final readback matches all six tested code hashes and
every original passive resource; temporary menu routes and Hier R are removed.
The original uninitialized-volume defect remains documented and preserved;
undefined numeric residues are not claimed equal. Host tracing resolves the
ten-character runtime keyword clamp. See dev-newmodules.md and
docs/remaining-prod-native-acceptance.md. Accepted Prod inventory is now
51 implementations across 61 files. UseModem is the sole remaining stock
implementation and is still explicitly deferred until its serial path can
be tested. The approved daily call limit remains 200.

On 2026-12-03 the user authorized proceeding with UseModem now, using mocked
serial/modem tests where possible and the best available validation otherwise.
This supersedes the earlier hardware-based deferral. Preserve the original
behavior, complete the Pascal implementation and independent review, and
distinguish executable comparisons with a modeled serial host from tests on
actual modem hardware. Do not claim physical-modem acceptance from mocks.

UseModem is now complete Pascal, independently reviewed and deployed through
the normal engine under that authorization. 920 original/rebuilt comparisons
and 10 actual-host executions pass. Tests exercise simultaneous callers,
port contention, complete byte forwarding, context changes, real reentrant
terminal-end callbacks, preferences and ownership. Host tracing resolves the
legacy constructor's Terminal initialization string, ANSI filtering Boolean,
port stages and deferred teardown. Live TCP-port rejection matches all 76
original bytes without normalization; installed XTRN matches the tested build.
Physical serial/modem interoperability remains untested. Native preference UI
was not exercised because guest mouse control was unreliable; its actual
registered callbacks passed executable comparisons and settings are unchanged.
No identified source/ABI fidelity finding remains open. All 52 stock Prod
implementations across 62 files now have restored, deployed Pascal. See
docs/usemodem-restoration.md, docs/usemodem-native-acceptance.md and the module
index for exact acceptance scope; do not describe UseModem as still deferred.
Final readback preserves every original UseModem passive resource and the
complete pretest Main Menu fork. The temporary U route is removed, receivers
have exited, and Prod is running with no callers or error entries after cleanup.

Deployment receivers must not run automatically at boot. Both old receiver
Startup Items aliases were moved to Desktop:Disabled Receiver Startup after
a URL Access Scripting type-10 system error. The revised host retains a single
listener throughout each batch and sends DONE. Start exactly one matching
receiver only after the host is waiting; the receiver stops after completion
or error and attempts bounded helper cleanup. Keep Windows desktop automation
off: use telnet and direct QMP for this guest, and inspect screenshots privately
in a subagent. The user needs their Windows mouse and desktop focus available.
