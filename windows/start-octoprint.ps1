param(
    [string]$TaskPrefix = 'OctoPrint',
    [int]$Port = 5000,
    [switch]$NoBrowser
)

$tasks = @($TaskPrefix, "$TaskPrefix Webcam", "$TaskPrefix Tunnel")

foreach ($name in $tasks) {
    $task = Get-ScheduledTask -TaskName $name -ErrorAction SilentlyContinue
    if ($task -and $task.State -ne 'Running') {
        Start-ScheduledTask -TaskName $name
    }
}

$deadline = (Get-Date).AddSeconds(90)
$up = $false
while (-not $up -and (Get-Date) -lt $deadline) {
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $client.Connect('127.0.0.1', $Port)
        $up = $true
    } catch {
        Start-Sleep -Seconds 1
    } finally {
        $client.Dispose()
    }
}

if (-not $up) {
    exit 1
}

if (-not $NoBrowser) {
    Start-Process "http://127.0.0.1:$Port"
}
