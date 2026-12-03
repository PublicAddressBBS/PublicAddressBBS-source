# Native message-command acceptance

Public Address v1.0b4d6, OS 9 production guest. Native checks on 2026-12-02 use
isolated restoration fixtures, not existing user discussions. Original and
rebuilt module execution are recorded separately below; machine-code comparison
evidence remains in the individual recovery documents.

## Fixture and evidence

`Fidelity Threads` is the threaded test message base. Allow Threads and Allow
Anonymous are enabled; Conference Operator is Test User #2. Message Life is0
(an incidental editor change to2 was corrected and visually verified before
acceptance continued). Original test thread is `Original Baseline`; the planned
replacement test thread is `Rebuilt Baseline`. Disposable moderator tests use
explicitly named temporary threads.

Remote Test User #2 connects through the native telnet listener at2323. Local
Limping Ninja #1 uses the BBS's local terminal; both are logged in concurrently.
Remote transcripts and exact sent commands are in
`cross-build/out/room-recovery/message-commands-original.log` and `.jsonl`.
`message-commands-original-two-callers.png` records the local caller reading
Test User's remaining reply while both are logged in. Guest screenshots are
kept as evidence files instead of being posted repeatedly to the main chat.

## Original native baseline

The seven original installed executables were backed up and verified by the
coordinator before these steps. The transcript records:

- Create/select `Original Baseline`, request reader help (`?`), post (`P`) an
  All-addressed message titled `Fidelity message one`, save editor text with
  `/S`, and read it with Return.
- Reply (`R`), save `Reply preservation test message.`, and read both messages.
  Reply title is `Re: Fidelity message one`, addressed to Test User #2.
- Return/next, previous (`-`), re-read (`=`), and next-new (`N`) operate through
  the reader. Boundary output includes no-previous, no-more and no-more-new.
- Delete (`D`) then `N` preserves the first message; `D` then `Y` removes it.
  The remaining reply can be read independently by Limping Ninja.
- Thread picker (`T`) list (`L`), numeric selection and quit (`Q`) return to
  their expected reader/menu destinations.
- After setting Conference Operator2 through the native editor, picker `L`
  exposes Delete and NonPuragable commands. `N`, thread1 toggles nonPurge and
  the list displays that annotation. The extra Return sent after this numeric
  response exits the picker; this is recorded, not concealed as a clean command.
- `A` creates `Original Disposable`. `D`, thread2, `N` cancels deletion and
  leaves it listed. Repeating `D`, thread2, `Y` removes it; Original Baseline
  remains. Only explicitly created test material was deleted.

After baseline completion, the BBS was quit through its native confirmation
dialog and the existing PA Prod Receiver launched for the coordinator's normal
deployment workflow. All seven modules installed successfully; readback confirms
the compiled executable hashes and preserved original non-code resources.

## Rebuilt native acceptance

**PASS.** After restarting the production BBS, remote Test User and local
Limping Ninja were logged in concurrently. Remote evidence is
`cross-build/out/room-recovery/message-commands-rebuilt.log` and `.jsonl`.
The prompt-driven `native_rebuilt_sequence.py` records the exact sequence and
asserts each expected response before sending the next command.

- Created `Rebuilt Baseline`, ran reader help, posted the identical title/body,
  and read message1. Replied with the identical reply body and verified the
  recovered `Re:` title and Test User recipient.
- Ran Return, `N`, `-`, `=`, `?`, `P`, `R`, `D`, `T` and `Q` in the reader.
  First-position, last-position and no-more-new output matched the baseline.
  The original's cached count after posting a reply was retained: before thread
  reentry it still reports no-more at the old end; after reentry Return reads
  reply2 of2. No compensating change was made to the port.
- `D` then `N` cancelled message deletion. `D` then `Y` deleted message1 and
  left the reply, which was subsequently displayed as message1 of1.
- Picker `L`, numeric selection, `N`, `A`, `D` and `Q` all ran. `N` toggled
  Rebuilt Baseline's nonPurge flag and displayed the annotation. `A` created
  `Rebuilt Disposable`; `D`, thread3, `N` preserved it, while `D`, thread3, `Y`
  removed it. Numeric2 returned to the retained test thread; `Q` returned to the
  reader and its `Q` returned to Main Menu.
- The local caller independently selected Rebuilt Baseline and read message1
  while remote Test User remained in the same reader. The local non-owner's
  deletion attempt was rejected with the retained typo, `You did not post this
  mesage.`. After remote confirmation deleted message1, local thread reentry
  and Return displayed the surviving reply as1 of1. These local checks have
  screenshot evidence `message-commands-rebuilt-denied-delete.png` and
  `message-commands-rebuilt-two-callers.png`. The denial is an additional rebuilt
  live check; it was not independently repeated in the original live baseline.

The coordinator independently compared rendered native output in
`message-command-native-render-comparison.json`: reader help is **176 bytes
identical**. Three unique rendered message screens are identical after replacing
only the Original/Rebuilt Baseline thread label: first message1 of1 (501 bytes),
first message1 of2 (501), and reply2 of2 (514), totaling **1,516 bytes**. This is
matched-screen equality, not whole-session equality; the original session also
contains exploratory input and different temporary thread numbers.

No native replacement discrepancy or crash was observed in these command flows.
The original and rebuilt baseline threads are retained as clearly labeled test
material, each with its surviving reply. Disposable test threads were removed.

## Desktop cleanup

**Complete.** Closed all accumulated Finder windows and quit Script Editor,
discarding the temporary untitled scripts through its normal save prompts.
The attempted self-quit AppleEvent was rejected by Script Editor, so its error
was dismissed and the ordinary Quit workflow used. No script dialogs remain.
The deployment receiver is closed. The automated remote test socket was closed;
the local Limping Ninja terminal is left at Main Menu ready for use. Only the
normal BBS Ports, Users On-line, empty Error and local terminal windows remain.
`message-commands-clean-desktop.png` records this final state.
