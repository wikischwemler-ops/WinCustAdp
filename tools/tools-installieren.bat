@echo off
rem Laedt die Tools aus tools.json herunter (GitHub-Release: neueste Version, Windows x64;
rem oder feste Adresse), prueft SHA-256-Summe bzw. Digitalsignatur und installiert sie
rem nacheinander still. Doppelklick genuegt.
rem
rem   tools-installieren.bat                            alle Tools aus tools.json
rem   tools-installieren.bat -Nur wordcraft,gridcraft   nur diese
rem   tools-installieren.bat -Pruefen                   nur anzeigen, nichts laden oder installieren
rem
rem Ein Fehler bei einem Tool (Download, Pruefsumme, Installer, Zeitueberschreitung)
rem bricht die Reihe nie ab: es geht mit dem naechsten weiter, am Ende steht eine Liste.
rem Schon installierte Tools in gleicher oder neuerer Version werden uebersprungen.
rem Die Installer landen in tools\downloads (nicht im Git). Installation braucht Admin-Rechte.
setlocal
set "TOOLS_DIR=%~dp0"

echo %* | find /i "-Pruefen" >nul
if errorlevel 1 (
  net session >nul 2>&1 || (
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -ArgumentList '%*' -Verb RunAs"
    exit /b
  )
)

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
$headers  = @{ 'User-Agent' = 'tools-installieren'; Accept = 'application/vnd.github+json' }
$failed   = New-Object System.Collections.Generic.List[string]
$done     = New-Object System.Collections.Generic.List[string]
$skipped  = New-Object System.Collections.Generic.List[string]

function Get-InstalledEntry([string]$Pattern) {
    $keys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    Get-ItemProperty -Path $keys -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -like $Pattern } | Select-Object -First 1
}

# "v2.56.1.windows.2" -> 2.56.1 ; "v8.9.9.1" -> 8.9.9.1
function ConvertTo-Ver([string]$Text) {
    if ($Text -match '(\d+(\.\d+)+)') {
        $v = $Matches[1]
        if ($Text -match 'windows') { $v = ($v.Split('.') | Select-Object -First 3) -join '.' }
        try { return [version]$v } catch { return $null }
    }
    return $null
}

function Get-ExpectedHash($Release, $Asset) {
    if ($Asset.digest -match '^sha256:(?<h>[0-9a-fA-F]{64})$') { return $Matches.h }
    $sums = $Release.assets | Where-Object { $_.name -eq 'SHA256SUMS.txt' } | Select-Object -First 1
    if ($sums) {
        $text = (Invoke-WebRequest -Uri $sums.browser_download_url -Headers $headers -UseBasicParsing).Content
        if ($text -is [byte[]]) { $text = [Text.Encoding]::UTF8.GetString($text) }
        $line = ($text -split "`r?`n") | Where-Object { $_ -match [regex]::Escape($Asset.name) } | Select-Object -First 1
        if ($line -match '^(?<h>[0-9a-fA-F]{64})') { return $Matches.h }
    }
    return $null
}

function Save-File([string]$Url, [string]$Path) {
    & curl.exe -L --fail --retry 3 --connect-timeout 30 -A 'Mozilla/5.0' -o $Path $Url
    if ($LASTEXITCODE -ne 0) { throw "Download fehlgeschlagen (curl $LASTEXITCODE)." }
}

# Runs one tool. Throws on any problem; the caller catches it and goes on.
function Invoke-Tool($tool) {
    $url = $null; $file = $null; $expected = $null; $latest = $null; $label = ''

    if ($tool.source -eq 'github') {
        $rel   = Invoke-RestMethod -Uri "https://api.github.com/repos/$($tool.repo)/releases/latest" -Headers $headers -TimeoutSec 30
        $asset = @($rel.assets | Where-Object { $_.name -match $tool.asset }) | Select-Object -First 1
        if (-not $asset) { throw "Keine Release-Datei passend zu '$($tool.asset)' gefunden." }
        $latest = ConvertTo-Ver $rel.tag_name
        $url    = $asset.browser_download_url
        $file   = Join-Path $dlDir $asset.name
        $label  = "{0}  ({1}, {2} MB)" -f $rel.tag_name, $asset.name, [math]::Round($asset.size / 1MB, 1)
        $expected = Get-ExpectedHash $rel $asset
        if (-not $expected -and -not $Pruefen) { throw 'Keine SHA-256-Summe gefunden - aus Sicherheitsgruenden nicht installiert.' }
    } elseif ($tool.source -eq 'url') {
        $url   = $tool.url
        $file  = Join-Path $dlDir $tool.fileName
        $label = "aktuelle Version von $($tool.url)"
    } else {
        throw "Unbekannte source '$($tool.source)' (erlaubt: github, url)."
    }
    Write-Host "Neueste Version: $label"

    $inst = Get-InstalledEntry $tool.displayName
    if ($inst) {
        Write-Host "Installiert:     $($inst.DisplayVersion)"
        $have = ConvertTo-Ver ([string]$inst.DisplayVersion)
        if ($tool.skipIfInstalled -or ($have -and $latest -and $have -ge $latest)) {
            Write-Host 'Schon vorhanden/aktuell - uebersprungen.' -ForegroundColor Green
            $skipped.Add($tool.name)
            return
        }
    } else {
        Write-Host 'Installiert:     nein'
    }
    if ($Pruefen) { Write-Host 'Nur Pruefen: wuerde herunterladen und installieren.'; return }

    New-Item -ItemType Directory -Force -Path $dlDir | Out-Null
    $ok = $expected -and (Test-Path -LiteralPath $file) -and ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -eq $expected)
    if ($ok) {
        Write-Host 'Installer liegt schon in tools\downloads und ist unveraendert.'
    } else {
        Write-Host 'Lade herunter ...'
        Save-File $url $file
        if ($expected) {
            $actual = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
            if ($actual -ne $expected) {
                Remove-Item -LiteralPath $file -Force
                throw "SHA-256 stimmt nicht (erwartet $expected, erhalten $actual). Datei geloescht."
            }
            Write-Host 'SHA-256 stimmt.' -ForegroundColor Green
        }
    }

    # .exe: the digital signature must be valid (and, if given, from the expected publisher).
    if ($file -like '*.exe') {
        $sig = Get-AuthenticodeSignature -LiteralPath $file
        if ($sig.Status -ne 'Valid') { throw "Digitalsignatur nicht gueltig ($($sig.Status))." }
        if ($tool.signer -and $sig.SignerCertificate.Subject -notmatch $tool.signer) {
            throw "Unerwarteter Herausgeber: $($sig.SignerCertificate.Subject)"
        }
        Write-Host "Signatur gueltig: $(($sig.SignerCertificate.Subject -split ',')[0])" -ForegroundColor Green
    }

    Write-Host 'Installiere ...'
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
        Write-Host "Installiert$(if ($p.ExitCode -ne 0) { ' (Neustart empfohlen)' })." -ForegroundColor Green
        $done.Add($tool.name)
    } else {
        throw "Installer Fehlercode $($p.ExitCode).$(if ($file -like '*.msi') { " Protokoll: $log" })"
    }
}

$tools = @($config.tools)
if ($Nur) { $tools = @($tools | Where-Object { $Nur -contains $_.name }) }
if ($tools.Count -eq 0) { Write-Host 'Keine passenden Tools in tools.json.' -ForegroundColor Red; exit 1 }

foreach ($tool in $tools) {
    Write-Host ''
    Write-Host "=== $($tool.name) ===" -ForegroundColor Cyan
    try {
        Invoke-Tool $tool
    } catch {
        Write-Host "FEHLER: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host '  -> weiter mit dem naechsten Tool.' -ForegroundColor Yellow
        $failed.Add($tool.name)
    }
}

Write-Host ''
Write-Host '=== Ergebnis ===' -ForegroundColor Cyan
if ($done.Count)    { Write-Host ("Installiert:    {0}" -f ($done -join ', ')) -ForegroundColor Green }
if ($skipped.Count) { Write-Host ("Uebersprungen:  {0}" -f ($skipped -join ', ')) }
if ($failed.Count)  {
    Write-Host ("Fehlgeschlagen: {0}" -f ($failed -join ', ')) -ForegroundColor Red
    exit 1
}
Write-Host 'Alles ohne Fehler.' -ForegroundColor Green
