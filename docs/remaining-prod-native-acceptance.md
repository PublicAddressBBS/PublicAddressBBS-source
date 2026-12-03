# Remaining six Prod modules: native runtime acceptance

**PASS: all six modules are accepted and deployed.** Paired native runtime
comparisons, native preference replay and final readback preserving every
original passive resource pass. See the
[independent restoration review](remaining-prod-independent-review.md)
for source, ABI and original/rebuilt executable validation.

## Exact terminal comparisons

An independent review read the original and rebuilt capture files directly:
28 primary command steps match **9,871 bytes**, and seven second-caller steps
match **1,906 bytes**. Inputs, expected prompt boundaries, raw binary output,
MacRoman text and byte counts agree; every capture reached its prompt.
Comparisons retain ANSI, whitespace, CR/LF and formfeeds, with **no normalization
and no excluded diagnostics in these final capture sets**. Earlier exploratory
and setup captures are preserved separately and are not passed off as matched
sessions.

| Module | Paired native behavior |
| --- | --- |
| SetUserDirectory | Saved fixture path followed by Hier entry into the expected directory. |
| SetUserFile | Return to Main Menu and the original invalid-directory outcome; separately corroborated live basename assignment described below. |
| Hier | Listing, empty/invalid input, root boundary, nested folder and alias entry/return, relisting, text dispatch, Quit, and second-caller message-folder dispatch/return. |
| Text File | All 30 stored CR-only lines, colored end-of-file pause, return and repeated read/reset. The original produces no intermediate pagination for this fixture. |
| FileScan | Actual new-file listing through Transfers, followed by a repeated scan reporting no new files. |
| MsgNewScan | First unread message, early Quit, resume at the next unread message, two threaded message transitions, exhaustion, and repeated no-new scans. |

The second caller's already-drained scan remains independent while the primary
caller is in message and thread readers. Its directory/message-folder commands
also retain its own context. Both callers subsequently logged out cleanly;
logout is operational evidence outside these compared module intervals.

## Setter memory proof and preflight discoveries

Four private RAM captures bracket SetUserFile on original and rebuilt code,
before any Hier numbered selection could overwrite the filename. Independently
reviewed offline inspection translates classic virtual pointers through the
captured PowerPC hashed page tables, including noncontiguous cross-page reads.
It discovers and corroborates host globals, follows OnlineUsers to the live
caller and checks the independent module-table chain. Both executions change
the filename from empty to `Read Me` while returning to Main Menu. An independent
rerun of the four-capture comparator passes.

The original supplies an uninitialized volume argument. Original and rebuilt
numeric volume residues differ; they are recorded as observations, **not an
equality claim**. The native memory comparison establishes the intended
basename assignment and return, while equivalent-residue executable tests
cover the recovered undefined-input behavior.

The attempted Hier R command used the archived twelve-character `HIERSHOWTEXT`
keyword. Host tracing established that v1.0b4d6 clamps loaded keywords to ten
characters, making the runtime keyword `HIERSHOWTE`; the longer test route
therefore fails lookup. R is not claimed as a successful native test. This
preflight finding required no change to the restored Pascal or archived
metadata. See the [host trace and memory methodology](user-path-and-hier-host-trace.md).
Text abort behavior is covered by paired executable tests, not claimed as a
native action in the final terminal replay.

## Evidence retained locally

Workstation-only evidence is under `.pa-local/remaining-prod`: final primary
and helper comparison JSON, frozen replay order, separate original/rebuilt
binary and JSON captures, and the independent setter memory result. RAM dumps
and account data are intentionally not published. Native preference replay
passed both setter chooser Cancel/accept/path save flows and Hier command edit
and drag cancellation. Final readback matches all six frozen Pascal code hashes,
exact Finder identities/paths and every original passive resource. Main Menu's
complete resource set also matches its pretest capture; all temporary routes
and the Hier R command are removed. Structured preference evidence is in
`native-preferences.json`; final checks are `live-after/manifest.json` and
`menu-restored.json`.
These bounded observations support restoration acceptance; they are not a
mathematical proof of equality for every possible execution.
