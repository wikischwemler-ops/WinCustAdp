@echo off
rem Laedt die neuesten Windows-Installer (x64, .msi) der Tools aus tools.json von GitHub
rem herunter, prueft die SHA-256-Summe und installiert sie still. Doppelklick genuegt.
rem
rem   tools-installieren.bat                      alle Tools aus tools.json
rem   tools-installieren.bat -Nur wordcraft,gridcraft   nur diese
rem   tools-installieren.bat -Pruefen             nur anzeigen, nichts laden oder installieren
rem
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

function Get-InstalledEntry([string]$Name) {
    $keys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    Get-ItemProperty -Path $keys -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -like "*$Name*" } | Select-Object -First 1
}

function ConvertTo-Ver([string]$Text) {
    try { return [version]($Text.Trim().TrimStart('v')) } catch { return $null }
}

$tools = @($config.tools)
if ($Nur) { $tools = @($tools | Where-Object { $Nur -contains $_.name }) }
if ($tools.Count -eq 0) { Write-Host 'Keine passenden Tools in tools.json.' -ForegroundColor Red; exit 1 }

foreach ($tool in $tools) {
    Write-Host ''
    Write-Host "=== $($tool.name) ===" -ForegroundColor Cyan
    try {
        $rel   = Invoke-RestMethod -Uri "https://api.github.com/repos/$($tool.repo)/releases/latest" -Headers $headers -TimeoutSec 30
        $asset = @($rel.assets | Where-Object { $_.name -match $tool.asset }) | Select-Object -First 1
        if (-not $asset) { throw "Kein Release-Datei passend zu '$($tool.asset)' gefunden." }
        $latest = ConvertTo-Ver $rel.tag_name
        Write-Host ("Neueste Version: {0}  ({1}, {2} MB)" -f $rel.tag_name, $asset.name, [math]::Round($asset.size / 1MB, 1))

        $inst = Get-InstalledEntry $tool.displayName
        if ($inst) {
            $have = ConvertTo-Ver ([string]$inst.DisplayVersion)
            Write-Host "Installiert:     $($inst.DisplayVersion)"
            if ($have -and $latest -and $have -ge $latest) {
                Write-Host 'Schon aktuell - uebersprungen.' -ForegroundColor Green
                continue
            }
        } else {
            Write-Host 'Installiert:     nein'
        }
        if ($Pruefen) { Write-Host 'Nur Pruefen: wuerde herunterladen und installieren.'; continue }

        # Expected SHA-256: from the release asset itself, else from SHA256SUMS.txt.
        $expected = $null
        if ($asset.digest -match '^sha256:(?<h>[0-9a-fA-F]{64})$') { $expected = $Matches.h }
        if (-not $expected) {
            $sums = $rel.assets | Where-Object { $_.name -eq 'SHA256SUMS.txt' } | Select-Object -First 1
            if ($sums) {
                $text = (Invoke-WebRequest -Uri $sums.browser_download_url -Headers $headers -UseBasicParsing).Content
                if ($text -is [byte[]]) { $text = [Text.Encoding]::UTF8.GetString($text) }
                $line = ($text -split "`r?`n") | Where-Object { $_ -match [regex]::Escape($asset.name) } | Select-Object -First 1
                if ($line -match '^(?<h>[0-9a-fA-F]{64})') { $expected = $Matches.h }
            }
        }
        if (-not $expected) { throw 'Keine SHA-256-Summe gefunden - Installation aus Sicherheitsgruenden abgebrochen.' }

        New-Item -ItemType Directory -Force -Path $dlDir | Out-Null
        $file = Join-Path $dlDir $asset.name
        $ok = (Test-Path -LiteralPath $file) -and ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -eq $expected)
        if ($ok) {
            Write-Host 'Installer liegt schon in tools\downloads und ist unveraendert.'
        } else {
            Write-Host 'Lade herunter ...'
            & curl.exe -L --fail --retry 3 -o $file $asset.browser_download_url
            if ($LASTEXITCODE -ne 0) { throw "Download fehlgeschlagen (curl $LASTEXITCODE)." }
            $actual = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
            if ($actual -ne $expected) {
                Remove-Item -LiteralPath $file -Force
                throw "SHA-256 stimmt nicht (erwartet $expected, erhalten $actual). Datei geloescht."
            }
            Write-Host 'SHA-256 stimmt.' -ForegroundColor Green
        }

        Write-Host 'Installiere ...'
        $log  = Join-Path $dlDir ("{0}-install.log" -f $tool.name)
        $args = "/i `"$file`" $($tool.installArgs) /l*v `"$log`""
        $p = Start-Process -FilePath msiexec.exe -ArgumentList $args -Wait -PassThru
        if ($p.ExitCode -in 0, 3010, 1641) {
            Write-Host "Installiert$(if ($p.ExitCode -ne 0) { ' (Neustart empfohlen)' })." -ForegroundColor Green
        } else {
            throw "msiexec Fehlercode $($p.ExitCode). Protokoll: $log"
        }
    } catch {
        Write-Host "FEHLER: $($_.Exception.Message)" -ForegroundColor Red
        $failed.Add($tool.name)
    }
}

Write-Host ''
if ($failed.Count -gt 0) {
    Write-Host ("Fehlgeschlagen: {0}" -f ($failed -join ', ')) -ForegroundColor Red
    exit 1
}
Write-Host 'Fertig.' -ForegroundColor Green
