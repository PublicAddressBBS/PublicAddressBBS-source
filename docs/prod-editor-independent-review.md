# Independent Editor review

The posting recovery agent independently read Editor.p, ProdEditorTypes.inc,
ProdEditorABI.inc, the archived production disassembly and Ghidra C, and the
existing executable fixture. This review is separate from implementation.

The source follows the line editor command dispatch and save, clear, help,
abort, list, replace, delete and upload continuations. Checked the signed
low-word replacement index at original $15C8–15CE; this intentional truncation
is distinct from the full-long range check immediately afterward. Checked
production terminal arguments for ANSI callbacks, CountChars' output byte,
414-byte private state, bounded 160-character lines, transfer failure byte152,
and the captured caller with a freshly resolved ModuleID on final unlock.
SDK InputString and CountChars declarations agree with the recovered call
arguments. Upload/import flow was cross-checked against $1ADE–271A, including
append exactly1, nonzero wrapping, file-error sequencing, disposal, local
chooser and remote scratch deletion. Original quirks listed in the main
recovery document remain intentional.

## Concrete findings

Stage207 originally copies PromptLine through the bounded helper at $1F1A;
$1F2C writes four literal bytes `02 3F 51 98` to AllowChars; $2016 appends
selectors through the bounded helper. Direct MPW string assignment omitted
the literal alignment byte and could overwrite previously defined trailing
prompt bytes. The existing fixture compared logical strings only. The new
`check_prod_editor_review.py` compares all1810 prompt bytes and reproduces
the initial zero-protocol difference at relative261 (152 versus32). The
implementer corrected the bounded copies and literal byte. The standard
11962-byte rebuild passed all12 independent comparisons, closing this finding.

The new independent fixture also invokes the archived host DoAutoAccept at
$315C4 for Q, ?, and every selector, in both caller slots, with zero, one and
three protocols. Further cases switch ActiveEntry and ModuleID from
ClearPrompt, SetPromptType, PromptUser, ClearProtoInfo, AddFileToQue and
EnterTransfer and compare both complete prompts and private/output outcomes.

Root additionally identified SFGetFile selector2 stack cleanup as28 bytes;
the old Editor fixture used26. The implementer corrected that fixture
and reported262 passing base cases on the corrected11962-byte build. No deployment or native acceptance is
asserted by this review.

Subsequent native acceptance is now recorded separately in
`.pa-local/prod-restoration/native/mail-rebuilt-acceptance.md`: the installed
editor's13 baseline command steps match original bytes exactly, remote upload
imports the same payload and completes its parent SendMail, and native
Standard File acceptance/cancellation passes with a second remote caller
connected. The imported local128-byte body matches the original full native
readback after explicit new-message ordinal/date substitutions. This native
result supplements, rather than changes, the independent source/fixture review.
