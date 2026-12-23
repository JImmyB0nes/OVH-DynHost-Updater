<p align="center">
  <picture>
    <source media="(max-width: 600px) and (prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/JImmyB0nes/OVH-DynHost-Updater/main/docs/brand/banner-narrow-dark.svg">
    <source media="(max-width: 600px)" srcset="https://raw.githubusercontent.com/JImmyB0nes/OVH-DynHost-Updater/main/docs/brand/banner-narrow-light.svg">
    <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/JImmyB0nes/OVH-DynHost-Updater/main/docs/brand/banner-dark.svg">
    <img src="https://raw.githubusercontent.com/JImmyB0nes/OVH-DynHost-Updater/main/docs/brand/banner-light.svg" alt="OVH DynHost Updater. Keeps an OVH DynHost record in sync with the public IPv4 of a Windows server." width="100%">
  </picture>
</p>

<p align="center">
  <a href="https://github.com/JImmyB0nes/OVH-DynHost-Updater/releases/latest"><img src="https://img.shields.io/github/v/release/JImmyB0nes/OVH-DynHost-Updater?style=flat-square&labelColor=2b2e36&color=ff6a33&label=release" alt="Latest release"></a>
  <a href="https://github.com/JImmyB0nes/OVH-DynHost-Updater/releases"><img src="https://img.shields.io/github/downloads/JImmyB0nes/OVH-DynHost-Updater/total?style=flat-square&labelColor=2b2e36&color=ff6a33&label=downloads" alt="Release downloads"></a>
  <img src="https://img.shields.io/badge/Windows-Server%20%7C%20PC-ff6a33?style=flat-square&labelColor=2b2e36" alt="Windows: Server | PC">
  <img src="https://img.shields.io/badge/PowerShell-script-ff6a33?style=flat-square&labelColor=2b2e36" alt="PowerShell: script">
</p>

<p align="center">
  <a href="#installation">Installation</a> ·
  <a href="#how-it-works">How it works</a> ·
  <a href="#files">Files</a> ·
  <a href="#checking-the-updater">Check</a> ·
  <a href="#security">Security</a> ·
  <a href="#uninstall">Uninstall</a>
</p>

The server checks its public IPv4 address **every 10 minutes** and updates your OVH DynHost host name when the address has changed. You enter the credentials once during setup; they are stored encrypted with AES-256.

## Requirements

- Windows Server or Windows PC with administrator rights
- Internet connection
- OVH DynHost with host name, username and password

## Installation

1. Download `OVH-DynDNS-installer.exe` from the [latest release](https://github.com/JImmyB0nes/OVH-DynHost-Updater/releases/latest) and copy it to the server.
2. Right-click the file and choose **Run as administrator**. The installer needs these rights to create files under `C:\scripts`, set permissions and create a scheduled task.
3. Enter the data the installer asks for. The password is not shown while you type.

   | Prompt | Example |
   | --- | --- |
   | DynHost Hostname | `home.example.de` |
   | DynHost Username | `my-dynhost-user` |
   | DynHost Password | entered hidden |

The installer then generates a random 256-bit AES key, encrypts the password, sets the file permissions, creates the scheduled task and runs a first test.

## How it works

```mermaid
flowchart LR
    A["Every 10 minutes"] --> B["Check public IPv4"]
    B --> C{"Changed?"}
    C -- No --> D["Do nothing"]
    C -- Yes --> E["Update OVH DynHost"]
    E --> F["Store new IP"]
```

The scheduled task is called `OVH-DynDNS`:

| Setting | Value |
| --- | --- |
| Interval | Every 10 minutes |
| User | SYSTEM, with elevated rights |
| Logon required | No, it also runs after a server reboot |

## Files

Everything is stored in `C:\scripts`:

| File | Purpose |
| --- | --- |
| `ovh-dyndns.ps1` | The updater |
| `OVH-DynDNS.config` | OVH DynHost configuration and encrypted password |
| `OVH-DynDNS.key` | AES key |
| `OVH-DynDNS_LastIP.txt` | Last known public IP |
| `OVH-DynDNS.log` | Log |

> [!IMPORTANT]
> Do not change or delete `OVH-DynDNS.config` and `OVH-DynDNS.key`, and protect both files: together they give access to the credentials.

## Checking the updater

Show the scheduled task. It should be `Ready`, `Enabled` and run as `SYSTEM`.

```powershell
schtasks /Query /TN "OVH-DynDNS" /V /FO LIST
```

Run it now and read the log:

```powershell
schtasks /Run /TN "OVH-DynDNS"
Get-Content C:\scripts\OVH-DynDNS.log -Tail 10
```

After an address change:

```
2026-08-31 11:00:01 - IP changed:  -> 203.0.113.10
2026-08-31 11:00:02 - OVH DynHost response: good
2026-08-31 11:00:02 - DynHost updated successfully.
```

If the address is the same:

```
2026-08-31 11:10:01 - No change. IP: 203.0.113.10
```

## Security

The password is never stored as plain text. Configuration and key are separate files, and only **SYSTEM** and **Administrators** can read them. Other users have no access.

## Uninstall

> [!WARNING]
> The second command deletes the whole folder `C:\scripts`, including the log, the credentials and anything else you keep there.

```powershell
schtasks /Delete /TN "OVH-DynDNS" /F
Remove-Item "C:\scripts" -Recurse -Force
```

---

<p align="center">
  <sub><a href="https://jimmybones.de">jimmybones.de</a> · <a href="https://github.com/JImmyB0nes">More projects by JImmyB0nes</a></sub>
</p>
