<#
    OperaCleanUp - macht Opera schlank. Standalone: nur Windows PowerShell, offline.

    Was passiert (Opera wird dafuer geschlossen, Tabs kommen beim Start wieder):
      1. Sicherung der Dateien Preferences / Secure Preferences / Local State.
      2. Erweiterungen aus config\opera-cleanup.json (z. B. Rich Hints Agent, G App Launcher,
         Opera AI, Shopping, NetMonitor, Opera-Werbeblocker ...) werden in Preferences
         deaktiviert. uBlock Origin bleibt immer.
      3. Einstellungen aus der Konfig: Uebersetzer aus, Vorschlaege/Kampagnen aus, KI/Sidebar/
         Shopping/Wallet aus (die zuletzt genannten nur, wenn der Schluessel im Profil existiert).
      4. Code Cache, GPUCache, Service Worker, Cache usw. werden GELOESCHT (Opera baut sie neu auf,
         es gehen nur zwischengespeicherte Daten verloren, keine Logins/Lesezeichen).
    Rueckgaengig:  OperaCleanUp.bat -Undo   (stellt Preferences/Erweiterungen aus der Sicherung
                   %USERPROFILE%\OperaCleanUp-Backup\<Zeit>\ wieder her; geloeschte Caches nicht)
    Nur anzeigen:  OperaCleanUp.bat -WhatIf
    Weitere Schalter: -Yes (Opera ohne Rueckfrage schliessen), -NoPause, -ProfileDir <Pfad>, -Start (Opera danach starten)
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [switch]$Undo, [string]$Backup, [switch]$Yes, [switch]$NoPause, [switch]$Start, [string]$ProfileDir
)
$ErrorActionPreference = 'Stop'
$cfgPath = Join-Path $PSScriptRoot '..\config\opera-cleanup.json'
$backupRoot = Join-Path $env:USERPROFILE 'OperaCleanUp-Backup'
$stamp = Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'

function Info($t) { Write-Host $t }
function Ok($t)   { Write-Host "[OK]   $t" -ForegroundColor Green }
function Warn($t) { Write-Host "[WARN] $t" -ForegroundColor Yellow }
function Size($p) {
    if (-not (Test-Path -LiteralPath $p)) { return 0 }
    $s = (Get-ChildItem -LiteralPath $p -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    if ($s) { [int64]$s } else { 0 }
}
function MB($b) { '{0:N0} MB' -f ($b / 1MB) }

Add-Type -AssemblyName System.Web.Extensions
$json = New-Object System.Web.Script.Serialization.JavaScriptSerializer
$json.MaxJsonLength = [int]::MaxValue
$json.RecursionLimit = 200
function Read-Json($p) { $json.DeserializeObject([IO.File]::ReadAllText($p, [Text.Encoding]::UTF8)) }
function Write-Json($o, $p) { [IO.File]::WriteAllText($p, $json.Serialize($o), (New-Object Text.UTF8Encoding($false))) }

function Stop-Opera {
    $procs = @(Get-Process -Name opera -ErrorAction SilentlyContinue)
    if (-not $procs) { return }
    if ($WhatIfPreference) { Info "[WhatIf] Opera ($($procs.Count) Prozesse) wuerde geschlossen."; return }
    if (-not $Yes) {
        $a = Read-Host 'Opera laeuft und muss geschlossen werden (Tabs kommen wieder). Schliessen? [J/n]'
        if ($a -match '^(n|N)') { throw 'Abgebrochen: Opera bleibt offen, nichts geaendert.' }
    }
    $procs | ForEach-Object { $null = $_.CloseMainWindow() }
    for ($i = 0; $i -lt 20 -and (Get-Process -Name opera -ErrorAction SilentlyContinue); $i++) { Start-Sleep 1 }
    Get-Process -Name opera -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep 2
    Ok 'Opera geschlossen.'
}

function Find-Profiles {
    $list = @()
    if ($ProfileDir) { $list += ,@{ Roaming = $ProfileDir; Local = $null } }
    else {
        foreach ($n in 'Opera Stable', 'Opera GX Stable') {
            $r = Join-Path $env:APPDATA "Opera Software\$n"
            $l = Join-Path $env:LOCALAPPDATA "Opera Software\$n"
            if ((Test-Path $r) -or (Test-Path $l)) { $list += ,@{ Roaming = $r; Local = $l } }
        }
    }
    $list
}

function Start-OperaExe {
    $exe = Join-Path $env:LOCALAPPDATA 'Programs\Opera\opera.exe'
    if (Test-Path $exe) { Start-Process $exe; Ok 'Opera gestartet.' } else { Warn 'opera.exe nicht gefunden.' }
}

try {
    $host.UI.RawUI.WindowTitle = 'WinCustAdp - OperaCleanUp'
    Write-Host '=== OperaCleanUp ===' -ForegroundColor Cyan
    $profiles = @(Find-Profiles)
    if (-not $profiles) { throw 'Kein Opera-Profil gefunden (%APPDATA%\Opera Software\Opera Stable). Mit -ProfileDir <Pfad> angeben.' }

    # ---------------------------------------------------------------- Undo
    if ($Undo) {
        if (-not $Backup) {
            $Backup = (Get-ChildItem $backupRoot -Directory -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -Last 1).FullName
        }
        if (-not $Backup -or -not (Test-Path (Join-Path $Backup 'manifest.json'))) { throw "Keine Sicherung gefunden in $backupRoot" }
        Info "Stelle wieder her aus: $Backup"
        $m = Read-Json (Join-Path $Backup 'manifest.json')
        Stop-Opera
        foreach ($f in $m['files']) {
            $src = Join-Path $Backup ('files\' + $f['id'])
            if ($PSCmdlet.ShouldProcess($f['path'], 'Datei zurueckkopieren')) {
                Copy-Item -LiteralPath $src -Destination $f['path'] -Force
                Ok "Zurueck: $($f['path'])"
            }
        }
        Info 'Fertig. Erweiterungen und Einstellungen sind wieder wie vorher.'
        if ($Start) { Start-OperaExe }
        return
    }

    # ------------------------------------------------------------- Cleanup
    if (-not (Test-Path $cfgPath)) { throw "Konfig fehlt: $cfgPath" }
    $cfg = Read-Json $cfgPath
    $keep = @($cfg['keepExtensions'])
    $dis  = @($cfg['disableExtensions'])
    Stop-Opera

    $bdir = Join-Path $backupRoot $stamp
    if (-not $WhatIfPreference) { New-Item -ItemType Directory -Force -Path (Join-Path $bdir 'files') | Out-Null }
    $manifest = @{ created = $stamp; files = New-Object Collections.ArrayList }
    $n = 0
    $sizeBefore = 0; $freed = 0

    foreach ($pr in $profiles) {
        $roots = @($pr.Roaming, $pr.Local) | Where-Object { $_ -and (Test-Path $_) }
        foreach ($r in $roots) { $sizeBefore += Size $r }
        Info "`nProfil: $($pr.Roaming)  ($(MB (Size $pr.Roaming)) + Cache $(MB (Size $pr.Local)))"
        if ($pr.Roaming -and (Test-Path $pr.Roaming)) {
            Get-ChildItem $pr.Roaming -Directory -ErrorAction SilentlyContinue | ForEach-Object {
                $s = Size $_.FullName
                if ($s -gt 50MB) { Info ('  gross: {0,-28} {1}' -f $_.Name, (MB $s)) }
            }
        }

        # 1) Dateien sichern + Preferences bearbeiten
        $prefFiles = @()
        foreach ($sub in 'Default', '') {
            $dir = if ($sub) { Join-Path $pr.Roaming $sub } else { $pr.Roaming }
            foreach ($fn in 'Preferences', 'Secure Preferences') {
                $p = Join-Path $dir $fn
                if (Test-Path -LiteralPath $p) { $prefFiles += $p }
            }
        }
        $ls = Join-Path $pr.Roaming 'Local State'
        $toBackup = @($prefFiles) + @($(if (Test-Path -LiteralPath $ls) { $ls }))
        foreach ($p in $toBackup) {
            $n++
            if ($PSCmdlet.ShouldProcess($p, 'Sichern')) {
                Copy-Item -LiteralPath $p -Destination (Join-Path $bdir "files\$n") -Force
                [void]$manifest.files.Add(@{ id = "$n"; path = $p })
            }
        }
        Ok "$($toBackup.Count) Profildateien gesichert."

        foreach ($p in $prefFiles | Where-Object { (Split-Path $_ -Leaf) -eq 'Preferences' }) {
            $o = Read-Json $p
            $changed = $false
            # Erweiterungen
            $ext = $null
            if ($o.ContainsKey('extensions') -and $o['extensions'] -is [Collections.IDictionary] -and $o['extensions'].ContainsKey('settings')) { $ext = $o['extensions']['settings'] }
            $left = @()
            if ($ext) {
                foreach ($id in @($ext.Keys)) {
                    $e = $ext[$id]
                    $name = ''
                    if ($e -is [Collections.IDictionary] -and $e.ContainsKey('manifest') -and $e['manifest'] -is [Collections.IDictionary] -and $e['manifest'].ContainsKey('name')) { $name = [string]$e['manifest']['name'] }
                    $hay = "$id $name"
                    if ($keep | Where-Object { $_ -and $hay -like "*$_*" }) { continue }
                    $hit = $dis | Where-Object { $_ -and $hay -like "*$_*" } | Select-Object -First 1
                    if (-not $hit) { continue }
                    $state = if ($e.ContainsKey('state')) { $e['state'] } else { $null }
                    if ($state -eq 0) { Info "  schon aus:      $name [$id]"; continue }
                    if ($PSCmdlet.ShouldProcess("$name [$id]", 'Erweiterung deaktivieren')) {
                        $e['state'] = 0
                        $e['disable_reasons'] = 1
                        $changed = $true
                        Ok "Erweiterung aus: $name [$id]"
                    } else { Info "  [WhatIf] aus:   $name [$id]" }
                }
            }
            # Einstellungen
            function Set-Path($root, $dotted, $val, $onlyIfPresent) {
                $parts = $dotted.Split('.')
                $node = $root
                for ($i = 0; $i -lt $parts.Count - 1; $i++) {
                    if (-not ($node -is [Collections.IDictionary]) -or -not $node.ContainsKey($parts[$i])) {
                        if ($onlyIfPresent) { return $false }
                        $node[$parts[$i]] = New-Object 'Collections.Generic.Dictionary[string,object]'
                    }
                    $node = $node[$parts[$i]]
                }
                if (-not ($node -is [Collections.IDictionary])) { return $false }
                if ($onlyIfPresent -and -not $node.ContainsKey($parts[-1])) { return $false }
                if ($node.ContainsKey($parts[-1]) -and $node[$parts[-1]] -eq $val) { return $false }
                $node[$parts[-1]] = $val
                return $true
            }
            foreach ($k in $cfg['prefs'].Keys) {
                if (Set-Path $o $k $cfg['prefs'][$k] $false) { if (-not $WhatIfPreference) { $changed = $true }; Ok "Einstellung: $k = $($cfg['prefs'][$k])" }
            }
            foreach ($k in $cfg['prefsOnlyIfPresent'].Keys) {
                if ($k.StartsWith('_')) { continue }
                if (Set-Path $o $k $cfg['prefsOnlyIfPresent'][$k] $true) { if (-not $WhatIfPreference) { $changed = $true }; Ok "Einstellung: $k = $($cfg['prefsOnlyIfPresent'][$k])" }
            }
            if ($changed -and -not $WhatIfPreference) { Write-Json $o $p; Ok "Geschrieben: $p" }
            # Kandidaten anzeigen (nur lesen)
            if ($cfg['reportPrefPattern']) {
                $found = New-Object Collections.ArrayList
                function Walk($node, $path) {
                    if ($node -is [Collections.IDictionary]) { foreach ($k in $node.Keys) { Walk $node[$k] ($(if ($path) { "$path.$k" } else { $k })) } }
                    elseif ($node -is [bool] -and $path -match $cfg['reportPrefPattern'] -and $path -notmatch '^extensions\.') { [void]$found.Add("$path = $node") }
                }
                Walk $o ''
                if ($found.Count) {
                    Info '  Weitere ein-/ausschaltbare Schluessel im Profil (bei Bedarf in config\opera-cleanup.json eintragen):'
                    $found | Select-Object -First 40 | ForEach-Object { Info "    $_" }
                }
            }
        }

        # 2) Caches loeschen
        foreach ($kind in 'Roaming', 'Local') {
            $root = $pr[$kind]
            if (-not $root -or -not (Test-Path $root)) { continue }
            $cands = @()
            foreach ($sub in '', 'Default') {
                $dir = if ($sub) { Join-Path $root $sub } else { $root }
                foreach ($d in $cfg['deleteDirs']) { $cands += Join-Path $dir $d }
                if ($kind -eq 'Local') { $cands += Join-Path $dir 'Cache' }
            }
            foreach ($c in $cands | Where-Object { Test-Path -LiteralPath $_ }) {
                $s = Size $c
                $n++
                if ($PSCmdlet.ShouldProcess($c, "Loeschen ($(MB $s))")) {
                    Remove-Item -LiteralPath $c -Recurse -Force -ErrorAction Continue
                    $freed += $s
                    Ok "Geloescht ($(MB $s)): $c"
                } else { Info "  [WhatIf] loeschen ($(MB $s)): $c" }
            }
        }
    }

    if (-not $WhatIfPreference) {
        Write-Json $manifest (Join-Path $bdir 'manifest.json')
        Write-Host ''
        Ok "Fertig. $(MB $freed) Cache geloescht."
        Info "Sicherung:   $bdir"
        Info 'Rueckgaengig: manual\OperaCleanUp.bat -Undo'
        Info 'Hinweis: Opera baut die Caches beim Start neu auf (erster Start etwas langsamer). Danach opera://extensions pruefen.'
        Info 'Sicherung (nur kleine Profildateien) kann spaeter per Hand geloescht werden.'
        if ($Start) { Start-OperaExe }
    }
} catch {
    Write-Host "[FAIL] $($_.Exception.Message)" -ForegroundColor Red
}
if (-not $NoPause) { Write-Host ''; Read-Host 'Enter zum Schliessen' }
