[CmdletBinding()]
param(
    [string]$Config = (Join-Path $PSScriptRoot 'targets.json'),
    [string]$Target,
    [Alias('Module')][string[]]$SelectedModules,
    [string]$Toolchains = (Join-Path $env:LOCALAPPDATA 'PublicAddressBBS/toolchains'),
    [switch]$BuildOnly,
    [switch]$StatusOnly,
    [switch]$Redeploy
)

$ErrorActionPreference = 'Stop'
if ($BuildOnly -and $Redeploy) { throw '-Redeploy requires a deployment target' }
if ($StatusOnly -and ($BuildOnly -or $Redeploy)) { throw '-StatusOnly cannot build or redeploy' }
$workspace = Split-Path -Parent $PSScriptRoot
$settings = Get-Content -Raw -LiteralPath $Config | ConvertFrom-Json -AsHashtable
if (!$Target) { $Target = $settings.activeTarget }
$destination = $settings.targets[$Target]
if (!$destination) { throw "Unknown deployment target: $Target" }

function Send-Response($stream, [int]$status, [string]$type, [byte[]]$body) {
    $reason = switch ($status) { 200 { 'OK' } 404 { 'Not Found' } default { 'Bad Request' } }
    $headers = "HTTP/1.0 $status $reason`r`nContent-Type: $type`r`nContent-Length: $($body.Length)`r`nCache-Control: no-store`r`nConnection: close`r`n`r`n"
    $stream.Write([Text.Encoding]::ASCII.GetBytes($headers))
    $stream.Write($body)
}

function Publish-Module([string]$name, [string]$artifact, [string]$RelativePath, [switch]$Inspect, [switch]$Complete) {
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
    $payload = if (!$Complete -and !$Inspect) { [IO.File]::ReadAllBytes($artifact) }
    if ($Complete) { Write-Host "Waiting for $Target to receive deployment completion…" }
    elseif ($Inspect) { Write-Host "Checking installed module on ${Target}: $name" }
    else { Write-Host "Waiting for $Target to install $name…" }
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
                "/ready/v2/$Target/stopped" {
                    Send-Response $stream 200 'text/plain' ($ascii.GetBytes('READY|2'))
                    if (!$script:receiverReady) { Write-Host "Receiver protocol 2 ready for $Target (target BBS stopped)" }
                    $script:receiverReady = $true
                }
                '/job.txt' {
                    if (!$script:receiverReady) {
                        Send-Response $stream 400 'text/plain' ($ascii.GetBytes('Receiver protocol 2 handshake required; update and start the matching receiver.'))
                        continue
                    }
                    if ($Complete) {
                        Send-Response $stream 200 'text/plain' ($ascii.GetBytes('DONE'))
                        $result = 'done'
                        break
                    }
                    $verb = if ($Inspect) { 'CHECK' } else { 'INSTALL' }
                    Send-Response $stream 200 'text/plain' ($ascii.GetBytes("$verb|$buildId|$name|$RelativePath"))
                    $servedJob = $true
                }
                { $Inspect -and $servedJob -and $_ -cmatch "^/inventory/$buildId/(present|missing|ambiguous)$" } {
                    Send-Response $stream 200 'text/plain' ($ascii.GetBytes('ACK'))
                    $result = ($path -split '/')[-1]
                }
                { !$Complete -and !$Inspect -and $servedJob -and $_ -ceq "/artifact/$buildId.bin" } {
                    Send-Response $stream 200 'application/x-macbinary' $payload
                    $servedArtifact = $true
                }
                { !$Inspect -and (($servedArtifact -and $_ -ceq "/ack/$buildId/ok") -or ($servedJob -and $_ -ceq "/ack/$buildId/error")) } {
                    Send-Response $stream 200 'text/plain' ($ascii.GetBytes('ACK'))
                    $result = ($path -split '/')[-1]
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
    if (!$result) {
        if (!$script:receiverReady) { throw "No protocol-2 receiver ready for $Target within $($destination.timeoutSeconds) seconds. Stop the target BBS and manually start its matching updated receiver while this host is waiting." }
        if ($Inspect) { throw "$Target did not report installed inventory within $($destination.timeoutSeconds) seconds" }
        if ($Complete) { throw "$Target did not receive deployment completion within $($destination.timeoutSeconds) seconds; modules were acknowledged but receiver shutdown is unconfirmed" }
        throw "$Target did not confirm installation within $($destination.timeoutSeconds) seconds"
    }
    if ($Complete) { Write-Host "$Target received deployment completion"; return }
    if ($Inspect) { return $result }
    Write-Host "$Target confirmed installation of $name ($buildId)"
}

function Get-Fingerprint($value) {
    $json = ConvertTo-Json -InputObject $value -Depth 10 -Compress
    [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($json)))
}

function Get-SourceFingerprint($module) {
    $hashes = @($module.inputs | ForEach-Object { (Get-FileHash -LiteralPath $_).Hash })
    Get-Fingerprint @($module.buildName, $module.unit, $shared, $hashes)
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
    $destinationKey = Get-Fingerprint @($Target, 'guest-http', $destination.listenAddress, [int]$destination.port)
} elseif (!$BuildOnly) {
    throw "Unsupported deployment transport: $($destination.transport)"
}

$mutex = [Threading.Mutex]::new($false, 'Local\PublicAddressBBS.BuildDeploy')
$locked = $false
$listener = $null
$watchdogLease = $null
try {
    try { $locked = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked = $true }
    if (!$locked) { throw 'A Public Address build or deployment is already running' }
    # On a monitored local VM, intentional guest downtime must not trigger
    # recovery during deployment. The OS releases this lease even on a crash.
    $watchdogRoot = if ($destination.watchdogDirectory) {
        [Environment]::ExpandEnvironmentVariables($destination.watchdogDirectory)
    } else { Join-Path $env:ProgramData 'PublicAddressVM' }
    if (!$BuildOnly -and !$StatusOnly -and $destination.transport -eq 'guest-http' -and
        (!$destination.listenAddress -or $destination.listenAddress -eq '127.0.0.1') -and (Test-Path "$watchdogRoot/watchdog-installed")) {
        $leaseDeadline = [DateTime]::UtcNow.AddSeconds(30)
        while (!$watchdogLease) {
            try { $watchdogLease = [IO.File]::Open("$watchdogRoot/deployment.lock", 'OpenOrCreate', 'ReadWrite', 'None') }
            catch [IO.IOException] {
                if ([DateTime]::UtcNow -ge $leaseDeadline) { throw 'Watchdog recovery is active; retry deployment after it finishes' }
                Start-Sleep -Milliseconds 250
            }
        }
    }
    $statePath = Join-Path $PSScriptRoot 'out/build-state.json'
    New-Item -ItemType Directory -Path (Split-Path -Parent $statePath) -Force | Out-Null
    $state = @{ built = @{}; deployed = @{} }
    if (Test-Path -LiteralPath $statePath) {
        $state = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json -AsHashtable
    }
    if (!$BuildOnly -and !$state.deployed.Contains($destinationKey)) {
        $state.deployed[$destinationKey] = @{}
    }

    $shared = [ordered]@{}
    $compilerIdentity = Join-Path $Toolchains 'mpw-windows/installed.txt'
    if (!(Test-Path -LiteralPath $compilerIdentity)) { throw 'Run cross-build/Install-PascalToolchain.ps1 first' }
    $tools = Join-Path $Toolchains 'mpw-windows'
    if (!$StatusOnly) {
        & "$tools/python/python.exe" -B "$PSScriptRoot/mpw/editor.py" $tools
        if ($LASTEXITCODE) { throw 'Failed to prepare Pascal editor interfaces' }
    }
    $shared['compiler'] = (Get-Content -Raw -LiteralPath $compilerIdentity)
    $sharedInputs = @(
        Get-Item -LiteralPath "$PSScriptRoot/Build-PascalModule.ps1"
        Get-Item -LiteralPath "$PSScriptRoot/mpw/build.py","$PSScriptRoot/mpw/resources.py","$PSScriptRoot/mpw/instances.py","$PSScriptRoot/mpw/segment.py","$PSScriptRoot/mpw/Entry.a"
        Get-ChildItem -File "$workspace/modules/ported/*.pas","$workspace/modules/ported/*.inc"
    )
    foreach ($file in $sharedInputs | Sort-Object FullName) {
        $shared[[IO.Path]::GetRelativePath($workspace, $file.FullName)] = (Get-FileHash -LiteralPath $file.FullName).Hash
    }
    $targetVersion = if ($destination.hostVersion) { $destination.hostVersion } else { throw "Target $Target must declare hostVersion" }
    $catalogJson = & "$tools/python/python.exe" -B "$PSScriptRoot/mpw/instances.py" --host $targetVersion
    if ($LASTEXITCODE) { throw 'Could not discover Pascal module instances' }
    $modules = @(($catalogJson -join "`n") | ConvertFrom-Json -AsHashtable)
    if ($SelectedModules) {
        foreach ($requested in $SelectedModules) {
            if ($requested -notin $modules.unit -and $requested -notin $modules.name) {
                throw "No module '$requested' for target $Target"
            }
        }
        $modules = @($modules | Where-Object { $_.unit -in $SelectedModules -or $_.name -in $SelectedModules })
    }
    if (!$modules.Count) { throw 'No Pascal modules found in modules/ported' }
    if ($StatusOnly) {
        Write-Host "Offline status for $Target; last ACK is history, not a live guest inventory or content check."
        foreach ($module in $modules) {
            $artifact = Join-Path $workspace $module.artifact
            $currentHash = if (Test-Path -LiteralPath $artifact -PathType Leaf) { (Get-FileHash -LiteralPath $artifact).Hash }
            $prior = $state.deployed[$destinationKey][$module.name]
            $built = $state.built[$module.name]
            $fingerprint = Get-SourceFingerprint $module
            $buildStatus = if (!$currentHash) { 'missing' } elseif ($built.inputs -ne $fingerprint -or $built.artifact -ne $currentHash) { 'stale' } else { 'current' }
            $hasSettings = $false
            if ($destination.settingsDirectory) {
                $settingsPath = [IO.Path]::GetFullPath($destination.settingsDirectory, $workspace)
                $hasSettings = Test-Path -LiteralPath (Join-Path $settingsPath "$($module.name).json") -PathType Leaf
            }
            $deploymentStatus = if (!$prior) { 'no acknowledgement' } elseif ($hasSettings) { 'settings: check during deploy' } elseif (!$currentHash -or $prior -ne $currentHash) { 'different artifact' } elseif ($buildStatus -ne 'current') { 'build required' } else { 'current artifact acknowledged (history only)' }
            [pscustomobject]@{ Module = $module.name; Build = $buildStatus; Deployment = $deploymentStatus; LastAcknowledgedSHA256 = $prior; ArtifactSHA256 = $currentHash }
        }
        return
    }
    foreach ($group in ($modules | Group-Object unit)) {
        $first = $group.Group[0]
        $fingerprint = Get-SourceFingerprint $first
        $needsBuild = $false
        foreach ($module in $group.Group) {
            $artifact = Join-Path $workspace $module.artifact
            $existingHash = if (Test-Path -LiteralPath $artifact -PathType Leaf) {
                (Get-FileHash -LiteralPath $artifact).Hash
            }
            $prior = $state.built[$module.name]
            if ($prior.inputs -ne $fingerprint -or !$existingHash -or $prior.artifact -ne $existingHash) {
                $needsBuild = $true
            }
        }
        if (!$needsBuild) {
            Write-Host "Up to date: $($first.unit) ($($group.Count) selected instances)"
            continue
        }
        # Compile once; build.py packages each configured instance from that code.
        & "$PSScriptRoot/Build-PascalModule.ps1" -Module $first.unit -Name $first.buildName -Toolchains $Toolchains
        if (!$?) { throw "Pascal build failed for $($first.unit)" }
        foreach ($module in $group.Group) {
            $artifact = Join-Path $workspace $module.artifact
            if (!(Test-Path -LiteralPath $artifact -PathType Leaf)) {
                throw "$($module.name) did not produce its configured artifact"
            }
            $state.built[$module.name] = @{ inputs = $fingerprint; artifact = (Get-FileHash -LiteralPath $artifact).Hash }
        }
        Save-State
    }
    if ($BuildOnly) { return }

    foreach ($module in $modules) {
        $name = $module.name
        $artifact = Join-Path $workspace $module.artifact
        $hash = $state.built[$name].artifact
        if ($destination.settingsDirectory) {
            $settingsPath = [IO.Path]::GetFullPath($destination.settingsDirectory, $workspace)
            $overrides = Join-Path $settingsPath "$name.json"
            if (Test-Path -LiteralPath $overrides -PathType Leaf) {
                $effective = Join-Path $PSScriptRoot "out/destinations/$destinationKey/$name.bin"
                & "$tools/python/python.exe" -B "$PSScriptRoot/mpw/site_resources.py" apply $artifact $overrides $effective
                if ($LASTEXITCODE) { throw "Could not apply saved $Target settings to $name" }
                $artifact = $effective
                $hash = (Get-FileHash -LiteralPath $artifact).Hash
            }
        }
        $module.deliveryPath = $artifact
        $module.deliveryHash = $hash
    }
    # An old ACK cannot establish that the module still exists. Query the guest
    # before deciding to skip anything, even when all local hashes match.
    $script:receiverReady = $false
    if ($destination.transport -eq 'guest-http') {
        $listenAddress = if ($destination.listenAddress) { [Net.IPAddress]::Parse($destination.listenAddress) } else { [Net.IPAddress]::Loopback }
        $listener = [Net.Sockets.TcpListener]::new($listenAddress, [int]$destination.port)
        $listener.Start()
        Write-Host "Host listening on port $($destination.port). Stop the $Target BBS, then manually start the matching protocol-2 receiver."
        foreach ($module in $modules) {
            $module.installed = Publish-Module -name $module.name -RelativePath $module.relativePath -Inspect
            if ($module.installed -eq 'ambiguous') { throw "Multiple installed copies of '$($module.name)' found; reconcile the paths before deployment." }
        }
        Write-Host 'Inventory checks presence from the first CHECK snapshot of this receiver session; INSTALL checks paths again. Guest content is not cryptographically verified. Use -Redeploy to replace existing files deliberately.'
    }
    $pending = @()
    foreach ($module in $modules) {
        $name = $module.name
        $artifact = $module.deliveryPath
        $hash = $module.deliveryHash
        $deployedHash = $state.deployed[$destinationKey][$name]
        if ($folder) {
            $staged = Join-Path $folder "$name.bin"
            $deployedHash = if (Test-Path -LiteralPath $staged -PathType Leaf) {
                (Get-FileHash -LiteralPath $staged).Hash
            }
        }
        if (!$Redeploy -and $deployedHash -eq $hash -and (!$listener -or $module.installed -eq 'present')) {
            Write-Host "Already deployed to ${Target}: $name"
            continue
        }
        $pending += $module
    }
    # The same listener remains open across inventory, replacement and DONE.
    foreach ($module in $pending) {
        $name = $module.name
        $artifact = $module.deliveryPath
        $hash = $module.deliveryHash
        Publish-Module -name $name -artifact $artifact -RelativePath $module.relativePath
        $state.deployed[$destinationKey][$name] = $hash
        Save-State
    }
    if ($listener) { Publish-Module -Complete }
} finally {
    if ($listener) { $listener.Stop() }
    if ($watchdogLease) { $watchdogLease.Dispose() }
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
