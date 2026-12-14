🔄 **Automatische OVH DynHost-Aktualisierung**
Der Windows Server prüft **alle 10 Minuten** seine öffentliche IPv4-Adresse und aktualisiert den hinterlegten OVH DynHost-Hostnamen automatisch, sobald sich die IP-Adresse ändert.
🔐 **Die DynHost-Zugangsdaten werden verschlüsselt gespeichert.**
Das Passwort wird bei der Einrichtung nicht sichtbar angezeigt und anschließend verschlüsselt auf dem Server abgelegt.



## 🔐 Sicherheit

Der OVH DynHost Installer speichert die Zugangsdaten **nicht im Klartext**.
Beim Einrichten werden:

*   🔑 das DynHost-Passwort verschlüsselt
    
*   🗝️ ein eigener AES-256-Schlüssel erzeugt
    
*   📁 Zugangsdaten und Schlüssel getrennt gespeichert
    
*   🛡️ die Zugriffsrechte auf **SYSTEM** und **Administratoren** beschränkt
    
*   ⚙️ der eigentliche Updater als **SYSTEM** ausgeführt
    

Das Passwort wird somit nicht einfach als Klartext in einer Konfigurationsdatei abgelegt.

* * *

# 🚀 Installation

## 1️⃣ Installer starten

Die Datei:
OVH-DynDNS-installer.rar
**als Administrator starten.**
Der Installer benötigt Administratorrechte, da:

*   Dateien unter `C:\scripts` angelegt werden
    
*   Dateiberechtigungen gesetzt werden
    
*   eine Windows-Aufgabe erstellt wird
    

* * *

## 2️⃣ OVH DynHost-Daten eingeben

Der Installer fragt nacheinander ab:
**DynHost Hostname**
Beispiel:
`home.example.de`
**DynHost Benutzername**
Beispiel:
`mein-dynhost-user`
**DynHost Passwort**
Das Passwort wird verdeckt eingegeben.

* * *

# 🔐 3️⃣ Zugangsdaten werden verschlüsselt

Nach der Eingabe erzeugt der Installer automatisch einen zufälligen **256-Bit-AES-Schlüssel**.
Anschließend wird das Passwort verschlüsselt gespeichert.
Es entstehen unter:
`C:\scripts`
folgende Dateien:
| Datei | Funktion |
| --- | --- |
| `OVH-DynDNS.config` | OVH DynHost-Konfiguration und verschlüsseltes Passwort |
| `OVH-DynDNS.key` | AES-Schlüssel |
| `OVH-DynDNS.log` | Protokoll der Updates |
| `OVH-DynDNS_LastIP.txt` | zuletzt bekannte öffentliche IP-Adresse |
| `ovh-dyndns.ps1` | eigentlicher DynHost-Updater |

🔒 **Wichtig:** Die `.config`- und `.key`-Datei sollten nicht manuell verändert oder gelöscht werden.

* * *

# 🛡️ 4️⃣ Dateiberechtigungen

Der Installer setzt die Berechtigungen der sensiblen Dateien automatisch.
Zugriff erhalten:

*   🖥️ **SYSTEM**
    
*   👨‍💻 **Administratoren**
    

Andere normale Benutzer erhalten keinen Zugriff auf die Zugangsdaten.

* * *

# ⚙️ 5️⃣ Windows-Aufgabe

Der Installer erstellt automatisch eine geplante Aufgabe:
`OVH-DynDNS`
Die Aufgabe läuft:

*   ⏱️ alle **10 Minuten**
    
*   👤 unter **SYSTEM**
    
*   🔝 mit erhöhten Rechten
    
*   🔄 automatisch im Hintergrund
    
*   🚫 ohne dass ein Benutzer angemeldet sein muss
    

Damit läuft die DynHost-Aktualisierung auch nach einem Neustart des Servers automatisch weiter.

* * *

# 🌍 6️⃣ Funktionsweise

Der Updater arbeitet nach folgendem Prinzip:

```
Internet
   │
   ▼
Öffentliche IPv4-Adresse ermitteln
   │
   ▼
Mit letzter gespeicherter IP vergleichen
   │
   ├── identisch
   │      └── keine Aktualisierung
   │
   └── geändert
          │
          ▼
     OVH DynHost Update
          │
          ▼
     neue IP gespeichert
```

Dadurch wird OVH nicht unnötig bei jedem Durchlauf aktualisiert.

* * *

# 🧪 7️⃣ Funktionstest

Nach der Installation führt der Installer automatisch einen ersten Funktionstest durch.
Das Ergebnis wird in:
`C:\scripts\OVH-DynDNS.log`
protokolliert.
Beispiel:

```
2026-08-31 11:00:01 - IP geaendert:  -> 77.20.65.10
2026-08-31 11:00:02 - OVH DynHost Antwort: good
2026-08-31 11:00:02 - DynHost erfolgreich aktualisiert.
```

Wenn sich die IP nicht geändert hat:

```
2026-08-31 11:10:01 - Keine Aenderung. IP: 77.20.65.10
```

* * *

# 🔎 8️⃣ Status kontrollieren

## Windows-Aufgabe prüfen

PowerShell als Administrator öffnen:

```powershell
schtasks /Query /TN "OVH-DynDNS" /V /FO LIST
```

Wichtig sind insbesondere:
**Status:**
`Bereit`
**Als Benutzer ausführen:**
`SYSTEM`
**Status der geplanten Aufgabe:**
`Aktiviert`

* * *

# ▶️ 9️⃣ Update manuell starten

Soll das Update einmal sofort ausgeführt werden:

```powershell
schtasks /Run /TN "OVH-DynDNS"
```

Danach das Log kontrollieren:

```powershell
Get-Content C:\scripts\OVH-DynDNS.log -Tail 10
```

* * *

# 🧪 🔄 10️⃣ Funktionstest nach einer IP-Änderung

Zur Kontrolle kann die Aufgabe manuell gestartet werden:

```powershell
schtasks /Run /TN "OVH-DynDNS"
```

Anschließend:

```powershell
Get-Content C:\scripts\OVH-DynDNS.log -Tail 10
```

Im Erfolgsfall sollte ein Eintrag erscheinen, der die Änderung der öffentlichen IP und die erfolgreiche OVH-Antwort dokumentiert.

* * *

# 📁 Dateien

Nach erfolgreicher Installation befindet sich die komplette Konfiguration unter:

```
C:\scripts
```

Übersicht:

```
C:\scripts\
│
├── ovh-dyndns.ps1
├── OVH-DynDNS.config
├── OVH-DynDNS.key
├── OVH-DynDNS_LastIP.txt
└── OVH-DynDNS.log
```

### 🔑 Besonders schützen

```
OVH-DynDNS.config
OVH-DynDNS.key
```

Diese beiden Dateien enthalten bzw. ermöglichen den Zugriff auf die verschlüsselten Zugangsdaten.

* * *

# 🗑️ Deinstallation

Falls der OVH DynHost-Updater entfernt werden soll:

### 1. Aufgabe löschen

```powershell
schtasks /Delete /TN "OVH-DynDNS" /F
```

### 2. Installationsordner entfernen

```powershell
Remove-Item "C:\scripts" -Recurse -Force
```

⚠️ **Achtung:** Dadurch werden auch Log, Konfiguration und Schlüssel gelöscht.