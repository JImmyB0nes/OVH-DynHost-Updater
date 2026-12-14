```powershell
# ============================================================
# OVH-DynHost-Installer.ps1
# OVHcloud DynHost Updater
# Script by R.C
# Windows PowerShell 5.1 / PowerShell 7
# ============================================================

$ErrorActionPreference = "Stop"

# ------------------------------------------------------------
# Einstellungen
# ------------------------------------------------------------

$InstallPath   = "C:\scripts"
$UpdaterScript = "$InstallPath\ovh-dynhost.ps1"
$ConfigFile    = "$InstallPath\OVH-DynHost.config"
$KeyFile       = "$InstallPath\OVH-DynHost.key"
$LogFile       = "$InstallPath\OVH-DynHost.log"
$LastIPFile    = "$InstallPath\OVH-DynHost_LastIP.txt"
$TaskName      = "OVH-DynHost"

# ============================================================
# Administrator prüfen
# ============================================================

$Identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$Principal = New-Object Security.Principal.WindowsPrincipal($Identity)

if (-not $Principal.IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)) {

    Write-Host ""
    Write-Host "==================================================" -ForegroundColor Red
    Write-Host " Dieses Programm muss als Administrator" -ForegroundColor Red
    Write-Host " gestartet werden." -ForegroundColor Red
    Write-Host "==================================================" -ForegroundColor Red
    Write-Host ""

    Read-Host "Enter zum Beenden"
    exit 1
}

# ============================================================
# Start
# ============================================================

Clear-Host

Write-Host ""
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host "             OVH DynHost Installer" -ForegroundColor Cyan
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "                 SCRIPT BY R.C" -ForegroundColor Yellow
Write-Host ""
Write-Host "==================================================" -ForegroundColor DarkCyan
Write-Host ""

Write-Host "Automatische OVH DynHost-Aktualisierung"
Write-Host ""
Write-Host "Intervall:      alle 10 Minuten"
Write-Host "Ausfuehrung:    SYSTEM"
Write-Host "Installation:   $InstallPath"
Write-Host ""

# ============================================================
# Installationsordner
# ============================================================

if (-not (Test-Path $InstallPath)) {

    New-Item `
        -Path $InstallPath `
        -ItemType Directory `
        -Force | Out-Null

    Write-Host "[OK] Installationsordner erstellt." -ForegroundColor Green
}
else {

    Write-Host "[OK] Installationsordner vorhanden." -ForegroundColor Green
}

# ============================================================
# OVH DynHost Daten
# ============================================================

Write-Host ""
Write-Host "OVH DynHost-Konfiguration" -ForegroundColor Yellow
Write-Host "--------------------------------------------------"

do {

    $Hostname = Read-Host "OVH DynHost Hostname"

    if ([string]::IsNullOrWhiteSpace($Hostname)) {
        Write-Host "Hostname darf nicht leer sein." -ForegroundColor Red
    }

}
until (-not [string]::IsNullOrWhiteSpace($Hostname))


do {

    $Username = Read-Host "OVH DynHost Benutzername"

    if ([string]::IsNullOrWhiteSpace($Username)) {
        Write-Host "Benutzername darf nicht leer sein." -ForegroundColor Red
    }

}
until (-not [string]::IsNullOrWhiteSpace($Username))


$PasswordSecure = Read-Host "OVH DynHost Passwort" -AsSecureString

# ============================================================
# AES Schlüssel erzeugen
# ============================================================

Write-Host ""
Write-Host "Verschluessele Zugangsdaten..." -ForegroundColor Gray

$AESKey = New-Object byte[] 32

$Random = [System.Security.Cryptography.RandomNumberGenerator]::Create()

try {
    $Random.GetBytes($AESKey)
}
finally {
    $Random.Dispose()
}

# ============================================================
# Schlüssel speichern
# ============================================================

[Convert]::ToBase64String($AESKey) |
    Set-Content `
        -Path $KeyFile `
        -Encoding ASCII

# ============================================================
# Passwort verschlüsseln
# ============================================================

$BSTR = [Runtime.InteropServices.Marshal]::SecureStringToBSTR(
    $PasswordSecure
)

try {

    $PlainPassword =
        [Runtime.InteropServices.Marshal]::PtrToStringBSTR($BSTR)

    $PlainBytes =
        [System.Text.Encoding]::UTF8.GetBytes($PlainPassword)

    $AES = New-Object System.Security.Cryptography.AesManaged

    try {

        $AES.Key = $AESKey
        $AES.GenerateIV()

        $Encryptor = $AES.CreateEncryptor()

        $EncryptedBytes =
            $Encryptor.TransformFinalBlock(
                $PlainBytes,
                0,
                $PlainBytes.Length
            )

        # IV + verschlüsseltes Passwort
        $OutputBytes = New-Object byte[] (
            $AES.IV.Length + $EncryptedBytes.Length
        )

        [Array]::Copy(
            $AES.IV,
            0,
            $OutputBytes,
            0,
            $AES.IV.Length
        )

        [Array]::Copy(
            $EncryptedBytes,
            0,
            $OutputBytes,
            $AES.IV.Length,
            $EncryptedBytes.Length
        )

        $EncryptedPassword =
            [Convert]::ToBase64String($OutputBytes)

    }
    finally {

        $AES.Dispose()

        [Array]::Clear(
            $PlainBytes,
            0,
            $PlainBytes.Length
        )
    }

}
finally {

    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($BSTR)
}

# ============================================================
# Konfiguration speichern
# ============================================================

$ConfigContent = @(
    "Hostname=$Hostname"
    "Username=$Username"
    "Password=$EncryptedPassword"
)

Set-Content `
    -Path $ConfigFile `
    -Value $ConfigContent `
    -Encoding UTF8

Write-Host "[OK] Zugangsdaten verschluesselt gespeichert." -ForegroundColor Green

# ============================================================
# Dateiberechtigungen setzen
# ============================================================

Write-Host "Setze Dateiberechtigungen..." -ForegroundColor Gray

# SYSTEM                    = S-1-5-18
# BUILTIN Administrators    = S-1-5-32-544

$SystemSID =
    New-Object System.Security.Principal.SecurityIdentifier(
        "S-1-5-18"
    )

$AdminSID =
    New-Object System.Security.Principal.SecurityIdentifier(
        "S-1-5-32-544"
    )

foreach ($File in @($ConfigFile, $KeyFile)) {

    $Acl = Get-Acl $File

    $Acl.SetAccessRuleProtection($true, $false)

    $SystemRule =
        New-Object System.Security.AccessControl.FileSystemAccessRule(
            $SystemSID,
            "FullControl",
            "Allow"
        )

    $AdminRule =
        New-Object System.Security.AccessControl.FileSystemAccessRule(
            $AdminSID,
            "FullControl",
            "Allow"
        )

    $Acl.AddAccessRule($SystemRule)
    $Acl.AddAccessRule($AdminRule)

    Set-Acl `
        -Path $File `
        -AclObject $Acl
}

Write-Host "[OK] Zugriffsrechte gesetzt." -ForegroundColor Green

# ============================================================
# OVH DynHost Updater erstellen
# ============================================================

Write-Host "Installiere OVH DynHost-Updater..." -ForegroundColor Gray

$UpdaterLines = @(
    '# ============================================================',
    '# OVH DynHost Updater',
    '# Script by R.C',
    '# ============================================================',
    '',
    '$ErrorActionPreference = "Stop"',
    '',
    '$InstallPath = "C:\scripts"',
    '$ConfigFile = "$InstallPath\OVH-DynHost.config"',
    '$KeyFile = "$InstallPath\OVH-DynHost.key"',
    '$LogFile = "$InstallPath\OVH-DynHost.log"',
    '$LastIPFile = "$InstallPath\OVH-DynHost_LastIP.txt"',
    '',
    '# ------------------------------------------------------------',
    '# Logging',
    '# ------------------------------------------------------------',
    '',
    'function Write-Log {',
    '    param([string]$Message)',
    '',
    '    $Time = Get-Date -Format "yyyy-MM-dd HH:mm:ss"',
    '    "$Time - $Message" | Out-File -FilePath $LogFile -Append -Encoding UTF8',
    '}',
    '',
    '# ------------------------------------------------------------',
    '# Passwort entschlüsseln',
    '# ------------------------------------------------------------',
    '',
    'function Unprotect-Password {',
    '',
    '    param(',
    '        [string]$EncryptedPassword,',
    '        [byte[]]$Key',
    '    )',
    '',
    '    $InputBytes = [Convert]::FromBase64String($EncryptedPassword)',
    '',
    '    if ($InputBytes.Length -le 16) {',
    '        throw "Verschluesselte Passwortdaten sind ungueltig."',
    '    }',
    '',
    '    $AES = New-Object System.Security.Cryptography.AesManaged',
    '',
    '    try {',
    '',
    '        $AES.Key = $Key',
    '',
    '        $IV = New-Object byte[] 16',
    '',
    '        [Array]::Copy(',
    '            $InputBytes,',
    '            0,',
    '            $IV,',
    '            0,',
    '            16',
    '        )',
    '',
    '        $AES.IV = $IV',
    '',
    '        $EncryptedBytes = New-Object byte[] ($InputBytes.Length - 16)',
    '',
    '        [Array]::Copy(',
    '            $InputBytes,',
    '            16,',
    '            $EncryptedBytes,',
    '            0,',
    '            $EncryptedBytes.Length',
    '        )',
    '',
    '        $Decryptor = $AES.CreateDecryptor()',
    '',
    '        $PlainBytes = $Decryptor.TransformFinalBlock(',
    '            $EncryptedBytes,',
    '            0,',
    '            $EncryptedBytes.Length',
    '        )',
    '',
    '        return [System.Text.Encoding]::UTF8.GetString($PlainBytes)',
    '',
    '    }',
    '    finally {',
    '        $AES.Dispose()',
    '    }',
    '}',
    '',
    '# ------------------------------------------------------------',
    '# OVH DynHost Update',
    '# ------------------------------------------------------------',
    '',
    'try {',
    '',
    '    $Config = @{}',
    '',
    '    Get-Content $ConfigFile | ForEach-Object {',
    '',
    '        if ($_ -match "^([^#][^=]*)=(.*)$") {',
    '            $Config[$matches[1].Trim()] = $matches[2].Trim()',
    '        }',
    '    }',
    '',
    '    $Hostname = $Config["Hostname"]',
    '    $Username = $Config["Username"]',
    '    $EncryptedPassword = $Config["Password"]',
    '',
    '    if ([string]::IsNullOrWhiteSpace($Hostname)) {',
    '        throw "Hostname fehlt in der Konfiguration."',
    '    }',
    '',
    '    if ([string]::IsNullOrWhiteSpace($Username)) {',
    '        throw "DynHost Benutzername fehlt in der Konfiguration."',
    '    }',
    '',
    '    if ([string]::IsNullOrWhiteSpace($EncryptedPassword)) {',
    '        throw "DynHost Passwort fehlt in der Konfiguration."',
    '    }',
    '',
    '    $KeyBase64 = (Get-Content $KeyFile -Raw).Trim()',
    '    $AESKey = [Convert]::FromBase64String($KeyBase64)',
    '',
    '    if ($AESKey.Length -ne 32) {',
    '        throw "Der AES-Schluessel ist ungueltig."',
    '    }',
    '',
    '    $Password = Unprotect-Password $EncryptedPassword $AESKey',
    '',
    '    # --------------------------------------------------------',
    '    # Oeffentliche IPv4-Adresse ermitteln',
    '    # --------------------------------------------------------',
    '',
    '    $CurrentIP = (Invoke-RestMethod -Uri "https://api.ipify.org").ToString().Trim()',
    '',
    '    if ([string]::IsNullOrWhiteSpace($CurrentIP)) {',
    '        throw "Oeffentliche IP konnte nicht ermittelt werden."',
    '    }',
    '',
    '    if ($CurrentIP -notmatch "^(?:\d{1,3}\.){3}\d{1,3}$") {',
    '        throw "Die ermittelte IP-Adresse ist keine gueltige IPv4-Adresse: $CurrentIP"',
    '    }',
    '',
    '    # --------------------------------------------------------',
    '    # Letzte bekannte IP lesen',
    '    # --------------------------------------------------------',
    '',
    '    $LastIP = ""',
    '',
    '    if (Test-Path $LastIPFile) {',
    '        $LastIP = (Get-Content $LastIPFile -Raw).Trim()',
    '    }',
    '',
    '    # --------------------------------------------------------',
    '    # Keine Änderung',
    '    # --------------------------------------------------------',
    '',
    '    if ($CurrentIP -eq $LastIP) {',
    '        Write-Log "Keine Aenderung. IP: $CurrentIP"',
    '        exit 0',
    '    }',
    '',
    '    Write-Log "IP geaendert: $LastIP -> $CurrentIP"',
    '',
    '    # --------------------------------------------------------',
    '    # OVH DynHost API',
    '    # --------------------------------------------------------',
    '',
    '    $AuthString = $Username + ":" + $Password',
    '    $AuthBytes = [System.Text.Encoding]::UTF8.GetBytes($AuthString)',
    '    $AuthBase64 = [Convert]::ToBase64String($AuthBytes)',
    '',
    '    $Headers = @{',
    '        "Authorization" = "Basic $AuthBase64"',
    '        "User-Agent" = "WindowsServer-OVH-DynHost-Updater/1.0"',
    '    }',
    '',
    '    $EncodedHostname = [System.Uri]::EscapeDataString($Hostname)',
    '    $EncodedIP = [System.Uri]::EscapeDataString($CurrentIP)',
    '',
    '    $URL = "https://dns.eu.ovhapis.com/nic/update?system=dyndns&hostname=$EncodedHostname&myip=$EncodedIP"',
    '',
    '    $Result = Invoke-RestMethod `',
    '        -Uri $URL `',
    '        -Headers $Headers `',
    '        -Method Get',
    '',
    '    $ResultText = $Result.ToString().Trim()',
    '',
    '    Write-Log "OVH DynHost Antwort: $ResultText"',
    '',
    '    # --------------------------------------------------------',
    '    # Erfolgreiche Antworten',
    '    # --------------------------------------------------------',
    '',
    '    if ($ResultText -match "^good\s") {',
    '',
    '        $CurrentIP | Out-File `',
    '            -FilePath $LastIPFile `',
    '            -Encoding ASCII',
    '',
    '        Write-Log "OVH DynHost erfolgreich aktualisiert."',
    '        exit 0',
    '    }',
    '',
    '    if ($ResultText -match "^nochg\s") {',
    '',
    '        $CurrentIP | Out-File `',
    '            -FilePath $LastIPFile `',
    '            -Encoding ASCII',
    '',
    '        Write-Log "OVH DynHost: IP ist bereits aktuell."',
    '        exit 0',
    '    }',
    '',
    '    Write-Log "FEHLER: OVH DynHost Update fehlgeschlagen: $ResultText"',
    '    exit 1',
    '',
    '}',
    'catch {',
    '',
    '    Write-Log "FEHLER: $($_.Exception.Message)"',
    '    exit 1',
    '}'
)

Set-Content `
    -Path $UpdaterScript `
    -Value $UpdaterLines `
    -Encoding UTF8

Write-Host "[OK] OVH DynHost-Updater installiert." -ForegroundColor Green

# ============================================================
# Vorhandene Aufgabe entfernen
# ============================================================

$ExistingTask =
    Get-ScheduledTask `
        -TaskName $TaskName `
        -ErrorAction SilentlyContinue

if ($ExistingTask) {

    Unregister-ScheduledTask `
        -TaskName $TaskName `
        -Confirm:$false

    Write-Host "[OK] Vorhandene Aufgabe entfernt." -ForegroundColor Green
}

# ============================================================
# Scheduled Task erstellen
# ============================================================

Write-Host "Erstelle Windows-Aufgabe..." -ForegroundColor Gray

$PowerShellPath =
    "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"

$Action =
    New-ScheduledTaskAction `
        -Execute $PowerShellPath `
        -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$UpdaterScript`""

$Trigger =
    New-ScheduledTaskTrigger `
        -Once `
        -At (Get-Date).AddMinutes(1) `
        -RepetitionInterval (New-TimeSpan -Minutes 10) `
        -RepetitionDuration (New-TimeSpan -Days 3650)

$TaskPrincipal =
    New-ScheduledTaskPrincipal `
        -UserId "SYSTEM" `
        -LogonType ServiceAccount `
        -RunLevel Highest

$Settings =
    New-ScheduledTaskSettingsSet `
        -MultipleInstances IgnoreNew `
        -StartWhenAvailable `
        -ExecutionTimeLimit (New-TimeSpan -Minutes 5)

Register-ScheduledTask `
    -TaskName $TaskName `
    -Action $Action `
    -Trigger $Trigger `
    -Principal $TaskPrincipal `
    -Settings $Settings `
    -Description "Automatisches OVH DynHost-Update alle 10 Minuten" `
    -Force | Out-Null

Write-Host "[OK] Windows-Aufgabe erstellt." -ForegroundColor Green

# ============================================================
# Sofortiger Funktionstest
# ============================================================

Write-Host ""
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host "             Funktionstest" -ForegroundColor Cyan
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host ""

Write-Host "Fuehre OVH DynHost-Update jetzt aus..." -ForegroundColor Gray

& $PowerShellPath `
    -NoProfile `
    -ExecutionPolicy Bypass `
    -File $UpdaterScript

# ============================================================
# Abschluss
# ============================================================

Write-Host ""
Write-Host "==================================================" -ForegroundColor Green
Write-Host "          Installation abgeschlossen" -ForegroundColor Green
Write-Host "==================================================" -ForegroundColor Green
Write-Host ""

Write-Host "Hostname:       $Hostname"
Write-Host "Aufgabe:        $TaskName"
Write-Host "Intervall:      alle 10 Minuten"
Write-Host "Ausfuehrung:    SYSTEM"
Write-Host "Script:         $UpdaterScript"
Write-Host "Konfiguration:  $ConfigFile"
Write-Host "Schluessel:     $KeyFile"
Write-Host "Log:            $LogFile"
Write-Host ""

if (Test-Path $LogFile) {

    Write-Host "Letzter Status:" -ForegroundColor Yellow
    Write-Host "--------------------------------------------------"

    Get-Content $LogFile -Tail 5

    Write-Host ""
}

Write-Host "OVH DynHost ist jetzt automatisch eingerichtet." -ForegroundColor Green
Write-Host ""

Read-Host "Enter zum Beenden"
```
