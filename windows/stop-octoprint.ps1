param(
    [string]$TaskPrefix = 'OctoPrint'
)

. (Join-Path $PSScriptRoot 'launcher-common.ps1')

$tasks = @("$TaskPrefix Tunnel", "$TaskPrefix Webcam", $TaskPrefix) |
    ForEach-Object { Get-ScheduledTask -TaskName $_ -ErrorAction SilentlyContinue } |
    Where-Object { $_ }

$all = Get-CimInstance Win32_Process
$signatures = @($tasks | ForEach-Object { $_.Actions } | Where-Object { $_.Arguments } | ForEach-Object { $_.Arguments.Trim() })

$targets = @($all | Where-Object {
    $line = $_.CommandLine
    $_.ProcessId -ne $PID -and $line -and @($signatures | Where-Object { $line.IndexOf($_, [StringComparison]::OrdinalIgnoreCase) -ge 0 }).Count -gt 0
} | ForEach-Object { $_.ProcessId })

$added = $true
while ($added) {
    $children = @($all | Where-Object { $targets -contains $_.ParentProcessId -and $targets -notcontains $_.ProcessId } | ForEach-Object { $_.ProcessId })
    $added = $children.Count -gt 0
    $targets += $children
}

foreach ($task in $tasks) {
    if ($task.State -eq 'Running') {
        Stop-ScheduledTask -TaskName $task.TaskName
    }
}

foreach ($id in $targets) {
    Stop-Process -Id $id -Force -ErrorAction SilentlyContinue
}

Update-LauncherShortcut $TaskPrefix $false
