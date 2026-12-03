# Production Main Menu and Prompt restoration

The two production module instances use the same executable. Their LNKS and
PMPT resources differ and are packaged independently by the standard build
engine. The preserved v0.9 source used MNUK, an incompatible earlier design;
this implementation reconstructs the complete production engine in MainMenu.p,
MainMenuPrefs.inc and MainMenuDrag.inc. Canonical resources come from the
archived Main Menu. No original executable is packaged as the replacement.

## Original routine map

Offsets refer to the v1.0b4d6 Main Menu XTRN 42, 14,000 bytes. ASM and Ghidra C
cross-check artifacts reside under `.pa-local/prod-delta-audit/navigation`.

| Original offset | Pascal responsibility |
| --- | --- |
| $045A/$04E4/$0518 | ASCII uppercase and numeric conversions |
| $0548/$0576/$05B8 | Item rectangle/procedure and list repaint |
| $0620/$06C8 | Choice/rule row descriptions |
| $0DCE | MoveAfter, preserving order and updating affected rows |
| $1290/$14E0 | DragListItem/DragItem, registered List Manager callback |
| $1732/$1770 | Disposal and close/save callback |
| $19C4 | Checkbox toggle, absolute difference from one |
| $1A06/$1BF0 | Choice/rule edit events and provisional-add cancellation |
| $1E0C/$1F50 | Choice/rule editor creation |
| $20CE/$23FC | Choice/rule list events, resource save/reload cancellation |
| $2700/$29A0 | List creation and main preference events |
| $2A16 | Main dispatch/signature check |
| $2A44/$2BFE | Resource initialization and shutdown |
| $2C16 | Main preference dialog creation/population |
| $2EA4/$3050 | Caller prompt setup and ordered link-rule evaluation |

## Recovered schema and behavior

LNKS entries are 100 bytes: operator word at 0, case flag at 2, comparison
string at 4, keyword at 86 and push/return flag at 98. PMPT has a 794-byte
header followed by 514-byte choices (trigger word plus display/replacement
Pascal strings). Explicit packed byte fields preserve the original layout.
String copies modify only their length and used characters; row moves copy
the complete record, including padding and old string tails.

Rules are ordered, gated by HasAccess, and stop at the first match. Operators
1–6 compare numeric input against the configured value; 7/8 compare strings;
9/10 contain/do not contain; 11/12 start/end comparisons; 13 is unconditional.
String equality/start/end use ASCII uppercase when the case flag is not
exactly one. Contains passes the raw case flag to host TextSearch. This is
deliberately distinct from the row description's zero/nonzero case label.

The original end comparison at $34A0 copies from Pascal index
`inputLength-patternLength`, not the conventional `+1`, when input length is
greater than one. That original defect is retained, not silently corrected.
Default resource creation also retains the three literal-tail bytes copied
after QUIT and Quit by the archived compiler at $2ABC/$2BB6.

The prompt phase retains the original caller pointer across PromptUser but
reloads that caller's private handle and the host's current ModuleID afterward
($3038–$3048). Rule evaluation likewise retains its caller. Separate callers
have separate scalar phases; PMPT and LNKS are shared module configuration.

List changes are provisional until OK writes the resource. Cancel unlocks,
releases and reloads the disk resource; reload failure disables the engine by
releasing its companion. Adding a row allocates it before opening its editor,
and editor Cancel removes that provisional row. Closing an editor through its
window follows the original close callback rather than pretending Cancel was
clicked. Original list disposal behavior is preserved: the shared close/
disposal callback disposes the dialog, without adding an unsolicited LDispose.

## Host meaning and ownership trace

Evidence is the original v1.0b4d6 host CODE 1 in
`cross-build/out/host-terminal/host.raw` and `host.asm`.

- Caller +2653 selects direct autoaccept pointers. DoAutoAccept at
  $315C4–$3170E tests it at $31622, reads the trigger word directly from the
  selected pointer, returns its display string at +2 and copies its replacement
  at +258 into caller +2110. The alternate branch dereferences a handle.
- Caller +1704 is LockAutos. ClearPrompt $30478–$3051E tests it at $3049C
  before disposing autoaccept entries. Unlocked direct pointers use DisposePtr;
  unlocked handles use DisposeHandle. MainMenu sets both flags because its
  pointers reference records inside the locked PMPT resource. The caller must
  never dispose those interior pointers.
- The runtime fixture executes the archived DoAutoAccept consumer and the
  archived ClearPrompt/ZeroPrompt/SetPromptType chain, with its original
  clearing and address helpers, against both modules' produced caller state.
  It verifies actual replacement/display strings and caller clearing rather
  than inferring correctness from pointer values alone.
- HasAccess ($CC), TextSearch ($260), SetPromptType ($250), PromptUser ($5C),
  PushModule ($248), PopModule ($24C) and LinkByKeyword ($D4) retain their SDK
  calling conventions. Link failure pops before emitting the exact archived
  ANSI error, regardless of whether the rule requested a push.

## Validation status

The standard production BuildOnly engine compiles the Pascal implementation
and packages all 33 original non-code resources. Runtime comparisons are in
`check_prod_mainmenu.py`; preference comparisons are in
`check_prod_mainmenu_prefs.py`. The latter currently passes 49 original/rebuilt
cases covering main save/toggle, both list editors, add/edit/delete, cancellation
reload, row moves and registered drag callbacks including edge autoscroll,
outside release and stationary release. Every callback is obtained from actual
BBSDialog/List Manager registration and uses the archived callback ABI.

Independent review and native acceptance pass; the standard-engine Pascal is
deployed in Prod. Original and rebuilt native rule drag and autoaccept drag
produced the same visible reordered rows and cancellation behavior. Actual rule
editing/saving temporarily routed P to TLOG and YLOG; both modules' output and
pagination match byte-for-byte, then PAGESYSOP was restored. Full installed-code
and passive-resource readback passes after restoration. Real routing also appears
in the 4,205-byte paired registration session (only fixture names/account number
and duration substituted). Evidence is under
`.pa-local/prod-restoration/native/prod25-ascii-rebuilt` and
`prod25-registration-rebuilt`, with scope in `display-navigation-coverage.md`.
Prompt remains a separately packaged resource instance of this same implementation.
