$tasks = 'OctoPrint Tunnel', 'OctoPrint Webcam', 'OctoPrint'

foreach ($name in $tasks) {
    $task = Get-ScheduledTask -TaskName $name -ErrorAction SilentlyContinue
    if ($task -and $task.State -eq 'Running') {
        Stop-ScheduledTask -TaskName $name
    }
}

$all = Get-CimInstance Win32_Process
$targets = @($all | Where-Object {
    $_.ProcessId -ne $PID -and (
        $_.CommandLine -like '*-m octoprint serve*' -or
        $_.CommandLine -like '*webcam.py*' -or
        $_.CommandLine -like '*tunnel*run octoprint*'
    )
} | ForEach-Object { $_.ProcessId })

$added = $true
while ($added) {
    $children = @($all | Where-Object { $targets -contains $_.ParentProcessId -and $targets -notcontains $_.ProcessId } | ForEach-Object { $_.ProcessId })
    $added = $children.Count -gt 0
    $targets += $children
}

foreach ($id in $targets) {
    Stop-Process -Id $id -Force -ErrorAction SilentlyContinue
}
