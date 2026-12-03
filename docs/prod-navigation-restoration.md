# Production navigation and login restoration

The seven units compile, passed independent review and executable comparisons,
and are deployed in Prod with applicable native acceptance complete. The initial
637-case runtime suite was expanded by caller/reentry, native callback, drag and
autoaccept validation documented in prod-navigation-independent-review.md.
MainMenu/Prompt has its own recovery document.

Sources: Quit, Disconnect, Defaults, NewUser, Login, ModulePrefs, LogInChain with scoped ProdNavigationTypes.inc, ProdNavigationCalls.inc and ProdLoginHelpers.inc. Shared archived BBSHeaders unchanged. Original Prod passive resource forks are preserved in the seven .rsrc templates with every XTRN removed. Source uses PA host v1.0b4d6 annotations.

Original disassembly, Ghidra crosscheck C, hashes and routine mappings are in .pa-local/prod-delta-audit/navigation; navigation-proposal.md records exact retention/merge boundaries.

## Concrete execution findings

- Quit removes second Dev pop; Disconnect removes leading file CR and elapsed-time report.
- Defaults InputNumber uses LongInt bounds. MPW Copy returns empty for count10 on a shorter password, whereas original clamps: explicit length branch now preserves valid3-9 character passwords. Original too-short-password stage32 quirk retained.
- Login12-byte state starts5, saves ANSI, applies port new-user/security/flag restrictions. Password retry clears554-byte account record, restores defaults, and preserves original three-long literal copy: trailing bytes26,49 occur after the logical UNKNOWN name. These remain outside string length but were exposed by full account-state comparison. Byte access uses Ptr, not ^Byte (MPW unpacked Byte occupies a word).
- NewUser keeps questionnaire and changes SNDM lookup to callback414, then SEND130 to resolved ID via344. Host26260 scans enabled XINF type, writes VAR index only on success. No-match still advances40.
- ModulePrefs source had padding and full-string-assignment behavior absent from both archived binaries. Restored save copies only length+1 keyword bytes and four raw type-character bytes, retaining original short-type behavior. Exact metadata bytes are compared, not just dialog labels. Menu appends placeholder then SetItem to avoid punctuation interpretation.
- LogInChain HEY relay retains parent stack operations. Add-with-no-selection retains nonempty edit text; deselection flushes pending row. Drawing uses borrowed visible region, cached drag patterns, bulk row initialization. Preference draw/drag parity passes the independent executable and native checks below.

## Validation boundary

check_prod_navigation.py executes original/rebuilt entries and compares callback output, persistent account bytes, private state, input and disposal observations. The initial637 cases cover ignored events, two caller identities, Disconnect choices, Login stages and port matrix, Defaults phases and NewUser questionnaire phases. Numeric birthdate cases use valid host-filtered values and Mac epoch conversion; uninitialized optional SEND fields are not asserted, while every defined packet field is observed. Subsequent caller/reentry and chain validation is recorded in the independent review and final batch results.

check_prod_navigation_prefs.py executes actual registered callbacks with foreign A4, compares metadata/resource/list state and adds explicit expected outcomes. It uses shared display Toolbox fixture primitives with navigation-specific KEY#/KEYW/menu semantics. No original executable is packaged into the Pascal outputs.

## Native acceptance, 2026-12-02

Original and rebuilt full registration sessions compare equal over 4,205 bytes,
including actual local idle Login plus remote registering caller. Only explicit
test handle/real name, account3/4 and disconnect duration45s/8s were substituted;
all ANSI, spacing, statistics and prompt control bytes remain compared. The same
36 input strings preserve original numeric autoaccept behavior. The session
creates the account, verifies its password, aborts validation feedback, runs
LoginChain, edits dimensions100x30 then restores defaults80x24, and exercises
Disconnect cancellation and confirmation. Evidence:
`.pa-local/prod-restoration/native/prod25-registration-rebuilt/full-comparison.json`.

Original/rebuilt native ModulePrefs popup population, module switch, metadata
synchronization and unchanged save match. LoginChain drag moves NEWS below
SHOWSTATS; restoring the fields and selecting another row flushes the original
order. WelcomeChain's separate SENSEANSI/WELCTXT resources were opened, both
rows selected and closed unchanged. Final installed readback confirms all original
passive resources and tested compiled code in all34 instances. Actual nested
message-menu Quit is recorded by the mail acceptance pass, separately from
ChatRoom's command of the same name. The first-class host traces and independent
review documents describe ABI semantics and retained original quirks. These
finite checks establish the recorded restoration acceptance, not exhaustive proof.
