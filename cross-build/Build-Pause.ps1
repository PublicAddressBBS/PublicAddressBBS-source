param(
    [string]$Toolchains = (Join-Path $env:LOCALAPPDATA 'PublicAddressBBS/toolchains'),
    [string]$OutputDirectory = (Join-Path $PSScriptRoot 'out/pause')
)

& (Join-Path $PSScriptRoot 'Build-PascalModule.ps1') -Module Pause -Toolchains $Toolchains -OutputDirectory $OutputDirectory
