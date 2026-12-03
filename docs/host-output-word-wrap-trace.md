# Host caller output word-wrap flag

Production Public Address v1.0b4d6, CODE1, caller byte3735 ($E97) enables
word wrapping in the output filtering pipeline. Suggested semantic name:
outputWordWrap. It is independent of the caller's ANSI preference byte523.

ChatRoom's LocalLine (ChatRoomAPI.inc), FlushPending and Receive (ChatRoom.p)
now document this meaning and the original scoped save/enable/restore behavior.
These are comment-only changes. Standard Prod BuildOnly rebuilt ChatRoom;
XTRN42 is byte-identical to the preceding drawing-fix artifact: 28,844 bytes,
SHA-256 ee18eb88b4c4856bb0e0b070b22a15e5f1136778c2f1c47c4bfeb8964c84e97b.
This comparison validates that the semantic documentation changed no code;
it is not a new deployment or native acceptance claim.

DoFilter $1541A looks up the active caller through host A5+$18A8/$1936.
It checks useANSI at $15444 and outputWordWrap at $1544C/$15536. Nonzero
selects the WW filter family; zero selects its ordinary counterpart:

| ANSI | Word wrap | No pending escape text | Pending escape text |
| --- | --- | --- | --- |
| yes | zero | FilterANSI $6330E | FilterANSIP $63C82 |
| yes | nonzero | FilterANSIWW $64E8C | FilterANSIWWP $65BB8 |
| no | zero | FilterASCII $62BC4 | FilterASCIIP $62F34 |
| no | nonzero | FilterASCIIWW $64662 | FilterASCIIWWP $64A42 |

The original embedded Pascal routine names at each routine end confirm this
mapping. P selects continuation parsing when caller Pascal string at byte6 is
nonempty. All routes receive that parser string, caller line-count storage3686,
terminal current-column word40 from caller's handle3694, screen width524 and
height526, raw text and output-length storage.

The wrapping ASCII consumer tracks its latest word separator and source position
($646B4 onward). At the width threshold ($649B6-$649D2), it rolls output/input
back to that separator when available, emits CR LF and increments line count.
The ANSI WW consumers apply the equivalent width behavior while interpreting
ANSI controls. These are actual output transformation routines, not a security,
filtering-permission or paging toggle.

check_host_output_wrap.py executes archived DoFilter and actual filter code,
with deterministic Memory Manager allocation only. All six cases pass: ANSI
and ASCII with byte3735 values0,1,2. At width10, `one two three four five` remains
unchanged for zero; both nonzero values produce
`one two\r\nthree\r\nfour five`. This executable check supports the meaning
inferred from dispatch, symbols and the consumer's separator/width logic.

ChatRoom LocalLine, pending-line flush and prompt-reprint output scope this flag
around SendANSIString/Handle, then restore the previous byte. Transfers' original
listing output uses the same scoped operation. Their intent is to word-wrap that
output without permanently changing the caller's output mode. Preserve the exact
previous byte on return, including a noncanonical nonzero value. The caller
pointer ownership and callback/reentry remain those of each original module.
