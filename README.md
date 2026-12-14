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

Neuer Tab ohne Werbung: Uhr, Google-Suche (Adressen wie `192.168.0.1` öffnen direkt) und deine Kacheln in Gruppen; bei Geräten im Heimnetz zeigt ein Punkt, ob sie erreichbar sind.

Unten auf der Seite löscht **🧹 Verlauf löschen** (nach einer Rückfrage) den ganzen Browserverlauf, also die Liste HISTORY in der Adressleiste. Anmeldungen und Cookies bleiben. Die Google-Suchvorschläge beim Tippen (SUGGESTIONS) schaltet `manual/Opera-Startseite.cmd` ab (`search.suggest_enabled`).

Einrichten: **Doppelklick auf `manual/Opera-StartseiteBeimStart.cmd`**, danach Opera über Startmenü oder Desktop starten. Trägt in alle Opera-Verknüpfungen (Startmenü, Desktop, Taskleiste) die Seite als Startadresse und die Erweiterung aus `opera-startseite` ein (`--load-extension`). Die Erweiterung ersetzt jeden neuen Tab (Strg+T, „+“) durch die eigene Seite, weil Opera den Neuen Tab offiziell nicht übernehmen lässt. Tabs der letzten Sitzung kommen trotzdem wieder. Rückgängig: `manual\Opera-StartseiteBeimStart.cmd -Undo`. Gilt nicht, wenn Opera über einen Link aus einem anderen Programm startet; dann kommt Operas eigener Neuer Tab. Auch wenn Opera über einen angeklickten Link startet (Mail, Chat, anderes Programm), lädt es die Erweiterung: das Skript trägt sie zusätzlich in den Link-Befehl `OperaStable` in der Registry ein (HKCU). Nach einem Opera-Update, das diesen Befehl zurücksetzt, das Skript erneut starten.

Operas eigene Kacheln (Speed Dial mit Partnerwerbung wie Temu, Booking, OTTO) ganz aus: Die Einstellung `startpage.hide_speeddial` ist geschützt und lässt sich nicht in die Datei `Preferences` schreiben. Gesetzt wurde sie über Operas Einstellungsseite (`chrome.settingsPrivate`, Opera mit `--remote-debugging-port` gestartet).

Kacheln ändern: [`opera-startseite/tiles.js`](opera-startseite/tiles.js) bearbeiten, dann neuen Tab öffnen.

## Tools installieren (`tools/`)

**Doppelklick auf `tools/tools-installieren.bat`** lädt die Tools aus [`tools/tools.json`](tools/tools.json) und startet die Installer **nacheinander** (jeder wartet auf den vorigen): .NET-Desktop-Runtime, Git, Git Extensions, Notepad++, Opera, ScreenCraft, YT MPx Loader sowie WordCraft, DeckCraft, VectorCraft, GridCraft und PDFCraft (`storytold/…`). Von GitHub kommt jeweils das **neueste Release** als Windows-64-Bit-Installer, sonst die offizielle Download-Adresse. Geprüft wird die SHA-256-Summe des Releases, bei `.exe`-Installern zusätzlich die Digitalsignatur (eigene Programme ohne Signatur nur mit geprüfter SHA-256-Summe). Braucht Admin-Rechte und fragt sie selbst an. Die Installer liegen danach in `tools/downloads/` (nicht im Git), die Installationsprotokolle auch.

**Logik je Tool:** nicht installiert → installieren; gleiche (oder neuere) Version installiert → nichts tun; neuere Version verfügbar → aktualisieren. Bei festen Adressen ohne Versionsangabe (z. B. Opera) wird die Version aus der heruntergeladenen Datei gelesen und erst dann verglichen.

**Ein Tool bricht die Reihe nie ab.** Ist ein Link **nicht erreichbar** (kein Netz, Seite weg, GitHub-Anfragelimit, Download bricht ab), wird das Tool **übersprungen – kein Fehler**. Echte Probleme (falsche SHA-256-Summe, ungültige Signatur, Installer scheitert oder braucht länger als `timeoutMinutes`, Standard 20) werden als Fehler gemeldet, die Reihe geht trotzdem weiter. Am Ende steht ein **HTML-Bericht** in `logs/tools-installieren-<Datum>.html` (Ergebnis je Tool, Versionen, Protokoll), der sich im Browser öffnet. Der Rückgabewert ist nur bei echten Fehlern ungleich 0. GitHub erlaubt ohne Anmeldung 60 Abfragen pro Stunde (ein Lauf braucht etwa 12); mit der Umgebungsvariable `GITHUB_TOKEN` sind es 5000.

Ein Eintrag in `tools.json` hat `source` (`github` mit `repo` und `asset` als Regex auf den Dateinamen, oder `url`), `installArgs` und `displayName` (erkennt die installierte Version). Ein neues Tool ist ein neuer Eintrag, die Beschreibung aller Felder steht in der Datei. Standard ist eine stille Installation (`/qn` bei `.msi`); wer den Installationsassistenten sehen will, nimmt die Argumente aus `installArgs` heraus.

```powershell
tools\tools-installieren.bat -Pruefen                  # nur anzeigen: Version, Größe, installiert ja/nein
tools\tools-installieren.bat -Nur wordcraft,gridcraft   # nur diese Tools
```

Die SHA-256-Summe stammt vom GitHub-Release selbst und schützt vor einem beschädigten Download, nicht vor einem manipulierten Release.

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
- `Defender-CpuLimit.ps1`: Defender-Scans höchstens 20 % CPU, niedrige Priorität, nur im Leerlauf,
- `Power-MaxPerformance.ps1`: am Netzteil maximale Leistung, kein Standby, USB und Geräte nie abschalten.

Die Skripte in `manual/` (Edge entfernen, Opera-Startseite …) bleiben bewusst einzeln, weil sie von Vorbedingungen abhängen.

## Manuelle Skripte (`manual/`)

Diese Skripte führt `Customize.cmd` **nicht** aus. Jedes wird einzeln per Doppelklick auf seine `.cmd`-Datei gestartet, fragt nach Admin-Rechten und lässt das Fenster offen, bis du Enter drückst.

| Starter | Wirkung |
|---|---|
| `Edge-Remove.cmd` | Deinstalliert Microsoft Edge samt Autostart und Verknüpfungen und sperrt die Neuinstallation über Edge Update. WebView2 bleibt (brauchen Windows und viele Apps). |
| `Apps-Remove.cmd` | Entfernt die Apps aus `config/apps-remove.json` – wie in Customize, nur einzeln. |
| `Usb-VBoxUSBMon-Off.cmd` | Schaltet den VirtualBox-USB-Filtertreiber `VBoxUSBMon` ab (Starttyp „deaktiviert“, Treiber wird gestoppt). Der Filter sitzt im Weg jedes USB-Geräts und kann Maus, Tastatur oder Headset verzögern, auch wenn VirtualBox nicht läuft. Nicht nutzen, wenn du USB-Geräte in VirtualBox brauchst; rückgängig: `sc.exe config VBoxUSBMon start= demand`. Läuft auch automatisch in `Customize.cmd`; dieser Starter ist nur zum einzelnen Ausführen. |
| `Power-MaxPerformance.cmd` | Alles auf maximale Leistung am Netzteil: Energiesparplan „Ultimativ“ (sonst „Höchstleistung“), CPU 100 %, Boost aggressiv, kein Standby/Ruhezustand, Display und Festplatte gehen nie aus, Deckel zu = nichts, USB-Energiesparen und PCIe-Link-Sparen aus, WLAN auf Höchstleistung, bei allen Geräten „Computer darf Gerät ausschalten“ aus. Nur Netzbetrieb (Akku bleibt unverändert), Sicherung des alten Plans in `backups/`. Mehr Wärme und Lüfterlärm. Läuft auch automatisch in `Customize.cmd`; dieser Starter ist nur zum einzelnen Ausführen. |
| `Defender-CpuLimit.cmd` | Begrenzt Defender-Scans auf 20 % CPU, niedrige Priorität, nur im Leerlauf. Der Echtzeitschutz bleibt unverändert. Rückgängig: `Set-MpPreference -ScanAvgCPULoadFactor 50 -EnableLowCpuPriority $false`. Läuft auch automatisch in `Customize.cmd`; dieser Starter ist nur zum einzelnen Ausführen. |
| `Start-AppList.cmd` | Startmenü nur mit schlichter App-Liste (ohne Kategorien, „Zuletzt hinzugefügt“, Empfehlungen); lädt das Startmenü sofort neu. Ohne Admin-Rechte. |
| `Opera-Startseite.cmd` | Opera-Startseite ohne Werbung, nur eigene Kacheln: verschiebt Partner-Kacheln (Booking, Temu, OTTO, TUI, AliExpress …) in den Papierkorb, damit Opera sie nicht wieder anlegt, schaltet Werbebenachrichtigungen, Vorschläge, Shopping-Deals und „akzeptable Werbung“ ab und legt die Kacheln aus [`config/opera-speeddial.json`](config/opera-speeddial.json) in dieser Reihenfolge an (selbst angelegte bleiben dahinter). Schließt und startet Opera neu, braucht Python (installiert `cryptography` bei Bedarf). Ohne Admin-Rechte. |

**Edge erst am Ende entfernen:** Nach einer Neuinstallation ist Edge der einzige Weg, einen anderen Browser herunterzuladen. `Edge-Remove` bricht deshalb ab, solange kein anderer Browser installiert ist. Reihenfolge: anderen Browser installieren, dann `Edge-Remove.cmd`. Bringt ein großes Windows-Update Edge zurück, einfach erneut ausführen.

Nur anzeigen, was passieren würde: `manual\Edge-Remove.cmd -WhatIf`

Neues manuelles Skript: `.ps1` in `manual/` ablegen und eine `.cmd` daneben nach dem Muster von `Edge-Remove.cmd` anlegen.

## Rückgängig machen

Jeder Lauf legt unter `backups/<Zeitstempel>/` den vorherigen Zustand der betroffenen Schlüssel ab.
Die gewünschte `.reg`-Datei dort per Doppelklick importieren.
Existierte ein Schlüssel vorher nicht, gibt es keine Sicherung – dann hilft der „Undo“-Hinweis in der Tweak-Datei.

## Branch-Namen

Neue Branches nur zweistufig als `xxx/yyy`, klein geschrieben: `xxx` = Präfix (`feat`, `fix`, `docs`, `chore` … oder der Windows-Benutzer wie `hp840g6`), `yyy` = funktionaler Name, z. B. `feat/taskbar-tweaks`. Flache Namen (`fix-taskbar`) und tiefere (`feat/a/b`) werden beim Anlegen abgelehnt.

- **Regeln:** `.githooks/branch-rules.json`
- **Lokal beim Push:** einmal je Klon `tools\git_hooks_einrichten.bat` ausführen (oder `git config core.hooksPath .githooks`).
- **Auf GitHub (verbindlich):** Settings → Rules → Rulesets → New ruleset → **Import a ruleset** → `.github/rulesets/branch-names.json`.
- Einzelnen Namen prüfen: `py .githooks/branch_check.py --name feat/taskbar-tweaks`

## Hinweis

`HKCU`-Tweaks gelten für das Konto, unter dem das Skript mit Admin-Rechten läuft.
Wenn du als Standardbenutzer arbeitest und dich mit einem separaten Admin-Konto anmeldest, landen sie beim Admin-Konto.
