<#
.SYNOPSIS
    Richtet WSL 2 mit Ubuntu auf Laufwerk D: ein (nur WSL, ohne iPhone/xtool).

.DESCRIPTION
    Ablauf in Phasen. Jede Phase prueft zuerst, ob sie schon erledigt ist -
    das Skript kann also jederzeit erneut gestartet werden und macht dort weiter,
    wo es aufgehoert hat.

      1. Vorpruefung      Windows-Version, Laufwerk, freier Speicher, Virtualisierung
      2. WSL-Grundlage    Windows-Funktionen + WSL installieren; falls noetig Neustart,
                          danach laeuft das Skript nach der Anmeldung automatisch weiter
      3. Ubuntu           nach -InstallPath (Standard D:\WSL\Ubuntu) installieren
      4. Linux-Benutzer   anlegen, Passwort setzen (Eingabe direkt in Linux, das Skript
                          sieht und speichert es nicht), als Standardbenutzer setzen
      5. /etc/wsl.conf    systemd, Standardbenutzer, Laufwerks-Einhaengung (/mnt/c, /mnt/d)
      6. Pakete           Ubuntu aktualisieren, git curl wget unzip build-essential
      7. .wslconfig       nur wenn -SpeicherGB oder -Prozessoren angegeben
      8. Abschlusspruefung

    Muss vom Windows-Benutzer gestartet werden, der WSL spaeter nutzt (WSL-Distributionen
    gehoeren immer zu einem Windows-Benutzer). Das Skript fordert Administratorrechte selbst an.

    Protokoll: -LogDatei (Standard D:\WSL\WSL_einrichten.log)

.EXAMPLE
    .\WSL-Setup.ps1

.EXAMPLE
    .\WSL-Setup.ps1 -LinuxUser hp840g6 -SpeicherGB 8 -Prozessoren 4

.EXAMPLE
    .\WSL-Setup.ps1 -SudoOhnePasswort
#>
[CmdletBinding()]
param(
    [string]$Distro      = 'Ubuntu',
    [string]$InstallPath = 'D:\WSL\Ubuntu',
    [string]$LinuxUser   = (($env:USERNAME.ToLower()) -replace '[^a-z0-9_-]', ''),
    [string]$LogDatei    = 'D:\WSL\WSL_einrichten.log',
    [switch]$SudoOhnePasswort,
    [int]$SpeicherGB     = 0,
    [int]$Prozessoren    = 0,
    [switch]$Fortsetzen
)

$ErrorActionPreference = 'Stop'
$TaskName   = 'WSL_einrichten_Fortsetzung'
$Gebunden   = @{} + $PSBoundParameters
$env:WSL_UTF8 = '1'   # wsl.exe gibt dann UTF-8 statt UTF-16 aus

# ---------------------------------------------------------------- Hilfsfunktionen

function Write-Phase([string]$Text) {
    Write-Host ''
    Write-Host ('=' * 70) -ForegroundColor DarkCyan
    Write-Host "  $Text" -ForegroundColor Cyan
    Write-Host ('=' * 70) -ForegroundColor DarkCyan
}
function Write-Ok([string]$Text)    { Write-Host "  [OK]    $Text" -ForegroundColor Green }
function Write-Info([string]$Text)  { Write-Host "  [..]    $Text" }
function Write-Warn([string]$Text)  { Write-Host "  [WARN]  $Text" -ForegroundColor Yellow }

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function ConvertTo-ArgString([hashtable]$Params, [switch]$MitFortsetzen) {
    $teile = @()
    foreach ($k in $Params.Keys) {
        $v = $Params[$k]
        if ($v -is [System.Management.Automation.SwitchParameter]) {
            if ($v.IsPresent) { $teile += "-$k" }
        } else {
            $teile += "-$k `"$v`""
        }
    }
    if ($MitFortsetzen -and -not $Params.ContainsKey('Fortsetzen')) { $teile += '-Fortsetzen' }
    $teile -join ' '
}

# Fuehrt ein natives Programm aus, ohne dass stderr unter PowerShell 5.1 zum Abbruch fuehrt.
# Gibt die Ausgabezeilen zurueck; der Exitcode steht danach in $LASTEXITCODE.
function Invoke-Nativ([scriptblock]$Block) {
    $alt = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = & $Block 2>&1 | ForEach-Object { ("$_" -replace "`0", '').TrimEnd() }
        return @($out | Where-Object { $_ -ne '' })
    } finally {
        $ErrorActionPreference = $alt
    }
}

function Test-WslInstalliert {
    Invoke-Nativ { wsl.exe --version } | Out-Null
    return ($LASTEXITCODE -eq 0)
}

function Get-Distros {
    $l = Invoke-Nativ { wsl.exe -l -q }
    if ($LASTEXITCODE -ne 0) { return @() }
    return @($l | ForEach-Object { $_.Trim() })
}

# Befehl als root in der Distribution ausfuehren; Abbruch bei Fehler.
# Hinweis: keine doppelten Anfuehrungszeichen im Befehl verwenden (PowerShell 5.1).
function Invoke-Root([string]$Befehl) {
    & wsl.exe -d $Distro -u root -- bash -c $Befehl
    if ($LASTEXITCODE -ne 0) { throw "Befehl in $Distro fehlgeschlagen (Code $LASTEXITCODE): $Befehl" }
}

# Prueft einen Befehl als root; liefert $true bei Exitcode 0. Ausgabe wird verworfen.
function Test-Root([string]$Befehl) {
    & wsl.exe -d $Distro -u root -- bash -c "$Befehl >/dev/null 2>&1"
    return ($LASTEXITCODE -eq 0)
}

function Register-Fortsetzung {
    $arg = "-NoProfile -ExecutionPolicy Bypass -NoExit -File `"$PSCommandPath`" " +
           (ConvertTo-ArgString $Gebunden -MitFortsetzen)
    $benutzer  = "$env:USERDOMAIN\$env:USERNAME"
    $action    = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument $arg
    $trigger   = New-ScheduledTaskTrigger -AtLogOn -User $benutzer
    $principal = New-ScheduledTaskPrincipal -UserId $benutzer -LogonType Interactive -RunLevel Highest
    Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger `
        -Principal $principal -Force | Out-Null
    Write-Ok "Fortsetzung nach der naechsten Anmeldung eingeplant (Aufgabe '$TaskName')."
}

# ---------------------------------------------------------------- Administratorrechte

if (-not $Gebunden.ContainsKey('LinuxUser')) { $Gebunden['LinuxUser'] = $LinuxUser }

if (-not (Test-Admin)) {
    Write-Host 'Fordere Administratorrechte an ...' -ForegroundColor Yellow
    $arg = "-NoProfile -ExecutionPolicy Bypass -NoExit -File `"$PSCommandPath`" " +
           (ConvertTo-ArgString $Gebunden)
    Start-Process powershell.exe -Verb RunAs -ArgumentList $arg
    Write-Host 'Das Skript laeuft im Administratorfenster weiter.'
    return
}

# ---------------------------------------------------------------- Protokoll

$logOrdner = Split-Path -Parent $LogDatei
if ($logOrdner -and -not (Test-Path $logOrdner)) { New-Item -ItemType Directory -Force $logOrdner | Out-Null }
Start-Transcript -Path $LogDatei -Append | Out-Null

try {
    # Eine eingeplante Fortsetzung wird nur einmal gebraucht.
    if (Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue) {
        Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
        Write-Info 'Eingeplante Fortsetzung entfernt (laeuft jetzt).'
    }

    if ($LinuxUser -notmatch '^[a-z_][a-z0-9_-]{0,31}$') {
        throw "Ungueltiger Linux-Benutzername '$LinuxUser'. Mit -LinuxUser einen Namen aus a-z, 0-9, _ und - angeben."
    }

    # ============================================================ 1. Vorpruefung
    Write-Phase '1/8  Vorpruefung'

    $build = [Environment]::OSVersion.Version.Build
    if ($build -lt 19041) { throw "Windows-Build $build ist zu alt (mindestens 19041 noetig)." }
    Write-Ok "Windows-Build $build"

    $laufwerk = (Split-Path -Qualifier $InstallPath).TrimEnd(':')
    $psd = Get-PSDrive -Name $laufwerk -ErrorAction SilentlyContinue
    if (-not $psd) { throw "Laufwerk $laufwerk`: nicht gefunden." }
    $freiGB = [math]::Round($psd.Free / 1GB, 1)
    if ($freiGB -lt 5)  { throw "Nur $freiGB GB frei auf $laufwerk`: - mindestens 5 GB noetig." }
    if ($freiGB -lt 15) { Write-Warn "Nur $freiGB GB frei auf $laufwerk`: (empfohlen: 15 GB oder mehr)." }
    else                { Write-Ok "$freiGB GB frei auf $laufwerk`:" }

    $cs = Get-CimInstance Win32_ComputerSystem
    if ($cs.HypervisorPresent) {
        Write-Ok 'Virtualisierung aktiv (Hypervisor laeuft bereits).'
    } else {
        $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
        if ($cpu.VirtualizationFirmwareEnabled) {
            Write-Ok 'Virtualisierung im BIOS eingeschaltet.'
        } else {
            throw ('Virtualisierung ist im BIOS ausgeschaltet. HP: beim Start F10 -> Advanced -> ' +
                   'System Options -> "Virtualization Technology (VTx)" einschalten, dann Skript erneut starten.')
        }
    }

    # ============================================================ 2. WSL-Grundlage
    Write-Phase '2/8  WSL-Grundlage'

    $neustart = $false
    foreach ($f in 'Microsoft-Windows-Subsystem-Linux', 'VirtualMachinePlatform') {
        $st = (Get-WindowsOptionalFeature -Online -FeatureName $f).State
        if ($st -eq 'Enabled') {
            Write-Ok "Windows-Funktion $f ist eingeschaltet."
        } elseif ($st -eq 'EnablePending') {
            Write-Info "Windows-Funktion $f wartet auf Neustart."
            $neustart = $true
        } else {
            Write-Info "Schalte Windows-Funktion $f ein ..."
            $r = Enable-WindowsOptionalFeature -Online -FeatureName $f -All -NoRestart
            if ($r.RestartNeeded) { $neustart = $true }
        }
    }

    if (Test-WslInstalliert) {
        Write-Ok 'WSL ist installiert.'
        Write-Info 'Suche WSL-Update ...'
        Invoke-Nativ { wsl.exe --update } | ForEach-Object { Write-Info $_ }
    } else {
        Write-Info 'Installiere WSL ...'
        Invoke-Nativ { wsl.exe --install --no-distribution } | ForEach-Object { Write-Info $_ }
        if (-not (Test-WslInstalliert)) {
            Write-Info 'Zweiter Versuch ueber Direkt-Download ...'
            Invoke-Nativ { wsl.exe --install --no-distribution --web-download } | ForEach-Object { Write-Info $_ }
        }
        if (-not (Test-WslInstalliert)) { $neustart = $true }
    }

    if ($neustart) {
        Write-Warn 'Ein Neustart ist noetig, bevor es weitergeht.'
        Register-Fortsetzung
        $antwort = Read-Host '  Jetzt neu starten? (j/n)'
        if ($antwort -match '^[jJyY]') {
            Stop-Transcript | Out-Null
            Restart-Computer -Force
        } else {
            Write-Info 'Kein Neustart. Das Skript laeuft nach dem naechsten Neustart und der Anmeldung automatisch weiter.'
        }
        return
    }
    Invoke-Nativ { wsl.exe --set-default-version 2 } | Out-Null

    # ============================================================ 3. Ubuntu installieren
    Write-Phase "3/8  $Distro installieren"

    if ((Get-Distros) -contains $Distro) {
        Write-Ok "$Distro ist bereits installiert."
    } else {
        $parent = Split-Path -Parent $InstallPath
        if (-not (Test-Path $parent)) { New-Item -ItemType Directory -Force $parent | Out-Null }
        if ((Test-Path $InstallPath) -and (Get-ChildItem $InstallPath -Force | Select-Object -First 1)) {
            throw "Der Ordner $InstallPath ist nicht leer. Bitte pruefen und leeren oder -InstallPath aendern."
        }
        Write-Info "Lade $Distro herunter und installiere nach $InstallPath (kann einige Minuten dauern) ..."
        & wsl.exe --install -d $Distro --location $InstallPath --no-launch
        if ($LASTEXITCODE -ne 0) {
            throw ("Installation von $Distro fehlgeschlagen (Code $LASTEXITCODE). " +
                   'Falls --location unbekannt ist: "wsl --update" ausfuehren und Skript erneut starten.')
        }
        if (-not ((Get-Distros) -contains $Distro)) {
            throw "$Distro wurde installiert, ist aber nicht registriert (wsl -l -q). Bitte Protokoll pruefen."
        }
        Write-Ok "$Distro installiert."
    }
    Invoke-Nativ { wsl.exe --set-default $Distro } | Out-Null

    # ============================================================ 4. Linux-Benutzer
    Write-Phase "4/8  Linux-Benutzer '$LinuxUser'"

    if (Test-Root "id -u $LinuxUser") {
        Write-Ok "Benutzer $LinuxUser existiert bereits."
    } else {
        Invoke-Root "useradd -m -s /bin/bash -G sudo $LinuxUser"
        Write-Ok "Benutzer $LinuxUser angelegt (Gruppe sudo)."
    }

    if ($SudoOhnePasswort) {
        Invoke-Root "echo '$LinuxUser ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/90-$LinuxUser && chmod 440 /etc/sudoers.d/90-$LinuxUser"
        Write-Ok 'sudo ohne Passwort eingerichtet.'
    }

    if (Test-Root "passwd -S $LinuxUser | grep -q ' P '") {
        Write-Ok 'Passwort ist bereits gesetzt.'
    } elseif ($SudoOhnePasswort) {
        Write-Info 'Kein Passwort gesetzt (nicht noetig wegen -SudoOhnePasswort). Spaeter mit "passwd" moeglich.'
    } else {
        Write-Host ''
        Write-Host "  Bitte jetzt das Linux-Passwort fuer '$LinuxUser' eingeben (wird fuer sudo gebraucht)." -ForegroundColor Yellow
        Write-Host '  Die Eingabe ist unsichtbar. Das Skript sieht und speichert das Passwort nicht.' -ForegroundColor Yellow
        $ok = $false
        for ($i = 1; $i -le 3 -and -not $ok; $i++) {
            & wsl.exe -d $Distro -u root -- passwd $LinuxUser
            $ok = ($LASTEXITCODE -eq 0)
            if (-not $ok) { Write-Warn 'Passwort nicht gesetzt, bitte erneut versuchen.' }
        }
        if (-not $ok) { throw 'Passwort konnte nicht gesetzt werden. Skript erneut starten.' }
        Write-Ok 'Passwort gesetzt.'
    }

    # ============================================================ 5. /etc/wsl.conf
    Write-Phase '5/8  /etc/wsl.conf'

    $wslConf = @"
# erstellt von WinCustAdp WSL-Setup (WSL_einrichten)
[boot]
systemd=true

[user]
default=$LinuxUser

[automount]
enabled=true
options="metadata,umask=22,fmask=11"

[interop]
appendWindowsPath=true
"@
    # Vorhandene fremde Datei sichern
    Invoke-Root 'if [ -f /etc/wsl.conf ] && ! grep -q WSL_einrichten /etc/wsl.conf; then cp /etc/wsl.conf /etc/wsl.conf.bak; fi'
    $wslConf | & wsl.exe -d $Distro -u root -- sh -c "tr -d '\r' > /etc/wsl.conf"
    if ($LASTEXITCODE -ne 0) { throw '/etc/wsl.conf konnte nicht geschrieben werden.' }
    Invoke-Nativ { wsl.exe --manage $Distro --set-default-user $LinuxUser } | Out-Null   # neuere WSL-Versionen
    Invoke-Nativ { wsl.exe --terminate $Distro } | Out-Null
    Write-Ok '/etc/wsl.conf geschrieben, Distribution neu gestartet.'

    # ============================================================ 6. Pakete
    Write-Phase '6/8  Ubuntu aktualisieren und Grundwerkzeuge installieren'

    Invoke-Root ('export DEBIAN_FRONTEND=noninteractive; apt-get update && apt-get -y upgrade && ' +
                 'apt-get -y install git curl wget unzip ca-certificates build-essential')
    Write-Ok 'Pakete aktuell.'

    # ============================================================ 7. .wslconfig
    Write-Phase '7/8  .wslconfig (Speicher/CPU)'

    if ($SpeicherGB -gt 0 -or $Prozessoren -gt 0) {
        $datei = Join-Path $env:USERPROFILE '.wslconfig'
        if (Test-Path $datei) {
            Copy-Item $datei "$datei.bak" -Force
            Write-Info "Vorhandene .wslconfig gesichert als $datei.bak"
        }
        $zeilen = @('# erstellt von WinCustAdp WSL-Setup (WSL_einrichten)', '[wsl2]')
        if ($SpeicherGB  -gt 0) { $zeilen += "memory=${SpeicherGB}GB" }
        if ($Prozessoren -gt 0) { $zeilen += "processors=$Prozessoren" }
        Set-Content -Path $datei -Value $zeilen -Encoding ASCII
        Invoke-Nativ { wsl.exe --shutdown } | Out-Null
        Write-Ok "$datei geschrieben."
    } else {
        Write-Info 'Uebersprungen (keine -SpeicherGB / -Prozessoren angegeben).'
    }

    # ============================================================ 8. Abschlusspruefung
    Write-Phase '8/8  Abschlusspruefung'

    $fehler = 0

    $liste = Invoke-Nativ { wsl.exe -l -v }
    $zeile = $liste | Where-Object { $_ -match "^\*?\s*$([regex]::Escape($Distro))\s" } | Select-Object -First 1
    if ($zeile -match '\s2\s*$') { Write-Ok "$Distro laeuft mit WSL 2." }
    else { Write-Warn "WSL-Version unklar: $zeile"; $fehler++ }

    $basis = Get-ChildItem 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss' -ErrorAction SilentlyContinue |
             ForEach-Object { Get-ItemProperty $_.PSPath } |
             Where-Object { $_.DistributionName -eq $Distro } | Select-Object -First 1 -ExpandProperty BasePath
    if ($basis -and $basis -like "*$InstallPath*") { Write-Ok "Speicherort: $basis" }
    else { Write-Warn "Speicherort ist $basis (erwartet: $InstallPath)"; $fehler++ }

    $wer = (Invoke-Nativ { wsl.exe -d $Distro -- whoami } | Select-Object -Last 1)
    if ($wer -eq $LinuxUser) { Write-Ok "Standardbenutzer: $wer" }
    else { Write-Warn "Standardbenutzer ist '$wer' statt '$LinuxUser'"; $fehler++ }

    Invoke-Nativ { wsl.exe -d $Distro -- test -d /mnt/d } | Out-Null
    if ($LASTEXITCODE -eq 0) { Write-Ok 'Windows-Laufwerk D: ist unter /mnt/d erreichbar.' }
    else { Write-Warn '/mnt/d nicht erreichbar.'; $fehler++ }

    $version = Invoke-Nativ { wsl.exe -d $Distro -- bash -c 'source /etc/os-release; echo $PRETTY_NAME' } | Select-Object -Last 1
    Write-Ok "System: $version"

    Write-Host ''
    if ($fehler -eq 0) {
        Write-Host '  Fertig. WSL ist eingerichtet.' -ForegroundColor Green
    } else {
        Write-Host "  Fertig mit $fehler Warnung(en) - siehe oben und im Protokoll $LogDatei" -ForegroundColor Yellow
    }
    Write-Host ''
    Write-Host '  Starten:            wsl'
    Write-Host "  Linux-Dateien:      Explorer -> \\wsl.localhost\$Distro\home\$LinuxUser"
    Write-Host '  Windows-Laufwerke:  in Linux unter /mnt/c und /mnt/d'
    Write-Host ''
}
catch {
    Write-Host ''
    Write-Host "  FEHLER: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "  Protokoll: $LogDatei" -ForegroundColor Red
    Write-Host '  Nach dem Beheben das Skript einfach erneut starten.' -ForegroundColor Red
}
finally {
    try { Stop-Transcript | Out-Null } catch { }
}
