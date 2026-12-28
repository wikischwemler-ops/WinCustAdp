# WinCustAdp

One-Click-Anpassungen für Windows 11.

## Ausführen

**Doppelklick auf `Customize.cmd`** – fertig.

Das Skript fordert Admin-Rechte an, sichert die betroffenen Registry-Schlüssel, importiert alle Registry-Tweaks, führt alle Skripte aus und startet den Explorer neu.

Optionen (über PowerShell):

```powershell
.\Customize.ps1 -WhatIf              # nur anzeigen, nichts ändern
.\Customize.ps1 -NoRestartExplorer   # Explorer nicht neu starten
.\Customize.ps1 -NoPause             # am Ende nicht auf Enter warten
```

## Struktur

```
WinCustAdp/
├── Customize.cmd   One-Click-Starter (Doppelklick)
├── Customize.ps1   Master-Skript, führt alles aus
├── registry/       .reg-Dateien, eine Funktion pro Datei
├── scripts/        .ps1-Dateien für alles, was .reg nicht kann
├── config/         Listen für die Skripte, z. B. zu entfernende Apps
├── live-hintergrund/ Animierter Desktop-Hintergrund und Sperrbildschirm-Bild
├── manual/         Skripte zum einzelnen Ausführen per Doppelklick (nicht in Customize)
├── tools/          Hilfen fürs Repo selbst (nicht von Customize.ps1 ausgeführt); tools-installieren.bat + tools.json laden und installieren Git, Notepad++, Opera und die Craft-Tools
├── .githooks/      Prüfung der Branch-Namen beim Push
├── .github/        GitHub-Ruleset für Branch-Namen
├── backups/        (automatisch) Registry-Sicherung pro Lauf
└── logs/           (automatisch) Protokoll pro Lauf
```

Reihenfolge: zuerst alle `registry/*.reg`, dann alle `scripts/*.ps1`, jeweils alphabetisch.
Dateien, die mit `_` beginnen, werden übersprungen (Vorlagen oder deaktivierte Tweaks).

## Neuen Tweak hinzufügen

**Registry:** `registry/_Template.reg` kopieren und nach Funktion benennen:
`<Bereich>-<Funktion>-<Zustand>.reg`, z. B. `Taskbar-Widgets-Off.reg`.
In jede Datei gehört ein Kommentar, was sie tut und wie man es rückgängig macht.

**Skript:** `scripts/_Template.ps1` kopieren, z. B. `Apps-RemoveBloatware.ps1`.

Einen Tweak deaktivieren: Datei mit `_` davor umbenennen.

## Enthaltene Tweaks

| Datei | Wirkung |
|---|---|
| `Explorer-AutoSuggest-Off.reg` | Keine Vorschlagsliste in der Adressleiste / im Ausführen-Dialog |
| `Explorer-InlineAutoComplete-Off.reg` | Keine Inline-Vervollständigung von Pfaden beim Tippen |
| `Explorer-ClassicContextMenu-On.reg` | Rechtsklick zeigt sofort das klassische, vollständige Kontextmenü |
| `Explorer-NewTextDocument-On.reg` | Rechtsklick → Neu → *Textdokument* wieder da (fehlt, wenn Notepad nicht installiert ist) |
| `Start-AppList-Clean.reg` | Startmenü: schlichte alphabetische App-Liste statt Kategorie-Kacheln, ohne „Zuletzt hinzugefügt“, Empfehlungen und Konto-Hinweise |
| `Gaming-GameBar-Off.reg` | Game Bar / Spielaufzeichnung aus; kein Microsoft-Store-Fenster „ms-gamingoverlay“ mehr beim Start von Spielen (z. B. Zwift), nachdem `Apps-Remove.ps1` die Xbox Game Bar entfernt hat |
| `Opera-PopupBlocker-On.reg` | Opera: uBlock Origin blendet Cookie-Banner, Newsletter- und Rabatt-Popups aus (Filterlisten per Richtlinie; uBlock Origin einmal installieren, siehe unten) |
| `Search-Web-Off.reg` | Suche ohne Web-/Bing-Ergebnisse |
| `Search-Policy-AppsSettingsOnly.reg` | Richtlinien für alle Benutzer: keine Web-, Bing- und Microsoft-Store-Treffer, keine Vorschläge, keine Cloud-Inhalte, keine Suchhighlights, kein Standort, kein Cortana/Copilot in der Suche. Wirkt nach Ab- und Anmelden. |
| `Search-Permissions.reg` | *Suchberechtigungen*: SafeSearch aus, keine Cloud-Treffer (Microsoft-/Geschäftskonto), kein Suchverlauf, keine Suchhighlights |
| `Search-Indexing-Classic.reg` | *Windows durchsuchen*: Indizierung „Klassisch“ (nur Bibliotheken und Desktop), Energieeinstellungen beim Indizieren ignorieren |
| `Search-Indexer-Off.reg` | Windows-Suchdienst (Indizierung) aus: Taskleisten-Suche findet nur noch Apps und Einstellungen, keine Dateien |

Die Suche findet danach nur noch Apps und Einstellungen. Die Suche im Explorer-Ordner funktioniert weiter, ist ohne Index aber langsamer; auch die Outlook-Suche kann langsamer werden. Wieder einschalten (als Admin): `sc config WSearch start= delayed-auto` und `sc start WSearch`. (Nur einzelne Ordner aus dem Index zu nehmen geht per Registry nicht zuverlässig: Die Richtlinie *PreventIndexingCertainPaths* wird vom Suchdienst ignoriert, getestet unter 25H2.)

## Opera ohne Cookie-Banner, Popups und Split Screen

**Doppelklick auf `manual/Opera-PopupBlocker.cmd`** – jederzeit wiederholbar. Schaltet *Split Screen* ab (zwei Tabs nebeneinander in einem Fenster, auch nicht mehr per Tab-Ziehen; über `manual/opera_prefs.py`, braucht Python), setzt die Filterlisten von uBlock Origin per Richtlinie (Standardlisten, EasyList Germany, Cookie-Hinweise, Newsletter, Overlays, sonstige Störer) und startet Opera neu. Fehlt uBlock Origin noch, öffnet sich die Seite im Opera-Add-on-Store: einmal „Zu Opera hinzufügen“ klicken, Opera neu starten.

Cookie-Banner werden nur ausgeblendet, nichts wird akzeptiert. Funktioniert eine Seite danach nicht richtig: uBlock-Symbol → großer Schalter, dann gilt für diese Seite keine Filterung.

## Eigene Startseite für Opera (`opera-startseite/`)

![Eigene Opera-Startseite mit Platinen-Hintergrund, Uhr, Suche und Kacheln](docs/images/opera-startseite.png)

Neuer Tab ohne Werbung: Uhr, Google-Suche (Adressen wie `192.168.0.1` öffnen direkt) und deine Kacheln in Gruppen; bei Geräten im Heimnetz zeigt ein Punkt, ob sie erreichbar sind.

Unten auf der Seite löscht **🧹 Verlauf löschen** (nach einer Rückfrage) den ganzen Browserverlauf, also die Liste HISTORY in der Adressleiste. Anmeldungen und Cookies bleiben. Die Google-Suchvorschläge beim Tippen (SUGGESTIONS) schaltet `manual/Opera-Startseite.cmd` ab (`search.suggest_enabled`).

Einrichten: **Doppelklick auf `manual/Opera-StartseiteBeimStart.cmd`**, danach Opera über Startmenü oder Desktop starten. Trägt in alle Opera-Verknüpfungen (Startmenü, Desktop, Taskleiste) die Seite als Startadresse und die Erweiterung aus `opera-startseite` ein (`--load-extension`). Die Erweiterung ersetzt jeden neuen Tab (Strg+T, „+“) durch die eigene Seite, weil Opera den Neuen Tab offiziell nicht übernehmen lässt. Tabs der letzten Sitzung kommen trotzdem wieder. Rückgängig: `manual\Opera-StartseiteBeimStart.cmd -Undo`. Gilt nicht, wenn Opera über einen Link aus einem anderen Programm startet; dann kommt Operas eigener Neuer Tab. Auch wenn Opera über einen angeklickten Link startet (Mail, Chat, anderes Programm), lädt es die Erweiterung: das Skript trägt sie zusätzlich in den Link-Befehl `OperaStable` in der Registry ein (HKCU). Nach einem Opera-Update, das diesen Befehl zurücksetzt, das Skript erneut starten.

Operas eigene Kacheln (Speed Dial mit Partnerwerbung wie Temu, Booking, OTTO) ganz aus: Die Einstellung `startpage.hide_speeddial` ist geschützt und lässt sich nicht in die Datei `Preferences` schreiben. Gesetzt wurde sie über Operas Einstellungsseite (`chrome.settingsPrivate`, Opera mit `--remote-debugging-port` gestartet).

Kacheln ändern: [`opera-startseite/tiles.js`](opera-startseite/tiles.js) bearbeiten, dann neuen Tab öffnen.

## Live-Hintergrund (`live-hintergrund/`)
![Animierter Elektronik-Hintergrund: Chip mit leuchtenden Leiterbahnen](docs/images/live-hintergrund.png)
*Animierter Desktop-Hintergrund: Lichtimpulse laufen vom Chip nach außen.*
- **An:** Doppelklick auf `manual/Live-Hintergrund.cmd`. Ein randloses Chrome-Fenster zeigt `live-hintergrund/index.html` hinter den Desktop-Symbolen. Nur Hauptbildschirm, braucht Google Chrome, sonst nichts zu installieren.
- **Aus:** `manual/Live-Hintergrund-Aus.cmd` stellt das normale Hintergrundbild wieder her.
- **Sperrbildschirm:** `manual/Sperrbildschirm.cmd` setzt `live-hintergrund/hintergrund.png` (2560×1440) als Standbild; Windows erlaubt dort keine Animation. Das vorherige Bild wird nicht gesichert; ändern unter Einstellungen › Personalisierung › Sperrbildschirm.
Nach einer Neuanmeldung neu starten (kein Autostart). Das Chrome-Fenster läuft dauerhaft mit und braucht etwas Leistung.
## Opera-Einstellungen und Kacheln zwischen PCs abgleichen (`manual/`)
Das Repo ist die Quelle: Auf dem Referenz-PC liest `manual/Opera-Export.cmd` aus Opera die **Speed-Dial-Kacheln** ([`config/opera-speeddial.json`](config/opera-speeddial.json)), die **Lesezeichenleiste** ([`config/opera-bookmarks.json`](config/opera-bookmarks.json)) und einige Startseiten-/Adressleisten-Einstellungen ([`config/opera-prefs.json`](config/opera-prefs.json)), zeigt die Änderungen und fragt, ob sie auf den aktuellen Branch committet und gepusht werden (nie auf `main`). Opera darf dabei offen bleiben. Auf dem anderen PC holt `manual/Opera-Sync-Import.cmd` den Stand per `git pull` und fügt fehlende Kacheln, Lesezeichen und Einstellungen in Opera ein. Dazu fragt es, ob Opera geschlossen werden darf (Tabs kommen wieder), sichert die Profildateien (`*.wincustadp.bak`) und löscht nichts. `Opera-Sync-Import.cmd replace` setzt die Kacheln genau in der Reihenfolge der Liste (eigene Zusatzkacheln stehen dahinter). Beide brauchen Python (installiert `cryptography` bei Bedarf), keine Admin-Rechte.
Nicht enthalten: Passwörter, Cookies, Anmeldungen, Verlauf, Tokens, Erweiterungsdaten. Partnerwerbe-Kacheln werden nicht exportiert. Startseite und Neuer Tab (`Secure Preferences`) lassen sich nicht sauber schreiben und kommen weiter über die Verknüpfungs-Skripte (`Opera-Google-Start.ps1`, `Opera-StartseiteBeimStart.cmd`).
Grenzen: Der Abgleich läuft nur in eine Richtung (Referenz-PC → Repo → anderer PC) und nur auf Knopfdruck. Löschungen und Änderungen am Zielrechner wandern nicht zurück. Für echten Dauer-Abgleich in beide Richtungen ist **Opera Sync** (Opera-Konto, Einstellungen → Synchronisierung) die richtige Lösung für Lesezeichen und Speed Dial; das Repo-Skript ergänzt das nur für Dinge, die Opera Sync nicht liefert (Werbe-Aus-Einstellungen, eigene Startseite, reproduzierbare Einrichtung auf einem frischen PC).
## Tools installieren (`tools/`)
**Doppelklick auf `tools/tools-installieren.bat`** lädt die Tools aus [`tools/tools.json`](tools/tools.json) und startet die Installer **nacheinander** (jeder wartet auf den vorigen): 7-Zip, .NET-Desktop-Runtime, Git, Git Extensions, Notepad++, Opera, ScreenCraft, YT MPx Loader sowie WordCraft, DeckCraft, VectorCraft, GridCraft und PDFCraft (`storytold/…`). Von GitHub kommt jeweils das **neueste Release** als Windows-64-Bit-Installer, sonst die offizielle Download-Adresse. Geprüft wird die SHA-256-Summe des Releases, bei `.exe`-Installern zusätzlich die Digitalsignatur (eigene Programme ohne Signatur nur mit geprüfter SHA-256-Summe). Braucht Admin-Rechte und fragt sie selbst an. Die Installer liegen danach in `tools/downloads/` (nicht im Git), die Installationsprotokolle auch.
**Logik je Tool:** nicht installiert → installieren; gleiche (oder neuere) Version installiert → nichts tun; neuere Version verfügbar → aktualisieren. Bei festen Adressen ohne Versionsangabe (z. B. Opera) wird die Version aus der heruntergeladenen Datei gelesen und erst dann verglichen.
**Ein Tool bricht die Reihe nie ab.** Ist ein Link **nicht erreichbar** (kein Netz, Seite weg, GitHub-Anfragelimit, Download bricht ab), wird das Tool **übersprungen – kein Fehler**. Echte Probleme (falsche SHA-256-Summe, ungültige Signatur, Installer scheitert oder braucht länger als `timeoutMinutes`, Standard 20) werden als Fehler gemeldet, die Reihe geht trotzdem weiter. Am Ende steht ein **HTML-Bericht** in `logs/tools-installieren-<Datum>.html` (Ergebnis je Tool, Versionen, Protokoll), der sich im Browser öffnet. Der Rückgabewert ist nur bei echten Fehlern ungleich 0. GitHub erlaubt ohne Anmeldung 60 Abfragen pro Stunde (ein Lauf braucht etwa 12); mit der Umgebungsvariable `GITHUB_TOKEN` sind es 5000.
Ein Eintrag in `tools.json` hat `source` (`github` mit `repo` und `asset` als Regex auf den Dateinamen, oder `url`), `installArgs` und `displayName` (erkennt die installierte Version). Ein neues Tool ist ein neuer Eintrag, die Beschreibung aller Felder steht in der Datei. Standard ist eine stille Installation (`/qn` bei `.msi`); wer den Installationsassistenten sehen will, nimmt die Argumente aus `installArgs` heraus.
```powershell
tools\tools-installieren.bat -Pruefen                  # nur anzeigen: Version, Größe, installiert ja/nein
tools\tools-installieren.bat -Nur wordcraft,gridcraft   # nur diese Tools
```
Fremde Programme liegen nicht im Repo. Wer TreeSizeFree, mp3_tag und AnyDesk mit nach `C:\tools` kopieren lassen will, legt sie selbst als Ordner `TreeSizeFree`, `mp3_tag` und `anydesk` in `tools/` (nicht im Git); fehlen sie, wird der Schritt übersprungen.

Die SHA-256-Summe stammt vom GitHub-Release selbst und schützt vor einem beschädigten Download, nicht vor einem manipulierten Release.
## Router neu starten (`tools/Router-Neustart.bat`)
**Doppelklick auf `tools/Router-Neustart.bat`** startet erst den D-Link (DIR-2660, `192.168.0.1`), danach den Speedport Pro (`192.168.2.1`) über das Netzwerk neu und wartet per Ping, bis das Internet wieder da ist (Ergebnis in grün/gelb/rot). Vorher wird die Anmeldung an **beiden** Routern geprüft: Scheitert eine, wird nichts neu gestartet. Das Internet ist dabei einige Minuten unterbrochen.

Das Skript gibt nur Statusmeldungen aus und fragt nie etwas ab (keine Rückfrage, keine Tastenpause). Es meldet sich mit leerem Passwort an; hat ein Router eins, einmal `tools\Router-Neustart.bat -Zugang` starten: Das Passwort wird mit Windows-DPAPI verschlüsselt unter `%LOCALAPPDATA%\WinCustAdp\router-zugang.json` abgelegt, also außerhalb des Repos und nur mit diesem Windows-Konto lesbar. Alternativ die Passwörter in `%LOCALAPPDATA%\WinCustAdp\router-passwoerter.txt` eintragen (`dlink=…`, `speedport=…`): Beim nächsten Lauf werden sie verschlüsselt und die Textdatei wird gelöscht. Bei Erfolg schließt sich das Fenster selbst, bei einem Fehler bleibt es 60 Sekunden offen.

```
tools\Router-Neustart.bat -Pruefen       # Trockenlauf: nur Anmeldung testen, nichts neu starten
tools\Router-Neustart.bat -Rueckfrage    # vorher "j/N" fragen
tools\Router-Neustart.bat -Zugang        # Passwörter eingeben und speichern
tools\Router-Neustart.bat -NurDLink      # oder -NurSpeedport
```

Technik: D-Link über HNAP1 (HMAC-MD5-Anmeldung, Aktion `Reboot`), Speedport über die Sagemcom-Schnittstelle `/cgi/json-req` (SHA-512-Anmeldung, Aktion `reboot`). Benutzer: `Admin` (D-Link) und `admin` (Speedport). Andere IPs per `-DLinkIp` / `-SpeedportIp`.

## Apps entfernen

`scripts/Apps-Remove.ps1` entfernt alle Apps aus [`config/apps-remove.json`](config/apps-remove.json) – für alle Benutzer und aus dem Windows-Abbild, damit sie für neue Benutzer nicht wiederkommen. Nicht installierte Apps werden übersprungen.

App hinzufügen: Paketnamen in die Liste `remove` eintragen. Namen finden:

```powershell
Get-AppxPackage | Where-Object { -not $_.IsFramework } | Select-Object Name | Sort-Object Name
```

Platzhalter sind erlaubt, z. B. `"Microsoft.Xbox*"`. Einzeln testen (als Admin): `.\scripts\Apps-Remove.ps1 -WhatIf`

Entfernte Apps lassen sich über den Microsoft Store neu installieren.

### Leistung & USB (`scripts/`, läuft automatisch in `Customize.cmd`)

`Customize.cmd` ist die Ein-Klick-Lösung nach einer Neuinstallation: Registry, Apps entfernen und zusätzlich

- `Usb-VBoxUSBMon-Off.ps1`: VirtualBox-USB-Filtertreiber aus (Maus-/Tastaturverzögerung),
- `Usb-PowerSaving-Off.ps1`: USB-, Maus-, Tastatur- und Bluetooth-Energiesparen dauerhaft aus, am Netz **und** im Akkubetrieb; ein Startup-Task setzt es nach jedem Neustart erneut (gegen Maus-Hänger),
- `Defender-CpuLimit.ps1`: Defender-Scans höchstens 10 % CPU, niedrige Priorität, nur im Leerlauf,
- `Power-MaxPerformance.ps1`: am Netzteil maximale Leistung, kein Standby, USB und Geräte nie abschalten.
- `Desktop-Shortcuts.ps1`: Desktop-Symbole für Opera, GridCraft, WordCraft, DeckCraft, ScreenCraft (nur wenn installiert und noch keins da ist) sowie `Herunterfahren.bat`, `Neustart.bat` und `Opera-Verlauf-loeschen.bat`,
- `Opera-Google-Start.ps1`: Opera startet mit google.de und kopiert die Erweiterung `opera-google-newtab` nach `C:\tools` (jeder neue Tab soll google.de öffnen; `--load-extension` ist in einem Testprofil nicht angesprungen, also nach dem Opera-Neustart prüfen),
- `Search-CpuLimit.ps1`: Windows-Suche (SearchIndexer, SearchProtocolHost, SearchFilterHost) hart auf 5 % CPU begrenzt (Startup-Task mit Job-Object, Kopie in `%ProgramData%\WinCustAdp`) plus Idle-CPU- und sehr niedrige I/O-Priorität,

Die Skripte in `manual/` (Edge entfernen, Opera-Startseite …) bleiben bewusst einzeln, weil sie von Vorbedingungen abhängen.

## Manuelle Skripte (`manual/`)

Diese Skripte führt `Customize.cmd` **nicht** aus. Jedes wird einzeln per Doppelklick auf seine `.cmd`-Datei gestartet, fragt bei Bedarf nach Admin-Rechten und lässt das Fenster offen, bis du Enter drückst.

| Starter | Wirkung |
|---|---|
| `Edge-Remove.cmd` | Deinstalliert Microsoft Edge samt Autostart und Verknüpfungen und sperrt die Neuinstallation über Edge Update. WebView2 bleibt (brauchen Windows und viele Apps). |
| `Apps-Remove.cmd` | Entfernt die Apps aus `config/apps-remove.json` – wie in Customize, nur einzeln. |
| `Usb-VBoxUSBMon-Off.cmd` | Schaltet den VirtualBox-USB-Filtertreiber `VBoxUSBMon` ab (Starttyp „deaktiviert“, Treiber wird gestoppt). Der Filter sitzt im Weg jedes USB-Geräts und kann Maus, Tastatur oder Headset verzögern, auch wenn VirtualBox nicht läuft. Nicht nutzen, wenn du USB-Geräte in VirtualBox brauchst; rückgängig: `sc.exe config VBoxUSBMon start= demand`. Läuft auch automatisch in `Customize.cmd`; dieser Starter ist nur zum einzelnen Ausführen. |
| `Usb-PowerSaving-Off.cmd` | Schaltet Energiesparen für USB und Eingabegeräte dauerhaft ab: „Selektives USB-Energiesparen“ und USB-3-Link-Energiesparen in **allen** Energieplänen aus (Netz und Akku), treiberweit `DisableSelectiveSuspend = 1`, bei Maus/Tastatur/HID, USB-Hubs und Bluetooth „Computer kann das Gerät ausschalten“ aus sowie die Geräte-Flags für Idle/Suspend auf 0. Der Startup-Task `WinCustAdp-UsbPowerSaving-Off` (SYSTEM, Kopie in `%ProgramData%\WinCustAdp`) setzt die Geräte-Einstellungen bei jedem Start erneut, weil Windows-Updates und neue Geräte sie zurücksetzen. Neustart empfohlen. Rückgängig: siehe Kopf von `scripts/Usb-PowerSaving-Off.ps1`. Läuft auch automatisch in `Customize.cmd`. |
| `Mouse-Diagnose.cmd` | Diagnose bei Maus-Verzögerung, ändert nichts: Maus-Typ (USB, Empfänger, Bluetooth), Geräte mit Fehlern, Stand des USB-Energiesparens, Fehler der letzten 3 Tage (USB, HID, Bluetooth, Grafik, Hardware), CPU-Spitzenreiter sowie Interrupt- und DPC-Last über 5 Sekunden. Am besten starten, während die Maus hängt. Ergebnis: `logs\mouse-diagnose-<Zeit>.txt`, öffnet sich im Editor. |
| `Usb-Filter-Check.cmd` | Zeigt jeden Treiber zwischen Maus/Tastatur und Windows, ändert nichts: Klassenfilter (Mouse, Keyboard, HID, USB), den kompletten Treiberstapel jeder Maus/Tastatur bis zum USB-Controller mit Geräte-Filtern, Hersteller und Signatur jedes Filters, alle laufenden Nicht-Microsoft-Kerneltreiber, bekannte USB-Mitschnitt- und Umleitungstreiber (USBPcap, VirtualBox, VMware, usbipd, HidHide …) sowie laufende Programme, die Maus-Hooks setzen könnten. Ergebnis: `logs\usb-filter-check-<Zeit>.txt`. |
| `Dock-Check.cmd` | Prüft Dock und USB-Baum, ändert nichts: kompletter Baum ab jedem USB-Controller mit Hersteller, VID:PID und Firmware-Revision jedes Hubs, Geräte mit Fehlern samt Problemcode und Anschlussort, Thunderbolt- und Dock-Geräte, wann Hubs/Empfänger zuletzt ab- und angemeldet wurden sowie USB-/Thunderbolt-Fehler der letzten 7 Tage. Ergebnis: `logs\dock-check-<Zeit>.txt`. |
| `Power-MaxPerformance.cmd` | Alles auf maximale Leistung am Netzteil: Energiesparplan „Ultimativ“ (sonst „Höchstleistung“), CPU 100 %, Boost aggressiv, kein Standby/Ruhezustand, Display und Festplatte gehen nie aus, Deckel zu = nichts, USB-Energiesparen und PCIe-Link-Sparen aus, WLAN auf Höchstleistung, bei allen Geräten „Computer darf Gerät ausschalten“ aus. Nur Netzbetrieb (Akku bleibt unverändert), Sicherung des alten Plans in `backups/`. Mehr Wärme und Lüfterlärm. Läuft auch automatisch in `Customize.cmd`; dieser Starter ist nur zum einzelnen Ausführen. |
| `Live-Hintergrund.cmd` / `Live-Hintergrund-Aus.cmd` | Animierten Desktop-Hintergrund starten / beenden. Ohne Admin-Rechte. |
| `Sperrbildschirm.cmd` | Elektronik-Bild als Sperrbildschirm setzen. Ohne Admin-Rechte. |
| `Defender-CpuLimit.cmd` | Begrenzt Defender-Scans auf 10 % CPU, niedrige Priorität, nur im Leerlauf. Der Echtzeitschutz bleibt unverändert. Rückgängig: `Set-MpPreference -ScanAvgCPULoadFactor 50 -EnableLowCpuPriority $false`. Läuft auch automatisch in `Customize.cmd`; dieser Starter ist nur zum einzelnen Ausführen. |
| `Search-CpuLimit.cmd` | Begrenzt die Windows-Suche hart auf 5 % CPU (Job-Object-Cap per Startup-Task `WinCustAdp-SearchCpuCap`) und setzt Idle-/I/O-Priorität per Image File Execution Options. Der Index dauert dadurch länger. Rückgängig: Task löschen und die `PerfOptions`-Schlüssel der drei Search-EXEs entfernen. Läuft auch automatisch in `Customize.cmd`. |
| `Avira-Remove.cmd` | Deinstalliert alle Avira-Produkte, damit nur Microsoft Defender schützt, und prüft danach, dass der Defender-Echtzeitschutz an ist. Läuft **nicht** in `Customize.cmd`. |
| `Start-AppList.cmd` | Startmenü nur mit schlichter App-Liste (ohne Kategorien, „Zuletzt hinzugefügt“, Empfehlungen); lädt das Startmenü sofort neu. Ohne Admin-Rechte. |
| `Opera-Startseite.cmd` | Opera-Startseite ohne Werbung, nur eigene Kacheln: verschiebt Partner-Kacheln (Booking, Temu, OTTO, TUI, AliExpress …) in den Papierkorb, damit Opera sie nicht wieder anlegt, schaltet Werbebenachrichtigungen, Vorschläge, Shopping-Deals und „akzeptable Werbung“ ab und legt die Kacheln aus [`config/opera-speeddial.json`](config/opera-speeddial.json) in dieser Reihenfolge an (selbst angelegte bleiben dahinter). Schließt und startet Opera neu, braucht Python (installiert `cryptography` bei Bedarf). Ohne Admin-Rechte. |
| `OperaCleanUp.bat` | Opera schlank machen, standalone (nur PowerShell, kein Python, keine Admin-Rechte): schliesst Opera, sichert `Preferences`, `Secure Preferences` und `Local State` nach `%USERPROFILE%\OperaCleanUp-Backup\<Zeit>\`, deaktiviert die in [`config/opera-cleanup.json`](config/opera-cleanup.json) genannten Erweiterungen (Rich Hints Agent, Continue On Support, G App Launcher, Browser Operator, Opera AI, Web AI, Opera One Obsidian, Opera Shopping, NetMonitor, Opera-Werbeblocker …; uBlock Origin bleibt), schaltet Uebersetzer, Vorschlaege und Kampagnen aus (KI, Sidebar, Shopping, Wallet nur, wenn der Schluessel im Profil existiert) und **loescht** Code Cache, GPUCache, Service Worker und Cache. Zeigt gerade nicht erfasste Schalter zum Eintragen in die Konfig an. Nur anzeigen: `-WhatIf`. Rueckgaengig (Erweiterungen/Einstellungen): `OperaCleanUp.bat -Undo`; geloeschte Caches baut Opera selbst neu auf. Auf dem Haupt-PC sank die Ladezeit von 7,4 s auf 0,9 s. |
| `WSL-Setup.cmd` | Richtet WSL 2 mit Ubuntu unter `D:\WSL\Ubuntu` ein: Windows-Funktionen, WSL, Ubuntu, Linux-Benutzer (Name = Windows-Benutzer klein), `/etc/wsl.conf`, Paket-Update und Grundwerkzeuge (git, curl, build-essential). Braucht es einen Neustart, läuft das Skript nach der nächsten Anmeldung von selbst weiter. Das Linux-Passwort tippst du direkt in Linux ein; das Skript sieht und speichert es nicht. Mehrfach startbar: Erledigtes wird übersprungen. Optionen: `-LinuxUser name`, `-InstallPath D:\…`, `-SpeicherGB 8 -Prozessoren 4` (schreibt `.wslconfig`), `-SudoOhnePasswort`. Protokoll: `D:\WSL\WSL_einrichten.log`. |
| `Router-USB-FTP.cmd` | Legt die USB-Sticks am D-Link-Router (FTP, `192.168.0.1`) als Netzwerkadresse *Router-USB* unter „Dieser PC“ an und öffnet sie. Kennwort fragt der Explorer beim ersten Öffnen („Kennwort speichern“ anhaken); im Skript steht keins. Den Benutzernamen fragt das Skript ab oder nimmt ihn per `Router-USB-FTP.cmd -User Name`. Ohne Admin-Rechte. SAMBA (SMB1) ist am Router aus. |

**Edge erst am Ende entfernen:** Nach einer Neuinstallation ist Edge der einzige Weg, einen anderen Browser herunterzuladen. `Edge-Remove` bricht deshalb ab, solange kein anderer Browser installiert ist. Reihenfolge: anderen Browser installieren, dann `Edge-Remove.cmd`. Bringt ein großes Windows-Update Edge zurück, einfach erneut ausführen.

Nur anzeigen, was passieren würde: `manual\Edge-Remove.cmd -WhatIf`

Neues manuelles Skript: `.ps1` in `manual/` ablegen und eine `.cmd` daneben nach dem Muster von `Edge-Remove.cmd` anlegen.

## Rückgängig machen

Jeder Lauf legt unter `backups/<Zeitstempel>/` den vorherigen Zustand der betroffenen Schlüssel ab.
Die gewünschte `.reg`-Datei dort per Doppelklick importieren.
Existierte ein Schlüssel vorher nicht, gibt es keine Sicherung – dann hilft der „Undo“-Hinweis in der Tweak-Datei.

## Branch-Namen

Neue Branches nur zweistufig als `xxx/yyy`, klein geschrieben: `xxx` = Präfix (`feat`, `fix`, `docs`, `chore` … oder der Windows-Benutzer in Kleinbuchstaben), `yyy` = funktionaler Name, z. B. `feat/taskbar-tweaks`. Flache Namen (`fix-taskbar`) und tiefere (`feat/a/b`) werden beim Anlegen abgelehnt.

- **Regeln:** `.githooks/branch-rules.json`
- **Lokal beim Push:** einmal je Klon `tools\git_hooks_einrichten.bat` ausführen (oder `git config core.hooksPath .githooks`).
- **Auf GitHub (verbindlich):** Settings → Rules → Rulesets → New ruleset → **Import a ruleset** → `.github/rulesets/branch-names.json`.
- Einzelnen Namen prüfen: `py .githooks/branch_check.py --name feat/taskbar-tweaks`

## Hinweis

`HKCU`-Tweaks gelten für das Konto, unter dem das Skript mit Admin-Rechten läuft.
Wenn du als Standardbenutzer arbeitest und dich mit einem separaten Admin-Konto anmeldest, landen sie beim Admin-Konto.
