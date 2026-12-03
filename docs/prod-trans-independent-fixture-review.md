# Independent Transfers fixture review

`check_prod_trans_review.py` passed40 original/rebuilt comparisons. It extends
the existing phase, list, protocol and completion suites rather than replacing
them. Both callers run the actual archived host DoAutoAccept $315C4 against
the protocol prompts created in stages14,26,67,70. Q, ?, and each selector
produce matching display/replacement/index results.

Stages15,16,27,28 execute positive queue insertion with the86-byte file record
copied into queue files320, incrementing count284 and resizing the queue.
Complete queue buffers are included in outcomes, rather than merely observing
a nonnil argument to AddFileToQue. Upload/download completion then exercises
ClearProtoInfo with success and failure flags.

Host tracing identified a weakness in the previous completion fixture:
ClearProtoInfo $3463C–346C6 does more than reset count fields. It resizes to410,
zeros410 bytes, sets current-file cursor282 to1, copies38 bytes from system
preferences164, and initializes buffer-size38 from preference150 times1024.
The independent fixture models these effects and compares final queue bytes.
The host's lock preservation was traced but is not claimed independently
exercised by this fixture. Existing module lock observations remain compared.

AddFileToQue $3459E calls IsFileInQue $34528 and ANDs that result with its third
Boolean before skipping insertion: this parameter is DontDup, not front.
SDK BBSHeaders.pas1626 confirms the name. Current module callers passfalse;
root was asked to correct the scoped declaration's semantic name.

The further20 cases cover storage alerts with an explicit application resource
file77 and restored file10, DuplicateFile success/error-43, retained behavior
for other alert choices, and nonnil security records. The transfer-credit
enable byte36 is exercised at0/1/2/255; signed credits-per-K word38 at-3/0/7.
GiveCredits' exact longword amount and user number are asserted. The root's
PTStorageAlert correction independently matches $2E00/$2EAA/$2F0A: save current
resource file, select globals66, Alert135/133/134, then restore. Root separately
owns same-volume MoveTheCat execution.

No Pascal mismatch was found by these40 comparisons. This document records
fixture review and executable evidence, not deployment or native acceptance.

## Search and keyword destination tails

A subsequent sentinel pass found a defined-tail mismatch hidden by initially
zeroed fixture buffers. Stage11 copied the incoming prompt's unused CC bytes
over the search buffer's AA bytes; the original bounded helper preserves AA.
The same direct assignment occurred in stages32,44,47,50. Original calls at
$1DBE/$3AA6/$43B6/$457A/$4722 all pass maximum255 to helper$498. Stage22's
keyword copy at$2B04 passes maximum45 after clamping the prompt's length.
All six assignments now use PTCopyString with those exact bounds.
`check_prod_trans_strings.py` checks explicit destination/input sentinels,
both callers, and lengths0/1/44/45/46/255 for all six stages. The combined
standard34586-byte rebuild passed all72 original/rebuilt comparisons.
