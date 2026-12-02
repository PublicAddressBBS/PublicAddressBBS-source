#requires -Version 7.2
[CmdletBinding()]
param(
    [string]$Toolchains = (Join-Path $env:LOCALAPPDATA 'PublicAddressBBS/toolchains'),
    [string]$CacheDirectory = (Join-Path $PSScriptRoot 'out/downloads')
)
$ErrorActionPreference = 'Stop'
$version = 'mpw-3.3.3-mps-e2b8c66-1'
$destination = [IO.Path]::GetFullPath((Join-Path $Toolchains 'mpw-windows'))
if (Test-Path "$destination/installed.txt") {
    if ((Get-Content "$destination/installed.txt") -eq $version) {
        & "$destination/python/python.exe" -B "$PSScriptRoot/mpw/editor.py" $destination
        if ($LASTEXITCODE) { throw 'Pascal editor setup failed' }
        Write-Host "Pascal toolchain already installed at $destination"
        return
    }
    throw "A different toolchain already exists at $destination"
}
New-Item -ItemType Directory -Force $Toolchains,$CacheDirectory | Out-Null
$CacheDirectory = (Resolve-Path -LiteralPath $CacheDirectory).Path
$root = (Resolve-Path -LiteralPath $Toolchains).Path
$work = Join-Path $root ('install-' + [guid]::NewGuid().ToString('N').Substring(0,12))
New-Item -ItemType Directory -Path $work | Out-Null

function Get-Archive([string]$file, [string]$url, [string]$sha) {
    $path = Join-Path $CacheDirectory $file
    if (!(Test-Path -LiteralPath $path) -or (Get-FileHash -LiteralPath $path).Hash -ne $sha) {
        $part = Join-Path $work $file
        Invoke-WebRequest $url -OutFile $part
        if ((Get-FileHash -LiteralPath $part).Hash -ne $sha) { throw "Wrong checksum for $file" }
        [IO.File]::Copy($part, $path, $true)
    }
    return $path
}
function Expand-Tool([string]$file, [string]$folder) {
    New-Item -ItemType Directory -Path $folder -Force | Out-Null
    [IO.Compression.ZipFile]::ExtractToDirectory($file, $folder)
}
try {
    $go = Get-Archive 'go.zip' 'https://go.dev/dl/go1.24.5.windows-amd64.zip' '658F432689106D4E0A401A2EBB522B1213F497BC8357142FE8DEF18D79F02957'
    $src = Get-Archive 'mps.zip' 'https://codeload.github.com/elliotnunn/mps/zip/e2b8c66e08caaf31e527e3dbecacd0926e11a47c' '6FA086374E6A47E3E1C604EB5164ECDC6B88DDF2A9F8656DF008B50F1D934145'
    $sdk = Get-Archive 'mpw.bin' 'https://ftpmirror.your.org/pub/misc/apple/ftp.apple.com/developer/Tool_Chest/Core_Mac_OS_Tools/MPW_etc./MPW-GM_Images/MPW-GM.img.bin' '99BBFA95BB9800C8FFC572FCE6D72E561F012331C5C623FA45F732502B6FA872'
    $pascal = Get-Archive 'pascal.bin' 'https://oldapplestuff.com/download/Macintosh/Macintosh_Garden/apps/MPW_Pascal_3.3.3.bin' 'C99EFC791DEF330E739738D3331BBDC3EF16A4F835A672AFD217417D75D9D83E'
    $unar = Get-Archive 'unar.zip' 'https://cdn.theunarchiver.com/downloads/unarWindows.zip' '61A6B299606282F72F51C278801EAC11D3DCCFAC83E2D68BCCCE33539912E0DD'
    $python = Get-Archive 'python-embed.zip' 'https://www.python.org/ftp/python/3.12.10/python-3.12.10-embed-amd64.zip' '4ACBED6DD1C744B0376E3B1CF57CE906F9DC9E95E68824584C8099A63025A3C3'
    $bundle = Join-Path $work 'bundle'
    Expand-Tool $go $work
    Expand-Tool $src "$work/src"
    Expand-Tool $unar "$work/unar"
    Expand-Tool $python "$bundle/python"
    $source = (Get-ChildItem "$work/src" -Directory -Filter 'mps-*').FullName
    $previousCache = $env:GOCACHE
    Push-Location $source
    try {
        $env:GOCACHE = Join-Path $work 'go-cache'
        & "$work/go/bin/go.exe" build -trimpath -o "$bundle/mps.exe" .
        if ($LASTEXITCODE) { throw 'Failed to build the Windows MPW runner' }
    } finally { $env:GOCACHE = $previousCache; Pop-Location }
    Copy-Item -LiteralPath "$source/COPYING" -Destination "$bundle/MPS-LICENSE"
    $previousMPW = $env:MPW
    try {
        $env:MPW = Join-Path $bundle 'mpw'
        & "$bundle/mps.exe" -install $sdk
        if ($LASTEXITCODE) { throw 'MPW installation failed' }
    } finally { $env:MPW = $previousMPW }
    & "$work/unar/unar.exe" -o "$work/compiler" -forks visible $pascal
    if ($LASTEXITCODE) { throw 'Pascal archive extraction failed' }
    & "$bundle/python/python.exe" "$PSScriptRoot/mpw/install.py" $bundle "$work/compiler/MPW Pascal.rsrc"
    if ($LASTEXITCODE) { throw 'Pascal SDK setup failed' }
    if ([IO.Path]::GetDirectoryName($destination) -ne $root) { throw 'Invalid install destination' }
    New-Item -ItemType Directory -Path $destination -Force | Out-Null
    Get-ChildItem -LiteralPath $bundle | Copy-Item -Recurse -Force -Destination $destination
    [IO.File]::WriteAllText("$destination/installed.txt",$version)
    & "$destination/python/python.exe" -B "$PSScriptRoot/mpw/editor.py" $destination
    if ($LASTEXITCODE) { throw 'Pascal editor setup failed' }
    Write-Host "Windows Pascal toolchain installed at $destination"
} finally {
    if ((Test-Path -LiteralPath $work) -and [IO.Path]::GetDirectoryName((Resolve-Path -LiteralPath $work).Path) -eq $root) {
        Remove-Item -LiteralPath $work -Recurse -Force
    }
}
