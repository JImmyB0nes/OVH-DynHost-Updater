🔄 **Automatic OVH DynHost Update**
The Windows Server checks its public IPv4 address **every 10 minutes** and automatically updates the configured OVH DynHost hostname whenever the IP address changes.
🔐 **The DynHost credentials are stored encrypted.**
The password is not displayed during setup and is then stored encrypted on the server.



## 🔐 Security

The OVH DynHost Installer does **not** store the credentials in plain text.
During setup:

*   🔑 the DynHost password is encrypted
    
*   🗝️ a dedicated AES-256 key is generated
    
*   📁 credentials and key are stored separately
    
*   🛡️ access rights are restricted to **SYSTEM** and **Administrators**
    
*   ⚙️ the actual updater runs as **SYSTEM**
    

The password is therefore not simply stored as plain text in a configuration file.

* * *

# 🚀 Installation

## 1️⃣ Start the installer

Start the file:
OVH-DynDNS-installer.rar
**as Administrator.**
The installer requires administrator rights because it:

*   creates files under `C:\scripts`
    
*   sets file permissions
    
*   creates a Windows scheduled task
    

* * *

## 2️⃣ Enter the OVH DynHost data

The installer asks for the following in sequence:
**DynHost Hostname**
Example:
`home.example.de`
**DynHost Username**
Example:
`my-dynhost-user`
**DynHost Password**
The password is entered hidden.

* * *

# 🔐 3️⃣ Credentials are encrypted

After the input, the installer automatically generates a random **256-bit AES key**.
The password is then stored encrypted.
The following files are created under:
`C:\scripts`
| File | Purpose |
| --- | --- |
| `OVH-DynDNS.config` | OVH DynHost configuration and encrypted password |
| `OVH-DynDNS.key` | AES key |
| `OVH-DynDNS.log` | Update log |
| `OVH-DynDNS_LastIP.txt` | Last known public IP address |
| `ovh-dyndns.ps1` | Actual DynHost updater |

🔒 **Important:** The `.config` and `.key` files should not be modified or deleted manually.

* * *

# 🛡️ 4️⃣ File permissions

The installer automatically sets the permissions of the sensitive files.
Access is granted to:

*   🖥️ **SYSTEM**
    
*   👨‍💻 **Administrators**
    

Other normal users get no access to the credentials.

* * *

# ⚙️ 5️⃣ Windows scheduled task

The installer automatically creates a scheduled task:
`OVH-DynDNS`
The task runs:

*   ⏱️ every **10 minutes**
    
*   👤 as **SYSTEM**
    
*   🔝 with elevated rights
    
*   🔄 automatically in the background
    
*   🚫 without requiring a user to be logged in
    

This ensures the DynHost update keeps running automatically even after a server reboot.

* * *

# 🌍 6️⃣ How it works

The updater works according to the following principle:

```
Internet
   │
   ▼
Determine public IPv4 address
   │
   ▼
Compare with last stored IP
   │
   ├── identical
   │      └── no update
   │
   └── changed
          │
          ▼
     OVH DynHost update
          │
          ▼
     new IP stored
```

This way OVH is not updated unnecessarily on every run.

* * *

# 🧪 7️⃣ Function test

After the installation, the installer automatically performs an initial function test.
The result is logged in:
`C:\scripts\OVH-DynDNS.log`
Example:

```
2026-08-31 11:00:01 - IP changed:  -> 77.20.65.10
2026-08-31 11:00:02 - OVH DynHost response: good
2026-08-31 11:00:02 - DynHost updated successfully.
```

If the IP has not changed:

```
2026-08-31 11:10:01 - No change. IP: 77.20.65.10
```

* * *

# 🔎 8️⃣ Check the status

## Check the Windows task

Open PowerShell as Administrator:

```powershell
schtasks /Query /TN "OVH-DynDNS" /V /FO LIST
```

The most important values are:
**Status:**
`Ready`
**Run as user:**
`SYSTEM`
**Scheduled task state:**
`Enabled`

* * *

# ▶️ 9️⃣ Start the update manually

If the update should be run once immediately:

```powershell
schtasks /Run /TN "OVH-DynDNS"
```

Then check the log:

```powershell
Get-Content C:\scripts\OVH-DynDNS.log -Tail 10
```

* * *

# 🧪 🔄 10️⃣ Function test after an IP change

For verification, the task can be started manually:

```powershell
schtasks /Run /TN "OVH-DynDNS"
```

Then:

```powershell
Get-Content C:\scripts\OVH-DynDNS.log -Tail 10
```

On success, an entry should appear documenting the change of the public IP and the successful OVH response.

* * *

# 📁 Files

After a successful installation, the complete configuration is located under:

```
C:\scripts
```

Overview:

```
C:\scripts\
│
├── ovh-dyndns.ps1
├── OVH-DynDNS.config
├── OVH-DynDNS.key
├── OVH-DynDNS_LastIP.txt
└── OVH-DynDNS.log
```

### 🔑 Protect these files in particular

```
OVH-DynDNS.config
OVH-DynDNS.key
```

These two files contain or enable access to the encrypted credentials.

* * *

# 🗑️ Uninstallation

If the OVH DynHost Updater should be removed:

### 1. Delete the task

```powershell
schtasks /Delete /TN "OVH-DynDNS" /F
```

### 2. Remove the installation folder

```powershell
Remove-Item "C:\scripts" -Recurse -Force
```

⚠️ **Warning:** This also deletes the log, configuration, and key.