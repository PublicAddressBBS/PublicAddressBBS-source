[CmdletBinding()]
param(
    [string]$Config = (Join-Path $PSScriptRoot 'targets.json'),
    [string]$Target,
    [switch]$BuildOnly
)

$ErrorActionPreference = 'Stop'
$workspace = Split-Path -Parent $PSScriptRoot
$settings = Get-Content -Raw -LiteralPath $Config | ConvertFrom-Json -AsHashtable
if (!$Target) { $Target = $settings.activeTarget }
$destination = $settings.targets[$Target]
if (!$BuildOnly -and !$destination) { throw "Unknown deployment target: $Target" }

function Send-Response($stream, [int]$status, [string]$type, [byte[]]$body) {
    $reason = switch ($status) { 200 { 'OK' } 404 { 'Not Found' } default { 'Bad Request' } }
    $headers = "HTTP/1.0 $status $reason`r`nContent-Type: $type`r`nContent-Length: $($body.Length)`r`nCache-Control: no-store`r`nConnection: close`r`n`r`n"
    $stream.Write([Text.Encoding]::ASCII.GetBytes($headers))
    $stream.Write($body)
}

function Publish-Module([string]$name, [string]$artifact) {
    if ($destination.transport -eq 'folder') {
        New-Item -ItemType Directory -Path $folder -Force | Out-Null
        $output = Join-Path $folder "$name.bin"
        $partialPath = "$output.$([guid]::NewGuid().ToString('N')).partial"
        try {
            [IO.File]::Copy($artifact, $partialPath)
            [IO.File]::Move($partialPath, $output, $true)
        } finally {
            [IO.File]::Delete($partialPath)
        }
        Write-Host "Staged MacBinary at $output"
        return
    }
    if ($destination.transport -ne 'guest-http') {
        throw "Unsupported deployment transport: $($destination.transport)"
    }

    $buildId = [guid]::NewGuid().ToString('N')
    $ascii = [Text.Encoding]::ASCII
    $payload = [IO.File]::ReadAllBytes($artifact)
    $listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, [int]$destination.port)
    $listener.Start()
    try {
        Write-Host "Waiting for $Target to install $name…"
        $deadline = [DateTime]::UtcNow.AddSeconds([int]$destination.timeoutSeconds)
        $servedJob = $false
        $servedArtifact = $false
        $result = $null
        while (!$result -and [DateTime]::UtcNow -lt $deadline) {
            if (!$listener.Pending()) { Start-Sleep -Milliseconds 100; continue }
            $client = $listener.AcceptTcpClient()
            try {
                $client.ReceiveTimeout = 1500
                $client.SendTimeout = 3000
                $stream = $client.GetStream()
                $reader = [IO.StreamReader]::new($stream, $ascii)
                $request = $reader.ReadLine()
                if ($request -cnotmatch '^GET (/[^ ]*) HTTP/1\.[01]$') {
                    Send-Response $stream 400 'text/plain' @()
                    continue
                }
                $path = ($Matches[1] -split '\?', 2)[0]
                Write-Verbose "Guest request $path"
                for ($i = 0; $i -lt 50; $i++) {
                    if (!$reader.ReadLine()) { break }
                }
                switch -CaseSensitive ($path) {
                    '/job.txt' {
                        Send-Response $stream 200 'text/plain' ($ascii.GetBytes("$buildId|$name"))
                        $servedJob = $true
                    }
                    "/artifact/$buildId.bin" {
                        Send-Response $stream 200 'application/x-macbinary' $payload
                        $servedArtifact = $true
                    }
                    { ($servedArtifact -and $_ -ceq "/ack/$buildId/ok") -or ($servedJob -and $_ -ceq "/ack/$buildId/error") } {
                        $result = ($path -split '/')[-1]
                        Send-Response $stream 200 'text/plain' ($ascii.GetBytes('ACK'))
                    }
                    default {
                        Send-Response $stream 404 'text/plain' @()
                    }
                }
            } catch [IO.IOException] {
                Write-Verbose $_.Exception.Message
            } finally {
                $client.Dispose()
            }
        }
        if ($result -eq 'error') { throw "$Target reported a deployment error for $name" }
        if (!$result) { throw "$Target did not confirm installation within $($destination.timeoutSeconds) seconds" }
        Write-Host "$Target confirmed installation of $name ($buildId)"
    } finally {
        $listener.Stop()
    }
}

function Get-Fingerprint($value) {
    $json = ConvertTo-Json -InputObject $value -Depth 10 -Compress
    [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($json)))
}

function Save-State {
    $temporary = "$statePath.$PID.tmp"
    try {
        [IO.File]::WriteAllText($temporary, (ConvertTo-Json $state -Depth 10))
        [IO.File]::Move($temporary, $statePath, $true)
    } finally {
        [IO.File]::Delete($temporary)
    }
}

$folder = $null
$destinationKey = $null
if ($destination.transport -eq 'folder') {
    $folder = [IO.Path]::GetFullPath($destination.path, $workspace)
    $destinationKey = Get-Fingerprint @($Target, 'folder', $folder)
} elseif ($destination.transport -eq 'guest-http') {
    $destinationKey = Get-Fingerprint @($Target, 'guest-http', [int]$destination.port)
} elseif (!$BuildOnly) {
    throw "Unsupported deployment transport: $($destination.transport)"
}

$mutex = [Threading.Mutex]::new($false, 'Local\PublicAddressBBS.BuildDeploy')
$locked = $false
try {
    try { $locked = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked = $true }
    if (!$locked) { throw 'A Public Address build or deployment is already running' }
    $statePath = Join-Path $PSScriptRoot 'out/build-state.json'
    New-Item -ItemType Directory -Path (Split-Path -Parent $statePath) -Force | Out-Null
    $state = @{ built = @{}; deployed = @{} }
    if (Test-Path -LiteralPath $statePath) {
        $state = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json -AsHashtable
    }
    if (!$BuildOnly -and !$state.deployed.Contains($destinationKey)) {
        $state.deployed[$destinationKey] = @{}
    }

    $modules = @($settings.modules)
    if (!$settings.modules -or $modules.Count -ne @($modules.name | Sort-Object -Unique).Count) {
        throw 'Configure at least one module and use unique module names'
    }
    foreach ($module in $modules) {
        $name = $module.name
        if ($name -cnotmatch '^[A-Za-z0-9][A-Za-z0-9 -]{0,30}$') {
            throw "Invalid classic Mac module filename: $name"
        }
        $build = Join-Path $workspace $module.buildScript
        $artifact = Join-Path $workspace $module.artifact
        $inputs = @($module.buildScript) + @($settings.sharedInputs) + @($module.inputs)
        $hashes = [ordered]@{}
        foreach ($inputPath in ($inputs | Sort-Object -Unique)) {
            $hashes[$inputPath] = (Get-FileHash -LiteralPath (Join-Path $workspace $inputPath)).Hash
        }
        $fingerprint = Get-Fingerprint @($module, $hashes)
        $existingHash = if (Test-Path -LiteralPath $artifact -PathType Leaf) {
            (Get-FileHash -LiteralPath $artifact).Hash
        }
        $prior = $state.built[$name]
        if ($prior.inputs -eq $fingerprint -and $existingHash -and $prior.artifact -eq $existingHash) {
            Write-Host "Up to date: $name"
            continue
        }
        $arguments = if ($module.arguments) { $module.arguments } else { @{} }
        & $build @arguments
        if (!$? -or !(Test-Path -LiteralPath $artifact -PathType Leaf)) {
            throw "$name did not produce its configured artifact"
        }
        $state.built[$name] = @{ inputs = $fingerprint; artifact = (Get-FileHash -LiteralPath $artifact).Hash }
        Save-State
    }
    if ($BuildOnly) { return }

    foreach ($module in $modules) {
        $name = $module.name
        $artifact = Join-Path $workspace $module.artifact
        $hash = $state.built[$name].artifact
        $deployedHash = $state.deployed[$destinationKey][$name]
        if ($folder) {
            $staged = Join-Path $folder "$name.bin"
            $deployedHash = if (Test-Path -LiteralPath $staged -PathType Leaf) {
                (Get-FileHash -LiteralPath $staged).Hash
            }
        }
        if ($deployedHash -eq $hash) {
            Write-Host "Already deployed to ${Target}: $name"
            continue
        }
        Publish-Module $name $artifact
        $state.deployed[$destinationKey][$name] = $hash
        Save-State
    }
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
