# Independent Hier runtime review

Reviewed the Pascal runtime against original disassembly and decompiled C under
`cross-build/out/file-hier-recovery`, the SDK, and original host consumers. Native
preferences have a separate reviewer; this review covers enumeration, selection,
filter callbacks, lifecycle and the terminal state machine.

Two concrete conversion mismatches were found and corrected:

1. The directory loop's branch $2B8A goes to $281A, resetting aliasFlag each
   row and restoring the original volume at $281C. Initial Pascal incorrectly
   retained both across rows. The corrected loop and mixed alias/directory/file
   comparisons now match the original.
2. Conditional callbacks must return exactly1 to count as handled. An independent
   executable probe returning2 showed original stack-pop/forward versus an
   incorrect Pascal early return. The final Pascal uses exact comparisons and
   tests0/1/2/255 for both numeric and string conditions.

Review also corrected the test comparator: it initially replaced every unfamiliar
filter pointer with a generic CODE token, which could hide nil or an unrelated
callback. The fixture now verifies the exact original trampoline or rebuilt
HierVarFilter symbol before normalizing code relocation.

The final runtime suite passes242 comparisons, including the corrected alias and
condition matrices, allocation failures, exact callback pointers, memory effects
and complete two-caller directory/history flows. Source review checked phase
transitions0–8, module dispatch, borrowed caller fields, template-read error
cleanup, folder/file security, volume versus directory selection, saved directory
ownership, filter lock restoration and original alias error quirks.

The [host trace](user-path-and-hier-host-trace.md) closes slots$036C/$041C/$0464
using actual registered routines and35 actual host executions. No runtime source
finding remains open after the corrections. This is code/executable acceptance;
native testing and deployment are reported separately by the batch.
