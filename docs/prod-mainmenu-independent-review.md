# Independent MainMenu review

Reviewed MainMenu.p, MainMenuPrefs.inc, MainMenuDrag.inc and the runtime/native
callback fixtures against original production disassembly and the preserved
Dev/Prod audit. Review was performed by the navigation restoration agent.

Concrete finding: drag drawing used patXor/patCopy (10/8), whereas original
PenMode calls push srcXor/srcCopy (2/0): $12DE, $13C0, $13D8, $1444, $145C,
$14A0. The implementation owner corrected these constants and added graphics
operation comparison to the native callback fixture. The owner reran all49 graphics-aware preference comparisons: PASS. Prior
resource/list equality alone missed this.

Source review corroborated PMPT794+514 rows, LNKS100 rows, rule comparison4,
keyword86 and push98; all13 matching operations; exact1 case sensitivity for
string equality/prefix/suffix; arbitrary byte flag passed to TextSearch; original
suffix indexing quirk; access gate before matching; current private handle and
module index after PromptUser; first matching rule; unconditional PopModule on
link error; persistent default resources and archived literal trailing bytes;
subordinate dialog save/cancel, row editing/deletion/reordering and autoscroll.

Additional independent original/rebuilt execution passed78 runtime edge cases:
all13 operators over signed32 extrema, empty patterns, one-character matches,
long suffix inputs, match-case255 and push2. Twelve additional native preference
comparisons passed for both rule/choice dialogs and field lengths0,1,11,80,81,255.
Existing fixture snapshots include full caller state and resources. The host
AutoAccept/ClearPrompt integration runs the original host consumer and checks
borrowed PMPT choice pointers. The fixture user property follows ActiveEntry;
therefore both callers receive their intended inputs in its two-caller scenario.

No further Pascal discrepancy was found in this bounded independent pass.
Native BBS acceptance and deployment are separate evidence owned by the parent.

## Follow-up review of the same defect in accepted modules

The owner found the same constants in MessageBasePrefs.inc and ChatRoomPrefs.inc.
Independent raw checks confirm MessageBase $FFC/$10DE/$10F6/$1162/$117A/$11BE
and ChatRoom $32FE/$33E0/$33F8/$3464/$347C/$34C0 push2/0. Their change to
srcXor/srcCopy is correct. The strengthened graphics fixture also exposed
ChatRoom DrawEditorList: original $2572 uses dialog+24 visible region, then
$2580/$258A/$2594 expand top-1/bottom+1/left-1 and preserve right. The correction
matches those instructions and preserves GetPort/SetPort/restore at254C/2552/25A4.
This bounded source review passes; executable reruns are owned by the implementer.
