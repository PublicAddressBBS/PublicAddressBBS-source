# Path setters and Text File independent review

Reviewed the final Pascal in `UserPathSetter.inc`, `SetUserDirectory.p`,
`SetUserFile.p` and `TextFile.p` against the original XTRN instructions in
`cross-build/out/remaining-selectors`, the production SDK calling conventions
and the implementer's executable fixtures. No remaining code discrepancy was
found in this reviewed scope after the corrections below.

## Findings corrected before acceptance

1. `GetPathPreference := StringHandle(h)^^` used MPW's fixed 256-byte copy.
   Original GetStr `$029C` copies only the Pascal string's length plus one.
   This was observable: an empty STR resource followed by an unused colon
   caused the rebuild to resolve `Disk:BBS` (directory) or `Disk:` (file),
   where the original resolved an empty path. The implementation now loads
   into a VAR string using a length-bounded byte copy. The regression poisons
   unused resource tails and checks the actual resolver arguments.
2. The first narrow-copy correction read the resource's length through a
   signed `Ptr` byte. Independent tests with 133- and 255-byte paths exposed
   a negative or zero BlockMove length. It now uses the unsigned Pascal
   `Length` operation; full-length paths pass without overreads or truncation.
3. `Delete(path,1,Length(root)-1)` differed from original SimplifyPath `$0410`
   when the host supplies an empty root. Original arithmetic wraps its output
   length and copies bytes with overlap, including its malformed result.
   The port now uses the exact length calculation and BlockMove. Empty roots,
   one-byte roots, exact prefixes, nonmatching/case-different prefixes and
   maximum-length strings all compare against the original.

The source retains the separately documented original uninitialized path and
volume inputs. The implementer's residue tests supply equal values **before
the original and rebuilt instructions consume them**, rather than replacing
callback outputs or pretending arbitrary compiler stack contents are equal.
The actual production GetDirID helper is also executed independently:
zero input volume requests lookup; nonzero input bypasses lookup; errors
preserve the output directory. This establishes why those original defects
cannot be silently converted to an initialized, successful path choice.

## Independent executable controls

`cross-build/tests/check_user_path_setters_review.py` passes **77 additional
original/rebuilt machine-code comparisons**. Results are saved in
`cross-build/out/remaining-selectors/independent-review.json`.

- Poisoned bytes beyond empty Pascal resource strings do not become input.
- Resolver, path-name and GetDrive callbacks change caller/module context;
  directory's user relookup and file's captured-user behavior stay distinct.
- Basenames at 30/31/32/33 and longer lengths retain their first 31 bytes;
  resolver failures still retain the original basename change while leaving
  directory metadata unchanged.
- Text File runs both phases, compares the exact end-of-file prompt bytes,
  and suppresses that prompt only for listing-abort byte exactly 1, including
  high-bit/noncanonical values 127/128/255.
- Relocated code runs all three modules successfully with their saved host
  state. Resource preference saves compare actual stored data and user bytes.
- Empty/minimal/normal roots and 255-byte paths exercise the original path
  simplification edge behavior without normalizing output.

Text File's caller pointer remains captured across host calls while its
module-slot index is re-read after calls, matching `$008E` and `$00CC`.
GetDrive is passed the volume by reference; SetUserDirectory's resolver
also uses the production VAR-volume ABI, not the old SDK by-value signature.
The preference save path retains original resource allocation, resize,
change/write/release order and dialog disposal ownership.

## Build metadata review

The engine's `validate_info` change preserves the archived Text File keyword
`HIERSHOWTEXT` (12 bytes) and bounds its Pascal string by the actual resource
length. It retains the minimum XINF size and leaves newly generated keyword
limits unchanged. The archived passive XINF is preserved, not rewritten to
fit the older SDK's ten-character declaration. Existing packaging tests cover
the long original keyword and rejected truncated resources.

This review establishes source and executable comparisons; native BBS
acceptance and deployment are recorded separately by the parent task.
