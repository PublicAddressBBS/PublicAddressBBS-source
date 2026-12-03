# Independent CheckEMail, SystemNews and WriteNews review

Reviewed the three Pascal implementations, shared ProdMailABI layout and
check_prod_mail_news.py against original Prod ASM and the prior C-backed audit.
CheckEMail preserves immediate decline-pop, exact uppercase Y, phase2 Link and
error-pop. The initial message search and new-message search retain VAR message
number/QScan flow. SystemNews retains directory initialization, conference
defaults10 messages/lifetime60, query/read/list/pause/scan persistence and private
ownership; completed text is disposed before PausePrompt ($4A4–4B4). WriteNews
retains only the header initialization actually performed by the original,
bounded author copy, editor handoff, conference creation, write and disposal.

Context checks distinguish the modules: SystemNews re-resolves ActiveEntry at
final unlock ($55A–582); WriteNews uses captured caller with current ModuleID
($34A–35E). This matches the Pascal implementations. The fixture uses genuine
connect/disconnect events8/10, real VAR targets, mutating directory volume,
initialized conference sentinels, full private/header bytes, locks and disposal.

Eight additional independent original/rebuilt comparisons pass in
check_prod_mail_news_review.py: context changes during ListTextHandle,
PausePrompt, EnterEditor, WriteMsg and PopModule; nil ReadMessageByNum followed
by ordinary completion or disconnect. Assertions prove the targeted callbacks
were reached and nil text was unlocked as in the original.

No concrete Pascal behavior mismatch found in these three. Shared ABI naming
finding sent to owner: PMInputNumber Boolean parameter names blank/echo should
be filterIt/CRBefore per the SDK, without changing its ABI. Independent review
of the larger mail modules is separate; these results are not native acceptance.
