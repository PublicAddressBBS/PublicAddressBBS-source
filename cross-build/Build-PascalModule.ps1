#requires -Version 7.2
param(
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z][A-Za-z0-9]{0,26}$')][string]$Module,
    [ValidatePattern('^(?=.{1,31}$) ?[A-Za-z0-9][A-Za-z0-9 ()-]*$')][string]$Name,
    [string]$Toolchains = (Join-Path $env:LOCALAPPDATA 'PublicAddressBBS/toolchains'),
    [string]$OutputDirectory
)
$ErrorActionPreference = 'Stop'
if (!$OutputDirectory) { $OutputDirectory = Join-Path $PSScriptRoot ('out/' + $Module.ToLowerInvariant()) }
$tools = Join-Path $Toolchains 'mpw-windows'
if (!(Test-Path "$tools/installed.txt")) { throw 'Run cross-build/Install-PascalToolchain.ps1 first' }
$arguments = @($Module, '--out', $OutputDirectory, '--toolchain', $tools)
if ($Name) { $arguments += @('--name', $Name) }
& "$tools/python/python.exe" -B "$PSScriptRoot/mpw/build.py" @arguments
if ($LASTEXITCODE) { throw "Pascal build failed for $Module" }
