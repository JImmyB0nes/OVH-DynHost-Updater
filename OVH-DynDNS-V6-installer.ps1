# ============================================================
# OVH-DynHost-Installer.ps1
# OVHcloud DynHost Updater
# IPv4 + IPv6 Support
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
$LastIPv4File  = "$InstallPath\OVH-DynHost_LastIPv4.txt"
$LastIPv6File  = "$InstallPath\OVH-DynHost_LastIPv6.txt"
$TaskName      = "OVH-DynHost"

# ============================================================
# Administrator prüfen
# ============================================================

$Identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$Principal = New-Object System.Security.Principal.WindowsPrincipal($Identity)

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
Write-Host "IPv4:           Unterstuetzt"
Write-Host "IPv6:           Unterstuetzt"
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

        if ($PlainBytes.Length -gt 0) {

            [Array]::Clear(
                $PlainBytes,
                0,
                $PlainBytes.Length
            )
        }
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
    '# IPv4 + IPv6 Support',
    '# Script by R.C',
    '# ============================================================',
    '',
    '$ErrorActionPreference = "Stop"',
    '',
    '$InstallPath = "C:\scripts"',
    '$ConfigFile = "$InstallPath\OVH-DynHost.config"',
    '$KeyFile = "$InstallPath\OVH-DynHost.key"',
    '$LogFile = "$InstallPath\OVH-DynHost.log"',
    '$LastIPv4File = "$InstallPath\OVH-DynHost_LastIPv4.txt"',
    '$LastIPv6File = "$InstallPath\OVH-DynHost_LastIPv6.txt"',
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
    '# IPv4 ermitteln',
    '# ------------------------------------------------------------',
    '',
    'function Get-PublicIPv4 {',
    '',
    '    try {',
    '',
    '        $IP = (Invoke-RestMethod -Uri "https://api.ipify.org" -TimeoutSec 15).ToString().Trim()',
    '',
    '        if ($IP -match "^(?:\d{1,3}\.){3}\d{1,3}$") {',
    '            return $IP',
    '        }',
    '',
    '        throw "Ungueltige IPv4-Adresse: $IP"',
    '',
    '    }',
    '    catch {',
    '        throw "Oeffentliche IPv4 konnte nicht ermittelt werden: $($_.Exception.Message)"',
    '    }',
    '}',
    '',
    '# ------------------------------------------------------------',
    '# IPv6 ermitteln',
    '# ------------------------------------------------------------',
    '',
    'function Get-PublicIPv6 {',
    '',
    '    try {',
    '',
    '        $IP = (Invoke-RestMethod -Uri "https://api6.ipify.org" -TimeoutSec 15).ToString().Trim()',
    '',
    '        $ParsedIP = $null',
    '',
    '        if ([System.Net.IPAddress]::TryParse($IP, [ref]$ParsedIP)) {',
    '',
    '            if ($ParsedIP.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetworkV6) {',
    '',
    '                # Link-Local und ULA ausschliessen',
    '                if ($IP -notmatch "^fe80:" -and',
    '                    $IP -notmatch "^fc" -and',
    '                    $IP -notmatch "^fd") {',
    '',
    '                    return $IP',
    '                }',
    '            }',
    '        }',
    '',
    '        throw "Keine gueltige oeffentliche IPv6-Adresse: $IP"',
    '',
    '    }',
    '    catch {',
    '        Write-Log "IPv6 nicht verfuegbar: $($_.Exception.Message)"',
    '        return $null',
    '    }',
    '}',
    '',
    '# ------------------------------------------------------------',
    '# OVH DynHost Update',
    '# ------------------------------------------------------------',
    '',
    'function Update-OVHDynHost {',
    '',
    '    param(',
    '        [string]$Hostname,',
    '        [string]$Username,',
    '        [string]$Password,',
    '        [string]$IP,',
    '        [string]$AddressType',
    '    )',
    '',
    '    $AuthString = $Username + ":" + $Password',
    '    $AuthBytes = [System.Text.Encoding]::UTF8.GetBytes($AuthString)',
    '    $AuthBase64 = [Convert]::ToBase64String($AuthBytes)',
    '',
    '    $Headers = @{',
    '        "Authorization" = "Basic $AuthBase64"',
    '        "User-Agent" = "WindowsServer-OVH-DynHost-Updater/2.0"',
    '    }',
    '',
    '    $EncodedHostname = [System.Uri]::EscapeDataString($Hostname)',
    '    $EncodedIP = [System.Uri]::EscapeDataString($IP)',
    '',
    '    $URL = "https://dns.eu.ovhapis.com/nic/update?system=dyndns&hostname=$EncodedHostname&myip=$EncodedIP"',
    '',
    '    Write-Log "Sende $AddressType Update: $IP"',
    '',
    '    $Result = Invoke-RestMethod `',
    '        -Uri $URL `',
    '        -Headers $Headers `',
    '        -Method Get `',
    '        -TimeoutSec 30',
    '',
    '    $ResultText = $Result.ToString().Trim()',
    '',
    '    Write-Log "OVH $AddressType Antwort: $ResultText"',
    '',
    '    if ($ResultText -match "^good\s") {',
    '        Write-Log "OVH $AddressType erfolgreich aktualisiert."',
    '        return $true',
    '    }',
    '',
    '    if ($ResultText -match "^nochg\s") {',
    '        Write-Log "OVH $AddressType: IP ist bereits aktuell."',
    '        return $true',
    '    }',
    '',
    '    Write-Log "FEHLER: OVH $AddressType Update fehlgeschlagen: $ResultText"',
    '    return $false',
    '}',
    '',
    '# ------------------------------------------------------------',
    '# Hauptprogramm',
    '# ------------------------------------------------------------',
    '',
    'try {',
    '',
    '    Write-Log "=================================================="',
    '    Write-Log "OVH DynHost Update gestartet"',
    '    Write-Log "=================================================="',
    '',
    '    # --------------------------------------------------------',
    '    # Konfiguration lesen',
    '    # --------------------------------------------------------',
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
    '    # --------------------------------------------------------',
    '    # AES Schlüssel laden',
    '    # --------------------------------------------------------',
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
    '    # Oeffentliche IP-Adressen ermitteln',
    '    # --------------------------------------------------------',
    '',
    '    $CurrentIPv4 = $null',
    '    $CurrentIPv6 = $null',
    '',
    '    try {',
    '        $CurrentIPv4 = Get-PublicIPv4',
    '        Write-Log "Aktuelle IPv4: $CurrentIPv4"',
    '    }',
    '    catch {',
    '        Write-Log "IPv4 konnte nicht ermittelt werden: $($_.Exception.Message)"',
    '    }',
    '',
    '    $CurrentIPv6 = Get-PublicIPv6',
    '',
    '    if ($CurrentIPv6) {',
    '        Write-Log "Aktuelle IPv6: $CurrentIPv6"',
    '    }',
    '    else {',
    '        Write-Log "Keine oeffentliche IPv6 verfuegbar."',
    '    }',
    '',
    '    if (-not $CurrentIPv4 -and -not $CurrentIPv6) {',
    '        throw "Es konnte weder eine oeffentliche IPv4 noch IPv6 ermittelt werden."',
    '    }',
    '',
    '    # --------------------------------------------------------',
    '    # Letzte IPv4 lesen',
    '    # --------------------------------------------------------',
    '',
    '    $LastIPv4 = ""',
    '',
    '    if (Test-Path $LastIPv4File) {',
    '        $LastIPv4 = (Get-Content $LastIPv4File -Raw).Trim()',
    '    }',
    '',
    '    # --------------------------------------------------------',
    '    # Letzte IPv6 lesen',
    '    # --------------------------------------------------------',
    '',
    '    $LastIPv6 = ""',
    '',
    '    if (Test-Path $LastIPv6File) {',
    '        $LastIPv6 = (Get-Content $LastIPv6File -Raw).Trim()',
    '    }',
    '',
    '    # --------------------------------------------------------',
    '    # IPv4 prüfen',
    '    # --------------------------------------------------------',
    '',
    '    if ($CurrentIPv4) {',
    '',
    '        if ($CurrentIPv4 -eq $LastIPv4) {',
    '',
    '            Write-Log "IPv4 unveraendert: $CurrentIPv4"',
    '        }',
    '        else {',
    '',
    '            Write-Log "IPv4 geaendert: $LastIPv4 -> $CurrentIPv4"',
    '',
    '            $IPv4Result = Update-OVHDynHost `',
    '                -Hostname $Hostname `',
    '                -Username $Username `',
    '                -Password $Password `',
    '                -IP $CurrentIPv4 `',
    '                -AddressType "IPv4"',
    '',
    '            if ($IPv4Result) {',
    '',
    '                $CurrentIPv4 | Out-File `',
    '                    -FilePath $LastIPv4File `',
    '                    -Encoding ASCII',
    '            }',
    '        }',
    '    }',
    '',
    '    # --------------------------------------------------------',
    '    # IPv6 prüfen',
    '    # --------------------------------------------------------',
    '',
    '    if ($CurrentIPv6) {',
    '',
    '        if ($CurrentIPv6 -eq $LastIPv6) {',
    '',
    '            Write-Log "IPv6 unveraendert: $CurrentIPv6"',
    '        }',
    '        else {',
    '',
    '            Write-Log "IPv6 geaendert: $LastIPv6 -> $CurrentIPv6"',
    '',
    '            $IPv6Result = Update-OVHDynHost `',
    '                -Hostname $Hostname `',
    '                -Username $Username `',
    '                -Password $Password `',
    '                -IP $CurrentIPv6 `',
    '                -AddressType "IPv6"',
    '',
    '            if ($IPv6Result) {',
    '',
    '                $CurrentIPv6 | Out-File `',
    '                    -FilePath $LastIPv6File `',
    '                    -Encoding ASCII',
    '            }',
    '        }',
    '    }',
    '',
    '    Write-Log "OVH DynHost Update beendet."',
    '    Write-Log "=================================================="',
    '',
    '    exit 0',
    '',
    '}',
    'catch {',
    '',
    '    Write-Log "FEHLER: $($_.Exception.Message)"',
    '    Write-Log "=================================================="',
    '    exit 1',
    '}'
)

Set-Content `
    -Path $UpdaterScript `
    -Value $UpdaterLines `
    -Encoding UTF8

Write-Host "[OK] OVH DynHost-Updater installiert." -ForegroundColor Green

# ============================================================
# Dateiberechtigungen für Updater setzen
# ============================================================

$UpdaterAcl = Get-Acl $UpdaterScript

$UpdaterAcl.SetAccessRuleProtection($true, $false)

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

$UpdaterAcl.AddAccessRule($SystemRule)
$UpdaterAcl.AddAccessRule($AdminRule)

Set-Acl `
    -Path $UpdaterScript `
    -AclObject $UpdaterAcl

Write-Host "[OK] Updater-Berechtigungen gesetzt." -ForegroundColor Green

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
    -Description "Automatisches OVH DynHost IPv4 und IPv6 Update alle 10 Minuten" `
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
Write-Host "IPv4:           aktiviert"
Write-Host "IPv6:           aktiviert"
Write-Host "Aufgabe:        $TaskName"
Write-Host "Intervall:      alle 10 Minuten"
Write-Host "Ausfuehrung:    SYSTEM"
Write-Host "Script:         $UpdaterScript"
Write-Host "Konfiguration:  $ConfigFile"
Write-Host "Schluessel:     $KeyFile"
Write-Host "IPv4 Status:    $LastIPv4File"
Write-Host "IPv6 Status:    $LastIPv6File"
Write-Host "Log:            $LogFile"
Write-Host ""

if (Test-Path $LogFile) {

    Write-Host "Letzter Status:" -ForegroundColor Yellow
    Write-Host "--------------------------------------------------"

    Get-Content $LogFile -Tail 10

    Write-Host ""
}

Write-Host "OVH DynHost IPv4 + IPv6 ist jetzt automatisch eingerichtet." -ForegroundColor Green
Write-Host ""

Read-Host "Enter zum Beenden"