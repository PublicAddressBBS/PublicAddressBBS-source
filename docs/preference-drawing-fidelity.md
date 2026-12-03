# Preference drawing fidelity correction

Independent MainMenu review exposed a recovered drawing constant mismatch. The
bounded follow-up checked previously restored Message Base and ChatRoom against
the original production code, then executed their actual registered list drag
callbacks with graphics observations enabled.

Message Base PenMode calls at $1000/$10E0/$10FA/$1164/$117E/$11C0 pass
2/0/2/0/2/0. ChatRoom calls at $3302/$33E2/$33FC/$3466/$3480/$34C2 pass
the same sequence. Pascal had used patXor/patCopy (10/8); it now uses
srcXor/srcCopy (2/0). This restores the original drawing operation, including
its reset around scrolling and at completion.

The stronger comparison also exposed ChatRoom DrawEditorList: original
$2572 passes the dialog visRgn to LUpdate, and $2580-$259A expands the frame
one pixel at top, bottom and left, leaving the right edge unchanged.
Pascal had created a rectangular region and omitted the expansion. The source
now mirrors the original region ownership and frame coordinates exactly.

Before correction, original/rebuilt drag comparisons failed on the recorded
PenMode arguments and ChatRoom frame rectangle. The shared preference fixture
now records PenMode values, eight-byte PenPat data and FrameRect coordinates;
both module drag result snapshots include this sequence.

After correction, standard BuildOnly succeeds for MessageBase, MessageBaseMail
and ChatRoom. All 35 Message Base preference comparisons pass, including six
installed drag/drop/autoscroll scenarios. The full ChatRoom preference suite
passes for original and rebuilt, including six drawing-aware drag comparisons,
command edits, cancellation, action save/export and file chooser paths. The
independent navigation reviewer checked both original ASM sequences and the
ChatRoom $254C-$25A8 port/region/frame flow and found the corrections match.
MainMenu's 49 preference comparisons also pass with the same shared graphics
observations. Independent source review and native acceptance now pass, and the
three corrected instances (Message Base, Message Base (MAIL), ChatRoom) are
deployed through the normal engine. Actual native command-list dragging rendered
and reordered rows in both message instances and ChatRoom; edits were cancelled.
ChatRoom's list/frame redraw was observed in its real host window. Native captures
are `message-public-drag.png`, `message-mail-drag.png`, and `chatroom-drag.png`
under `.pa-local/prod-restoration/native/prod25-ascii-rebuilt`. Native observation
complements the exact PenMode/region/frame executable comparisons above; it is
not a claim of pixel-by-pixel screenshot identity or exhaustive gestures.
Final all34-instance readback confirms tested compiled code and every original
passive resource remain intact after the native tests.
