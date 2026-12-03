#requires -Version 7.2
[CmdletBinding()]
param(
    [ValidateSet('local-dev','prod')][string]$Target = 'local-dev',
    [string]$Config = (Join-Path $PSScriptRoot 'targets.json'),
    [string]$BrokerAddress = '10.0.2.2',
    [string]$OutputDirectory = (Join-Path $PSScriptRoot 'out/bootstrap'),
    [switch]$Serve,
    [int]$Port = 18084,
    [string]$ListenAddress = '127.0.0.1'
)
$ErrorActionPreference = 'Stop'
$settings = Get-Content -Raw -LiteralPath $Config | ConvertFrom-Json -AsHashtable
$destination = $settings.targets[$Target]
if (!$destination -or $destination.transport -ne 'guest-http') { throw 'Choose a guest-http destination.' }
if ($BrokerAddress -notmatch '^[A-Za-z0-9.-]+$') { throw 'BrokerAddress must be an IPv4 address or hostname.' }
$broker = "http://${BrokerAddress}:$($destination.port)"
$source = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'guest/PA Module Receiver.applescript')
if ($source -notmatch 'property configuredBroker : ""') { throw 'Receiver template lacks configuredBroker.' }
$source = $source.Replace('property configuredBroker : ""', "property configuredBroker : `"$broker`"")
$appName = if ($Target -eq 'prod') { 'PA Prod Receiver' } else { 'PA Module Receiver' }
$guestFolder = if ($Target -eq 'prod') { 'Prod' } else { 'Dev' }
New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
[Text.Encoding]::RegisterProvider([Text.CodePagesEncodingProvider]::Instance)
$mac = [Text.Encoding]::GetEncoding(10000)
[IO.File]::WriteAllText((Join-Path $OutputDirectory 'Receiver.txt'), ($source -replace "`r?`n", "`r"), $mac)
$instructions = @"
Public Address v1.0b4d6 receiver setup

1. Install the v1.0b4d6 distribution under Desktop:PublicAddress:${guestFolder}:
   The host application and Modules folder must be directly inside ${guestFolder}.
2. Copy Receiver.txt into the Mac guest using a shared disk, mounted transfer
   image, or download it from this bootstrap server.
3. Open its text in Script Editor. Compile, then Save As Application named
   exactly '$appName'. Select Stay Open. Keep it on the Desktop, not Startup Items.
4. Stop this destination's BBS. Start a Deploy command on Windows.
5. When Windows asks for the receiver, open '$appName' in Mac OS 9.
6. Wait for installation and completion. The receiver quits; then start the BBS.

Receiver destination: $broker
Bootstrap server and deployment server are separate. Stop the bootstrap server
after copying the source (Ctrl+C). It does not start the receiver or install the BBS.
Never run the Dev and Prod receivers together.
"@
[IO.File]::WriteAllText((Join-Path $OutputDirectory 'SETUP.txt'), $instructions, [Text.Encoding]::ASCII)
$html = '<html><head><title>Public Address receiver setup</title></head><body><h1>Public Address v1.0b4d6</h1><p><a href="Receiver.txt">Receiver source</a> | <a href="SETUP.txt">Setup instructions</a></p><pre>' + [System.Net.WebUtility]::HtmlEncode($instructions) + '</pre></body></html>'
[IO.File]::WriteAllText((Join-Path $OutputDirectory 'index.html'), $html, [Text.Encoding]::ASCII)
Write-Host "Prepared $appName for $broker in $OutputDirectory"
if ($Serve) {
    $python = Join-Path $env:LOCALAPPDATA 'PublicAddressBBS/toolchains/mpw-windows/python/python.exe'
    if (!(Test-Path -LiteralPath $python)) { $python = (Get-Command python -ErrorAction Stop).Source }
    Write-Host "In the guest, open http://${BrokerAddress}:$Port/ . Stop this server with Ctrl+C after copying."
    & $python -B -m http.server $Port --bind $ListenAddress --directory $OutputDirectory
    if ($LASTEXITCODE) { throw 'Bootstrap server stopped with an error.' }
}
