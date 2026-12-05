param(
    [string]$Python = (Join-Path $env:USERPROFILE 'OctoPrint\venv\Scripts\pythonw.exe'),
    [string]$BaseDir = (Join-Path $env:USERPROFILE 'OctoPrint\data'),
    [string]$ListenHost = '127.0.0.1',
    [int]$Port = 5000,
    [ValidatePattern('^[A-Za-z0-9._-]*$')]
    [string]$TunnelName,
    [string]$TunnelConfig,
    [string]$Cloudflared,
    [string]$WebcamScript,
    [string]$WebcamPython,
    [ValidatePattern('^[A-Za-z0-9 ._-]+$')]
    [string]$TaskPrefix = 'OctoPrint',
    [switch]$StartAtLogon,
    [switch]$NoShortcuts,
    [switch]$Remove
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'launcher-common.ps1')

$serverTask = $TaskPrefix
$webcamTask = "$TaskPrefix Webcam"
$tunnelTask = "$TaskPrefix Tunnel"
$launcherTask = "$TaskPrefix Launcher"
$desktop = [Environment]::GetFolderPath('Desktop')
$links = @(
    (Join-Path $desktop "Start $TaskPrefix.lnk"),
    (Join-Path $desktop "Stop $TaskPrefix.lnk"),
    (Join-Path $desktop "$TaskPrefix.lnk")
)
$startScript = Join-Path $PSScriptRoot 'start-octoprint.ps1'
$stopScript = Join-Path $PSScriptRoot 'stop-octoprint.ps1'
$toggleScript = Join-Path $PSScriptRoot 'toggle-octoprint.ps1'
$conhost = Join-Path $env:SystemRoot 'System32\conhost.exe'
$powershell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'

function Remove-LauncherTask([string]$Name) {
    if (Get-ScheduledTask -TaskName $Name -ErrorAction SilentlyContinue) {
        Unregister-ScheduledTask -TaskName $Name -Confirm:$false
        Write-Host "Removed task: $Name"
    }
}

if ($Remove) {
    & $stopScript -TaskPrefix $TaskPrefix
    foreach ($name in @($launcherTask, $serverTask, $webcamTask, $tunnelTask)) {
        Remove-LauncherTask $name
    }
    Remove-Item $links -ErrorAction SilentlyContinue
    Write-Host 'Removed shortcut.'
    return
}

if (-not (Test-Path $Python)) {
    throw "Python not found: $Python"
}

$wasRunning = Test-LauncherRunning $TaskPrefix

$rootDir = Split-Path $BaseDir
if (-not (Test-Path $rootDir)) {
    New-Item -ItemType Directory -Force $rootDir | Out-Null
}

$user = "$env:USERDOMAIN\$env:USERNAME"
$principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1) -MultipleInstances IgnoreNew

function Register-LauncherTask([string]$Name, [string]$Execute, [string]$Arguments, [switch]$AtLogon) {
    $action = New-ScheduledTaskAction -Execute $Execute -Argument $Arguments -WorkingDirectory $rootDir
    $options = @{
        TaskName  = $Name
        Action    = $action
        Principal = $principal
        Settings  = $settings
        Force     = $true
    }
    if ($AtLogon) {
        $options.Trigger = New-ScheduledTaskTrigger -AtLogOn -User $user
    }
    Register-ScheduledTask @options | Out-Null
    Write-Host "Registered task: $Name"
}

function Get-ConsolePython([string]$Path) {
    $console = Join-Path (Split-Path $Path) 'python.exe'
    if ((Split-Path $Path -Leaf) -ieq 'pythonw.exe' -and (Test-Path $console)) {
        return $console
    }
    return $Path
}

$serverPython = Get-ConsolePython $Python
Register-LauncherTask $serverTask $conhost "--headless `"$serverPython`" -m octoprint serve --host $ListenHost --port $Port --basedir `"$BaseDir`""

if ($WebcamScript) {
    if (-not (Test-Path $WebcamScript)) {
        throw "Webcam script not found: $WebcamScript"
    }
    $webcamPythonPath = Get-ConsolePython $(if ($WebcamPython) { $WebcamPython } else { $Python })
    Register-LauncherTask $webcamTask $conhost "--headless `"$webcamPythonPath`" `"$WebcamScript`""
}

if ($TunnelName) {
    if (-not $Cloudflared) {
        $found = Get-Command cloudflared -ErrorAction SilentlyContinue
        $candidates = @(
            $(if ($found) { $found.Source }),
            (Join-Path ${env:ProgramFiles(x86)} 'cloudflared\cloudflared.exe'),
            (Join-Path $env:ProgramFiles 'cloudflared\cloudflared.exe')
        ) | Where-Object { $_ -and (Test-Path $_) }
        $Cloudflared = $candidates | Select-Object -First 1
    }
    if (-not $Cloudflared -or -not (Test-Path $Cloudflared)) {
        throw 'cloudflared not found. Install it or pass -Cloudflared with its full path.'
    }
    $command = "--headless `"$Cloudflared`" tunnel"
    if ($TunnelConfig) {
        if (-not (Test-Path $TunnelConfig)) {
            throw "Tunnel config not found: $TunnelConfig"
        }
        $command += " --config `"$TunnelConfig`""
    }
    $command += " --logfile `"$(Join-Path $rootDir 'cloudflared.log')`" run $TunnelName"
    Register-LauncherTask $tunnelTask $conhost $command
}

if ($StartAtLogon) {
    Register-LauncherTask $launcherTask $conhost "--headless `"$powershell`" -NoProfile -ExecutionPolicy Bypass -File `"$startScript`" -TaskPrefix `"$TaskPrefix`" -Port $Port -NoBrowser" -AtLogon
} else {
    Remove-LauncherTask $launcherTask
}

if ($wasRunning) {
    & $startScript -TaskPrefix $TaskPrefix -Port $Port -NoBrowser
    Write-Host "Restarted $TaskPrefix."
}

if ($NoShortcuts) {
    return
}

function New-LauncherIcon([string]$Path, [switch]$Stop) {
    Add-Type -AssemblyName System.Drawing
    $source = Join-Path $PSScriptRoot '..\src\octoprint\static\img\tentacle-76x76.png'
    $bitmap = New-Object System.Drawing.Bitmap 64, 64
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.SmoothingMode = 'AntiAlias'
    $graphics.InterpolationMode = 'HighQualityBicubic'
    if (Test-Path $source) {
        $image = [System.Drawing.Image]::FromFile((Resolve-Path $source))
        $graphics.DrawImage($image, 0, 0, 64, 64)
        $image.Dispose()
    }
    if ($Stop) {
        $red = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(220, 38, 38))
        $white = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::White)
        $graphics.FillEllipse($red, 30, 30, 34, 34)
        $graphics.FillRectangle($white, 40, 40, 14, 14)
        $red.Dispose()
        $white.Dispose()
    }
    $graphics.Dispose()
    $png = New-Object System.IO.MemoryStream
    $bitmap.Save($png, [System.Drawing.Imaging.ImageFormat]::Png)
    $bitmap.Dispose()
    $bytes = $png.ToArray()
    $ico = New-Object System.IO.MemoryStream
    $writer = New-Object System.IO.BinaryWriter $ico
    $writer.Write([UInt16]0)
    $writer.Write([UInt16]1)
    $writer.Write([UInt16]1)
    $writer.Write([Byte]64)
    $writer.Write([Byte]64)
    $writer.Write([Byte]0)
    $writer.Write([Byte]0)
    $writer.Write([UInt16]1)
    $writer.Write([UInt16]32)
    $writer.Write([UInt32]$bytes.Length)
    $writer.Write([UInt32]22)
    $writer.Write($bytes)
    $writer.Flush()
    [System.IO.File]::WriteAllBytes($Path, $ico.ToArray())
    $writer.Dispose()
}

function New-LauncherShortcut([string]$Path, [string]$Script, [string]$Arguments, [string]$Icon, [string]$Description) {
    $shell = New-Object -ComObject WScript.Shell
    $link = $shell.CreateShortcut($Path)
    $link.TargetPath = $conhost
    $link.Arguments = "--headless `"$powershell`" -NoProfile -ExecutionPolicy Bypass -File `"$Script`" $Arguments"
    $link.WorkingDirectory = $PSScriptRoot
    $link.IconLocation = "$Icon,0"
    $link.WindowStyle = 7
    $link.Description = $Description
    $link.Save()
    Write-Host "Created shortcut: $Path"
}

$iconDir = Join-Path $env:LOCALAPPDATA 'OctoPrintLauncher'
New-Item -ItemType Directory -Force $iconDir | Out-Null
$startIcon = Join-Path $iconDir 'start.ico'
$stopIcon = Join-Path $iconDir 'stop.ico'
New-LauncherIcon $startIcon
New-LauncherIcon $stopIcon -Stop

Remove-Item $links -ErrorAction SilentlyContinue
$running = Test-LauncherRunning $TaskPrefix
$linkPath = if ($running) { $links[1] } else { $links[0] }
$linkIcon = if ($running) { $stopIcon } else { $startIcon }
$linkLabel = if ($running) { "Stop $TaskPrefix" } else { "Start $TaskPrefix" }
New-LauncherShortcut $linkPath $toggleScript "-TaskPrefix `"$TaskPrefix`" -Port $Port" $linkIcon $linkLabel

Write-Host "Done. The desktop shortcut starts $TaskPrefix, and changes to Stop $TaskPrefix while it is running."
