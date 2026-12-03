# Prod Transfers restoration

Source review, independent fixture review, original/rebuilt executable comparisons,
targeted native acceptance and installed-code readback pass.

The retained Pascal is merged with the archived v1.0b4d6 Transfers XTRN 42 and its XTRN 2 helper segment. The new build compiles all code from `modules/ported/Trans.p`; its passive resource template excludes executable resources. Tests load the original helper segment and apply its THINK jump-table relocations, rather than substituting new behavior for original routines.

## Recovered production changes

- Folder access level/flag belongs to the folder record. Transfer configuration is 86 bytes; private state 544 bytes. Production protocol records are 264 bytes, with selector at 262. Protocol queues have NumFiles at 284 and Files at 320; transfer failure is byte 152. The old SDK layouts are deliberately untouched.
- Protocol prompts clone complete static choices and append protocol selector characters. Duplicate selectors resolve to the last match. Batch download asks whether to disconnect; completion starts a cancellable ten-second countdown. An aborted transfer clears that request. Successful disconnect-bound transfers omit the ordinary success banner, as the original does.
- File listing and new-scan paths require Validated or SysOp. Unvalidated descriptions are retained without display, matching original ownership even where that looks undesirable. Editing instead permits the uploader or SysOp.
- Completed transfers iterate every NumFiles entry, test FileGood, and always advance past unsuccessful entries. Accounting uses 1024-byte units. Daily upload/download counters are updated at the original locations; their SDK names and the host maintenance reset identify their purpose.
- Listing output temporarily enables the captured caller's output word wrapping, then restores it. See `host-output-word-wrap-trace.md` for actual host dispatcher/filter execution.
- Original whole-longword copies of static prompt literals preserve trailing bytes because the host copies complete autoaccept records. These bytes do not extend the logical strings.

## Archive description import: host meaning

The module's prompt saying Abort can import a StuffIt or Compact Pro description is implemented through SaveNewDesc, not an unimplemented module-side parser. Host callback slot $234 reaches routine $78A4. Its incoming description length is tested at $7ABC. A nonzero supplied description skips extraction. For a zero-length description:

1. The host opens the uploaded file's resource fork, reads resource ID 0 of type `SitC` ($7B2E–$7B98), and copies its contents through $A2E8. The FourCC was verified by executing the archived host DATA decoder at CODE 1+$13A; A5−32398 contains `SitC`.
2. If still empty, it retrieves Finder type/creator ($7BAA) and accepts PACT/CPCT or APPL/EXTR ($7BC4–$7BFA).
3. It opens the data fork, reads an eight-byte header, follows the positive offset in its second longword, reads up to 262 bytes, and extracts the length-prefixed comment at offset 6, appending CR ($7C00–$7D3C). Decoded host diagnostics name this GetCompactProNote.
4. It updates DescLength at $7D4E and saves the resulting description. The module continues to delegate file metadata and archive parsing to this host callback.

This is a traced original host dependency; it is not a claim that the module independently parses archive formats.

## Executable evidence so far

- `check_proSd_trans.py`: 360 phase/input comparisons, including complete private/caller and autoaccept bytes.
- `check_prod_trans_positive.py`: 52 positive description/template/directory/callback cases, including exact rendered output, validation permissions, 1024-byte display units, token expansion, word-wrap callback width and accessible-directory selection.
- `check_prod_trans_protocols.py`: 68 prompts, selectors, duplicate selectors and complete/cancelled countdown scenarios for both caller slots.
- `check_prod_trans_queues.py`: 36 good/bad/mixed completed transfer queues, free downloads, failed sessions and upload/download accounting.

Counts describe executed cases, not proof of every possible input. Independent queue ownership, changing callback context and actual host autoaccept comparisons pass. The local chooser/storage suite passes 27 cases, including corrected application resource-fork selection and Alert IDs 135/133/134. A further 72 sentinel cases verify bounded search/keyword copies. The original has undefined local values on failed template allocation/open paths; finite fixtures cannot establish equality of arbitrary uninitialized stack bytes.

## Native acceptance and delivery

Original and rebuilt BBS sessions completed 128-byte and 7040-byte XMODEM
uploads, a 128-byte download, and a two-file YMODEM batch. Received payloads
match exactly. The real account counters increased by two uploads/6K and
three downloads/6K, matching the original's division by 1024. Space canceled
the disconnect countdown and returned to the directory prompt.

The combined transfer/SMTP acceptance record contains 28 matched output
fragments totaling 4,273 bytes, retaining ANSI, spaces and line endings.
Only explicitly named fixture filenames and their fixed-width filename
padding were substituted. Original exploratory commands, differing countdown
cancel timing and the first preview's different host user-lookup state are
not represented as identical whole-session output. The deterministic boundary
preview matches after its filename substitution.

Evidence and exact comparison boundaries are in
`.pa-local/prod-restoration/native/transfer-mail-acceptance.md` and
`native/transfer-output-comparison/comparison.json` beneath that restoration
directory. Normal deployment and live readback confirm the tested 34,586-byte
Pascal code, original Finder path/identity and unchanged passive resources.
