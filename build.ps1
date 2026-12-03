[CmdletBinding()]
param(
    [Parameter(Position=0)][ValidateSet('Status','Build','Deploy')][string]$Action = 'Status',
    [string]$Target,
    [Alias('Module')][string[]]$SelectedModules,
    [string]$Config = (Join-Path $PSScriptRoot 'cross-build/targets.json'),
    [string]$Toolchains = (Join-Path $env:LOCALAPPDATA 'PublicAddressBBS/toolchains'),
    [switch]$Redeploy
)
$ErrorActionPreference = 'Stop'
if ($Redeploy -and $Action -ne 'Deploy') { throw '-Redeploy is only valid with Deploy' }
$options = @{Config=$Config; Toolchains=$Toolchains}
if ($Target) { $options.Target = $Target }
if ($SelectedModules) { $options.SelectedModules = $SelectedModules }
switch ($Action) {
    'Status' { $options.StatusOnly = $true }
    'Build' { $options.BuildOnly = $true }
    'Deploy' { $options.Redeploy = $Redeploy }
}
& (Join-Path $PSScriptRoot 'cross-build/Build-Deploy.ps1') @options
