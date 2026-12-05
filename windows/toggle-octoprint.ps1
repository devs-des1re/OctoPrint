param(
    [string]$TaskPrefix = 'OctoPrint',
    [int]$Port = 5000,
    [switch]$NoBrowser
)

. (Join-Path $PSScriptRoot 'launcher-common.ps1')

if (Test-LauncherRunning $TaskPrefix) {
    & (Join-Path $PSScriptRoot 'stop-octoprint.ps1') -TaskPrefix $TaskPrefix
} else {
    & (Join-Path $PSScriptRoot 'start-octoprint.ps1') -TaskPrefix $TaskPrefix -Port $Port -NoBrowser:$NoBrowser
}
