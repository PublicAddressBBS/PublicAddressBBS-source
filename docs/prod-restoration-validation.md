# Production restoration validation

The accepted inventory is **51 distinct Prod implementations across 61 installed
Finder files**, out of 52 stock implementations across 62 files. UseModem is
the sole deferred implementation. See the [module index](../dev-newmodules.md)
for provenance, routine offsets, build identities and retained original behavior.

## Accepted and deployed

The earlier accepted batches cover ChatRoom and its six command modules, the
two IfANSI instances, ANSISysOpChat, SenseANSI, TelnetOut, Message Base and its
MAIL instance, FlatMail, FlatMessages, SelectFolderByType, NextMsg, PrevMsg,
NextNewMsg, PickThread, Post, Post Reply and DeleteMsg.

These have complete Pascal implementations, independent reviews,
original/rebuilt machine-code comparisons and applicable native acceptance.
ChatRoom acceptance includes two callers and native preference editing;
ANSISysOpChat includes local/remote entry and typing in both directions.
Message command acceptance includes posting, replying, navigation, deletion,
thread operations and two callers. Three complete message renderings matched
after substituting only the distinct test-thread labels; reader help matched
all 176 bytes. The [native message-command record](message-command-native-acceptance.md)
states the exact boundaries, rather than claiming identical entire sessions.

The subsequent retained-source batch comprises **25 implementations packaged
as 31 Finder files**. Production behavior and ABI deltas were merged into the
surviving Pascal. Three preference-drawing fixes in earlier restorations were
also validated and delivered, bringing this deployment's readback scope to
34 files; those three are not additional inventory entries.

| Area | Accepted evidence |
| --- | --- |
| Login, chains and navigation | Independent source/fixture review, runtime and preference comparisons, complete native registration/chain transcript, nested Quit and drag/cancellation. [Recovery](prod-navigation-restoration.md), [review](prod-navigation-independent-review.md). |
| Main Menu and display | Rule dispatch, preferences, native routing, chooser/editor interactions, chat/log output and original host output-wrap tracing. [Menu](prod-mainmenu-restoration.md), [display](prod-display-restoration.md), [host trace](host-output-word-wrap-trace.md). |
| Mail, news and editor | Original/rebuilt state and callback comparisons; native composition, reading, reply/forward/delete, attachments, SMTP and persisted headers/bodies. [Mail](prod-mail-restoration.md), [editor](prod-editor-restoration.md). |
| Transfers | Protocol and queue/accounting comparisons, independent fixture review, real XMODEM/YMODEM payloads, countdown cancellation and durable storage checks. [Recovery](prod-trans-restoration.md), [review](prod-trans-independent-review.md). |
| Packaging and installed identity | Exact Finder names, MacBinary identity/CRC, compiled XTRN 42 without archived executable substitution, shared-instance code identity and preservation of all captured passive resources. Final installed readback matched the tested Pascal for all 34 affected files. [Packaging review](prod-instance-build-review.md). |

The retained-source native record includes a 4,205-byte registration transcript,
67 mail/editor/news command-step comparisons and seven complete message/readback
comparisons. Reports identify dynamic-field substitutions explicitly and retain
ANSI and spacing. Finite successful comparisons support acceptance; they do
not prove exhaustive equality for every possible input. The original WriteNews
uninitialized-header defect remains deliberately preserved, with its actual
consumer gates traced in the [storage analysis](prod-news-header-storage-trace.md).

## Final six ports — accepted and deployed

FileScan, Hier, MsgNewScan, SetUserDirectory, SetUserFile and Text File have
complete Pascal implementations, independent reviews, 1,855 original/rebuilt
executable comparisons, 35 actual-host executions and eight packaging tests.
Paired native terminal comparison passes 35 captures / 11,777 bytes without
normalization; two callers, native preferences and live filename memory checks
also pass. Final readback matches all six frozen Pascal builds and every original
passive resource; temporary menu routes are removed. No identified fidelity gap
remains in this batch. UseModem stays deferred until its serial path is testable.
See [native acceptance](remaining-prod-native-acceptance.md),
[independent review](remaining-prod-independent-review.md) and
[host tracing](user-path-and-hier-host-trace.md).

## Deployment receiver

A URL Access Scripting type-10 guest crash interrupted native work. Receiver
hardening replaces indefinite background polling with an explicit bounded
session and a continuous host batch listener ending with `DONE`. Both startup
aliases are disabled. Independent review, native compilation, host transport
tests, final malformed-job cleanup, and a real original-Hier restoration pass.
The latter included automatic receiver/helper exit and exact resource readback.
Finder's false-negative helper lookup was removed from owned-helper cleanup.
The final-revision stalled-server retest also passed: one GET over 75 seconds,
no retry, error -1712 logged, and automatic receiver/helper exit confirmed by
process enumeration. No identified receiver cleanup gap remains from these
checks; the exact crash mechanism remains unproven. These installer checks do
not change module acceptance counts.
See the [receiver recovery evidence](receiver-deployment-recovery.md) and
[independent review](receiver-lifecycle-independent-review.md).

## Evidence and reproducibility

The retained-source batch has a generated workstation validation snapshot dated
`2026-12-03T06:41:51Z`; the final six-module batch has its subsequent native and
installed-readback records dated 2026-12-03. Detailed transcripts, raw
installed readbacks, full hashes and generated results are retained locally
under `.pa-local/prod-restoration`; the final six-module batch uses
`.pa-local/remaining-prod`. These are intentionally **workstation-only**, not
GitHub download links. No private system guide, account data or credentials
are copied here.

Published recovery documents and `cross-build/tests` describe the checks.
Some executable comparisons require the separately obtained original archives
or local native fixtures; a fresh checkout does not contain all acceptance
inputs. The [build instructions](COMPILING.md) explain host selection,
packaging and the normal deployment engine. A local build or publication of
source does not change a module's acceptance status.
