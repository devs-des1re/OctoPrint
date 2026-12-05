$tasks = 'OctoPrint', 'OctoPrint Webcam', 'OctoPrint Tunnel'

foreach ($name in $tasks) {
    if ((Get-ScheduledTask -TaskName $name).State -ne 'Running') {
        Start-ScheduledTask -TaskName $name
    }
}

$deadline = (Get-Date).AddSeconds(90)
$up = $false
while (-not $up -and (Get-Date) -lt $deadline) {
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $client.Connect('127.0.0.1', 5000)
        $up = $true
    } catch {
        Start-Sleep -Seconds 1
    } finally {
        $client.Dispose()
    }
}

Start-Process 'http://127.0.0.1:5000'
