# Remaining Prod restoration: independent review record

The six Pascal implementations and offline validation are complete. This
document records source and executable review; subsequent paired native
acceptance and final deployment/readback also pass, recorded separately in
[the native acceptance record](remaining-prod-native-acceptance.md).

## FileScan

Independent reviewer: root, separate from the implementation agent.
Reviewed Pascal and executable fixture against original XTRN 42 ($001C-$0082).
The compatibility signature and event-six gate match. PopModule precedes the
type lookup. The $0414 callback receives `TRNS` and an output word; the Boolean
result controls whether $0344 receives `NEWF`, nil, zero and that module ID.
Failure leaves the ID unused. The fixture changes caller/module during Pop,
checks complete call order/arguments, and includes rejected signatures/events.
No source discrepancy found. The implementation agent reports 552 passing
original/rebuilt cases and unchanged passive resources.

## Text File

Independent reviewer: root, separate from the implementation agent.
Reviewed Pascal against the entire original XTRN 42 ($001C-$0104) and the
19-byte pause string at $010E. The two longword phases, cached user pointer,
re-read ModuleID, filename/directory/volume fields, pause gate and Pop order
match. The abort byte must be compared with exactly one, not generic nonzero.
Executable testing subsequently caught the MPW unpacked-byte load issue; the
implementation now uses a packed byte record. Review requested reentry cases
at DoCR, ListTextFile and PausePrompt plus noncanonical abort bytes.

## MsgNewScan

Root's initial review checked every state branch against $010A-$0728 and
flagged the no-new-message newline order. Its original format differs from
the scanning notice. Executable comparison confirmed the finding and the
implementation was corrected. The implementation's own fixture additionally
found literal alignment bytes outside Pascal string lengths, and a full-size
Str255 assignment overwriting a thread-title buffer tail. Those are corrected;
the final independent reviews and executable suites pass 661 primary and 18
independent cases. See [MsgNewScan review](msgnewscan-independent-source-review.md).

## Packaging

The archived Text File XINF contains `HIERSHOWTEXT` (12 bytes). The build engine
previously rejected preserved keywords longer than the old SDK's string[10].
Validation now checks the serialized string against its actual resource size;
it neither truncates nor rewrites archived metadata. Newly generated legacy
metadata retains the existing ten-character limit. Eight packaging tests pass,
including the real archived keyword and malformed/truncated-resource controls.

## Hier preferences

Root implemented HierPrefs.inc, HierPrefsTypes.inc and HierDrag.inc, so root's
own execution tests are not an independent source review. All 44 original/
rebuilt cases pass, including exact resource bytes, dialog fields, command-list
changes, registered drag callbacks, chooser accept/cancel, and file-creation
failure paths. A separate agent reviewed the source and fixture and added 60
passing adversarial cases. See [independent preferences review](hier-preferences-independent-review.md).

## Hier runtime and path setters

Separate independent reviews found and resolved concrete implementation
differences: Hier's per-entry alias/volume reset, exact Boolean condition gate,
and strict callback-pointer comparison; setters' resource string overcopy,
signed-byte length in the first attempted fix, and empty-root path simplification.
The final [Hier runtime review](hier-runtime-independent-review.md) and
[setter review](user-path-setters-independent-review.md) have no open findings.
The [host trace](user-path-and-hier-host-trace.md) executes the actual registered
host routines to resolve volume ownership, file type defaults and conditional
output semantics.

## Frozen offline result

The normal engine rebuilt the six selected units. The final consolidated run
passed 1,855 original/rebuilt comparison cases, 35 targeted actual-host
executions and eight packaging tests. Source and artifact hashes remained
unchanged during the run. All six Finder names/type/creator values and passive
resource sets match the captured originals; each executable comes from Pascal.
See [.pa-local/remaining-prod/validation-report.md](../.pa-local/remaining-prod/validation-report.md)
and its structured offline-validation.json for exact suites and frozen hashes.
Both later gates pass; see the linked native acceptance record for their separate evidence.
