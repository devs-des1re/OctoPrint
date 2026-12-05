function Get-LauncherTaskNames([string]$TaskPrefix) {
    @($TaskPrefix, "$TaskPrefix Webcam", "$TaskPrefix Tunnel")
}

function Test-LauncherRunning([string]$TaskPrefix) {
    $running = Get-LauncherTaskNames $TaskPrefix |
        ForEach-Object { Get-ScheduledTask -TaskName $_ -ErrorAction SilentlyContinue } |
        Where-Object { $_.State -eq 'Running' }
    [bool]$running
}

function Get-LauncherIcon([bool]$Running) {
    $name = if ($Running) { 'stop.ico' } else { 'start.ico' }
    Join-Path (Join-Path $env:LOCALAPPDATA 'OctoPrintLauncher') $name
}

function Update-LauncherShortcut([string]$TaskPrefix, [bool]$Running) {
    $desktop = [Environment]::GetFolderPath('Desktop')
    $startPath = Join-Path $desktop "Start $TaskPrefix.lnk"
    $stopPath = Join-Path $desktop "Stop $TaskPrefix.lnk"
    $current = @($startPath, $stopPath) | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $current) {
        return
    }
    $target = if ($Running) { $stopPath } else { $startPath }
    $shell = New-Object -ComObject WScript.Shell
    $link = $shell.CreateShortcut($current)
    $icon = Get-LauncherIcon $Running
    if (Test-Path $icon) {
        $link.IconLocation = "$icon,0"
    }
    $link.Description = if ($Running) { "Stop $TaskPrefix" } else { "Start $TaskPrefix" }
    $link.Save()
    if ($current -ne $target) {
        Remove-Item $target -ErrorAction SilentlyContinue
        Move-Item $current $target
    }
}
