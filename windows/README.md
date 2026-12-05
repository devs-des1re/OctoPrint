# OctoPrint Windows launcher

Run OctoPrint on Windows in the background, with an optional webcam stream and an optional Cloudflare Tunnel for remote access. Everything starts and stops from one desktop shortcut, with no terminal windows.

## Requirements

- Windows 10 (version 1809 or newer) or Windows 11
- Python 3.9 or newer
- [cloudflared](https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/downloads/) if you want remote access

## 1. Install OctoPrint from this fork

```powershell
git clone -b windows-launcher https://github.com/devs-des1re/OctoPrint.git
python -m venv "$env:USERPROFILE\OctoPrint\venv"
& "$env:USERPROFILE\OctoPrint\venv\Scripts\python.exe" -m pip install -e .\OctoPrint
```

## 2. Set up your tunnel (optional)

Log in to Cloudflare, create a tunnel and point a hostname on your domain at it:

```powershell
cloudflared tunnel login
cloudflared tunnel create octoprint
cloudflared tunnel route dns octoprint octoprint.example.com
```

`create` prints the tunnel ID and writes a credentials file to `%USERPROFILE%\.cloudflared`. Create a config file such as `%USERPROFILE%\OctoPrint\cloudflared.yml`:

```yaml
tunnel: YOUR-TUNNEL-ID
credentials-file: C:\Users\YOU\.cloudflared\YOUR-TUNNEL-ID.json
ingress:
  - hostname: octoprint.example.com
    service: http://127.0.0.1:5000
  - service: http_status:404
```

Anyone who finds the address can reach your OctoPrint login page, so keep a strong password and consider putting the hostname behind Cloudflare Access.

## 3. Run the setup

Basic, local only:

```powershell
.\OctoPrint\windows\setup.ps1
```

With a tunnel, a webcam script and start at logon:

```powershell
.\OctoPrint\windows\setup.ps1 `
  -TunnelName octoprint `
  -TunnelConfig "$env:USERPROFILE\OctoPrint\cloudflared.yml" `
  -WebcamScript "$env:USERPROFILE\OctoPrint\webcam.py" `
  -StartAtLogon
```

This registers scheduled tasks for OctoPrint, the webcam and the tunnel, and creates a desktop shortcut. If PowerShell blocks the script, run it with `powershell -ExecutionPolicy Bypass -File .\OctoPrint\windows\setup.ps1` instead.

| Option | Default | Purpose |
| --- | --- | --- |
| `-Python` | `%USERPROFILE%\OctoPrint\venv\Scripts\pythonw.exe` | Python that runs OctoPrint |
| `-BaseDir` | `%USERPROFILE%\OctoPrint\data` | OctoPrint settings, users and uploads |
| `-ListenHost` | `127.0.0.1` | Address OctoPrint listens on |
| `-Port` | `5000` | Port OctoPrint listens on |
| `-TunnelName` | none | Cloudflare tunnel to run |
| `-TunnelConfig` | none | Path to the cloudflared config file |
| `-Cloudflared` | found automatically | Path to `cloudflared.exe` |
| `-WebcamScript` | none | Python script that serves the webcam stream |
| `-WebcamPython` | same as `-Python` | Python that runs the webcam script |
| `-TaskPrefix` | `OctoPrint` | Name used for the tasks and the shortcut |
| `-StartAtLogon` | off | Start everything when you log in |
| `-NoShortcuts` | off | Skip the desktop shortcut |
| `-Remove` | off | Stop everything and remove the tasks and the shortcut |

Run the setup again at any time to change the options.

## 4. Use it

The desktop shortcut switches between two states:

- **Start OctoPrint**: starts OctoPrint, the webcam and the tunnel, then opens OctoPrint in your browser. The shortcut then turns into Stop OctoPrint.
- **Stop OctoPrint**: stops all of them. The shortcut then turns back into Start OctoPrint.

It always acts on what is actually running, so a click does the right thing even if OctoPrint was started some other way.

From a terminal:

```powershell
.\OctoPrint\windows\toggle-octoprint.ps1
.\OctoPrint\windows\start-octoprint.ps1
.\OctoPrint\windows\start-octoprint.ps1 -NoBrowser
.\OctoPrint\windows\stop-octoprint.ps1
```

## Remove

```powershell
.\OctoPrint\windows\setup.ps1 -Remove
```

Your OctoPrint settings, users and uploads are not touched.
