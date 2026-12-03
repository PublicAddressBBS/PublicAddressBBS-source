# User directory, file and text restoration

SetUserDirectory, SetUserFile and Text File now have complete Pascal sources
in `modules/ported`, built by the normal production build engine. Original
XTRN42 sizes are 2,288, 2,262 and 290 bytes. Original resource forks are from
`extracted/PA-BBSv1.0b4d6/PA-BBSv1.0b4d6/Modules`; the read-only live capture
matches those archives. Every passive resource is retained in the corresponding
`modules/resources` template. This document records conversion and executable
validation; native acceptance and deployment are separate parent-batch actions.

## Routine map and behavior

Both setters share GetStr $029C, SetStr $02E2, FullPath $0376, RelativePath
$0410, DisposePreferences $04FE, ClosePreferences $053C and PreferenceEvent
$059E. SetUserDirectory Main is $06D8; SetUserFile Main is $0692. Their native
preferences retain resource128, field2, browse item3, Geneva9, module locking,
registration, focus, save and disposal callbacks. File selection accepts all
Finder types; directory selection uses the host directory chooser.

Relative paths beginning with colon expand against the application's directory,
not the caller's directory. Preference saving removes a matching application
root without case folding. SetUserFile peels the final name backward and retains
the first31 basename characters. It updates the name even if directory resolution
fails, as the original does. DirectoryID3744, volume3748 and volume-name3750 are
updated only after successful resolution. File retains its cached caller;
Directory re-reads the active caller after the host callback. Both then pop.

Text File Main $001C handles only XUserActive. Its private module slot is a
numeric phase, not a memory handle. Phase0 emits two CRs, lists caller filename
3786 in the current directory and marks phase1. Phase1 emits the exact colored
end-of-file pause unless caller abort byte2773 equals exactly1, clears phase
and pops. Other phases/events do nothing. The caller pointer is retained while
ModuleID is re-read after callbacks.

## Original defects deliberately retained

Directory Main initializes volume0, but checks an uninitialized path before
loading its resource. File Main and the Directory chooser pass an uninitialized
volume to production GetDirID. FullPath tests byte1 even for an empty string.
These omissions are preserved and documented, not converted into invented
fallback rules. Equal-residue tests supply the same undefined input before
the relevant original/rebuilt instructions and compare the resulting volume.
They do not claim identical arbitrary stack garbage across different compilers.

An empty root returned by PathNameFromDirID causes the original RelativePath
overlapping move to prepend its new length byte. The Pascal retains this malformed
error result. Missing allocation recovery in original resource creation is also
retained; independent tests check the original failure behavior.

Resource strings are copied only through length+1. Reading their unused heap
tail is not equivalent to preserving uninitialized stack input. Independent
tests caught this distinction with an empty resource followed by a colon byte.

## Validation

`cross-build/tests/check_user_path_setters.py` passes201 original/rebuilt machine
code comparisons: events/signature, phases, canonical/noncanonical abort bytes,
multiple caller slots, callback reentry, path variants, basename truncation,
resolution errors, preference focus/save, chooser accept/cancel and equal-residue
controls. It compares callback data, caller bytes, private slots and saved
resources, preserving ANSI and string-tail bytes.

`check_user_path_host.py` passes13 actual host GetDirID executions.
`check_user_path_setters_review.py` adds77 independently authored controls.
See [independent review](user-path-setters-independent-review.md) and
[host trace](user-path-and-hier-host-trace.md).

Execution and independent review corrected MPW's unpacked Byte pointer width,
concat-to-Str31 truncation, fixed-string tail overwrites, resource-tail reads,
signed resource length128–255 and the empty-root overlapping move. The rebuilt
Pascal reproduces the original defined effects. Disassembly and Ghidra C analysis
are in `cross-build/out/remaining-selectors`; C's classic Pascal/Toolbox artifacts
were resolved against actual instructions and machine execution.

Paired native acceptance and final deployment/readback now pass. See the
[native record](remaining-prod-native-acceptance.md) for terminal comparisons,
preference checks, direct filename observation and preserved original defects.
