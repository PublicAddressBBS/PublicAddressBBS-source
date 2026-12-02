#requires -Version 5.1
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

function Find-DevTool([string]$Command, [string[]]$Locations) {
    $onPath = Get-Command $Command -CommandType Application -All -ErrorAction SilentlyContinue
    foreach ($path in @($onPath.Source) + $Locations) {
        if (!$path -or !(Test-Path -LiteralPath $path -PathType Leaf)) { continue }
        if ($Command -eq 'pwsh.exe') {
            $version = & $path -Version
            if ($LASTEXITCODE -ne 0 -or $version -notmatch '^PowerShell (\d+\.\d+)') { continue }
            if ([version]$Matches[1] -lt [version]'7.2') { continue }
        }
        return $path
    }
}

function Install-DevTool([string]$Package, [string]$Command, [string[]]$Locations) {
    $path = Find-DevTool $Command $Locations
    if (!$path) {
        $manager = Get-Command winget.exe -CommandType Application -ErrorAction SilentlyContinue
        if (!$manager) { throw "Install Microsoft's App Installer to get WinGet, then rerun setup. Missing package: $Package" }
        Write-Host "Installing $Package with WinGet"
        & $manager.Source install --id $Package --exact --source winget --accept-source-agreements --accept-package-agreements | Out-Host
        if ($LASTEXITCODE -ne 0) { throw "WinGet failed to install $Package (exit $LASTEXITCODE)" }
        $path = Find-DevTool $Command $Locations
        if (!$path) { throw "WinGet installed $Package. Open a new terminal and rerun setup so it can find $Command." }
    }
    Write-Host "Using $Package at $path"
    return $path
}

$null = Install-DevTool 'Git.Git' 'git.exe' @(
    "$env:ProgramFiles/Git/cmd/git.exe"
    "$env:LOCALAPPDATA/Programs/Git/cmd/git.exe"
)
$shell = Install-DevTool 'Microsoft.PowerShell' 'pwsh.exe' @(
    "$env:ProgramFiles/PowerShell/7/pwsh.exe"
    "$env:LOCALAPPDATA/Microsoft/WindowsApps/pwsh.exe"
)
$editor = Install-DevTool 'Microsoft.VisualStudioCode' 'code.cmd' @(
    "$env:LOCALAPPDATA/Programs/Microsoft VS Code/bin/code.cmd"
    "$env:ProgramFiles/Microsoft VS Code/bin/code.cmd"
)

$extension = 'coolchyni.fpctoolkit'
$installed = @(& $editor --list-extensions)
if ($LASTEXITCODE -ne 0) { throw "VS Code could not list installed extensions (exit $LASTEXITCODE)" }
if ($installed -notcontains $extension) {
    Write-Host "Installing VS Code extension $extension"
    & $editor --install-extension $extension
    if ($LASTEXITCODE -ne 0) { throw "VS Code could not install $extension (exit $LASTEXITCODE)" }
} else {
    Write-Host "VS Code extension $extension is installed"
}

& $shell -NoProfile -File (Join-Path $PSScriptRoot 'Install-PascalToolchain.ps1')
if ($LASTEXITCODE -ne 0) { throw "Pascal toolchain setup failed (exit $LASTEXITCODE)" }

Write-Host 'Checking the Windows module build'
& $shell -NoProfile -File (Join-Path $PSScriptRoot 'Build-Deploy.ps1') -BuildOnly
if ($LASTEXITCODE -ne 0) { throw "Module build failed (exit $LASTEXITCODE)" }
Write-Host 'Windows development setup complete. Open the repository folder in VS Code.'
