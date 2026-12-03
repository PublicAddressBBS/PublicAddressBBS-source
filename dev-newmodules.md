# Recovered production modules

Latest restoration: **UseModem**, completing the stock Prod Pascal set.
Independent review, 920 original/rebuilt executable comparisons and 10
actual-host executions pass. Its live TCP-port rejection matches all 76
original output bytes; the installed code matches the tested build. Serial
success paths use the user-authorized modeled host and scripted peer, not
physical modem hardware. Native preference UI was not exercised; its actual
registered callbacks were tested in the executable comparisons. See the
[recovery notes](docs/usemodem-restoration.md) and
[native record](docs/usemodem-native-acceptance.md).

Detailed transcripts, installed readbacks and the generated validation report
under `.pa-local/prod-restoration` are workstation-only evidence, excluded from
Git. The public summary describes their scope and links the published reviews.

## Current inventory — 2026-12-03

Counts below come from the extracted stock Dev v0.9b9 and Prod v1.0b4d6
module resource forks, grouped by identical XTRN bytes. They describe stock
modules, not every third-party add-on or protocol/driver in the archive collection.

| Stock set | Module files | Distinct executable implementations | Source status |
| --- | ---: | ---: | --- |
| Dev v0.9b9 | 30 | 28 | All 28 have recovered/ported Pascal. SysOp Menu shares Main Menu code; System Info shares ShowText code. |
| Prod v1.0b4d6 | 62 | 52 | All 52 implementations across 62 files restored and deployed; UseModem uses the authorized mocked serial validation described below. |

The first twenty-four restored Prod files are the seven ChatRoom modules, both IfANSI
instances, ANSISysOpChat, SenseANSI, TelnetOut, both Message Base instances,
FlatMail, FlatMessages, SelectFolderByType, NextMsg, PrevMsg, NextNewMsg,
PickThread, Post, Post Reply and DeleteMsg. The subsequent 31 files are listed
in the retained-source batch below. Their older Dev counterparts required
production ABI and behavior deltas; they were not used unchanged as replacements.

The next six restored files are FileScan, Hier, MsgNewScan, SetUserDirectory,
SetUserFile and Text File. Their
[independent review](docs/remaining-prod-independent-review.md),
[host trace](docs/user-path-and-hier-host-trace.md) and
[native acceptance](docs/remaining-prod-native-acceptance.md) record the evidence.
UseModem completes the stock inventory. Its
[host trace](docs/usemodem-host-trace.md) and
[independent review](docs/usemodem-independent-review.md) document the final
restoration and explicit hardware-validation boundary.

Additional configured copies share older-source counterparts: WelcomeChain
uses LoginChain code; Display Message, Main menu text, MsgHelp and WelcomeText
use ShowText code; Prompt uses Main Menu code. These are not additional
unique missing implementations.

Earlier batch acceptance: **PASS** for the seven ChatRoom modules, both IfANSI
instances and ANSISysOpChat, with the deliberate corrections/extensions below
kept explicit. The identified ChatRoom preference-editor fidelity gaps are
fixed, independently reviewed, compared against the original executable and
validated in OS 9. ChatRoom was deployed and Prod restarted; final live
readback matches the build and preserves all prior non-code resources.
The unavailable Channels editor is original release behavior, not missing
recovered functionality. IfANSI has no identified recovery discrepancy.
ANSISysOpChat's padding beyond
81 characters is a confirmed original uninitialized-memory defect; the Pascal
deliberately fills the requested padding with spaces (evidence below).
Broader operational testing is separate from these restoration acceptance
items. Core host source remains unrecovered; third-party add-ons and
drivers/protocols need their own inventory.

Public Address v1.0b4d6 uses a different host record from v0.9b9. The production sources declare their host version so the same Windows build command can select the correct modules for each BBS.

From the repository root, run the following in PowerShell 7 with the Prod BBS stopped and the guest's **PA Prod Receiver** running.

```powershell
./cross-build/Build-Deploy.ps1 -Target prod
```

The command compiles changed Pascal sources with MPW, packages the resource forks as MacBinary, and waits for an installation acknowledgement for each changed module. The receiver finds each existing Finder file by name under `Prod:Modules` and saves the old file under `Prod:Module Rollback`. Relaunch `Prod:Public Address (FAT)` to use the replacements. Add `-BuildOnly` to compile offline, or `-Module ChatRoomPage` to select one module.

| Installed module | Pascal source | Recovered behavior |
| --- | --- | --- |
| Message Base | [MessageBase.p](modules/ported/MessageBase.p) | Message command dispatch, thread/index state, text filters, caller context and complete preferences. |
| Message Base (MAIL) | [MessageBaseMail.p](modules/ported/MessageBaseMail.p) | Shared message-base implementation with the original mail-specific resources. |
| FlatMail | [FlatMail.p](modules/ported/FlatMail.p) | Accessible MAIL folder listing and selection with the original MAIL? keyword. |
| FlatMessages | [FlatMessages.p](modules/ported/FlatMessages.p) | Accessible MESG folder listing and selection. |
| SelectFolderByType | [SelectFolderByType.p](modules/ported/SelectFolderByType.p) | Configurable folder-type selection, caller directory restoration and preferences. |
| SenseANSI | [SenseANSI.p](modules/ported/SenseANSI.p) | Per-caller ANSI probe, host cursor-report handling, timeout and local bypass. |
| TelnetOut | [TelnetOut.p](modules/ported/TelnetOut.p) | Address/socket prompts, outbound TCP terminal, bidirectional forwarding and disconnect cleanup. |
| ChatRoom | [ChatRoom.p](modules/ported/ChatRoom.p) | Manages caller sessions, prompts, command links, broadcasts, and preferences. Exact `/help` prints private help and returns to the prompt. |
| ChatRoom-Action | [ChatRoomAction.p](modules/ported/ChatRoomAction.p) | Reads named `ACTS` resources for actions such as `@grin`. Selects templates for ordinary, self, everyone, named-target and message forms. |
| ChatRoom-Forget | [ChatRoomForget.p](modules/ported/ChatRoomForget.p) | Toggles a caller's ignore flag with `/forget` or `/ignore`. |
| ChatRoom-Invite | [ChatRoomInvite.p](modules/ported/ChatRoomInvite.p) | Checks moderator status, toggles invitations, and handles revocation. |
| ChatRoom-Join | [ChatRoomJoin.p](modules/ported/ChatRoomJoin.p) | Checks access, changes channel and moderator, and announces departures and arrivals. |
| ChatRoom-Page | [ChatRoomPage.p](modules/ported/ChatRoomPage.p) | Resolves an online recipient and sends a page. Stock `!Alex` sends a bell and `!Alex Hi` sends a message. |
| ChatRoom-Whisper | [ChatRoomWhisper.p](modules/ported/ChatRoomWhisper.p) | Sends a private message to another caller in the channel. Stock `/Alex Hi` is shorthand for `/whisper Alex Hi`. |
| IfANSI | [IfANSI.p](modules/ported/IfANSI.p) | Links through the caller's configured ANSI or plain destination and handles the preferences dialog. |
| IfANSI - CHAT | [IfANSIChat.p](modules/ported/IfANSIChat.p) | Shares the [IfANSI Pascal implementation](modules/ported/IfANSICore.inc). Its own keyword resources select the chat destinations. |
| ANSISysOpChat | [ANSISysOpChat.p](modules/ported/ANSISysOpChat.p) | Split-screen SysOp/caller chat, keyboard hooks, scrolling and [preferences/file operations](modules/ported/ANSISysOpChatPrefs.inc), compiled through the same build engine. |

The top-level Pascal units and their shared includes are under [modules/ported](modules/ported/). The [resource templates](modules/resources/) preserve the release descriptors, dialogs, actions, and preferences. The build generates each executable `XTRN 42` from source.

The [ChatRoom regression test](cross-build/tests/check_chatroom.py) executes the built 68K entry points and archived 68K routines against the same simulated host. It checks release metadata/non-code resources, two distinct callers, helper module IDs, actual compiled filter callbacks, command output/state, introduction/roster/prompt stages, and allocation failure. This is machine-code differential testing, not a live two-terminal acceptance test.

## 2026-12-02 ChatRoom parity repair

### Preferences recovery follow-through

The original preference editor was only partially reconstructed. This pass
recovers its command and action editing paths in `ChatRoomPrefs.inc`, compiled
into the same ChatRoom module by the existing build engine.

| Original XTRN routine | Recovered behavior |
| --- | --- |
| `$1A4C`, `$1D50`, `$1FEE` | Complete command labels, checkbox semantics, empty trigger converted to CR, case-preserved 11-character keywords, provisional new rows and child cancellation. Short strings preserve their unused resource bytes. |
| `$2186` | Command-list acceptance writes PRFS; cancellation reloads it and rebinds every connected caller to the new preferences handle. |
| `$32B0`, `$350A`, `$378E` | Mouse tracking, edge scrolling and command reordering. Moves preserve the entire 100-byte row, including flags and command precedence. |
| `$25C4`, `$272A`, `$2B26`, `$0C82` | Sorted action names, empty/duplicate-name rejection, and in-place updates of the eight editable STR# entries while preserving additional entries. |
| `$2DC4` | Action-list dismissal, text export with original columns/count/footer, overwrite truncation and busy-cursor feedback. |
| `$39E6`, `$3BBE`, `$3CF2`, `$3E96` | List/default dialogs, original default-button handling and Geneva font settings, and asynchronous host-owned callbacks. |
| `$0A48`, `$0AE4`, `$404A` | Relative introduction paths, TEXT-file selection, creating/opening the introduction file, and the original disabled Channels response: “Temporarily out of service.” |

`cross-build/tests/check_chatroom_prefs.py` passes against the original and
final rebuilt executable. It executes registered dialog callbacks, with a
resource manager that actually replaces handles on cancellation and a Toolbox
list model that does not implement the module's ordering logic. Coverage
includes transaction rollback/caller rebinding, checkbox and string semantics,
poisoned unused string storage, all 16 command label combinations, action
validation/sorting/editing and retention of extra stored strings, export and
overwrite/error paths, legacy file selection and create failures, five whole-row
reorder boundaries and six installed drag callback/drop/autoscroll scenarios.
The existing ChatRoom runtime regression also passes.

An independent source reviewer checked the final Pascal against original
instructions and SDK callbacks. Findings about ignored click modifiers and
legacy file picker APIs were corrected and revalidated. No concrete source
finding remains open in this batch.

Native OS 9 acceptance passed: command dragging, edge autoscroll, Cancel
restoring the original order, unchanged action save, and action-list export.
The exported file's bytes match the original four-column layout and footer.
With Limping Ninja and Test User both in ChatRoom, command-list Cancel reloaded
preferences; subsequent messages worked in both directions and actions/help
worked. Both test callers logged out afterward; Prod remains running.

ChatRoom was installed with the standard receiver, then restarted. Final XTRN
is 28,852 bytes, SHA-256 prefix `9efb25a0ba58`. Readback after native tests
matches the Pascal build and preserves every prior non-code resource across
the seven ChatRoom modules and two IfANSI instances. ANSISysOpChat remains the
previous validated Pascal build. Local evidence is under
`cross-build/out/room-recovery/chatroom-native-*.png` and
`chatroom-native-session.txt` (ignored test artifacts).

The previous fixture kept ModuleID fixed across companions and copied expansion templates without invoking the compiled filter. Its passing results did not establish runtime parity. The reported missing action recipients, empty page fields, unconditional moderator text, and prompt differences exposed those omissions.

The sources remain top-level Pascal units built by the same build engine. `ChatRoomActions.inc` shares the action implementation between inline actions and the ACTION companion; it is compiled into both modules, not installed as another module.

| Original XTRN location | Pascal implementation / correction |
| --- | --- |
| ChatRoom `$0DAA–$16DC` | `FilterText`: saved parent module ID; MESSAGE/I/CHANNEL/TARGET/MODERATOR substitution; conditional stack push/pop, numeric and target gender conditions; previous-filter delegation. User names come from the host user index, including offline names. |
| ChatRoom `$4422`, `$4504` | `InChannel`, `WhosHere`: active session, exact channel, sysop-chat exclusion; original colors, separators and empty-room template. |
| ChatRoom `$486E` | `Broadcast`: sender/excluded-recipient handling, echo, expansion, trailing-space purge, recipient ignore flags. |
| ChatRoom `$4AF8` | `LookupUser`: numeric ID first (including leading zeros), exact name next, prefix last; failed lookup preserves the caller's output variable. |
| ChatRoom `$4CCC–$4E98` | `InterruptPrompt`: CountChars, prompt type exclusion, distinct interrupt/erase options, original ANSI/plain erasure and wrap behavior. |
| ChatRoom `$4FC2` | `Kick`: caller-context switch, prompt preservation, departure/default-channel arrival, moderator reset and restart flag. |
| ChatRoom Main `$5336` | Saved module identity, active/idle/receive/connect/logon/disconnect dispatch and phases 0–4. Sysop-chat suspension preserves input; bare actions execute inline. |
| ChatRoom-Action Main `$03F4` | No-target/all/text/self/named-target paths; availability before ignore checking; local acknowledgement and direct target message before other-recipient broadcast. |
| ChatRoom-Page Main `$0324` | Recipient resolution, availability, ignore checks, bell/message forms and preserving recipient prefix on wrapped input. |
| ChatRoom-Whisper Main `$03E0` | Recipient resolution and private delivery; active membership now uses the session record. See the deliberate correction below. |
| ChatRoom-Invite / ChatRoom-Join | Invite ALL updates individual flags and the future-connection default; individual revocations remain effective. Creating a new channel clears invitations; joining an existing channel checks its moderator's individual invitation. |

### Independent review

The isolated reviewer first read SDK/module documentation without reading the implementation, then reviewed the corrected Pascal independently. Confirmed findings addressed:

- Whisper read byte 2 of the host user record rather than the ChatRoom session's active flag.
- Blocking preference editor loops stalled the BBS. Editors now register callbacks using `BBSDialog` / `QuasiModal` and return to the host.
- Existing callers' flag handles could remain undersized after a failed connection allocation. Failed sessions are not published; direct flag accesses are bounded. The regression test injects allocation failure and checks guard bytes.
- Asynchronous action editors could retain an ACTS handle released by live action execution. Editors retain resource IDs and control text, then reacquire the resource on save.
- Callback code now stays pinned until the last chat session/dialog releases its ownership.
- Nil checks precede session dereferences, including with eager Pascal Boolean evaluation.

### Compatibility decisions and verification limits

`/help` remains the requested addition. The archived Whisper availability routine at `$0340/$036A/$0392` reads the current helper ModuleID instead of the parent ChatRoom ID. The differential test reproduces that failure separately; the port uses the parent ID and session active flag so whispers can work. Memory-failure guards and shared callback ownership are defensive corrections, not claims about identical failure behavior.

The original's omission of the page-echo default during fresh-user initialization and its legacy `ESC A` wrapped-line sequence are retained. The reviewer flagged them as conventional behavior concerns; the archived instructions and direct comparisons establish that they are original behavior.

The runtime fixture alone did not establish preference-editor parity. That
gap is closed by the subsequent preferences recovery and native acceptance
recorded above. The seven corrected ChatRoom modules were deployed through
the receiver and read back to verify installed code and resources. Broader
operational testing is separate from restoration acceptance, not an implied
list of unfinished recovery work.

**ANSISysOpChat** is the separate split-screen SysOp chat editor. Its [first-pass reconstruction](docs/ANSISysOpChat.pas.txt) is historical analysis, superseded by the complete Pascal implementation described in the restoration follow-up below.

## 2026-12-02 comments and validation follow-up

Added explanatory comments to all seven ChatRoom Pascal units, their three shared includes, and `IfANSICore.inc`. The comments explain callback lifetime, parent-module identity, session and user identifiers, recipient-specific ignore flags, command routing, invitation ownership, prompt interruption, asynchronous preference editing and ANSI fallback behavior. The separate ANSISysOpChat pseudocode also received explanatory comments. Comments describe the reasons for the code rather than narrating each assignment.

All nine compile-ready modules rebuilt with the standard `Build-Deploy.ps1 -Target prod -BuildOnly` command. Their packaged binaries are byte-for-byte unchanged by the comment pass. No production replacement or restart was needed for these comments. An independent source review of ChatRoom found no new confirmed runtime defect.

### ChatRoom validation

The executable regression suite passed again: all seven packages retain release metadata and non-code resources; private `/help` accepts another line; 15 routing cases; all six companion usage/forwarding entries; two-caller actions, paging, whisper, ignore, invite and join; original-versus-rebuilt filters and 24 prompt cases; 22 companion comparisons; eight main command/state comparisons; introduction/roster/prompt phases; immediate/deferred delivery and idle; and allocation-failure bounds. The original Whisper helper-ID defect remains an explicitly documented difference.

The tests now read the original ChatRoom XTRN directly from the extracted release resource fork instead of relying on an untracked disassembly scratch file.

### IfANSI and IfANSI - CHAT validation

The new tracked [IfANSI test](cross-build/tests/check_ifansi.py) runs each archived variant and its current standard-build Pascal replacement against the same host fixture. **Each variant passed 22 routing comparisons and 12 preference/error comparisons**, plus invalid-signature rejection, unused-event handling, dialog reopening and non-code resource preservation.

Routing covers ANSI bytes 0, 1, 128 and 255, successful and failed destinations, ANSI-to-plain fallback, final error/pop behavior, and non-first caller/module indices. Preferences cover existing and missing keywords, empty-string saves, each independent write failure, selecting an already-open window, closing/disposal/unlocking and reopening. Calls return with the expected stack and host A5 intact. Original preference callback bodies are entered directly; the THINK loader-generated trampolines are not simulated. Rebuilt callbacks are called through their registered pointers.

This preserves the original's lack of handling for failed dialog allocation or failed dialog registration. Those failure modes are not certified safe by the passing tests. Native Mac window interactions and the host's real link destinations remain live acceptance checks.

### ANSISysOpChat validation

At this earlier comment pass, the [ANSISysOpChat test](cross-build/tests/check_ansisysopchat.py) executed only the **archived machine code**, with independent expected state/output checks. The subsequent restoration below adds the actual Pascal replacement and original-versus-rebuilt comparisons.

Passed: seven path cases; five cursor-spacing cases; seven odd/even pane heights checking retained rows, color attributes and cursor placement; staged entry and both keyboard-hook installations; caller line storage and scrolling; exit, hook restoration and code unlock; disconnect and resource release at shutdown; incompatible host rejection; missing backdrop reporting; failed caller-state allocation and subsequent no-op events; preference-window reuse, all eight geometry fields, backdrop text saving, resource writing, disposal and reopening. Original preference callback bodies are called directly, without emulating loader-created trampolines.

The review documented original limitations rather than silently changing them:

- Exit/disconnect leaves the two separately allocated pane handles undisposed; the test reproduces disposal of only the outer session handle.
- Stage-two pane allocations are unchecked in the archived flow. The allocation-failure test covers the outer caller-state allocation, not safe recovery from either pane allocation failing.
- The SysOp input routine indexes its saved lines using `row - 2`, assuming the default top row even though preferences permit another top row.
- Scrolling redraws the lower area but leaves its saved row records intact; the recovered description now explains this distinction.

At that earlier stage, the per-window key-input callback ABI and partial-key
handling, file picker/open/embed branches, native rendering and live multi-user
behavior were unverified. The subsequent Pascal restoration and acceptance
record below supersede this historical gap list; it is not current open work.

### Repeating the checks

After the normal Prod build, run these scripts with the installed Python/Unicorn test environment (the same environment used for `check_modules.py`):

```text
python -B cross-build/tests/check_chatroom.py
python -B cross-build/tests/check_ifansi.py
python -B cross-build/tests/check_ansisysopchat.py
```

The scripts require the extracted `PA-BBSv1.0b4d6` release and current build artifacts. They do not connect to or restart Prod.

## 2026-12-02 ANSISysOpChat Pascal restoration

Replaced the incomplete recovery deliverable with [ANSISysOpChat.p](modules/ported/ANSISysOpChat.p) and [ANSISysOpChatPrefs.inc](modules/ported/ANSISysOpChatPrefs.inc). All module paths are implemented in Pascal: initialization/defaults, connect/disconnect, staged chat entry, caller line handling, local keyboard input, exit, preferences and file picker/open/embed operations. Its six-resource package preserves the release non-code resources and compiles an 8,894-byte XTRN through the existing engine. No archived executable is packaged as its implementation.

| Original routine | Recovered Pascal |
| --- | --- |
| `$0056`, `$0104`, `$021A` | `FixPath`, `SimplifyPath`, `SkipForward` |
| `$02AE` | `ScrollText`: pane-specific redraw, retained rows, attributes and erasure |
| `$05B8`, `$05D6` | `LockoutKeyProc`, `MyKeyProc`: exact callback frame, partial keys, echo, prompt/context swapping |
| `$0B4C`, `$0B9E`, `$0D34` | Preference disposal, save and event callbacks |
| `$11E2` | Main event dispatcher, lifecycle and three active stages |
| `$207C` | `CreateBackdropFile`: hierarchical create/get-info/set-info |

The keyboard ABI is `keyCode, modifiers: Integer; window: WindowPtr` (eight bytes), not the incomplete signature in the first-pass notes. The prompt-input processor takes five pointers, including count and consumed by reference. The preferences event callback takes a word and two pointers (ten bytes). The prompt snapshot is exactly 1,810 bytes. V1 terminal callbacks explicitly receive the terminal pointer, unlike the older SDK declarations.

### Independent review and executable evidence

An independent reviewer checked the original instructions and SDK, then reviewed the Pascal. It found a cached resource-data pointer across host geometry-edit callbacks. The implementation now retains the handle and reacquires its contents after each host call. A regression forces the preference resource to move and poisons its former memory, confirming the fix against original behavior.

Live preference-save readback then caught a second recovery defect: MPW copied unused bytes of a fixed-size string buffer, whereas the original wrote only its length byte and contents. Both the preference backdrop save and completed-line store now use explicit length-sized copies. Tests poison stack locals and unused row-string storage; original/rebuilt comparisons pass, and a repeated native save preserves the entire original preference resource byte-for-byte.

Both executable suites pass with `--compiled`:

```text
python -B cross-build/tests/check_ansisysopchat.py --compiled
python -B cross-build/tests/check_ansisysopchat_files.py --compiled
```

Coverage includes seven path cases, five cursor-spacing cases, seven pane heights, lifecycle/caller output, fresh defaults, missing-backdrop reporting, failed outer-state/preferences allocation, preferences save/reopen and moving resources. Sixteen keyboard scenarios compare actual original and rebuilt hooks with no/partial/full key consumption, echo, line completion, scrolling, and host mode/prompt restoration when another caller or module is active. Fifteen file-preference scenarios compare chooser cancellation/settings/open failure, file creation and metadata errors, existing/new embedded settings, resource-fork creation retry, and resource/allocation failures. Tests compare semantic host calls, output and state, and assert stack cleanup. All non-code resources match the release.

### Installed build and live checks

The existing Prod resource fork was saved under `.pa-local/prod-before-ansisysopchat/`, and site settings captured before replacement. The normal receiver acknowledged installation; Prod was restarted. Final read-only disk readback, including after the native preferences save, confirmed installed XTRN SHA-256 `3161d5ddfb485ee4ae848068a026722585c14d1714f3e668fb20d76874016294` and preservation of every prior non-code resource.

In the actual OS 9 host, local SysOp logon entered ANSISysOpChat through the User menu, displayed its split-screen backdrop, accepted twelve lines through the real keyboard hook, scrolled the SysOp pane, and exited back to the main menu. No error appeared in the BBS error window. Screenshot evidence is in the ignored build output at `cross-build/out/ansisysopchat/live-sysop-scroll.png`.

The native preferences dialog also opened with all eight geometry fields and the configured backdrop populated, then closed through its save/disposal callback and returned to the caller window. Its screenshot is `cross-build/out/ansisysopchat/live-preferences.png`.

The subsequent two-caller live test connected Test User over Telnet while Limping Ninja remained locally logged in. The SysOp keyboard sent text to Test User's upper pane; remote input appeared in the lower pane. Twelve lines from each side exercised both scroll paths. Exiting restored the remote main-menu prompt, and both test sessions were logged out. Evidence: `cross-build/out/ansisysopchat/live-two-caller-scroll.png` and the ignored `cross-build/out/room-recovery/ansi_remote_log.txt`. No BBS error appeared. IfANSI - CHAT's native preferences also opened and closed with unchanged keyword values.

Native chooser/open/embed actions are covered by 15 machine-code comparisons but were not clicked through in Prod. Prolonged sessions and exhaustive terminal compatibility are not established by these checks. The fixture and live scenarios provide concrete evidence, not a mathematical guarantee for every possible host state.

### Explicit compatibility limitations

The port retains the documented original pane-buffer leak, unchecked pane allocations/pending-key growth, fixed SysOp `row - 2` indexing, and embedded CHAT resource ID mismatch. These are legacy defects, not claims of sound design. The 504-byte pending-key region ends at the saved SysOp string. Fixing these behaviors would be a separate, documented maintenance change rather than silently calling altered behavior identical.

One deliberate correction concerns padding longer than 81 characters. The
original seed at XTRN `$21C8` contains exactly 81 spaces. Instructions
`$02C2–$02D6` copy its 82 bytes, including the length, into a local Str255;
`$0350` and `$0536` then change the length without initializing any additional
characters. The replacement fills all requested padding with spaces. This
preserves the intended line erasure and deliberately avoids sending stale
stack contents; it does not claim byte equivalence to undefined memory.

`cross-build/tests/check_ansisysopchat_padding.py` executes both binaries with
two distinct stack-fill patterns. All 328 comparisons covering every length
0–81 in both redraw and erase paths match. Another 24 cases at lengths 82,
83, 127, 253, 254 and 255 reproduce the original's dependence on stack contents
and verify initialized spaces in the replacement, unchanged row records and
cursor positions, and the same 255-byte output clipping. This is a documented
original defect correction, not an unresolved decompilation path.

## 2026-12-02 SenseANSI and TelnetOut recovery

Status: **PASS** — complete Pascal recovery, independent review, original/rebuilt
executable comparisons and native replacement acceptance. Both are deployed in
Prod and the BBS has been restarted. No identified fidelity gaps remain in these
two restorations. UseModem is explicitly deferred
until its serial hardware path can be tested. This pass makes no intentional
behavior changes to either original module.

The complete Pascal units are `modules/ported/SenseANSI.p` and
`modules/ported/TelnetOut.p`. Their resource templates preserve the original
XINF descriptors. The standard build engine compiles both executable XTRNs;
neither package contains the original executable as a substitute. Build sizes
are 1,214 and 2,488 bytes respectively, with two resources per module.

| Original routine | Recovered behavior |
| --- | --- |
| SenseANSI `$006E`, `$008C`, `$00EA` | Compatibility/event dispatch, six-byte per-caller allocation and disconnect disposal. |
| SenseANSI `$0142`, `$01B2`, `$023E–$02CC` | Local bypass, exact terminal query, input consumption, signed timeout and cursor-report checks, final unlock. |
| TelnetOut `$00C2`, `$00E0`, `$0116` | Dispatch, 264-byte caller state, terminal backlink clearing and disconnect cleanup. |
| TelnetOut `$0248`, `$028E`, `$030E`, `$041E` | Address/socket prompts, default port 23, TCP opening and caller-to-terminal forwarding. |
| TelnetOut `$04DE`, `$0568` | Terminal-to-caller forwarding, lost connection, module return and host-context restoration. |

Source inputs are the archived v1.0b4d6 forks under
`extracted/PA-BBSv1.0b4d6/PA-BBSv1.0b4d6/Modules`. Original XTRN SHA-256:

- SenseANSI: `4da9be5e06a3be93f38064f0d6594999ca22b873025f5f5344fcfba4aa204954`.
- TelnetOut: `01fcea0e62cd1c0bebae7c0d7bc3b6566f798a9bbcfe6e49bdb311a0ed23be21`.

Raw assembly and Ghidra C were compared with the Pascal. The C retains Pascal
stack artifacts; original instructions and differential execution resolve those
ambiguities. Local analysis artifacts are in `cross-build/out/senseansi-recovery`
and `cross-build/out/telnetout-recovery`.

Independent review and executable tests corrected TelnetOut's error punctuation,
exact output bytes, canonical Boolean success test, host record alignment,
unsigned string lengths and required handle lookups after host callbacks. V1
NewTCPTerminal takes four Boolean arguments and the numeric prompt uses 32-bit
bounds; the older SDK declarations are not used for these calls. The first
Boolean enables Telnet protocol processing (`useTelnetProtocol`). A subsequent
[host trace](docs/NewTCPTerminal-flag-trace.md) established its meaning through
both receive/send consumers and the native "Use Telnet Protocol" checkbox.

`check_senseansi.py` passes 176 original/rebuilt comparisons, including the exact
probe, strict signed 300-tick timeout and wrap boundaries, input precedence and
consumption, cursor sentinels, allocation failure, local bypass, changing host
context and separate callers. `check_telnetout.py` passes lifecycle comparisons,
20 socket/open results, seven forwarding gates, abort/allocation/cleanup/no-op
paths, two callers with independent terminals, long input-count truncation,
poisoned string storage and callback-driven module/backlink changes.

Original details are preserved rather than silently repaired: SenseANSI still
queries the cursor after timing out and can therefore pop twice; it delegates
report parsing and successful ANSI detection to the host. Both modules leave
disposed caller slots for host teardown. TelnetOut preserves silent allocation
failure and the original terminal-input assumption that a positive input count
has a valid backlink. These are observed original contracts/limitations, not
unfinished recovery paths.

### Native acceptance and installed verification

Original and rebuilt SenseANSI emitted identical caller bytes for a silent
terminal (username prompt after 5.03 seconds) and a fragmented cursor report
(0.50 seconds). Immediate replies reached the username prompt in 0.06 seconds
with both versions. The timeout and fragmented-report logs are compared byte
for byte by `cross-build/out/room-recovery/compare_terminal_live.py`.

Original and rebuilt TelnetOut were exercised through the same temporary,
unsaved ChatRoom command route, with a second caller logged in. Both accepted
empty-address cancellation, connected to the controlled TCP peer at
`10.0.2.2:2324`, forwarded `caller-to-peer` plus CR unchanged, delivered the
peer's ANSI-colored reply unchanged, and returned to the ChatRoom prompt after
peer closure with identical Connection Lost output. The comparison script
asserts identical caller output across the whole abort/connect/traffic/loss
transaction and identical peer-received bytes. Evidence logs are
`cross-build/out/room-recovery/telnet-{original,rebuilt}.log` and
`sense-{original,rebuilt}-{silent,fragmented}.log`.

The temporary command edit was cancelled, both test callers logged out, and
the BBS error window remained empty. Read-only live disk verification confirms
the ChatRoom preferences are unchanged and both installed executable resources
match the standard Pascal build, with all prior non-code resources preserved:

- SenseANSI: `035fdaaa480e10ed0de5cca59e7a4d8907bb7777152e83206c25017b63230d9d`.
- TelnetOut: `2d58f67d058ece2953d785085dd7e56e7f6b53cdd528b26bbecf926b1affc535`.

Pre-installation forks remain in `.pa-local/prod-before-terminal-modules/`.
This batch deliberately changes no original behavior; UseModem remains for
the final batch when its serial path is testable.

## 2026-12-02 Message Base and folder-selector recovery

Status: **PASS**. Complete Pascal implementations, independent review,
original/rebuilt executable comparisons and applicable native acceptance pass.
All five are deployed in Prod and verified by installed resource readback.
No identified fidelity gap remains in this batch. These ports compile through
the standard engine; no original executable substitutes for Pascal.

| Finder module | Pascal source | Shared implementation / purpose |
| --- | --- | --- |
| Message Base | [MessageBase.p](modules/ported/MessageBase.p) | MessageBaseCore.inc and MessageBasePrefs.inc; public message context, commands, filtering and preferences. |
| Message Base (MAIL) | [MessageBaseMail.p](modules/ported/MessageBaseMail.p) | Same implementation; original MAILBASE descriptor and distinct mail preferences. |
| FlatMail | [FlatMail.p](modules/ported/FlatMail.p) | FolderSelectorCore.inc; accessible MAIL folders and child-handler routing. |
| FlatMessages | [FlatMessages.p](modules/ported/FlatMessages.p) | Same selector; accessible MESG folders. |
| SelectFolderByType | [SelectFolderByType.p](modules/ported/SelectFolderByType.p) | Same selector; configurable MTYP. Stock type is zero. |

Source provenance is the extracted v1.0b4d6 distribution under
`extracted/PA-BBSv1.0b4d6/PA-BBSv1.0b4d6/Modules`. Message Base and Message Base
(MAIL) share a 13,914-byte original XTRN 42; their twelve non-code resources
per instance remain exact, including distinct MPRF command lists. The three
selectors share a 2,940-byte original XTRN 42 (SHA-256
`6bd3113b4b555e3da6bb0895fcd7f77f64eb9ab5029c3c80fe051b00b9e67654`). Their
non-code resources are likewise preserved. Original assembly and Ghidra C
are retained locally under `cross-build/out/messagebase-recovery` and
`cross-build/out/folder-selector-recovery`; trap and Pascal-stack decompiler
artifacts were resolved against original instructions and execution.

| Original routine ranges | Recovered behavior |
| --- | --- |
| Message Base `$042C–$18DD` | Preferences/defaults, command editing, list dragging and asynchronous callbacks. |
| Message Base `$190C`, `$2224` | Output substitutions, condition forwarding and physical-record index rebuilding. |
| Message Base `$22EA–$2A54` | Event dispatch, initialization and caller allocation/disposal. |
| Message Base `$2B2E–$335E`, `$3362` | Folder/thread/read/display/command state machine and multi-caller maintenance. |
| Selectors `$02E0–$0530` | Preference save/disposal, exact OSType handling and dispatch. |
| Selectors `$0534–$08FE` | Caller ownership, accessible-folder discovery and paced/abortable listing. |
| Selectors `$0902–$0AB4` | Prompt/selection, child entry and directory restoration. |

Detailed evidence: [Message Base](docs/message-base-recovery.md),
[preferences](docs/message-base-preferences-recovery.md),
[original host trace](docs/message-base-host-trace.md), and
[folder selectors](docs/folder-selector-recovery.md).
Host tracing established that slots `$43C/$440` push/pop shared directory
context independently of output-filter restoration; index entries are physical
record ordinals, while QScan is the highest-read sequence. Numeric-condition
callbacks report recognized syntax, not comparison truth. Selector tracing
established StartRepeating/abort state, flat-handler lookup and MTYP ownership
across asynchronous callbacks. Pascal comments and fixture side effects reflect
these findings.

Independent review corrected strict numeric Boolean handling, signed-word
field addressing, ValidRect calls and raw stored flag bytes. Selector review
corrected logical access shifts, string-tail preservation and resource-read
failure behavior. Findings were fixed and tests rerun. No intentional behavior
change is introduced. Original unchecked allocations, disconnect ownership,
copy tails and signed-displacement overflow are documented and preserved.

The standard engine builds each Message Base into 19,992 code bytes and each
selector into 3,300 code bytes. `check_message_base.py` passes 184 runtime/filter
comparisons plus lifecycle, allocation failure, two-caller context restoration
and teardown-ownership assertions. It executes installed filter/rebuild callbacks
and all public/mail commands. `check_message_base_prefs.py` passes registered
drag/autoscroll, add/edit/remove/save/cancel/default, poisoned-storage and signed
offset boundary cases. `check_folder_selectors.py` passes 168 comparisons over
all three copies, including preference callbacks, access/security, listing abort,
child return, changing host context and simultaneous callers. All compare
original/rebuilt behavior and verify exact non-code resources.

### Native acceptance and installed verification

The original modules have been exercised in the actual Prod host with a
populated Restoration Test conference. The public transaction lists/selects the
conference, reads its test message, shows Help and returns to the main menu;
the original mail transaction displays a message for Test User. An earlier
empty-folder transaction records the original no-message-bases response.
Evidence is in `cross-build/out/room-recovery/message-original.log` and
`message-original-populated.log` with corresponding JSONL command records.
These original-only runs establish a baseline, **not replacement acceptance**.

The rebuilt public workflow matched the original exactly across 1,081 caller
output bytes for `M`, `L`, `1`, `1` plus Return, `?`, `Z`, and `Q`: conference
listing/selection, message display, help, invalid input and return. Local
Limping Ninja and remote Test User were simultaneously connected to the same
Restoration Test fixture. No BBS error output appeared.

Native Message Base preferences rendered the full Commands list. Editing Q
showed the original keyword and flags; changing its trigger to X then pressing
Escape cancelled that edit. Dragging Q down to row 8 visibly reordered it;
dragging below the list exercised autoscroll. Escape cancelled the parent list
changes, then Command-W saved the main preferences. The MAIL preferences also
opened and saved with the correct title and defaults. FlatMail displayed MAIL
after a fresh restart; see the selector recovery record. The native MAIL runtime
was not entered: the existing CheckEmail route is a different module. Its shared
implementation and distinct resource variant were compared by machine execution.

The receiver filename whitelist was corrected to accept parentheses, preserving
the original `Message Base (MAIL)` Finder name. All five modules were installed
through the normal receiver and Prod restarted. Final resource readback confirms
that every non-code resource matches its pre-deployment counterpart and the
installed XTRN resources match the compiled Pascal builds:

| Installed modules | Code bytes | XTRN SHA-256 |
| --- | ---: | --- |
| Message Base; Message Base (MAIL) | 19,992 | `643a5422b54c2dbc47bbcc3eed74b4115756838ade7e657534dfcaf8a2833c27` |
| FlatMail; FlatMessages; SelectFolderByType | 3,300 | `086f0c94aeef247f546781ae2d80b6267f8bbce5de7498903d19787edea6e80e` |

This acceptance records the source review, executable comparisons and native
checks actually performed; it does not claim exhaustive mathematical proof.

## Seven message commands — PASS, deployed and verified

Conversion completed 2026-12-02. Source: stock Prod v1.0b4d6 message modules
under `extracted/PA-BBSv1.0b4d6/PA-BBSv1.0b4d6/Modules/Message Base Modules`.
Each has its own compile-ready Pascal unit in `modules/ported`. Shared ABI
includes are `MessageNavigation.inc`, `PostingABI.inc` and `ThreadDeleteABI.inc`.
Resource templates contain only original non-code resources; the standard
engine compiles and packages new XTRN code. None wraps the old executable.

| Module / Pascal source | Original entry | Completed conversion | Compiled code bytes |
| --- | --- | --- | ---: |
| NextMsg / `NextMsg.p` | `$0064` | Advance selection, index mapping, exhaustion and scan continuation | 904 |
| PrevMsg / `PrevMsg.p` | `$0064` | Previous selection and original boundary behavior | 724 |
| NextNewMsg / `NextNewMsg.p` | `$0064` | Host new-message search, physical-to-visible mapping and scan continuation | 1,076 |
| PickThread / `PickThread.p` | `$01B4` | Caller allocation/disposal, all 14 phases, listing, selection, creation, deletion and purge protection | 5,750 |
| Post / `Post.p` | `$0204` | All nine phases: access, recipient, title, editor, posting credit, anonymity, write and cleanup | 4,488 |
| Post Reply / `PostReply.p` | `$0290` | Selection validation, deferred POST routing, recipient/anonymity/subject preparation and international prefix comparison | 1,608 |
| DeleteMsg / `DeleteMsg.p` | `$0064` | Permission, confirmation, index refresh, deletion and selection update | 2,094 |

Full original routine maps, host offsets, ownership rules and preserved quirks:
[navigation recovery](docs/message-navigation-recovery.md),
[posting recovery](docs/message-posting-recovery.md),
[thread/deletion recovery](docs/message-thread-delete-recovery.md), and
[shared host trace](docs/message-base-host-trace.md).
Original disassembly and Ghidra exports are retained in the corresponding
`cross-build/out` recovery directories. Separately named analysis copies remove
unsupported traps for C analysis; those copies are not build inputs. Original
instructions and the SDK establish trap semantics and Pascal stack cleanup.

### Source and build validation

- Independent navigation review by the thread/deletion agent corrected notice
  framing to the original `CR LF LF + text + CR LF`.
- Independent DeleteMsg review by the navigation agent found no remaining
  source discrepancy after exact original output strings were restored.
- Independent Post/PostReply review by the navigation agent corrected the
  inlined `IUMagString` trap to `$A9ED`. The original out-of-line helper used
  `$ADED` to pop its own return address; that auto-pop is incorrect inline.
  The root also checked all nine Post phases, Reply flow and raw prompt bytes.
- Independent PickThread review by the posting agent found no remaining source
  discrepancy. Static inspection of compiled instructions confirmed the
  96-byte thread record stride and raw `noPurge` byte intersection, without
  Boolean canonicalization. Production InputNumber uses longword bounds.
- Host tracing resolved scan-owned flags and the two-pop continuation, physical
  index versus quick-scan sequence, deferred Link/editor routing, posting-credit
  compensation, thread record ownership, deletion markers and purge protection.
  No identified source/ABI meaning remains unresolved in these seven modules.
- All seven compile with `cross-build/Build-Deploy.ps1 -Target prod -BuildOnly
  -Module NextMsg,PrevMsg,NextNewMsg,PickThread,Post,PostReply,DeleteMsg`.
  The corrected PostReply was rebuilt afterward. Parsed resource-map checks
  confirm exact original non-code data, names and attributes in every package.
  Each packaged XTRN differs from its original and comes from the Pascal build.

Original quirks are retained: unchecked previous-row arithmetic; failed scan
saves still continuing; Post's unusual access predicate; ignored posting/deletion
write results; original prompt spelling; and context changes across module
returns. These are documented, not silently redesigned. No feature extension
was added in this batch.

### Build identities and acceptance status

| Module | Compiled XTRN SHA-256 |
| --- | --- |
| NextMsg | `0840839a0ae23437502c0525ae04d386f50f6f889daf7b1c20ed4a27bb81b2ec` |
| PrevMsg | `a22afa93ead952de47d8f028864cde0962d5d8057bc6c080e1d99928a9083aeb` |
| NextNewMsg | `1b943932e315758a8b2dff2d4d6525384c568024e74f3355227dc8534aeff521` |
| PickThread | `2ecccb43f084b9df36dbca237449c673acad67e14cde6ed1bbc9addce62007a0` |
| Post | `f1db0144e3aaa7633dd393355fb0d1cbe9e3f63ca86b13f13a3cf523b8d9c2f9` |
| Post Reply | `7a31b7b6533f45d64745171c4a8056c5c10ab738d7c9ca87a2c387d0906a98f1` |
| DeleteMsg | `a7aaf73daee7e2b3b7f287141336caf201ed13b125f72e065d7c10ab0b4368b2` |

Packaging evidence is recorded locally in
`cross-build/out/message-command-conversion-packaging.json`. Source review,
compilation and original/rebuilt machine-code comparisons are complete. The
final independently reviewed suites pass 408 navigation, 376 posting/reply,
336 thread-picker and 994 deletion scenarios: **2,114 total**. Original and
rebuilt native sessions, deployment and installed readback are complete.
These seven are included in the accepted restoration inventory.

### Executable validation follow-through

The user authorized baseline/rebuilt testing and deployment after the conversion
pass. Execution exposed two conversion discrepancies that source review had
missed. Both are corrected and independently reviewed:

- Navigation's shared context must be a **packed record**. MPW otherwise gives
  unpacked Byte fields word-sized storage, moving the rebuild callback from
  offset 614 to 620 and writing flags with the wrong width. The corrected
  layout preserves consecutive flag bytes and the callback ABI.
- Post Reply must preserve titles shorter than three characters when checking
  the reply prefix. MPW Copy differs from the original compiler's clamping
  behavior, so the conversion now truncates only strings longer than three.

The build identities above reflect these corrections. Detailed executable
coverage and independently reviewed fixture contracts are recorded in the
three recovery documents. Native acceptance and installation also pass.

Installed resource readback now confirms all seven XTRN resources match the
build identities above, with every prior non-code resource unchanged. Backups
are under `.pa-local/prod-before-message-commands`; delivery used the normal
Prod receiver and rollback folders. Native original/rebuilt outcomes and
desktop cleanup are recorded in
[native acceptance](docs/message-command-native-acceptance.md).

Native checks created the Fidelity Threads message base and separate original
and rebuilt baseline threads. They exercised posting, replying, editor saves,
next/previous/new/re-read/help, deletion cancellation/confirmation, and thread
add/list/select/nonpurge/delete/quit. Two callers operated concurrently; the
local caller read the remote caller's messages, was denied deletion of another
user's message, and refreshed to the surviving reply after remote deletion.
The original delayed count refresh after replying was reproduced, not changed.

Three full message renderings match byte-for-byte after normalizing only the
different test-thread labels (1,516 bytes total); reader help matches all 176
bytes. This is not a claim of identical whole sessions: exploratory inputs and
test-thread numbering differ. Exact transcripts and the comparison report are
linked from the native acceptance record.

Prod remains running. Temporary Script Editor/Finder windows and the receiver
were closed; the remote test socket was disconnected. Only normal BBS windows
remain, with the local caller at Main Menu and an empty Error Window. No
outstanding fidelity or acceptance task remains for this seven-module batch.


## All 25 retained-source Prod implementations — PASS and deployed

The user authorized merging all production deltas, then comparing original and
rebuilt code, function and output. The
[validation report](.pa-local/prod-restoration/validation-report.md) records
all 25 implementations / 31 Finder instances, the latest executable suites,
independent review links, native acceptance and installed readback. All 31
original installed resource forks were captured before changes; their code
matched the audited archive. Final readback preserves every passive resource,
exact Finder identity and installation path while matching the tested Pascal
code. The separate three drawing fixes also pass these delivery checks.

| Implementations | Completed evidence |
| --- | --- |
| ModulePrefs, Defaults, LogInChain, Login, NewUser, Disconnect, Quit | Reviewed Pascal, executable comparisons, complete registration/chain transcript, native preferences and nested Quit pass. [Navigation](docs/prod-navigation-restoration.md), [review](docs/prod-navigation-independent-review.md). |
| Notices, UsersOnline, PageSysop, Pause, TodayLog, YesterdayLog, ShowStats, SysOpChat, ShowFile | Runtime/preferences comparisons, independent review, actual log pages, bidirectional SysOpChat and native chooser/editor pass. [Display](docs/prod-display-restoration.md). |
| MainMenu | Full rule engine/preferences, independent review, native routing and drag/cancel replay pass. [Restoration](docs/prod-mainmenu-restoration.md), [review](docs/prod-mainmenu-independent-review.md). |
| CheckEMail, SystemNews, WriteNews | Lifecycle/disposal/author-copy comparisons, independent review, native mail-now/news flows and persisted caller scans pass. [Mail](docs/prod-mail-restoration.md), [review](docs/prod-mail-news-independent-review.md). |
| Feedback, Email | Runtime/preferences review, native reply/forward/delete, full rendered messages, attachment download and persisted headers/bodies pass. [Mail](docs/prod-mail-restoration.md). |
| Editor | Production commands/upload/import, 262 executable cases plus independent cases, strict terminal replay and native local chooser accept/cancel pass. [Editor](docs/prod-editor-restoration.md). |
| SendMail | Production delivery/SMTP, independent review, actual attachment upload and exact accepted/rejected SMTP wire comparisons pass. [Mail](docs/prod-mail-restoration.md), [review](docs/prod-sendmail-independent-review.md). |
| Trans | Protocols, listing access, queue/accounting, real XMODEM/YMODEM transfers, countdown cancellation, exact matched output and independent fixture review pass. [Transfers](docs/prod-trans-restoration.md), [review](docs/prod-trans-independent-review.md). |

The single engine compiles each unit once and packages its configured instances.
MainMenu also supplies Prompt; LogInChain supplies WelcomeChain; ShowFile also
supplies Main menu text, WelcomeText, Display Message and MsgHelp. Each retains
its own passive resources. [Packaging review](docs/prod-instance-build-review.md).

Stronger tests also corrected earlier Message Base/ChatRoom pen modes and the
ChatRoom redraw region/frame. Independent review, executable comparisons,
native acceptance and deployment pass. [Drawing evidence](docs/preference-drawing-fidelity.md).
Host caller3735 means output word wrapping, verified by executing the original
host dispatcher/filters. [Host trace](docs/host-output-word-wrap-trace.md).

The native evidence includes a 4,205-byte registration transcript, exact ASCII
chat/log output, 67 mail/editor/news command-step comparisons, seven complete
message/readback comparisons, real protocol payloads and durable storage checks.
Each report states its comparison boundaries and explicit dynamic-field
substitutions; these are not blanket ANSI/whitespace normalization or a claim
of exhaustive equality for every possible input. The original WriteNews
uninitialized-header defect is preserved, with initialized fields and actual
consumer gates verified in the [storage trace](docs/prod-news-header-storage-trace.md).


## Final six Prod implementations — PASS and deployed, 2026-12-03

FileScan, Hier, MsgNewScan, SetUserDirectory, SetUserFile and Text File are
complete Pascal in `modules/ported`, built and delivered by the single normal
engine. Source provenance, original offsets, recovered flow and fixes are in
[FileScan](docs/filescan-restoration.md), [Hier](docs/hier-restoration.md),
[MsgNewScan](docs/msgnewscan-restoration.md) and
[the path setters/Text File](docs/user-path-setters-restoration.md).

Independent source/fixture reviews and 1,855 original/rebuilt executable
comparisons pass, alongside 35 actual-host executions and eight packaging tests.
The paired live run passes 28 primary and seven second-caller captures:
**11,777 identical bytes without normalization**. It covers directories/aliases,
text output and EOF/reset, actual file listings and no-new scans, early message
scan exit/resume, both threaded areas, exhaustion and independent callers.
Native setter choosers/save and Hier edit/drag cancellation also pass.

Read-only translated RAM inspection independently verifies SetUserFile changes
the filename from empty to `Read Me` in both builds. The original uninitialized
volume input remains preserved; different numeric stack residues are recorded,
not called equal. Host tracing resolves the ten-character loaded-keyword clamp.
The invalid twelve-character temporary R route is not a successful native test.
Text abort is covered by paired executable tests; the CR-only native fixture
reaches EOF without an intermediate pager. See the
[native record](docs/remaining-prod-native-acceptance.md) for exact boundaries.

Final readback verifies each tested Pascal code hash, exact Finder identity/path,
and every original passive resource. The temporary Main Menu routes and Hier
command are removed. The user-approved daily call limit of 200 is unchanged.

| Installed module | XTRN 42 SHA-256 |
| --- | --- |
| Text File | `b298bab11e92c95d4c826d8e50d4a2a72616c3c2680c4b118099ecf80dd1cbcb` |
| MsgNewScan | `4f7bbf7057e8f281415841dca29f27e991e2586140dede1200a37c8be397ab05` |
| FileScan | `5900d9498c30e1e27a43eea064c7a6cf592fffffe3f0eb530c66cc0e999bfc19` |
| Hier | `351dddc7b6f2e819885f623b67f489b08ce4aca1d9df068fa827a51920d3609a` |
| SetUserDirectory | `9b68cc310fb5d17e3568109e79213e5ea7d5f1043911bba1d17e396d6be9dc14` |
| SetUserFile | `82a83f7c6d9e43234d04459e4672f869746f19c9e423cb533036f5347d67afbe` |

## UseModem — PASS and deployed with mocked serial validation, 2026-12-03

The final stock implementation is complete in
[UseModem.p](modules/ported/UseModem.p), with its five original passive resources
in `modules/resources/UseModem.rsrc`. It builds through the same engine as the
other modules. The user authorized mocked serial validation in place of waiting
for physical modem hardware.

[Recovery notes](docs/usemodem-restoration.md) map every original routine from
the stock v1.0b4d6 XTRN 42: preference read/write at `$0280/$02C6`, disposal/close
at `$035A/$0398`, and the dispatcher at `$03EC`. The source preserves the
264-byte private record, event subscriptions, exact forwarded/output bytes,
callback order and original preferences. There are no deliberate behavior
extensions or corrections to original defects in this restoration.

The [independent review](docs/usemodem-independent-review.md) is complete.
**920 original/rebuilt executable comparisons pass**: 379 main cases and 541
independent boundary cases. These execute both modules, registered preference
callbacks and reentrant terminal-disconnect events. They cover two callers,
port contention, context changes, all-byte traffic, split peer replies, exact
Boolean/mode gates, allocation failures, resource saves and relocation. Tests
caught and corrected a ShowWindow mismatch; independent review corrected an
intermediate InvalRect regression back to the original ValidRect.

The [host trace](docs/usemodem-host-trace.md) resolves the legacy constructor's
hidden initialization flag, driver Terminal string, port ownership, terminal
mode, ANSI filtering and eventual disconnect states. **10 actual-host execution
checks pass**, with explicit OS/UI/driver boundaries. These establish host
semantics separately from the original/rebuilt module comparisons.

The tested 3,090-byte Pascal XTRN 42 SHA-256 is
`aba7582aa4944c633b232f9c6c42e0f4e8d8ea4e3c338e0cf65d9e5f0b1bf724`.
The complete MacBinary SHA-256 is
`ca7f5b6e83c417781bacab3a03c4bbe67b27ec04a3496700774ecd629f35282e`.
Original XTRN 42 is 3,002 bytes, SHA-256
`7c353b63afcff2d592ff1238c7a7dda678fa86ae49ead926ec2b15280d1ae13e`.

The rebuilt module is installed through the normal receiver. Its live TCP-port
rejection and return to Main Menu match **all 76 original bytes**, including
ANSI and line endings, without normalization. Installed code matches the
tested hash. See the [native record](docs/usemodem-native-acceptance.md) for
readback and cleanup evidence.

Physical UART, modem, line signaling and telephone-network interoperability
are not claimed tested. Native preference UI was not exercised because guest
mouse control was unreliable; the settings remained unchanged. The actual
registered save/disposal callbacks passed original/rebuilt execution tests.
No identified Pascal or host-ABI fidelity question remains open. This is
acceptance under the user's best-available/mocked-validation instruction,
not a claim of physical-modem acceptance.
