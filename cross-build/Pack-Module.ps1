param(
    [Parameter(Mandatory)][string]$CodePath,
    [Parameter(Mandatory)][byte[]]$Info,
    [Parameter(Mandatory)][ValidatePattern('^[ -~]{1,63}$')][string]$Name,
    [Parameter(Mandatory)][string]$OutputPath
)

$ErrorActionPreference = 'Stop'

function Write-BigEndian([byte[]]$buffer, [int]$offset, [long]$value, [int]$width) {
    for ($i = $width - 1; $i -ge 0; $i--) {
        $buffer[$offset + $i] = $value -band 255
        $value = $value -shr 8
    }
}

$ascii = [Text.Encoding]::ASCII
$code = [IO.File]::ReadAllBytes($CodePath)
$fileName = $ascii.GetBytes($Name)

# Resource fork: data records, then a map with two types and one reference each.
$dataStart = 256
$dataSize = 8 + $code.Length + $info.Length
$mapStart = $dataStart + $dataSize
$mapSize = 70
$fork = [byte[]]::new($mapStart + $mapSize)
Write-BigEndian $fork 0 $dataStart 4
Write-BigEndian $fork 4 $mapStart 4
Write-BigEndian $fork 8 $dataSize 4
Write-BigEndian $fork 12 $mapSize 4
Write-BigEndian $fork $dataStart $code.Length 4
$code.CopyTo($fork, $dataStart + 4)
$infoOffset = 4 + $code.Length
Write-BigEndian $fork ($dataStart + $infoOffset) $info.Length 4
$info.CopyTo($fork, $dataStart + $infoOffset + 4)
[Array]::Copy($fork, 0, $fork, $mapStart, 16)
Write-BigEndian $fork ($mapStart + 24) 28 2
Write-BigEndian $fork ($mapStart + 26) $mapSize 2
$types = $mapStart + 28
Write-BigEndian $fork $types 1 2
$ascii.GetBytes('XTRN').CopyTo($fork, $types + 2)
Write-BigEndian $fork ($types + 8) 18 2
$ascii.GetBytes('XINF').CopyTo($fork, $types + 10)
Write-BigEndian $fork ($types + 16) 30 2
$reference = $types + 18
Write-BigEndian $fork $reference 42 2
Write-BigEndian $fork ($reference + 2) 65535 2
Write-BigEndian $fork ($reference + 14) 65535 2
Write-BigEndian $fork ($reference + 17) $infoOffset 3

# MacBinary II, with an empty data fork and a 128-byte aligned resource fork.
$output = [byte[]]::new(128 + 128 * [int][Math]::Ceiling($fork.Length / 128))
$output[1] = $fileName.Length
$fileName.CopyTo($output, 2)
$ascii.GetBytes('MODUPBAD').CopyTo($output, 65)
Write-BigEndian $output 87 $fork.Length 4
$output[122] = 129
$output[123] = 129
$crc = 0
for ($i = 0; $i -lt 124; $i++) {
    $crc = $crc -bxor ([int]$output[$i] -shl 8)
    for ($bit = 0; $bit -lt 8; $bit++) {
        $polynomial = if ($crc -band 0x8000) { 0x1021 } else { 0 }
        $crc = (($crc -shl 1) -bxor $polynomial) -band 0xffff
    }
}
Write-BigEndian $output 124 $crc 2
$fork.CopyTo($output, 128)
[IO.File]::WriteAllBytes($OutputPath, $output)
Get-Item -LiteralPath $OutputPath
