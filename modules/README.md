# Module sources

- [original](original/) preserves the byte-for-byte extraction of the Public Address v0.9b9 Rev A module programming kit. The Pascal files use classic Macintosh line endings and MacRoman. The kit also includes C and C++ skeletons, the original API headers, and procedure documentation.
- [ported](ported/) contains editable UTF-8 source and the subset of the v0.9b9 module ABI needed by the Windows builds. Changes here are intended to be reviewed with normal Git diffs.
- [resources](resources/) holds the stock `XINF 0` bytes used when packaging each ported module. The cross-build constructs the module resource fork with those bytes and the newly compiled `XTRN 42` code.

Start with the Pascal project or skeleton in the original kit. For native THINK Pascal development, expand the original `procsdocsv0.9b9.sit` on Mac OS 9. The checked-in `.rsrc` sidecars preserve the extracted metadata in AppleDouble form. A resource fork in a separate companion file can result in a name ending in `.rsrc.rsrc`.

The recovered sources are for BBS modules. The local collection has no identified source project for the Public Address host. See [archive provenance](../docs/ARCHIVES.md).
