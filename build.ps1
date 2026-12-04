[CmdletBinding()]
param(
    [Parameter(Position=0)][ValidateSet('Status','Build','Deploy','Host')][string]$Action = 'Status',
    [string]$Target,
    [Alias('Module')][string[]]$SelectedModules,
    [string]$Config = (Join-Path $PSScriptRoot 'cross-build/targets.json'),
    [string]$Toolchains = (Join-Path $env:LOCALAPPDATA 'PublicAddressBBS/toolchains'),
    [switch]$Redeploy,
    [string]$HostDataFork,
    [string]$HostResourceFork
)
$ErrorActionPreference = 'Stop'
if ($Redeploy -and $Action -ne 'Deploy') { throw '-Redeploy is only valid with Deploy' }
if ($Action -eq 'Host') {
    if (!$HostDataFork -or !$HostResourceFork) { throw 'Host requires -HostDataFork and -HostResourceFork from the preserved v1.0b4d6 application' }
    $output = Join-Path $PSScriptRoot 'cross-build/out/host'
    & "$Toolchains/mpw-windows/python/python.exe" -B "$PSScriptRoot/cross-build/mpw/brand_host.py" $HostResourceFork "$output/Public Address.rsrc" --release "$PSScriptRoot/cross-build/host-release.json" --data-fork $HostDataFork --output-data-fork "$output/Public Address.data" --output-macbinary "$output/Public Address.bin"
    if ($LASTEXITCODE) { throw 'Host release packaging failed' }
    Write-Host "Host release ready: $output/Public Address.bin"
    return
}
$options = @{Config=$Config; Toolchains=$Toolchains}
if ($Target) { $options.Target = $Target }
if ($SelectedModules) { $options.SelectedModules = $SelectedModules }
switch ($Action) {
    'Status' { $options.StatusOnly = $true }
    'Build' { $options.BuildOnly = $true }
    'Deploy' { $options.Redeploy = $Redeploy }
}
& (Join-Path $PSScriptRoot 'cross-build/Build-Deploy.ps1') @options
