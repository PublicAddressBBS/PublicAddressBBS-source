# Message Base preference recovery

Implementation: `modules/ported/MessageBasePrefs.inc`, shared by Message Base
and Message Base (MAIL). The original XTRN is identical in both releases;
existing MPRF command rows differ and remain resource data.

## Routine map

| Original offset | Pascal responsibility |
| --- | --- |
| $042C | Pattern lookup used by list drag |
| $046A, $04A8 | Host dialog disposal and close/save callbacks |
| $057E | Command description, including threading/return/change flags |
| $06FA, $073C | Toggle controls; command edit accept/cancel |
| $09BA, $09FC | Install user item; open command editor |
| $0BFA | Command list click/add/edit/remove/save/cancel |
| $0F18, $0F80 | List repaint and row geometry |
| $0FAE | Outline drag and timed edge scrolling |
| $11FE | Move complete 518-byte rows |
| $1496 | Registered List Manager click-loop callback |
| $16E8, $189C | Open command list; main preferences event |
| $2318–$2438 | Open/focus main preferences |
| $243C–$2902 | Initialize and seed missing default MPRF |

MPRF has a280-byte header and518-byte command rows. Header fields are two
keyword strings in12-byte slots, then a256-byte prompt. Each row contains
a trigger word, two256-byte Pascal strings, return/threading/list-change bytes,
and one pad byte. The low trigger byte is displayed; an empty editor trigger
stores carriage return. Header keywords truncate to10; command keywords retain
up to255. Unused bytes are preserved when strings are shortened.

## Observed original behavior retained

Command-list Cancel releases/reloads MPRF and recalculates the row count.
Runtime contexts refer to the shared handle variable so reload is visible.
Adding grows the handle and initializes only meaningful fields. Canceling a
new row shrinks it. Removing an existing row shifts later rows but **does not
shrink the resource**. Saving and reopening can therefore recover the stale
last row. This original defect is preserved, not repaired silently.

The release does not dispose its List Manager handle when removing the list
dialog. It ignores child BBSDialog registration returns and relies on the host
for removal/quasi-modal unwinding. Main dialog disposal alone unlocks the module.

Default-resource constants were copied in rounded blocks, including adjacent
literal bytes outside visible Pascal strings. The implementation reproduces
all8050 default bytes. Stored noncanonical Boolean bytes pass unchanged to
SetCtl. All three dialog-open paths use ValidRect, as in original A92A; an
independent review caught and corrected an initial InvalRect mismatch.

## Executable comparisons

`cross-build/tests/check_message_base_prefs.py` executes original and rebuilt
callbacks under equivalent Toolbox/host state. Coverage includes main fields,
focus-existing window,15 labels, flag combinations, noncanonical stored flags,
empty/high-byte triggers, poisoned unused row storage, edit/add/remove and
save/cancel, keyword truncation, whole-row moves, complete initial MPRF bytes,
and six installed lClickLoop scenarios: up/down/outside/stationary drops and
both edge-scroll directions. Repaint trap identities are compared explicitly.

The suite passes after the independent-review correction, using the standard
20142-byte Pascal build. Native UI acceptance and deployment are separate parent
batch steps; this document does not claim them. Ghidra original.c was consulted
as a cross-check but has Toolbox bad-instruction truncation and incorrect
Pascal stack temporaries; untouched assembly and executable results resolve
those artifacts.

## Signed word arithmetic review

A second independent pass identified the original compiler's signed16-bit
command-field offsets. Pascal now preserves each field's wrap separately;
keyword addresses specifically sign-extend `index*518` then add20 outside the
wrap. Handle resize sizes and removed-row copy lengths likewise retain the
original word truncation. This preserves the original large-command-list
failure behavior rather than silently extending the format. Executable editor
comparisons at rows62,63,64,126,127 pass alongside the normal scenarios.
