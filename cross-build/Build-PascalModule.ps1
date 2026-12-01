param(
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z][A-Za-z0-9]*$')][string]$Module,
    [string]$Toolchains = (Join-Path $env:LOCALAPPDATA 'PublicAddressBBS/toolchains'),
    [string]$OutputDirectory
)

$ErrorActionPreference = 'Stop'
$workspace = Split-Path -Parent $PSScriptRoot
if (!$OutputDirectory) { $OutputDirectory = Join-Path $PSScriptRoot ('out/' + $Module.ToLowerInvariant()) }
$sourceDirectory = Join-Path $workspace 'modules/ported'
$src = Join-Path $sourceDirectory "$Module.p"
$resource = Join-Path $workspace "modules/resources/$Module.xinf"
$gcc = Join-Path $Toolchains 'gcc-9.2.1/m68k-elf/bin'
$fpc = Join-Path $Toolchains 'fpc-3.3.1'
New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
$out = (Resolve-Path -LiteralPath $OutputDirectory).Path
Push-Location $out
try {
    & "$fpc/m68k-compiler/ppcross68k.exe" -n -dPA_CROSS -Tembedded -Cp68000 -Cfsoft -Aas "-FD$gcc" -XPm68k-elf- -a -O2 "-Fu$fpc/m68k-rtl" "-Fu$sourceDirectory" "-FU$out" $src
    if ($LASTEXITCODE) { throw 'Pascal cross-compile failed' }
    # A resource can load anywhere. Convert the compiler's known absolute
    # string address and calls to 68000 PC-relative instructions.
    $asm = [IO.File]::ReadAllText("$out/$Module.s").Replace([string][char]13, "")
    $asm = [regex]::Replace($asm, '(?m)^(\s*pea\s+)(\.Ld\d+)[ \t]*\r?$', '$1$2(%pc)')
    $asm = [regex]::Replace($asm, '(?m)^(\s*)jbsr\s+(pa_[a-z_]+)[ \t]*\r?$', '$1bsr.w $2')
    [IO.File]::WriteAllText("$out/$Module.pic.s", $asm)
    & "$gcc/m68k-elf-as.exe" -m68000 "$out/$Module.pic.s" -o "$out/$Module.o"
    if ($LASTEXITCODE) { throw 'Assembly failed' }
    & "$gcc/m68k-elf-gcc.exe" -m68000 -nostdlib "-Wl,-T,$PSScriptRoot/module.ld,--gc-sections,--emit-relocs" (Join-Path $PSScriptRoot 'module-entry.S') "$out/$Module.o" -o "$out/$Module.elf"
    if ($LASTEXITCODE) { throw "$Module link failed" }
    $relocations = & "$gcc/m68k-elf-objdump.exe" -r -j '.text' "$out/$Module.elf"
    if ($LASTEXITCODE -or ($relocations -match 'R_68K_(?!PC16\b)')) {
        throw "$Module contains an unsupported relocation"
    }
    $symbols = & "$gcc/m68k-elf-nm.exe" "$out/$Module.elf"
    if ($LASTEXITCODE -or -not ($symbols -match '^0+ T pa_entry$') -or $symbols -match '^\s+U ') {
        throw 'The linked entry point or imports are invalid'
    }
    & "$gcc/m68k-elf-objcopy.exe" -O binary -j .text "$out/$Module.elf" "$out/$Module.text"
    if ($LASTEXITCODE) { throw 'Code extraction failed' }
} finally {
    Pop-Location
}

$info = [IO.File]::ReadAllBytes($resource)
if ($info.Length -lt 36) { throw "Invalid XINF 0 for $Module" }
& (Join-Path $PSScriptRoot 'Pack-Module.ps1') -CodePath "$out/$Module.text" -Info $info -Name $Module -OutputPath "$out/$Module.bin"
