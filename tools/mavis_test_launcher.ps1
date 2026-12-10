# mavis_test_launcher.ps1 - Collider device test launcher.
#
# One command shows the targets this machine can really run, launches the app on the
# one you pick, and opens a named screen straight into it.
#
#   powershell -File tools\mavis_test_launcher.ps1 list
#   powershell -File tools\mavis_test_launcher.ps1 screens
#   powershell -File tools\mavis_test_launcher.ps1 run chrome --screen market --size phone
#
# Windows PowerShell 5.1. Flutter is the only thing it needs.

[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateSet('list', 'screens', 'run', 'stop')]
    [string]$Command = 'list',

    [Parameter(Position = 1)]
    [string]$Target = '',

    [string]$Screen = '',
    [string]$Size = '',
    [int]$Port = 8474,
    [int]$CdpPort = 9222,
    [switch]$NoBrowser,
    [switch]$KeepOpen
)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$ShotDir = Join-Path $RepoRoot 'artifacts\launcher-shots'
$LogDir = Join-Path $RepoRoot 'artifacts\launcher-logs'

function Write-Head([string]$Title) {
    Write-Output ''
    Write-Output ('== ' + $Title + ' ==')
}

function Get-FlutterExe {
    $c = Get-Command flutter -ErrorAction SilentlyContinue
    if (-not $c) {
        throw 'Flutter is not on PATH. Install Flutter, reopen the terminal, and run this again.'
    }
    return $c.Source
}

function Get-BrowserExe([string]$Which) {
    $pf = [Environment]::GetFolderPath('ProgramFiles')
    $pf86 = [Environment]::GetFolderPath('ProgramFilesX86')
    if ($Which -eq 'edge') {
        $candidates = @(
            (Join-Path $pf86 'Microsoft\Edge\Application\msedge.exe'),
            (Join-Path $pf 'Microsoft\Edge\Application\msedge.exe')
        )
    } else {
        $candidates = @(
            (Join-Path $pf 'Google\Chrome\Application\chrome.exe'),
            (Join-Path $pf86 'Google\Chrome\Application\chrome.exe'),
            (Join-Path $env:LOCALAPPDATA 'Google\Chrome\Application\chrome.exe')
        )
    }
    foreach ($c in $candidates) {
        if (Test-Path $c) { return $c }
    }
    return ''
}

function Test-WindowsDesktopToolchain {
    $vswhere = Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (Test-Path $vswhere) {
        $found = & $vswhere -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -format value -property installationPath 2>$null
        if ($found) { return $true }
    }
    if (Test-Path (Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'Microsoft Visual Studio')) { return $true }
    return $false
}

function Get-AndroidSdkPath {
    foreach ($p in @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, (Join-Path $env:LOCALAPPDATA 'Android\Sdk'))) {
        if ($p -and (Test-Path $p)) { return $p }
    }
    return ''
}

# ------------------------------------------------------------------ targets

function Get-Targets {
    $flutter = Get-FlutterExe
    $targets = New-Object System.Collections.ArrayList

    $devices = New-Object System.Collections.ArrayList
    $emulators = New-Object System.Collections.ArrayList
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        # The plain device list is parsed instead of the JSON: on PowerShell 5.1
        # ConvertFrom-Json folds a top-level array into one object.
        foreach ($line in @(& $flutter devices 2>$null)) {
            $t = $line.Trim()
            if ($t -match '^([^\u2022]+)\u2022\s*([^\u2022]+)\u2022\s*([^\u2022]+?)\s*\u2022\s*(.+)$') {
                [void]$devices.Add([pscustomobject]@{
                        Name          = $Matches[1].Trim()
                        Id            = $Matches[2].Trim()
                        TargetPlatform = $Matches[3].Trim()
                        Sdk           = $Matches[4].Trim()
                    })
            }
        }

        # flutter emulators has no --machine flag. The plain list is a table:
        # Id, Name, Manufacturer, Platform.
        foreach ($line in @(& $flutter emulators 2>$null)) {
            $t = $line.Trim()
            if ($t -match '^(emulator-\S+)\s+(\S.*?)\s{2,}(\S.*?)\s{2,}(\S+)$') {
                [void]$emulators.Add([pscustomobject]@{ Name = $Matches[2].Trim(); Id = $Matches[1]; Sdk = $Matches[4].Trim() })
            }
        }
    } finally {
        $ErrorActionPreference = $prev
    }

    foreach ($d in $devices) {
        $kind = 'web'
        $ready = $true
        $note = $d.sdk

        if ($d.id -eq 'windows') {
            $kind = 'desktop'
            if (Test-WindowsDesktopToolchain) {
                $note = 'Windows desktop (Visual Studio toolchain found)'
            } else {
                $ready = $false
                $note = 'BLOCKED: no Visual Studio C++ toolchain. flutter doctor says "Visual Studio not installed". Install Visual Studio 2022 with the "Desktop development with C++" workload.'
            }
        } elseif ($d.targetPlatform -like 'android*') {
            $kind = 'android device'
            $note = 'Connected Android device: ' + $d.name
        } elseif ($d.targetPlatform -like 'ios*') {
            $kind = 'iOS simulator'
            $note = 'iOS simulator: ' + $d.name
        } else {
            $note = $d.name + ' ' + $d.sdk
        }

        [void]$targets.Add([pscustomobject]@{ Id = $d.id; Name = $d.name; Kind = $kind; Ready = $ready; Note = $note })
    }

    if ($emulators.Count -gt 0) {
        foreach ($e in $emulators) {
            [void]$targets.Add([pscustomobject]@{ Id = ('emulator:' + $e.name); Name = $e.name; Kind = 'android emulator'; Ready = $true; Note = ('AVD: ' + $e.name + ' (' + $e.sdk + ')') })
        }
    } else {
        $why = 'no AVD images installed'
        $sdk = Get-AndroidSdkPath
        if (-not $sdk) { $why = 'no Android SDK found (flutter doctor: "Unable to locate Android SDK") and no AVD images' }
        [void]$targets.Add([pscustomobject]@{ Id = 'android emulator'; Name = 'Android emulator'; Kind = 'android emulator'; Ready = $false; Note = ('BLOCKED: ' + $why + '. Install Android Studio, then run: flutter emulators') })
    }

    if (-not ($targets | Where-Object { $_.Kind -eq 'iOS simulator' })) {
        [void]$targets.Add([pscustomobject]@{ Id = 'ios simulator'; Name = 'iOS simulator'; Kind = 'iOS simulator'; Ready = $false; Note = 'BLOCKED: an iOS simulator needs macOS with Xcode. This machine is Windows.' })
    }
    if (-not ($targets | Where-Object { $_.Kind -eq 'android device' })) {
        [void]$targets.Add([pscustomobject]@{ Id = 'android device'; Name = 'Connected Android device'; Kind = 'android device'; Ready = $false; Note = 'BLOCKED: no Android device over USB and no adb device list.' })
    }
    return $targets
}

function Show-Targets {
    Write-Head 'Targets on this machine'
    $rows = Get-Targets
    foreach ($t in $rows) {
        $mark = 'READY'
        if (-not $t.Ready) { $mark = 'BLOCKED' }
        Write-Output ('  ' + $mark.PadRight(8) + $t.Id.PadRight(18) + $t.Kind.PadRight(18) + $t.Note)
    }
    $ready = @($rows | Where-Object { $_.Ready }).Id
    Write-Output ''
    Write-Output ('  Launch one with:  run <id>   (ready: ' + ($ready -join ', ') + ')')
}

# ------------------------------------------------------------------ screens

function Get-Screens {
    return @(
        [pscustomobject]@{ Name = 'home';      Query = '';                 Define = '';          Note = 'resting canvas' },
        [pscustomobject]@{ Name = 'smartgen';  Query = 'drawer=smartgen';  Define = 'smartgen';  Note = 'Smart Gen workspace' },
        [pscustomobject]@{ Name = 'market';    Query = 'drawer=market';    Define = 'market';    Note = 'Discover Market' },
        [pscustomobject]@{ Name = 'themes';    Query = 'drawer=themes';    Define = 'themes';    Note = 'Theme Gallery' },
        [pscustomobject]@{ Name = 'premium';   Query = 'drawer=premium';   Define = 'premium';   Note = 'Premium Theme Market' },
        [pscustomobject]@{ Name = 'files';     Query = 'drawer=files';     Define = 'files';     Note = 'Files' },
        [pscustomobject]@{ Name = 'music';     Query = 'drawer=music';     Define = 'music';     Note = 'Music (opens Files then Music)' },
        [pscustomobject]@{ Name = 'documents'; Query = 'drawer=documents'; Define = 'documents'; Note = 'Documents' },
        [pscustomobject]@{ Name = 'consensus'; Query = 'drawer=consensus'; Define = 'consensus'; Note = 'Consensus scene' },
        [pscustomobject]@{ Name = 'settings';  Query = 'drawer=settings';  Define = 'settings';  Note = 'Settings overlay' },
        [pscustomobject]@{ Name = 'apps';      Query = 'drawer=apps';      Define = 'apps';      Note = 'Apps platter' },
        [pscustomobject]@{ Name = 'history';   Query = 'drawer=history';   Define = 'history';   Note = 'History overlay' },
        [pscustomobject]@{ Name = 'upgrade';   Query = 'drawer=upgrade';   Define = 'upgrade';   Note = 'Upgrade overlay' },
        [pscustomobject]@{ Name = 'browser';   Query = 'browser=1';       Define = 'browser';   Note = 'In-app browser' },
        [pscustomobject]@{ Name = 'split';     Query = 'split=1';         Define = 'split';     Note = 'Split view control room' }
    )
}

function Show-Screens {
    Write-Head 'Screens you can open directly'
    foreach ($s in (Get-Screens)) {
        $q = $s.Query
        if (-not $q) { $q = '-' }
        Write-Output ('  ' + $s.Name.PadRight(11) + ' ?' + $q.PadRight(20) + $s.Note)
    }
    Write-Output ''
    Write-Output '  Web opens the screen through the URL query. A native build uses --dart-define=COLLIDER_SCREEN=<name>.'
}

function Resolve-Screen([string]$Name) {
    if (-not $Name) { return $null }
    $all = Get-Screens
    $hit = $all | Where-Object { $_.Name -eq $Name.Trim().ToLower() } | Select-Object -First 1
    if (-not $hit) {
        Write-Output ('Unknown screen: ' + $Name)
        Write-Output ('Known: ' + (($all.Name) -join ', '))
        exit 2
    }
    return $hit
}

# ------------------------------------------------------------------ cdp

$script:CdpWs = $null
$script:CdpId = 0
$script:CdpEvents = New-Object System.Collections.ArrayList
$script:CdpBuffer = New-Object System.Text.StringBuilder

function Get-FreePort([int]$Preferred) {
    # Another session's browser can already hold the port, so take the next free one.
    for ($i = 0; $i -lt 40; $i++) {
        $candidate = $Preferred + $i
        $listener = $null
        try {
            $listener = New-Object System.Net.Sockets.TcpListener ([System.Net.IPAddress]::Loopback), $candidate
            $listener.Start()
            $listener.Stop()
            return $candidate
        } catch {
            if ($listener) { try { $listener.Stop() } catch {} }
        }
    }
    return $Preferred
}

function Get-CdpPageTarget {
    # Chrome may bind the DevTools port on IPv4, on IPv6, or on both, so both are tried.
    foreach ($hostName in @('127.0.0.1', '[::1]')) {
        try {
            $list = Invoke-RestMethod -Uri ('http://' + $hostName + ':' + $CdpPort + '/json/list') -TimeoutSec 5
        } catch { continue }
        if (-not $list) { continue }
        foreach ($t in $list) {
            if ($t.type -eq 'page' -and $t.webSocketDebuggerUrl) {
                # The websocket URL must point at the host that answered.
                $fixed = $t.webSocketDebuggerUrl -replace '127\.0\.0\.1', $hostName.Trim('[', ']')
                return [pscustomobject]@{ Type = $t.type; WebSocketDebuggerUrl = $fixed; Url = $t.url }
            }
        }
    }
    return $null
}

function Send-Cdp([string]$Method, $Params) {
    if (-not $script:CdpWs) { return $null }
    $script:CdpId = $script:CdpId + 1
    $id = $script:CdpId
    $msg = @{ id = $id; method = $Method; params = $Params }
    $json = $msg | ConvertTo-Json -Depth 12 -Compress
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
    $seg = New-Object System.ArraySegment[byte] (,$bytes)
    try {
        $script:CdpWs.SendAsync($seg, [System.Net.WebSockets.WebSocketMessageType]::Text, $true, [System.Threading.CancellationToken]::None).GetAwaiter().GetResult() | Out-Null
    } catch { return $null }
    return $id
}

function Read-CdpMessage([int]$TimeoutMs) {
    if (-not $script:CdpWs) { return $null }
    $buffer = New-Object byte[] 65536
    # One deadline for the whole message. A screenshot is a megabyte of base64
    # and arrives in many frames, so the deadline must cover the whole thing:
    # cancelling between frames would leave the socket out of step.
    $cts = New-Object System.Threading.CancellationTokenSource
    $cts.CancelAfter($TimeoutMs)
    try {
        do {
            $seg = New-Object System.ArraySegment[byte] (,$buffer)
            $res = $script:CdpWs.ReceiveAsync($seg, $cts.Token).GetAwaiter().GetResult()
            if ($res.Count -gt 0) {
                [void]$script:CdpBuffer.Append([System.Text.Encoding]::UTF8.GetString($buffer, 0, $res.Count))
            }
            if ($res.EndOfMessage) {
                $text = $script:CdpBuffer.ToString()
                $script:CdpBuffer.Clear()
                if (-not $text) { return $null }
                try { return ($text | ConvertFrom-Json) } catch { return $null }
            }
        } while ($true)
    } catch {
        # The socket is no longer trustworthy after a cancel.
        $script:CdpWs = $null
        $script:CdpBuffer.Clear()
        return $null
    } finally {
        $cts.Dispose()
    }
}

function Invoke-Cdp([string]$Method, $Params, [int]$TimeoutMs = 8000) {
    $id = Send-Cdp $Method $Params
    if (-not $id) { return $null }
    $deadline = (Get-Date).AddMilliseconds($TimeoutMs)
    $readMs = [Math]::Min($TimeoutMs, 20000)
    while ((Get-Date) -lt $deadline) {
        $msg = Read-CdpMessage $readMs
        if (-not $msg) { continue }
        if ($msg.id -eq $id) {
            if ($msg.error) { return $null }
            return $msg.result
        }
        if ($msg.method) { [void]$script:CdpEvents.Add($msg) }
    }
    return $null
}

function Connect-Cdp {
    $page = Get-CdpPageTarget
    if (-not $page) { return $false }
    try {
        $ws = New-Object System.Net.WebSockets.ClientWebSocket
        $ws.ConnectAsync([Uri]$page.webSocketDebuggerUrl, [System.Threading.CancellationToken]::None).GetAwaiter().GetResult() | Out-Null
        $script:CdpWs = $ws
    } catch { return $false }
    Invoke-Cdp 'Page.enable' @{} | Out-Null
    Invoke-Cdp 'Runtime.enable' @{} | Out-Null
    Invoke-Cdp 'Log.enable' @{} | Out-Null
    return $true
}

function Is-BrowserNoise([string]$Url) {
    # Edge loads its own MSN services and reports their failures. They are the
    # browser talking, not the app.
    if (-not $Url) { return $false }
    return ($Url -like '*msn.com*' -or $Url -like '*microsoft.com*' -or $Url -like '*bing.com*')
}

function Get-ConsoleProblems {
    $problems = New-Object System.Collections.ArrayList
    foreach ($e in $script:CdpEvents) {
        if ($e.method -eq 'Runtime.consoleAPICalled') {
            $type = $e.params.type
            if ($type -eq 'error' -or $type -eq 'assert') {
                $text = ''
                foreach ($a in $e.params.args) {
                    if ($a.value) { $text = $text + $a.value }
                    elseif ($a.description) { $text = $text + $a.description }
                }
                [void]$problems.Add(('console.' + $type + ': ' + $text))
            }
        } elseif ($e.method -eq 'Runtime.exceptionThrown') {
            $d = $e.params.exceptionDetails
            $text = $d.text
            if ($d.exception -and $d.exception.description) { $text = $d.exception.description }
            [void]$problems.Add(('uncaught: ' + $text))
        } elseif ($e.method -eq 'Log.entryAdded') {
            $entry = $e.params.entry
            if ($entry.level -eq 'error' -and -not (Is-BrowserNoise $entry.url)) {
                [void]$problems.Add(('log.error: ' + $entry.text + ' ' + $entry.url))
            }
        }
    }
    return $problems
}

function Save-Screenshot([string]$Path) {
    $res = Invoke-Cdp 'Page.captureScreenshot' @{ format = 'png' } 120000
    if (-not $res -or -not $res.data) { return $false }
    $bytes = [Convert]::FromBase64String($res.data)
    [System.IO.File]::WriteAllBytes($Path, $bytes)
    return $true
}

# ------------------------------------------------------------------ run

function Get-SizePixels([string]$Size) {
    if (-not $Size) { return $null }
    $s = $Size.Trim().ToLower()
    if ($s -eq 'phone') { return @(405, 874) }
    if ($s -eq 'tablet') { return @(834, 1112) }
    if ($s -eq 'desktop') { return @(1440, 900) }
    if ($s -match '^(\d+)x(\d+)$') { return @([int]$Matches[1], [int]$Matches[2]) }
    return $null
}

function Invoke-Run {
    if (-not $Target) {
        Show-Targets
        exit 1
    }

    $targets = Get-Targets
    $chosen = $targets | Where-Object { $_.Id -eq $Target } | Select-Object -First 1
    if (-not $chosen) {
        $chosen = $targets | Where-Object { $_.Id -like ($Target + '*') } | Select-Object -First 1
    }
    if (-not $chosen) {
        Write-Output ('Unknown target: ' + $Target)
        Show-Targets
        exit 2
    }
    if (-not $chosen.Ready) {
        Write-Output ('Cannot launch ' + $chosen.Id + ': ' + $chosen.Note)
        exit 3
    }

    $screen = Resolve-Screen $Screen
    $flutter = Get-FlutterExe
    New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
    New-Item -ItemType Directory -Force -Path $ShotDir | Out-Null

    $isWeb = ($chosen.Kind -eq 'web')
    $query = ''
    $define = ''
    if ($screen) {
        if ($isWeb) { $query = $screen.Query } else { $define = $screen.Define }
    }

    $stamp = (Get-Date -Format 'yyyyMMdd-HHmmss')
    $log = Join-Path $LogDir ($chosen.Id + '-' + $stamp + '.log')
    $pidFile = Join-Path $LogDir ($chosen.Id + '.pid')
    Write-Output ('  pid file: ' + $pidFile)

    # Both ports are picked free: another session's browser or server may hold them.
    # The script scope is what the CDP helpers read.
    if ($isWeb) {
        $Port = Get-FreePort $Port
        $script:Port = $Port
    }
    $CdpPort = Get-FreePort $CdpPort
    $script:CdpPort = $CdpPort

    $runArgs = @('run')
    if ($isWeb) {
        # web-server serves the app; this script opens the browser itself so it can
        # read the console and size the viewport.
        $runArgs += @('-d', 'web-server', '--web-port', "$Port", '--web-hostname', '127.0.0.1')
    } else {
        $runArgs += @('-d', $chosen.Id)
    }
    if ($define) { $runArgs += ('--dart-define=COLLIDER_SCREEN=' + $define) }

    # A full disk kills the Dart compiler with a bare "not enough space".
    # Saying so up front is kinder than that.
    $free = (Get-PSDrive -Name ($env:SystemDrive.TrimEnd(':') + '')) -ErrorAction SilentlyContinue
    $freeBytes = 0
    try {
        $sysDrive = [System.IO.Path]::GetPathRoot($env:TEMP)
        $driveInfo = New-Object System.IO.DriveInfo $sysDrive
        $freeBytes = $driveInfo.AvailableFreeSpace
    } catch { $freeBytes = 0 }
    if ($freeBytes -gt 0 -and $freeBytes -lt 1GB) {
        Write-Output ''
        Write-Output ('  WARNING: only ' + [math]::Round($freeBytes / 1MB) + ' MB free on ' + $env:TEMP)
        Write-Output '           The Dart compiler needs about 2 GB of scratch space to build.'
        Write-Output '           Set TEMP to a drive with room before launching.'
    }

    Write-Head ('Launching ' + $chosen.Name + ' (' + $chosen.Id + ')')
    Write-Output ('  command: ' + ($runArgs -join ' '))
    Write-Output ('  log:     ' + $log)

    # A .cmd file is written and run instead of a quoted command line: cmd.exe
    # eats the quotes around a redirect target when it is given as one string.
    $runner = Join-Path $LogDir ($chosen.Id + '-' + $stamp + '.cmd')
    $runnerLines = @(
        '@echo off',
        ('"' + $flutter + '" ' + ($runArgs -join ' ') + ' > "' + $log + '" 2>&1')
    )
    Set-Content -Path $runner -Value $runnerLines -Encoding ASCII
    $proc = Start-Process -FilePath $env:ComSpec -ArgumentList '/c', ('"' + $runner + '"') -WindowStyle Hidden -PassThru
    Set-Content -Path $pidFile -Value $proc.Id -Encoding ASCII
    Write-Output ('  pid:      ' + $proc.Id)

    $url = ''
    $deadline = (Get-Date).AddSeconds(300)
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Seconds 3
        $text = ''
        if (Test-Path $log) { $text = Get-Content -Raw -ErrorAction SilentlyContinue $log }
        if ($text) {
            $m = [regex]::Match($text, 'is being served (?:on|at) (http://[^\s]+)')
            if ($m.Success) { $url = $m.Groups[1].Value; break }
            if ($text -match 'Error: ' -or $text -match 'FAILURE:') { break }
        }
        if ($proc.HasExited) { break }
    }

    if (-not $url) {
        Write-Output ''
        Write-Output 'The app did not reach a served URL.'
        $text = ''
        if (Test-Path $log) { $text = Get-Content -Raw -ErrorAction SilentlyContinue $log }
        if ($text) {
            $lines = @($text -split '\r?\n' | Where-Object { $_.Trim() -ne '' })
            foreach ($l in @($lines | Select-Object -Last 18)) { Write-Output ('  ' + $l) }
        }
        Write-Output ('Full log: ' + $log)
        exit 4
    }

    if ($query) { $url = $url + '?' + $query }

    Write-Output ''
    Write-Output ('  Device:   ' + $chosen.Name + '  (' + $chosen.Id + ')')
    Write-Output ('  URL:      ' + $url)
    Write-Output ('  Port:     ' + $Port)
    if ($screen) { Write-Output ('  Screen:   ' + $screen.Name + ' (' + $screen.Note + ')') }

    if ($isWeb -and -not $NoBrowser) {
        $browser = Get-BrowserExe $chosen.Id
        if ($browser) {
            # A fresh profile every run: Chrome hands the command to an existing
            # instance when the profile is already open, and then never opens a
            # DevTools port.
            $profile = Join-Path $env:TEMP ('collider-launcher-' + $chosen.Id + '-' + $stamp)
            $bargs = @(
                ('--remote-debugging-port=' + $CdpPort),
                ('--user-data-dir=' + $profile),
                '--no-first-run',
                '--no-default-browser-check',
                '--remote-allow-origins=*',
                # The window is sized in CSS pixels: on a scaled display a raw
                # pixel size would boot the app at a fraction of the target width.
                '--force-device-scale-factor=1',
                '--app=about:blank'
            )
            $px = Get-SizePixels $Size
            if ($px) { $bargs += ('--window-size=' + $px[0] + ',' + $px[1]) }
            $browserProc = Start-Process -FilePath $browser -ArgumentList $bargs -PassThru
            Set-Content -Path $pidFile -Value $browserProc.Id -Encoding ASCII
            Write-Output ('  Browser:  ' + $browser)
        } else {
            Write-Output '  Browser:  not found for this target. Open the URL by hand.'
        }

        $attempt = (Get-Date).AddSeconds(60)
        $cdpOk = $false
        while ((Get-Date) -lt $attempt) {
            if (Get-CdpPageTarget) { $cdpOk = Connect-Cdp; if ($cdpOk) { break } }
            Start-Sleep -Milliseconds 700
        }
        if (-not $cdpOk) {
            Write-Output '  DevTools: not reachable on port ' + $CdpPort + ', so the browser console was not read.'
        }

        if ($cdpOk) {
            $px = Get-SizePixels $Size
            if ($px) {
                Invoke-Cdp 'Emulation.setDeviceMetricsOverride' @{
                    width = $px[0]; height = $px[1]; deviceScaleFactor = 1; mobile = ($px[0] -lt 700)
                } | Out-Null
                Write-Output ('  Viewport: ' + $px[0] + 'x' + $px[1])
            }
            # Only what happens from this navigation on is this run's business.
            $script:CdpEvents.Clear()
            Invoke-Cdp 'Page.navigate' @{ url = $url } 20000 | Out-Null
            Write-Output '  Loading the app...'
            Start-Sleep -Seconds 8
            # The first document can lay out at the window's own size before the
            # viewport override lands. Reloading makes the app paint once, at
            # the size it was asked for.
            Invoke-Cdp 'Page.reload' @{} 20000 | Out-Null
            Start-Sleep -Seconds 14
            $vp = Invoke-Cdp 'Runtime.evaluate' @{ expression = 'JSON.stringify([window.innerWidth, window.innerHeight])'; returnByValue = $true } 10000
            if ($vp -and $vp.result -and $vp.result.value) {
                Write-Output ('  Viewport seen by the app: ' + $vp.result.value)
            }
            $label = 'home'
            if ($screen) { $label = $screen.Name }
            $shot = Join-Path $ShotDir ($chosen.Id + '-' + $label + '-' + $stamp + '.png')
            if (Save-Screenshot $shot) { Write-Output ('  Shot:     ' + $shot) }
            $problems = Get-ConsoleProblems
            Write-Output ('  Console problems: ' + $problems.Count)
            foreach ($p in $problems) { Write-Output ('    ' + $p) }
        } else {
            Write-Output '  DevTools: not reachable, so the browser console was not read.'
        }
    }

    Write-Output ('  Log:      ' + $log)

    $flutterErrors = @()
    if (Test-Path $log) {
        $flutterErrors = @(Get-Content -ErrorAction SilentlyContinue $log | Where-Object { $_ -match 'EXCEPTION|Unhandled|Failed to compile|Error:' })
    }
    Write-Output ('  Flutter errors: ' + $flutterErrors.Count)
    foreach ($e in $flutterErrors) { Write-Output ('    ' + $e) }

    if ($KeepOpen) {
        Write-Output ''
        Write-Output '  The app keeps running. Stop it with:'
        Write-Output ('    taskkill /PID ' + $proc.Id + ' /T /F')
    }
}

function Stop-Running {
    Write-Head 'Stopping what the launcher started'
    $found = $false
    $pidDir = Join-Path (Split-Path -Parent $PSScriptRoot) 'artifacts\launcher-logs'
    foreach ($f in @(Get-ChildItem -Path $pidDir -Filter '*.pid' -ErrorAction SilentlyContinue)) {
        # The full path is needed: Get-Content reads a FileInfo by name.
        $pidText = (Get-Content -Raw -LiteralPath $f.FullName).Trim()
        $proc = Get-Process -Id ([int]$pidText) -ErrorAction SilentlyContinue
        if ($proc) {
            Write-Output ('  stopping ' + $proc.ProcessName + ' ' + $proc.Id + ' (' + $f.BaseName + ')')
            Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
            $found = $true
        } else {
            Write-Output ('  already gone: ' + $f.BaseName)
        }
        Remove-Item $f -Force -ErrorAction SilentlyContinue
    }
    if (-not $found) { Write-Output '  nothing of ours is running.' }
    Write-Output ''
    Write-Output '  A running flutter run also holds the build lock. If a new launch says'
    Write-Output '  "Waiting for connection from debug service", stop that one first.'
}

switch ($Command) {
    'list' { Show-Targets }
    'screens' { Show-Screens }
    'stop' { Stop-Running }
    'run' { Invoke-Run }
}
