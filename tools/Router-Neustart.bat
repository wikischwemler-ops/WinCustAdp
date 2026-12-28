@echo off
rem Startet D-Link (DIR-2660) und danach Speedport Pro per Netzwerk neu und wartet, bis das
rem Internet wieder da ist. Doppelklick genuegt; keine Administratorrechte noetig.
rem Die Datei ist eigenstaendig (PowerShell-Code steht unten drin): sie funktioniert auch
rem allein, z. B. kopiert auf den Desktop.
rem
rem   Router-Neustart.bat              startet beide Router sofort neu (keine Eingabe noetig)
rem   Router-Neustart.bat -Pruefen     Trockenlauf: nur Anmeldung testen, nichts neu starten
rem   Router-Neustart.bat -Rueckfrage  vorher "j/N" fragen
rem   Router-Neustart.bat -Zugang      Passwoerter eingeben und speichern (nur bei Bedarf)
rem   Router-Neustart.bat -NurDLink    (oder -NurSpeedport) nur einen der beiden
rem
rem Es wird mit leerem Passwort angemeldet, das Skript gibt nur Statusmeldungen aus (keine Abfragen).
rem Nur mit -Zugang koennen Passwoerter eingegeben werden; sie liegen verschluesselt unter
rem %LOCALAPPDATA%\WinCustAdp\router-zugang.json (nicht im Repository).
rem Passwoerter alternativ in %LOCALAPPDATA%\WinCustAdp\router-passwoerter.txt eintragen (Zeilen
rem dlink=... und speedport=...): Das Skript uebernimmt sie beim naechsten Lauf und loescht die Textdatei.
rem Bei Erfolg schliesst sich das Fenster selbst, bei Fehler bleibt es 60 s offen.
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$c=[IO.File]::ReadAllText('%~f0'); $i=$c.IndexOf('#PS1-'+'START#'); & ([scriptblock]::Create($c.Substring($i))) %*; exit $LASTEXITCODE"
set "RC=%ERRORLEVEL%"
if not "%RC%"=="0" (
  echo.
  echo Fenster schliesst sich in 60 Sekunden ...
  ping -n 61 127.0.0.1 >nul
)
exit /b %RC%
#PS1-START#
<#
.SYNOPSIS
  Startet erst den D-Link-Router (DIR-2660) und danach den Speedport Pro per Netzwerk neu
  und wartet, bis das Internet wieder da ist.

.DESCRIPTION
  Aufruf ueblicherweise ueber Router-Neustart.bat (Doppelklick).

  Ablauf
    1. Zugangsdaten laden (beim ersten Lauf abfragen, siehe unten).
    2. Vorpruefung: Anmeldung an beiden Routern. Scheitert eine, wird NICHTS neu gestartet.
    3. D-Link neu starten (HNAP-Aktion "Reboot"), warten bis er wieder antwortet.
    4. Speedport neu starten (Sagemcom-XMO-Aktion "reboot"), warten bis er wieder antwortet.
    5. Warten, bis das Internet wieder erreichbar ist (Ping auf 1.1.1.1 / 8.8.8.8), Ergebnis ausgeben.

  Zugangsdaten
    Standard: leeres Passwort, es gibt nie eine Abfrage. Nur mit -Zugang werden Passwoerter
    eingegeben (Eingabe verdeckt) und mit Windows-DPAPI verschluesselt
    unter %LOCALAPPDATA%\WinCustAdp\router-zugang.json abgelegt. Die Datei liegt ausserhalb des
    Repositorys, ist nur mit diesem Windows-Konto auf diesem PC lesbar und wird nie committet.
    Neu eingeben: -Zugang.

.PARAMETER Pruefen
  Trockenlauf: meldet sich an beiden Routern an und prueft, ob "Neustart" angeboten wird,
  startet aber nichts neu.
.PARAMETER Rueckfrage
  Vor dem Neustart "j/N" fragen (Standard: sofort neu starten).
.PARAMETER Zugang
  Zugangsdaten neu abfragen und speichern.
.PARAMETER NurDLink
  Nur den D-Link neu starten.
.PARAMETER NurSpeedport
  Nur den Speedport neu starten.
#>
[CmdletBinding()]
param(
    [switch]$Pruefen,
    [switch]$Rueckfrage,
    [switch]$Zugang,
    [switch]$NurDLink,
    [switch]$NurSpeedport,
    [string]$DLinkIp    = '192.168.0.1',
    [string]$SpeedportIp = '192.168.2.1',
    [string]$DLinkUser  = 'Admin',
    [string]$SpeedportUser = 'admin',
    # Nur fuer Tests: Anmeldung des Speedport als "guest" ohne Passwort (kein Neustart moeglich).
    [switch]$TestGastLogin
)

$ErrorActionPreference = 'Stop'
$ProgressPreference    = 'SilentlyContinue'

function Write-Step([string]$Text) { Write-Host ("[{0:HH:mm:ss}] {1}" -f (Get-Date), $Text) }
function Stop-Mit([string]$Text)   { Write-Host ''; Write-Host "FEHLER: $Text" -ForegroundColor Red; exit 1 }

# --- Windows PowerShell 5.1 meldet bei den Router-Antworten sonst "protocol violation" -------
[Net.ServicePointManager]::Expect100Continue = $false   # D-Link antwortet sonst mit 417
try {
    $t = [Type]::GetType('System.Net.Configuration.SettingsSectionInternal, System')
    $sec = $t.GetProperty('Section', [Reflection.BindingFlags]'Static,NonPublic').GetValue($null, $null)
    $f = $t.GetField('useUnsafeHeaderParsing', [Reflection.BindingFlags]'Instance,NonPublic')
    $f.SetValue($sec, $true)
} catch { }

# ================================================================================================
# Zugangsdaten
# ================================================================================================
$ZugangDir  = Join-Path $env:LOCALAPPDATA 'WinCustAdp'
$ZugangFile = Join-Path $ZugangDir 'router-zugang.json'

function ConvertTo-Plain([securestring]$s) {
    $b = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)
    try { [Runtime.InteropServices.Marshal]::PtrToStringBSTR($b) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b) }
}

function Save-Zugang([string]$Name, [string]$Plain) {
    $d = [ordered]@{ dlink = ''; speedport = '' }
    if (Test-Path $ZugangFile) {
        try { $o = Get-Content $ZugangFile -Raw | ConvertFrom-Json
              if ($null -ne $o.dlink) { $d.dlink = [string]$o.dlink }
              if ($null -ne $o.speedport) { $d.speedport = [string]$o.speedport } } catch { }
    }
    $d[$Name] = if ($Plain.Length) { ConvertFrom-SecureString (ConvertTo-SecureString $Plain -AsPlainText -Force) } else { '' }
    New-Item -ItemType Directory -Force -Path $ZugangDir | Out-Null
    ([pscustomobject]$d) | ConvertTo-Json | Set-Content -Path $ZugangFile -Encoding UTF8
}

$PwDatei = Join-Path $ZugangDir 'router-passwoerter.txt'

# Klartext-Datei einlesen, verschluesseln (DPAPI) und die Klartext-Datei danach loeschen.
function Import-PasswortDatei {
    if (-not (Test-Path $PwDatei)) { return }
    $v = @{}
    foreach ($line in Get-Content $PwDatei) {
        if ($line -match '^\s*(dlink|speedport)\s*=(.*)$') { $v[$Matches[1]] = $Matches[2].Trim() }
    }
    $done = $false
    foreach ($k in 'dlink', 'speedport') {
        if ($v.ContainsKey($k) -and $v[$k] -ne 'HIER-PASSWORT-EINTRAGEN') { Save-Zugang $k $v[$k]; $done = $true }
    }
    if ($done) {
        Remove-Item $PwDatei -Force
        Write-Step 'Passwoerter aus router-passwoerter.txt uebernommen, verschluesselt gespeichert, Textdatei geloescht.'
    }
}

function Get-Zugang {
    Import-PasswortDatei
    $r = @{ dlink = ''; speedport = '' }
    if ($Zugang) {
        # Nur auf ausdruecklichen Wunsch (-Zugang): Passwoerter eingeben und speichern.
        Write-Host 'Passwoerter eingeben (leer = keines; Eingabe unsichtbar).'
        $r.dlink     = ConvertTo-Plain (Read-Host "Passwort D-Link ($DLinkIp, Benutzer $DLinkUser)" -AsSecureString)
        $r.speedport = ConvertTo-Plain (Read-Host "Passwort Speedport ($SpeedportIp, Benutzer $SpeedportUser)" -AsSecureString)
        Save-Zugang 'dlink' $r.dlink; Save-Zugang 'speedport' $r.speedport
        Write-Host "Gespeichert: $ZugangFile"
    }
    elseif (Test-Path $ZugangFile) {
        try {
            $d = Get-Content $ZugangFile -Raw | ConvertFrom-Json
            foreach ($k in 'dlink', 'speedport') {
                if ($d.$k) { $r[$k] = ConvertTo-Plain (ConvertTo-SecureString $d.$k) }
            }
        } catch { }
    }
    [pscustomobject]@{ DLink = $r.dlink; Speedport = $r.speedport }
}

# Meldet an. Es gibt keine Abfragen: scheitert die Anmeldung, wird das gemeldet und abgebrochen.
function Connect-MitNachfrage([string]$Name, [string]$Key, [scriptblock]$Connect, [string]$Pass) {
    try { return @{ Conn = (& $Connect $Pass); Pass = $Pass } }
    catch {
        if ($_.Exception.Message -match 'abgelehnt') {
            throw "$($_.Exception.Message) Es ist ein Passwort noetig: einmal 'Router-Neustart.bat -Zugang' starten und es eingeben."
        }
        throw
    }
}

# ================================================================================================
# Hilfen: Hashes
# ================================================================================================
function Get-HmacMd5Hex([string]$Key, [string]$Data) {
    $h = New-Object Security.Cryptography.HMACMD5 (, [Text.Encoding]::UTF8.GetBytes($Key))
    try { -join ($h.ComputeHash([Text.Encoding]::UTF8.GetBytes($Data)) | ForEach-Object { $_.ToString('x2') }) }
    finally { $h.Dispose() }
}
function Get-Sha512Hex([string]$Text) {
    $h = [Security.Cryptography.SHA512]::Create()
    try { -join ($h.ComputeHash([Text.Encoding]::UTF8.GetBytes($Text)) | ForEach-Object { $_.ToString('x2') }) }
    finally { $h.Dispose() }
}

# ================================================================================================
# D-Link DIR-2660 (HNAP1, HMAC-MD5)
# ================================================================================================
$HnapNs = 'http://purenetworks.com/HNAP1/'

function Invoke-Hnap {
    param($Session, [string]$Ip, [string]$Action, [string]$InnerXml, [string]$PrivateKey = 'withoutloginkey')
    $uri  = '"' + $HnapNs + $Action + '"'
    $ts   = ([long]([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() % 2000000000000)).ToString()
    $auth = (Get-HmacMd5Hex $PrivateKey ($ts + $uri)).ToUpper() + ' ' + $ts
    $body = '<?xml version="1.0" encoding="utf-8"?><soap:Envelope xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xsd="http://www.w3.org/2001/XMLSchema" xmlns:soap="http://schemas.xmlsoap.org/soap/envelope/"><soap:Body>' +
            "<$Action xmlns=`"$HnapNs`">$InnerXml</$Action></soap:Body></soap:Envelope>"
    $r = Invoke-WebRequest -Uri "http://$Ip/HNAP1/" -Method Post -UseBasicParsing -TimeoutSec 15 `
            -WebSession $Session -ContentType 'text/xml; charset=utf-8' `
            -Headers @{ SOAPAction = $uri; HNAP_AUTH = $auth } -Body $body
    [xml]$r.Content
}
function Get-HnapValue($Xml, [string]$Name) {
    $n = $Xml.GetElementsByTagName($Name)
    if ($n.Count) { $n[0].InnerText } else { '' }
}

function Connect-DLink([string]$Ip, [string]$User, [string]$Password) {
    $s = New-Object Microsoft.PowerShell.Commands.WebRequestSession
    $x = Invoke-Hnap $s $Ip 'Login' "<Action>request</Action><Username>$User</Username><LoginPassword></LoginPassword><Captcha></Captcha>"
    $ch = Get-HnapValue $x 'Challenge'; $ck = Get-HnapValue $x 'Cookie'; $pk = Get-HnapValue $x 'PublicKey'
    if (-not ($ch -and $ck -and $pk)) { throw 'D-Link: unerwartete Antwort auf die Anmeldeanfrage.' }
    $priv = (Get-HmacMd5Hex ($pk + $Password) $ch).ToUpper()
    $pass = (Get-HmacMd5Hex $priv $ch).ToUpper()
    $s.Cookies.Add((New-Object Net.Cookie('uid', $ck, '/', $Ip)))
    $x = Invoke-Hnap $s $Ip 'Login' "<Action>login</Action><Username>$User</Username><LoginPassword>$pass</LoginPassword><Captcha></Captcha>" $priv
    $res = (Get-HnapValue $x 'LoginResult').ToUpper()
    if ($res -notin 'OK', 'SUCCESS') { throw "D-Link: Anmeldung abgelehnt ($res)." }
    [pscustomobject]@{ Session = $s; Ip = $Ip; Key = $priv }
}

function Test-DLinkReboot($C) {
    $x = Invoke-Hnap $C.Session $C.Ip 'GetDeviceSettings' '' $C.Key
    $actions = ($x.GetElementsByTagName('SOAPActions') | ForEach-Object { $_.InnerXml }) -join ' '
    $model = Get-HnapValue $x 'ModelName'
    [pscustomobject]@{ Model = $model; HatReboot = ($actions -match '/HNAP1/Reboot') }
}

function Send-DLinkReboot($C) {
    $x = Invoke-Hnap $C.Session $C.Ip 'Reboot' '' $C.Key
    $res = (Get-HnapValue $x 'RebootResult').ToUpper()
    if ($res -ne 'OK') { throw "D-Link: Neustart abgelehnt ($res)." }
}

# ================================================================================================
# Speedport Pro (Sagemcom XMO, /cgi/json-req, SHA-512)
# ================================================================================================
function Invoke-Xmo {
    param($C, [object[]]$Actions)
    $cnonce = [uint32](Get-Random -Minimum 1 -Maximum 2147483647)
    $id = $C.ReqIndex; $C.ReqIndex++
    $ha1  = Get-Sha512Hex ($C.User + ':' + $C.Nonce + ':' + $C.PassHash)
    $auth = Get-Sha512Hex ($ha1 + ':' + $id + ':' + $cnonce + ':JSON:/cgi/json-req')
    $req = [ordered]@{ request = [ordered]@{
        id = $id; 'session-id' = $C.SessionId; priority = $true; actions = $Actions
        cnonce = $cnonce; 'auth-key' = $auth } }
    $json = $req | ConvertTo-Json -Depth 10 -Compress
    $r = Invoke-WebRequest -Uri "http://$($C.Ip)/cgi/json-req" -Method Post -UseBasicParsing -TimeoutSec 20 `
            -ContentType 'application/x-www-form-urlencoded; charset=UTF-8' `
            -Body ('req=' + [Uri]::EscapeDataString($json))
    $r.Content | ConvertFrom-Json
}

function Connect-Speedport([string]$Ip, [string]$User, [string]$Password) {
    $C = [pscustomobject]@{ Ip = $Ip; User = $User; PassHash = (Get-Sha512Hex $Password)
                            Nonce = ''; SessionId = 0; ReqIndex = 0 }
    $login = [ordered]@{ id = 0; method = 'logIn'; parameters = [ordered]@{
        user = $User; persistent = 'true'
        'session-options' = [ordered]@{
            nss = @([ordered]@{ name = 'gtw'; uri = 'http://sagemcom.com/gateway-data' })
            'context-flags' = [ordered]@{ 'get-content-name' = $true; 'local-time' = $true }
            'capability-depth' = 2
            'capability-flags' = [ordered]@{ name = $true; 'default-value' = $false; restriction = $true; description = $false }
            'time-format' = 'ISO_8601'
            'write-only-string' = '_XMO_WRITE_ONLY_'
            'undefined-write-only-string' = '_XMO_UNDEFINED_WRITE_ONLY_'
        } } }
    $resp = Invoke-Xmo $C @($login)
    $act  = $resp.reply.actions | Select-Object -First 1
    $cb   = $act.callbacks | Select-Object -First 1
    # 16777239 = XMO_NO_ERR (Aktion ok); 16777216 = XMO_REQUEST_NO_ERR (Anfrage ok)
    if (-not $act -or $act.error.code -ne 16777239 -or -not $cb) {
        $code = if ($act) { $act.error.code } else { $resp.reply.error.code }
        throw "Speedport: Anmeldung abgelehnt (Code $code)."
    }
    $C.SessionId = [string]$cb.parameters.id
    $C.Nonce     = [string]$cb.parameters.nonce
    $C
}

function Disconnect-Speedport($C) {
    try { Invoke-Xmo $C @([ordered]@{ id = 0; method = 'logOut' }) | Out-Null } catch { }
}

function Send-SpeedportReboot($C) {
    $a = [ordered]@{ id = 0; method = 'reboot'; xpath = 'Device'; parameters = [ordered]@{ source = 'GUI' } }
    try { $resp = Invoke-Xmo $C @($a) }
    catch {
        # Das Geraet kann die Verbindung schon beim Neustart schliessen: das gilt als Erfolg.
        Write-Step 'Speedport hat die Verbindung beim Neustart beendet (normal).'
        return
    }
    if ($resp.reply.error.code -ne 16777216) {
        throw "Speedport: Neustart abgelehnt (Code $($resp.reply.error.code))."
    }
}

# ================================================================================================
# Warten
# ================================================================================================
function Test-Ping([string]$Ip) {
    $p = New-Object Net.NetworkInformation.Ping
    try { ($p.Send($Ip, 1500)).Status -eq 'Success' } catch { $false } finally { $p.Dispose() }
}
function Wait-Neustart([string]$Name, [string]$Ip, [int]$MaxHoch = 300) {
    Write-Step "Warte, bis $Name ($Ip) herunterfaehrt ..."
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while ((Test-Ping $Ip) -and $sw.Elapsed.TotalSeconds -lt 60) { Start-Sleep -Seconds 1 }
    if (Test-Ping $Ip) { Write-Step "$Name antwortet weiter - Neustart evtl. nicht gestartet; warte trotzdem." }
    else { Write-Step "$Name ist aus. Warte auf Wiederkehr ..." }
    $sw.Restart()
    while ($sw.Elapsed.TotalSeconds -lt $MaxHoch) {
        if (Test-Ping $Ip) { Write-Step ("$Name ist wieder erreichbar (nach {0:n0} s)." -f $sw.Elapsed.TotalSeconds); return $true }
        Start-Sleep -Seconds 2
    }
    Write-Step "$Name ist nach $MaxHoch s nicht wieder erreichbar."
    return $false
}
function Wait-Internet([int]$Max = 420) {
    Write-Step 'Warte auf Internet (Ping 1.1.1.1 / 8.8.8.8) ...'
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalSeconds -lt $Max) {
        if ((Test-Ping '1.1.1.1') -or (Test-Ping '8.8.8.8')) { return [int]$sw.Elapsed.TotalSeconds }
        Start-Sleep -Seconds 3
    }
    return -1
}

# ================================================================================================
# Ablauf
# ================================================================================================
Write-Host ''
Write-Host '=== Router-Neustart: D-Link, danach Speedport ===' -ForegroundColor Cyan
if ($Pruefen) { Write-Host '(Trockenlauf: es wird nichts neu gestartet)' -ForegroundColor Yellow }

$tuDLink = -not $NurSpeedport
$tuSpeed = -not $NurDLink

# --- 1. Vorpruefung -----------------------------------------------------------------------------
$spUser = $SpeedportUser; $spPass = ''; $dlPass = ''
if ($TestGastLogin) { $spUser = 'guest'; $spPass = ''; $tuDLink = $false }
else {
    $z = Get-Zugang
    $dlPass = $z.DLink; $spPass = $z.Speedport
}

try {
    if ($tuDLink) {
        Write-Step "Pruefe Anmeldung am D-Link ($DLinkIp) ..."
        $r = Connect-MitNachfrage 'D-Link' 'dlink' { param($pw) Connect-DLink $DLinkIp $DLinkUser $pw } $dlPass
        $dl = $r.Conn; $dlPass = $r.Pass
        $info = Test-DLinkReboot $dl
        if (-not $info.HatReboot) { throw 'D-Link bietet die Aktion "Reboot" nicht an.' }
        Write-Step "D-Link ok: $($info.Model), Neustart verfuegbar."
    }
    if ($tuSpeed) {
        Write-Step "Pruefe Anmeldung am Speedport ($SpeedportIp) ..."
        if ($TestGastLogin) { $sp = Connect-Speedport $SpeedportIp $spUser $spPass }
        else {
            $r = Connect-MitNachfrage 'Speedport' 'speedport' { param($pw) Connect-Speedport $SpeedportIp $SpeedportUser $pw } $spPass
            $sp = $r.Conn; $spPass = $r.Pass
        }
        Write-Step "Speedport ok: angemeldet als $spUser."
        Disconnect-Speedport $sp
    }
} catch { Stop-Mit $_.Exception.Message }

if ($Pruefen -or $TestGastLogin) {
    Write-Host ''
    Write-Host 'Trockenlauf fertig: beide Anmeldungen funktionieren, nichts wurde neu gestartet.' -ForegroundColor Green
    exit 0
}

# --- 2. Rueckfrage ------------------------------------------------------------------------------
if ($Rueckfrage) {
    Write-Host ''
    Write-Host 'Das Internet ist dabei einige Minuten unterbrochen (WLAN-Verbindung bricht kurz ab).'
    $a = Read-Host 'Jetzt neu starten? (j/N)'
    if ($a -notmatch '^[jJyY]') { Write-Host 'Abgebrochen.'; exit 0 }
}

$ok = $true
# --- 3. D-Link ----------------------------------------------------------------------------------
if ($tuDLink) {
    try {
        Write-Step 'Starte D-Link neu ...'
        Send-DLinkReboot $dl
        if (-not (Wait-Neustart 'D-Link' $DLinkIp 300)) { $ok = $false }
        else { Start-Sleep -Seconds 10 }   # WLAN/DHCP des PCs kurz Zeit geben
    } catch { Write-Host "FEHLER: $($_.Exception.Message)" -ForegroundColor Red; $ok = $false }
}

# --- 4. Speedport -------------------------------------------------------------------------------
if ($tuSpeed) {
    try {
        # Nach dem D-Link-Neustart ist der Speedport erst wieder erreichbar, wenn der PC neu verbunden ist.
        $sw = [Diagnostics.Stopwatch]::StartNew()
        while (-not (Test-Ping $SpeedportIp) -and $sw.Elapsed.TotalSeconds -lt 120) { Start-Sleep -Seconds 2 }
        if (-not (Test-Ping $SpeedportIp)) { throw "Speedport ($SpeedportIp) nicht erreichbar." }
        Write-Step 'Starte Speedport neu ...'
        $sp = Connect-Speedport $SpeedportIp $SpeedportUser $spPass
        Send-SpeedportReboot $sp
        if (-not (Wait-Neustart 'Speedport' $SpeedportIp 420)) { $ok = $false }
    } catch { Write-Host "FEHLER: $($_.Exception.Message)" -ForegroundColor Red; $ok = $false }
}

# --- 5. Internet --------------------------------------------------------------------------------
$sek = Wait-Internet 420
Write-Host ''
if ($sek -ge 0 -and $ok) {
    Write-Host "FERTIG: Beide Router laufen wieder, Internet ist da (nach $sek s)." -ForegroundColor Green
    exit 0
} elseif ($sek -ge 0) {
    Write-Host "Internet ist da (nach $sek s), aber ein Schritt hatte Probleme (siehe oben)." -ForegroundColor Yellow
    exit 2
} else {
    Write-Host 'Internet ist nach 7 Minuten noch nicht wieder da. Router-Lampen pruefen, ggf. Speedport-Anmeldung der Leitung abwarten.' -ForegroundColor Red
    exit 3
}
