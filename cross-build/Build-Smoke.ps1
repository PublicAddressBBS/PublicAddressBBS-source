param(
    [string]$Toolchain = (Join-Path $env:LOCALAPPDATA 'PublicAddressBBS/toolchains/gcc-9.2.1'),
    [string]$OutputDirectory = (Join-Path $PSScriptRoot 'out')
)

$ErrorActionPreference = 'Stop'
$cc = Get-ChildItem -LiteralPath $Toolchain -Filter m68k-elf-gcc.exe -Recurse -File |
    Select-Object -First 1
if (!$cc) { throw "m68k-elf-gcc.exe missing from $Toolchain" }
$bin = $cc.DirectoryName
New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
$elf = Join-Path $OutputDirectory 'smoke.elf'
$raw = Join-Path $OutputDirectory 'smoke.text'
& $cc.FullName -m68000 -Os -ffreestanding -fno-stack-protector -fno-pic -nostdlib '-Wl,-Ttext=0,--entry=pa_entry' (Join-Path $PSScriptRoot 'smoke.c') -o $elf
if ($LASTEXITCODE) { throw '68K compile or link failed' }
$symbols = & "$bin/m68k-elf-nm.exe" $elf
if ($LASTEXITCODE -or !($symbols -match '^0+ T pa_entry$')) {
    throw 'The Pascal ABI entry point must be at the start of the code resource'
}
& "$bin/m68k-elf-objcopy.exe" -O binary -j .text $elf $raw
if ($LASTEXITCODE) { throw 'Could not extract the linked 68K code' }

$ascii = [Text.Encoding]::ASCII
$keyword = $ascii.GetBytes('PAXSMOKE')

# ModuleSpecsRec and trailing padding from the v0.9b9 Pascal skeleton.
$info = [byte[]]::new(45)
$ascii.GetBytes('XXXX').CopyTo($info, 0)
$info[18] = 0x80
$info[24] = $keyword.Length
$keyword.CopyTo($info, 25)

& (Join-Path $PSScriptRoot 'Pack-Module.ps1') -CodePath $raw -Info $info -Name 'PA Cross Smoke' -OutputPath (Join-Path $OutputDirectory 'PA Cross Smoke.bin')
