[CmdletBinding(DefaultParameterSetName = 'Single')]
param(
    [Parameter(Mandatory, ParameterSetName = 'Single')]
    [ValidatePattern('^[A-Za-z0-9][A-Za-z0-9 _-]*$')]
    [string]$Source,
    [Parameter(Mandatory, ParameterSetName = 'All')]
    [switch]$All
)

$ErrorActionPreference = 'Stop'
$workspace = Split-Path -Parent $PSScriptRoot
$original = Join-Path $workspace 'modules/original'
$ported = Join-Path $workspace 'modules/ported'
$resources = Join-Path $workspace 'modules/resources'
[Text.Encoding]::RegisterProvider([Text.CodePagesEncodingProvider]::Instance)
$macRoman = [Text.Encoding]::GetEncoding(10000)
$entry = '(?im)^([ \t]*procedure[ \t]+MAIN[ \t]*\([^\n]*\)[ \t]*;)[ \t]*$'

function Read-ModuleInfo([string]$path) {
    $bytes = [IO.File]::ReadAllBytes($path)
    function U16([int]$offset) { ([int]$bytes[$offset] -shl 8) -bor $bytes[$offset + 1] }
    function U32([int]$offset) { ((U16 $offset) -shl 16) -bor (U16 ($offset + 2)) }
    if ((U32 0) -ne 0x00051607) { throw "Expected an AppleDouble file: $path" }
    for ($i = 0; $i -lt (U16 24); $i++) {
        $entryOffset = 26 + 12 * $i
        if ((U32 $entryOffset) -eq 2) { $fork = U32 ($entryOffset + 4); break }
    }
    if (!$fork) { throw "Missing resource fork: $path" }
    $data = $fork + (U32 $fork)
    $map = $fork + (U32 ($fork + 4))
    $types = $map + (U16 ($map + 24))
    for ($i = 0; $i -le (U16 $types); $i++) {
        $type = $types + 2 + 8 * $i
        if ([Text.Encoding]::ASCII.GetString($bytes, $type, 4) -cne 'XINF') { continue }
        $references = $types + (U16 ($type + 6))
        for ($j = 0; $j -le (U16 ($type + 4)); $j++) {
            $reference = $references + 12 * $j
            if ((U16 $reference) -ne 0) { continue }
            $record = $data + ((U32 ($reference + 4)) -band 0xffffff)
            $size = U32 $record
            if ($size -lt 36 -or $record + 4 + $size -gt $bytes.Length) { throw "Invalid XINF 0: $path" }
            return ,([byte[]]$bytes[($record + 4)..($record + 3 + $size)])
        }
    }
    throw "Missing XINF 0: $path"
}

$files = if ($All) {
    Get-ChildItem -LiteralPath $original -Filter '*.p' -File
} else {
    Get-Item -LiteralPath (Join-Path $original "$Source.p")
}
foreach ($file in $files) {
    $text = $macRoman.GetString([IO.File]::ReadAllBytes($file.FullName)) -replace '\r\n?', "`n"
    $entries = [regex]::Matches($text, $entry)
    if ($entries.Count -eq 0 -and $All) { continue }
    $unitDeclaration = [regex]::Match($text, '(?im)^unit[ \t]+[A-Za-z][A-Za-z0-9]*[ \t]*;')
    $unit = $file.BaseName -replace '[^A-Za-z0-9]', ''
    if ($entries.Count -ne 2 -or !$unitDeclaration.Success -or $unit -notmatch '^[A-Za-z]') {
        Write-Warning "No standard module entry found in $($file.Name)"
        continue
    }
    $sourcePath = Join-Path $ported "$unit.p"
    $metadataPath = Join-Path $resources "$unit.xinf"
    if (!(Test-Path -LiteralPath $sourcePath)) {
        $text = $text.Remove($unitDeclaration.Index, $unitDeclaration.Length)
        $text = $text.Insert($unitDeclaration.Index, "unit PA$unit;")
        $text = $text -replace '(?is)\buses\s+(?:SANE,\s*)?BBSHeaders(?:,\s*SetUpA4Fix)?;', 'uses ClassicSDK, BBSHeaders;'
        $text = $text -replace '(?im)^[ \t]*(?:RememberA4First|RememberA4|RestoreA4|SetUpA4|PopA4|PushA4);[ \t]*\n', ''
        [IO.File]::WriteAllText($sourcePath, ($text -replace '(?m)[ \t]+$',''))
        Write-Host "Imported a starting copy of $($file.Name) into modules/ported/$unit.p. Build and verify any compiler-specific edits."
    } else {
        Write-Host "Editable source already exists: $unit.p"
    }
    if (!(Test-Path -LiteralPath $metadataPath)) {
        $suffix = ".$([char]0x03c0).rsrc.rsrc"
        $companions = @(Get-ChildItem -LiteralPath $original -Filter "*$suffix" -File | Where-Object {
            ($_.Name.Substring(0, $_.Name.Length - $suffix.Length) -replace '[^A-Za-z0-9]', '') -eq $unit
        })
        if ($companions.Count -ne 1) {
            Write-Warning "Expected one resource companion for $($file.Name)"
            continue
        }
        try {
            [IO.File]::WriteAllBytes($metadataPath, (Read-ModuleInfo $companions[0].FullName))
        } catch {
            Write-Warning "Metadata for ${unit}: $($_.Exception.Message)"
        }
    }
}
