# Production display module restoration

Implementation status: all nine Pascal units compile through the standard engine, passed independent review, and are deployed in Prod. Original v1.0b4d6 versus rebuilt execution passes 260 runtime cases and125 native-dialog/callback cases. Applicable native acceptance now passes as recorded below; finite scenarios are not an exhaustive proof.

Sources: `modules/ported/Notices.p`, `UsersOnline.p`, `PageSysop.p`, `Pause.p`, `TodayLog.p`, `YesterdayLog.p`, `ShowStats.p`, `SysOpChat.p`, `ShowFile.p`; scoped production views/helpers are `ProdDisplayTypes.inc` and `ProdDisplayABI.inc`. The archived SDK remains unchanged. Source retains the surviving algorithms except the specific production deltas documented below. Templates in `modules/resources` contain original Prod non-code resources only. Root packaging supplies ShowText's separate configured instances.

Original extraction hashes, complete routine maps, ASM and cross-check C are recorded locally in `.pa-local/prod-delta-audit/display/inventory.json` and the adjacent evidence files. Originals come from PA-BBSv1.0b4d6; Dev comparisons use pav0.9b9. The proposal record supplies original source-line references. No original XTRN is packaged as a replacement implementation.

## Implemented changes

* Notices Main$6E: six-byte caller allocation and nil/error handling; StartRepeating rather than direct action mutation; PopAction on normal exhaustion only; terminal-aware ANSI default; original callback-sensitive private-slot unlock preserved.
* OnlineUsers Main$1D8, helpers$A4/$D4: existing count/formatting retained, HEY forwarding added with actual pop/capture-parent/push/restore ordering. The original fills width-1 underline bytes even when visible length is capped70; restored code preserves this oddity. Age uses a production signed-word return, rather than the old SDK Byte declaration.
* PageSysop Main$53A and callbacks$25A/$38A/$3B8/$4C2: old paging/preferences logic retained with Prod prompt offset2110 and globals layout. PlayAsyncSound succeeds only for exact Boolean1, as original. Sound-resource ownership, clamped repeats and native list callbacks remain intact.
* Pause Main$64, logs Main$26 and ShowStats Main$18C/helper$138: production ABI adaptation, preserving original text, fixed48-flag iteration, date-based log filename, yesterday subtraction86400, pause -1 sentinel and statistics arithmetic.
* SysOpChat Main$92: production prompt offsets and one-byte wrap field; unconditional host ExitSysOpChat after optional exit text. Host owns session/window cleanup.
* ShowText Main$9A0, helpers$358/$39E/$432/$4CC/$5BA/$5F8/$690: full root-relative path expansion and case-sensitive prefix removal; fields2/6; native browse/edit buttons and HCreate error sequence; HEY relay; immediate listing/pop without the Dev extra CR/private phase. Window redraw ends with **ValidRect**, matching trapA92A, not InvalRect.

ShowFile's earlier port added resource validation/allocation guards not present in either original. This production restoration follows original GetResource/read, allocate-or-resize/write/release behavior instead; it does not silently retain those corrections while claiming original failure semantics. The original may fault on allocation failure in this path. HCreate retains a created file after a later metadata failure; no rollback was added.

## Host semantic traces

Production host CODE1 registration$1F2FC/$1F312 maps slot270 to AGE$17F02. That routine converts current/birth dates, subtracts years with month/day adjustment, and writes a **word** result at$17F50. This closes both meaning and result ABI; original OnlineUsers$46E reads a word and sign extends. Shared PDAge matches it.

Slot410 registration$1FE4C/$1FE60 maps STARTREPEATING$1A0F4. It calls the saved-action routine$18C62, sets caller action2728=2, copies pause preference528→3678, clears aborted3680 and sets3679. Tests model these visible field effects; the module delegates action-stack ownership to the host.

Slot368 registration$1F9A8/$1F9BE maps SETANSITODEFAULT$3E5EA. It dereferences its terminal handle, reads terminal ANSI48, converts via$61D42, and sends nonempty ANSI output. Notices passes the handle stored at caller3694. Slot408 maps EXIT SYSOP CHAT$31550 (registration$1FE16) and retains host chat/window restoration ownership. Slot40C maps native file editor$BBBC (registration$1FE30/$1FE46), which opens the path and creates/owns its editor window. ShowText's HCreate helper$27A performs synchronous PBHCreate/PBHGetFInfo/PBHSetFInfo, stopping on first OSErr; prefix helper$216 is raw CMPM.B, not case folding.

## Executed comparisons

`cross-build/tests/check_prod_display.py`:260 original/rebuilt cases, exact calls/output, all caller records/private slots and notice state bytes. Includes signature/ignored events, caller1/3, interleaved callers, log present/absent, statistics, list widths, HEY/other forwarding, all SysOpChat phases and exit, notice allocation failure/nil/abort/exhaustion and module-ID change on pop, all PageSysop runtime phases, availability/paging combinations and blank/nonblank reasons.

`cross-build/tests/check_prod_display_prefs.py`:125 original/rebuilt cases. Executes actual registered callbacks with a foreign A4 and validates stack/A5 return. ShowText display ANSI fallback/empty paths, preference reopen/save, root/case/absolute paths, both chooser buttons with accept/cancel, both editor buttons, existing/absent file and each creation-stage failure. PageSysop preference list creation, draw/click/selection/test/close/dispose, repeat clamps and sound/beep fallback across exact/noncanonical return bytes and repeat counts. Resource mutations, native call order, paths and selection state are compared.

Execution exposed and corrected the Age word ABI, a missed PageSysop moved prompt access, the SysOpChat wrap-byte width and ShowText ValidRect call. The fixtures model native Toolbox ABI, including list selectors, record-by-reference event callback arguments, Boolean high-byte result slots and Standard File reply layout. These complement the actual guest acceptance below.

## Native acceptance and deployment, 2026-12-02

The 4,205-byte complete original/rebuilt registration session matches after only
explicit equal-length fixture names, account number and disconnect duration
substitutions. This includes ShowStats, UsersOnline with an actual second idle
local Login caller, Pause, configured Notices, and PageSysop empty reason,
nonempty page and toggle-off output. No ANSI, spacing or statistics were stripped.
Evidence: `.pa-local/prod-restoration/native/prod25-registration-rebuilt/full-comparison.json`.

An independent reviewer compared the actual plain SysOpChat interval (160 bytes),
TodayLog first page (644 bytes), YesterdayLog first page (683 bytes), pagination
stops and matching Defaults/ANSI steps: 15 comparisons pass with no transformations.
The native host module label confirmed SysOpChat, with typing in both directions
and host Cmd0 exit. An initial focus setup miss produced a room line before the
chat interval; that is documented, not normalized into a full-session match.
Evidence: `prod25-ascii-rebuilt/independent-native-comparison.json` in that native folder.

Original and rebuilt ShowText native chooser acceptance selected the same existing
disposable text fixture; Open displayed its content in the actual host editor.
Editor close, original path restoration, second chooser cancellation and preference
save matched. PageSysop sound-list preview/close was replayed without settings
changes. All 34 installed instances passed compiled-code and passive-resource
readback after the tests. See `display-navigation-coverage.md` in the native folder
for per-unit scope, aliases and exact replay gestures. No identified fidelity gap
remains in these scoped display targets; broader operational tests are separate.
