# Hier preferences independent review

Reviewed `HierPrefsTypes.inc`, `HierPrefs.inc` and `HierDrag.inc` independently
against the original v1.0b4d6 XTRN instructions `$0866–$1E8A` and preference
entry `$2BF0–$2D20`, with SDK/Toolbox call signatures. The original source of
evidence is `cross-build/out/file-hier-recovery/Hier.raw` and `Hier.asm`.

No remaining source discrepancy was found in the reviewed preferences flow.
The packed 516-byte command record, 1,024-byte four-path prefix, signed-word
command addressing, length-bounded string copies, raw record moves, retained
tail after deletion, cancel/reload ownership, callbacks, list redraw geometry,
drag XOR/copy transitions, scroll throttling and cancellation match the
original. Main-dialog disposal unlocks the module; child disposal does not.

The original drag routine at `$09C0` checks the vertical view inclusively,
forces the horizontal coordinate to its starting value, accumulates one row
height per scroll and returns `$80008000` only when released outside. The
click-loop at `$0E9C` rounds upward displacement differently from downward
displacement, clamps the insertion point and suppresses adjacent no-op moves.
These details are mirrored by the Pascal, not inferred from modern UI behavior.

The implementer's fixture runs registered callbacks with their actual
argument layout and A4/A5 preservation. Its resource reload replaces handles;
its list model performs Toolbox primitives rather than calculating the
module's intended ordering. File creation compares fields actually consumed
by create/get-info/set-info, including PBAD/TEXT, instead of treating stack
residue in untouched parameter-block fields as meaningful initialization.

The independently authored `cross-build/tests/check_hier_prefs_review.py`
passes **60 additional original/rebuilt executable comparisons**:

- Empty through 255-byte display/keyword strings, noncanonical Boolean bytes
  2/128/255, high-bit record fields, exact saved KEYS bytes and displayed cells.
- No selected row, deletion of every row, add after an empty list, save and
  cancel; all retain the original no-selection beeps and resource behavior.
- Dragging at view edges, outside then back inside, ignored horizontal
  displacement, scroll boundaries and actual frame/erase operation ordering.
- Relative-root, relative-file, absolute and maximum-length paths, including
  FileExists values 2 and 255 (original checks exactly 1).
- Double-click below, at and above the ten-tick threshold, and main-dialog
  disposal/reopening with exact lock/unlock balance.

Result: `cross-build/out/hier/preferences-independent-review.json`. These are
code-level executable comparisons. They do not replace the requested native
preference-dialog acceptance, which is coordinated separately by the parent.
