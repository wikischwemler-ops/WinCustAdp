@echo off
rem Laedt die Tools aus tools.json herunter (GitHub-Release: neueste Version, Windows x64;
rem oder feste Adresse), prueft SHA-256-Summe bzw. Digitalsignatur und installiert sie
rem nacheinander still. Doppelklick genuegt.
rem
rem   tools-installieren.bat                            alle Tools aus tools.json
rem   tools-installieren.bat -Nur wordcraft,gridcraft   nur diese
rem   tools-installieren.bat -Pruefen                   nur anzeigen, nichts laden oder installieren
rem
rem Logik je Tool:  nicht installiert -> installieren
rem                 gleiche (oder neuere) Version installiert -> nichts tun
rem                 neuere Version verfuegbar -> aktualisieren
rem Ist ein Link nicht erreichbar (kein Netz, 404, Limit, Download bricht ab), wird das Tool
rem uebersprungen - kein Fehler. Ein Bericht (HTML) landet in ..\logs und oeffnet sich am Ende.
rem Echte Fehler (falsche Pruefsumme, ungueltige Signatur, Installer scheitert, Zeitueberschreitung)
rem werden als Fehler gemeldet. Kein Tool bricht je die Reihe ab.
rem Die Installer liegen in tools\downloads (nicht im Git). Installation braucht Admin-Rechte.
setlocal
set "TOOLS_DIR=%~dp0"

echo %* | find /i "-Pruefen" >nul
if errorlevel 1 (
  net session >nul 2>&1 || (
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -ArgumentList '%*' -Verb RunAs"
    exit /b
  )
)


rem --- Vorab: Programme nach C:\tools kopieren (nur was dort noch fehlt) -------------------
rem Ordner C:\tools wird angelegt, falls er fehlt. TreeSizeFree, mp3_tag und anydesk werden aus
rem diesem Ordner dorthin kopiert; vorhandene Dateien werden nie ueberschrieben.
rem Erst danach startet der JSON-Install. Bei -Pruefen wird nichts kopiert.
if not defined TARGET set "TARGET=C:\tools"
set "COPY_PROGS=TreeSizeFree mp3_tag anydesk"
echo %* | find /i "-Pruefen" >nul
if errorlevel 1 (
  if /i not "%TOOLS_DIR:~0,-1%"=="%TARGET%" call :copyprogs
)
goto :runps

:copyprogs
echo.
echo === Vorbereitung: %TARGET% ===
if not exist "%TARGET%\" (
  mkdir "%TARGET%" || (echo FEHLER: %TARGET% konnte nicht angelegt werden. & exit /b 1)
  echo Ordner %TARGET% angelegt.
)
for %%P in (%COPY_PROGS%) do (
  if not exist "%TOOLS_DIR%%%P\" (
    echo %%P: Quelle %TOOLS_DIR%%%P fehlt - uebersprungen.
  ) else (
    if exist "%TARGET%\%%P\" (set "NEWDIR=") else (set "NEWDIR=1")
    robocopy "%TOOLS_DIR%%%P" "%TARGET%\%%P" /E /XC /XN /XO /NJH /NJS /NP /NFL /NDL >nul
    if errorlevel 8 (echo %%P: FEHLER beim Kopieren.) else if defined NEWDIR (echo %%P: nach %TARGET% kopiert.) else (echo %%P: ist schon in %TARGET% - fehlende Dateien ergaenzt, nichts ueberschrieben.)
  )
)
exit /b 0

:runps
powershell -NoProfile -ExecutionPolicy Bypass -Command "$t=[IO.File]::ReadAllText('%~f0'); $sb=[scriptblock]::Create($t.Substring($t.IndexOf('#PS'+'BEGIN'))); & $sb %*"
set "RC=%errorlevel%"
if not defined NOPAUSE pause
exit /b %RC%

#PSBEGIN
param([switch]$Pruefen, [string[]]$Nur)
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$toolsDir = $env:TOOLS_DIR.TrimEnd('\')
$config   = Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $toolsDir 'tools.json') | ConvertFrom-Json
$dlDir    = Join-Path $toolsDir $config.downloadDir
$logDir   = Join-Path (Split-Path -Parent $toolsDir) 'logs'
$headers  = @{ 'User-Agent' = 'tools-installieren'; Accept = 'application/vnd.github+json' }
$started  = Get-Date
$results  = New-Object System.Collections.Generic.List[object]
$ctx      = @{ Lines = $null; Status = ''; Installed = ''; Available = ''; Message = ''; RateLimited = $false }

# --- Logging per tool (console + report) --------------------------------------
function Log([string]$Text, [string]$Color = '') {
    if ($Color) { Write-Host $Text -ForegroundColor $Color } else { Write-Host $Text }
    if ($ctx.Lines) { $ctx.Lines.Add($Text) }
}
function Set-Result([string]$Status, [string]$Message = '') {
    $ctx.Status = $Status
    $ctx.Message = $Message
}

# A link that cannot be reached is not an error: the tool is skipped.
function Stop-Unreachable([string]$Text) {
    $e = New-Object System.Exception $Text
    $e.Data['unreachable'] = $true
    throw $e
}

# --- Helpers --------------------------------------------------------------------
# "v2.56.1.windows.2" -> 2.56.1 ; "v8.9.9.1" -> 8.9.9.1
function ConvertTo-Ver([string]$Text) {
    if ($Text -match '(\d+(\.\d+)+)') {
        $v = $Matches[1]
        if ($Text -match 'windows') { $v = ($v.Split('.') | Select-Object -First 3) -join '.' }
        try { return [version]$v } catch { return $null }
    }
    return $null
}

function Get-InstalledEntry([string]$Pattern) {
    $keys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    $all = @(Get-ItemProperty -Path $keys -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -like $Pattern })
    if ($all.Count -le 1) { return $all | Select-Object -First 1 }
    # Several matches (e.g. runtime 10.0.16 and 10.0.17): take the highest version.
    $all | Sort-Object -Descending -Property {
        $v = ConvertTo-Ver ([string]$_.DisplayVersion); if ($v) { $v } else { [version]'0.0' }
    } | Select-Object -First 1
}

# GitHub API call with retries; GITHUB_TOKEN/GH_TOKEN, if set, raises the limit
# from 60 to 5000 requests per hour. Any final failure = link not reachable.
function Invoke-GitHub([string]$Uri) {
    $h = @{} + $headers
    $token = if ($env:GITHUB_TOKEN) { $env:GITHUB_TOKEN } else { $env:GH_TOKEN }
    if ($token) { $h['Authorization'] = "Bearer $token" }
    if ($ctx.RateLimited) { Stop-Unreachable 'GitHub-Anfragelimit schon erreicht (siehe oben) - keine weitere Abfrage.' }
    $last = $null
    foreach ($wait in 0, 5, 15) {
        if ($wait) { Start-Sleep -Seconds $wait }
        try { return Invoke-RestMethod -Uri $Uri -Headers $h -TimeoutSec 30 }
        catch {
            $last = $_
            $code = 0
            if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode }
            if ($code -notin 0, 403, 429, 500, 502, 503, 504) { break }
            # Limit used up: retrying would not help (and would only use more requests).
            $left = $null
            if ($_.Exception.Response) { try { $left = $_.Exception.Response.Headers['X-RateLimit-Remaining'] } catch { } }
            if ($code -in 403, 429 -and "$left" -eq '0') { $ctx.RateLimited = $true; break }
        }
    }
    $code = if ($last.Exception.Response) { [int]$last.Exception.Response.StatusCode } else { 0 }
    $hint = if ($code -in 403, 429) { ' (vermutlich Anfragelimit; GITHUB_TOKEN setzen oder spaeter erneut)' } else { '' }
    Stop-Unreachable "GitHub nicht erreichbar: HTTP $code$hint"
}

function Get-ExpectedHash($Release, $Asset) {
    if ($Asset.digest -match '^sha256:(?<h>[0-9a-fA-F]{64})$') { return $Matches.h }
    $sums = $Release.assets | Where-Object { $_.name -eq 'SHA256SUMS.txt' } | Select-Object -First 1
    if ($sums) {
        try { $text = (Invoke-WebRequest -Uri $sums.browser_download_url -Headers $headers -UseBasicParsing -TimeoutSec 30).Content }
        catch { Stop-Unreachable "SHA256SUMS.txt nicht erreichbar: $($_.Exception.Message)" }
        if ($text -is [byte[]]) { $text = [Text.Encoding]::UTF8.GetString($text) }
        $line = ($text -split "`r?`n") | Where-Object { $_ -match [regex]::Escape($Asset.name) } | Select-Object -First 1
        if ($line -match '^(?<h>[0-9a-fA-F]{64})') { return $Matches.h }
    }
    return $null
}

function Save-File([string]$Url, [string]$Path) {
    & curl.exe -L --fail --retry 3 --connect-timeout 30 -A 'Mozilla/5.0' -o $Path $Url
    if ($LASTEXITCODE -ne 0) {
        Remove-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
        Stop-Unreachable "Download nicht erreichbar oder abgebrochen (curl $LASTEXITCODE)."
    }
}

# --- One tool ---------------------------------------------------------------------
# Sets the result via Set-Result; real problems throw, unreachable links throw with a marker.
function Invoke-Tool($tool) {
    $url = $null; $file = $null; $expected = $null; $latest = $null; $label = ''

    if ($tool.source -eq 'github') {
        $rel   = Invoke-GitHub "https://api.github.com/repos/$($tool.repo)/releases/latest"
        $asset = @($rel.assets | Where-Object { $_.name -match $tool.asset }) | Select-Object -First 1
        if (-not $asset) { throw "Keine Release-Datei passend zu '$($tool.asset)' gefunden." }
        $latest = ConvertTo-Ver $rel.tag_name
        $url    = $asset.browser_download_url
        $file   = Join-Path $dlDir $asset.name
        $label  = "{0}  ({1}, {2} MB)" -f $rel.tag_name, $asset.name, [math]::Round($asset.size / 1MB, 1)
        $ctx.Available = $rel.tag_name
        $expected = Get-ExpectedHash $rel $asset
        if (-not $expected -and -not $Pruefen) { throw 'Keine SHA-256-Summe gefunden - aus Sicherheitsgruenden nicht installiert.' }
    } elseif ($tool.source -eq 'url') {
        $url   = $tool.url
        $file  = Join-Path $dlDir $tool.fileName
        $label = "aktuelle Version von $($tool.url)"
        if ($tool.versionRegex) {
            # Version from the address the download link leads to (e.g. .../10.0.16/...exe).
            $final = (& curl.exe -s -L -I --max-time 30 -o NUL -w '%{url_effective}' $url)
            if ($final -match $tool.versionRegex) {
                $latest = ConvertTo-Ver $Matches[1]
                $label = "$latest  ($final)"
                $ctx.Available = "$latest"
            }
        }
    } elseif ($tool.source -eq 'local') {
        # Installer lies next to this file: no download, installed straight from here.
        $file = Join-Path $toolsDir $tool.file
        if (-not (Test-Path -LiteralPath $file)) { Stop-Unreachable "Lokaler Installer fehlt: $file" }
        $expected = $tool.sha256
        $fileVer  = [string](Get-Item -LiteralPath $file).VersionInfo.ProductVersion
        $latest   = ConvertTo-Ver $fileVer
        $label    = "$fileVer  (lokal: $($tool.file))"
        $ctx.Available = $fileVer
    } else {
        throw "Unbekannte source '$($tool.source)' (erlaubt: github, url, local)."
    }
    Log "Neueste Version: $label"

    # Decision: not installed -> install; same version -> nothing; newer available -> update.
    $inst = Get-InstalledEntry $tool.displayName
    $have = $null
    $isUpdate = $false
    $decideAfterDownload = $false
    if ($inst) {
        $ctx.Installed = [string]$inst.DisplayVersion
        Log "Installiert:     $($inst.DisplayVersion)"
        $have = ConvertTo-Ver ([string]$inst.DisplayVersion)
        if ($tool.skipIfInstalled) {
            Log 'Schon vorhanden - uebersprungen (aktualisiert sich selbst).' 'Green'
            Set-Result 'Aktuell' 'Schon vorhanden, aktualisiert sich selbst.'
            return
        }
        if ($have -and $latest) {
            if ($have -ge $latest) {
                Log 'Gleiche Version (oder neuer) installiert - nichts zu tun.' 'Green'
                Set-Result 'Aktuell' 'Gleiche oder neuere Version installiert.'
                return
            }
            Log "Neuere Version verfuegbar ($have -> $latest)." 'Yellow'
            $isUpdate = $true
        } else {
            # Version of the download is unknown: download, read it from the file, then compare.
            $decideAfterDownload = $true
            Log 'Version des Downloads erst nach dem Laden bekannt - wird dann verglichen.'
        }
    } else {
        Log 'Installiert:     nein - wird installiert.' 'Yellow'
    }
    if ($Pruefen) {
        Log 'Nur Pruefen: wuerde herunterladen und installieren.'
        Set-Result 'Pruefmodus' $(if ($inst) { 'Wuerde aktualisieren bzw. Version nach Download vergleichen.' } else { 'Wuerde installieren.' })
        return
    }

    New-Item -ItemType Directory -Force -Path $dlDir | Out-Null
    $ok = $expected -and (Test-Path -LiteralPath $file) -and ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -eq $expected)
    if ($tool.source -eq 'local') {
        if ($expected -and -not $ok) { throw "SHA-256 des lokalen Installers stimmt nicht (erwartet $expected)." }
        Log 'Lokaler Installer - kein Download.'
        if ($ok) { Log 'SHA-256 stimmt.' 'Green' }
    } elseif ($ok) {
        Log 'Installer liegt schon in tools\downloads und ist unveraendert.'
    } else {
        Log 'Lade herunter ...'
        Save-File $url $file
        if ($expected) {
            $actual = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
            if ($actual -ne $expected) {
                Remove-Item -LiteralPath $file -Force
                throw "SHA-256 stimmt nicht (erwartet $expected, erhalten $actual). Datei geloescht."
            }
            Log 'SHA-256 stimmt.' 'Green'
        }
    }

    if ($decideAfterDownload) {
        $fileVer = ConvertTo-Ver ([string](Get-Item -LiteralPath $file).VersionInfo.ProductVersion)
        $ctx.Available = "$fileVer"
        if ($fileVer -and $have -and $have -ge $fileVer) {
            Log "Installiert $have, Download $fileVer - nichts zu tun." 'Green'
            Set-Result 'Aktuell' "Installiert $have, Download $fileVer."
            return
        }
        Log "Download $fileVer ist neuer als installiert $have."
        $isUpdate = $true
    }

    # .exe: the digital signature must be valid (and, if given, from the expected publisher).
    if ($file -like '*.exe') {
        $sig = Get-AuthenticodeSignature -LiteralPath $file
        if ($sig.Status -eq 'NotSigned' -and $tool.allowUnsigned) {
            # Own programs without a code-signing certificate: allowed only with a checked SHA-256.
            if (-not $expected) { throw 'Unsigniert und ohne SHA-256-Summe - nicht installiert.' }
            Log 'Ohne Digitalsignatur (erlaubt), SHA-256 ist geprueft.' 'Yellow'
        } else {
            if ($sig.Status -ne 'Valid') { throw "Digitalsignatur nicht gueltig ($($sig.Status))." }
            if ($tool.signer -and $sig.SignerCertificate.Subject -notmatch $tool.signer) {
                throw "Unerwarteter Herausgeber: $($sig.SignerCertificate.Subject)"
            }
            Log "Signatur gueltig: $(($sig.SignerCertificate.Subject -split ',')[0])" 'Green'
        }
    }

    Log 'Installiere ...'
    $log = Join-Path $dlDir ("{0}-install.log" -f ($tool.name -replace '[^\w.-]', '_'))
    if ($file -like '*.msi') {
        $p = Start-Process -FilePath msiexec.exe -ArgumentList "/i `"$file`" $($tool.installArgs) /l*v `"$log`"" -PassThru
    } else {
        $p = Start-Process -FilePath $file -ArgumentList $tool.installArgs -PassThru
    }
    $minutes = if ($tool.timeoutMinutes) { [int]$tool.timeoutMinutes } else { 20 }
    if (-not $p.WaitForExit($minutes * 60 * 1000)) {
        try { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue } catch { }
        throw "Installer nach $minutes Minuten nicht fertig - abgebrochen."
    }
    if ($p.ExitCode -in 0, 3010, 1641) {
        $note = if ($p.ExitCode -ne 0) { ' (Neustart empfohlen)' } else { '' }
        Log "Installiert$note." 'Green'
        Set-Result $(if ($isUpdate) { 'Aktualisiert' } else { 'Installiert' }) $note.Trim()
    } else {
        throw "Installer Fehlercode $($p.ExitCode).$(if ($file -like '*.msi') { " Protokoll: $log" })"
    }
}

# --- HTML report ---------------------------------------------------------------------
function Write-Report([string]$Path) {
    $enc = { param($s) [System.Net.WebUtility]::HtmlEncode([string]$s) }
    $color = @{ Installiert = '#1a7f37'; Aktualisiert = '#1a7f37'; Aktuell = '#57606a'; Uebersprungen = '#9a6700'; Fehler = '#cf222e'; Pruefmodus = '#0969da' }
    $count = { param($st) @($results | Where-Object { $_.Status -eq $st }).Count }
    $rows = foreach ($r in $results) {
        $c = if ($color[$r.Status]) { $color[$r.Status] } else { '#57606a' }
        $label = if ($r.Status -eq 'Uebersprungen') { 'Übersprungen (nicht erreichbar)' } else { $r.Status }
        "<tr><td>$(& $enc $r.Name)</td><td style='color:$c;font-weight:600'>$(& $enc $label)</td><td>$(& $enc $r.Installed)</td><td>$(& $enc $r.Available)</td><td>$(& $enc $r.Message)</td></tr>"
    }
    $details = foreach ($r in $results) {
        "<details><summary>$(& $enc $r.Name) &ndash; $(& $enc $r.Status)</summary><pre>$(& $enc ($r.Lines -join [Environment]::NewLine))</pre></details>"
    }
    $mode = if ($Pruefen) { ' (nur Prüfen)' } else { '' }
    $html = @"
<!DOCTYPE html>
<html lang="de"><head><meta charset="utf-8"><title>Tools installieren - Bericht</title>
<style>
body{font:14px/1.5 'Segoe UI',sans-serif;margin:2rem auto;max-width:60rem;color:#1f2328;padding:0 1rem}
h1{font-size:1.4rem;margin-bottom:.2rem} .sub{color:#57606a;margin-bottom:1rem}
.sum span{display:inline-block;margin-right:1.2rem;font-weight:600}
table{border-collapse:collapse;width:100%;margin:1rem 0} th,td{text-align:left;padding:.4rem .6rem;border-bottom:1px solid #d0d7de;vertical-align:top}
th{background:#f6f8fa} details{margin:.3rem 0} summary{cursor:pointer;font-weight:600}
pre{background:#f6f8fa;padding:.6rem;overflow:auto;white-space:pre-wrap}
</style></head><body>
<h1>Tools installieren - Bericht$mode</h1>
<div class="sub">$($started.ToString('dd.MM.yyyy HH:mm:ss')) &middot; Dauer $([math]::Round(((Get-Date) - $started).TotalSeconds)) s &middot; $env:COMPUTERNAME</div>
<div class="sum">
<span style="color:#1a7f37">Installiert/aktualisiert: $((& $count 'Installiert') + (& $count 'Aktualisiert'))</span>
<span style="color:#57606a">Aktuell: $(& $count 'Aktuell')</span>
<span style="color:#9a6700">Übersprungen: $(& $count 'Uebersprungen')</span>
<span style="color:#cf222e">Fehler: $(& $count 'Fehler')</span>
</div>
<table><tr><th>Tool</th><th>Ergebnis</th><th>Installiert</th><th>Verfügbar</th><th>Hinweis</th></tr>
$($rows -join "`n")
</table>
<h2 style="font-size:1.1rem">Protokoll je Tool</h2>
$($details -join "`n")
</body></html>
"@
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Path) | Out-Null
    [System.IO.File]::WriteAllText($Path, $html, (New-Object System.Text.UTF8Encoding($true)))
}

# --- Run ---------------------------------------------------------------------------------
$tools = @($config.tools)
if ($Nur) { $tools = @($tools | Where-Object { $Nur -contains $_.name }) }
if ($tools.Count -eq 0) { Write-Host 'Keine passenden Tools in tools.json.' -ForegroundColor Red; exit 1 }

foreach ($tool in $tools) {
    Write-Host ''
    Write-Host "=== $($tool.name) ===" -ForegroundColor Cyan
    $ctx.Lines = New-Object System.Collections.Generic.List[string]
    $ctx.Status = ''; $ctx.Installed = ''; $ctx.Available = ''; $ctx.Message = ''
    try {
        Invoke-Tool $tool
        if (-not $ctx.Status) { Set-Result 'Aktuell' }
    } catch {
        $msg = $_.Exception.Message
        if ($_.Exception.Data['unreachable']) {
            Log "NICHT ERREICHBAR: $msg" 'Yellow'
            Log '  -> uebersprungen, weiter mit dem naechsten Tool.' 'Yellow'
            Set-Result 'Uebersprungen' $msg
        } else {
            Log "FEHLER: $msg" 'Red'
            Log '  -> weiter mit dem naechsten Tool.' 'Yellow'
            Set-Result 'Fehler' $msg
        }
    }
    $results.Add([pscustomobject]@{
        Name = $tool.name; Status = $ctx.Status; Installed = $ctx.Installed
        Available = $ctx.Available; Message = $ctx.Message; Lines = @($ctx.Lines)
    })
}

# --- Summary + report -----------------------------------------------------------------------
$by = { param($st) @($results | Where-Object { $_.Status -eq $st } | ForEach-Object { $_.Name }) }
Write-Host ''
Write-Host '=== Ergebnis ===' -ForegroundColor Cyan
$inst = @(& $by 'Installiert'); $upd = @(& $by 'Aktualisiert'); $cur = @(& $by 'Aktuell')
$unr  = @(& $by 'Uebersprungen'); $err = @(& $by 'Fehler'); $chk = @(& $by 'Pruefmodus')
if ($inst.Count) { Write-Host ("Neu installiert:      {0}" -f ($inst -join ', ')) -ForegroundColor Green }
if ($upd.Count)  { Write-Host ("Aktualisiert:         {0}" -f ($upd -join ', ')) -ForegroundColor Green }
if ($cur.Count)  { Write-Host ("Schon aktuell:        {0}" -f ($cur -join ', ')) }
if ($chk.Count)  { Write-Host ("Geprueft:             {0}" -f ($chk -join ', ')) }
if ($unr.Count)  { Write-Host ("Nicht erreichbar:     {0}  (kein Fehler, uebersprungen)" -f ($unr -join ', ')) -ForegroundColor Yellow }
if ($err.Count)  { Write-Host ("Fehlgeschlagen:       {0}" -f ($err -join ', ')) -ForegroundColor Red }

$reportPath = Join-Path $logDir ("tools-installieren-{0}.html" -f $started.ToString('yyyyMMdd-HHmmss'))
try {
    Write-Report $reportPath
    Write-Host "Bericht: $reportPath"
    # Open through explorer.exe so the browser starts with normal user rights.
    if (-not $env:NOPAUSE) { Start-Process -FilePath explorer.exe -ArgumentList "`"$reportPath`"" }
} catch {
    Write-Host "Bericht konnte nicht geschrieben werden: $($_.Exception.Message)" -ForegroundColor Yellow
}

if ($err.Count) { exit 1 }
Write-Host 'Keine Fehler.' -ForegroundColor Green
