# WinCustAdp

One-Click-Anpassungen fÃ¼r Windows 11.

## AusfÃ¼hren

**Doppelklick auf `Customize.cmd`** â€“ fertig.

Das Skript fordert Admin-Rechte an, sichert die betroffenen Registry-SchlÃ¼ssel, importiert alle Registry-Tweaks, fÃ¼hrt alle Skripte aus und startet den Explorer neu.

Optionen (Ã¼ber PowerShell):

```powershell
.\Customize.ps1 -WhatIf              # nur anzeigen, nichts Ã¤ndern
.\Customize.ps1 -NoRestartExplorer   # Explorer nicht neu starten
.\Customize.ps1 -NoPause             # am Ende nicht auf Enter warten
```

## Struktur

```
WinCustAdp/
â”œâ”€â”€ Customize.cmd   One-Click-Starter (Doppelklick)
â”œâ”€â”€ Customize.ps1   Master-Skript, fÃ¼hrt alles aus
â”œâ”€â”€ registry/       .reg-Dateien, eine Funktion pro Datei
â”œâ”€â”€ scripts/        .ps1-Dateien fÃ¼r alles, was .reg nicht kann
â”œâ”€â”€ config/         Listen fÃ¼r die Skripte, z. B. zu entfernende Apps
â”œâ”€â”€ manual/         Skripte zum einzelnen AusfÃ¼hren per Doppelklick (nicht in Customize)
â”œâ”€â”€ tools/          Hilfen fÃ¼rs Repo selbst (nicht von Customize.ps1 ausgefÃ¼hrt)
â”œâ”€â”€ .githooks/      PrÃ¼fung der Branch-Namen beim Push
â”œâ”€â”€ .github/        GitHub-Ruleset fÃ¼r Branch-Namen
â”œâ”€â”€ backups/        (automatisch) Registry-Sicherung pro Lauf
â””â”€â”€ logs/           (automatisch) Protokoll pro Lauf
```

Reihenfolge: zuerst alle `registry/*.reg`, dann alle `scripts/*.ps1`, jeweils alphabetisch.
Dateien, die mit `_` beginnen, werden Ã¼bersprungen (Vorlagen oder deaktivierte Tweaks).

## Neuen Tweak hinzufÃ¼gen

**Registry:** `registry/_Template.reg` kopieren und nach Funktion benennen:
`<Bereich>-<Funktion>-<Zustand>.reg`, z. B. `Taskbar-Widgets-Off.reg`.
In jede Datei gehÃ¶rt ein Kommentar, was sie tut und wie man es rÃ¼ckgÃ¤ngig macht.

**Skript:** `scripts/_Template.ps1` kopieren, z. B. `Apps-RemoveBloatware.ps1`.

Einen Tweak deaktivieren: Datei mit `_` davor umbenennen.

## Enthaltene Tweaks

| Datei | Wirkung |
|---|---|
| `Explorer-AutoSuggest-Off.reg` | Keine Vorschlagsliste in der Adressleiste / im AusfÃ¼hren-Dialog |
| `Explorer-InlineAutoComplete-Off.reg` | Keine Inline-VervollstÃ¤ndigung von Pfaden beim Tippen |
| `Explorer-ClassicContextMenu-On.reg` | Rechtsklick zeigt sofort das klassische, vollstÃ¤ndige KontextmenÃ¼ |
| `Explorer-NewTextDocument-On.reg` | Rechtsklick â†’ Neu â†’ *Textdokument* wieder da (fehlt, wenn Notepad nicht installiert ist) |
| `Start-AppList-Clean.reg` | StartmenÃ¼: schlichte alphabetische App-Liste statt Kategorie-Kacheln, ohne â€žZuletzt hinzugefÃ¼gtâ€œ, Empfehlungen und Konto-Hinweise |
| `Gaming-GameBar-Off.reg` | Game Bar / Spielaufzeichnung aus; kein Microsoft-Store-Fenster â€žms-gamingoverlayâ€œ mehr beim Start von Spielen (z. B. Zwift), nachdem `Apps-Remove.ps1` die Xbox Game Bar entfernt hat |
| `Opera-PopupBlocker-On.reg` | Opera: uBlock Origin blendet Cookie-Banner, Newsletter- und Rabatt-Popups aus (Filterlisten per Richtlinie; uBlock Origin einmal installieren, siehe unten) |
| `Search-Web-Off.reg` | Suche ohne Web-/Bing-Ergebnisse |
| `Search-Policy-AppsSettingsOnly.reg` | Richtlinien fÃ¼r alle Benutzer: keine Web-, Bing- und Microsoft-Store-Treffer, keine VorschlÃ¤ge, keine Cloud-Inhalte, keine Suchhighlights, kein Standort, kein Cortana/Copilot in der Suche. Wirkt nach Ab- und Anmelden. |
| `Search-Permissions.reg` | *Suchberechtigungen*: SafeSearch aus, keine Cloud-Treffer (Microsoft-/GeschÃ¤ftskonto), kein Suchverlauf, keine Suchhighlights |
| `Search-Indexing-Classic.reg` | *Windows durchsuchen*: Indizierung â€žKlassischâ€œ (nur Bibliotheken und Desktop), Energieeinstellungen beim Indizieren ignorieren |
| `Search-Indexer-Off.reg` | Windows-Suchdienst (Indizierung) aus: Taskleisten-Suche findet nur noch Apps und Einstellungen, keine Dateien |

Die Suche findet danach nur noch Apps und Einstellungen. Die Suche im Explorer-Ordner funktioniert weiter, ist ohne Index aber langsamer; auch die Outlook-Suche kann langsamer werden. Wieder einschalten (als Admin): `sc config WSearch start= delayed-auto` und `sc start WSearch`. (Nur einzelne Ordner aus dem Index zu nehmen geht per Registry nicht zuverlÃ¤ssig: Die Richtlinie *PreventIndexingCertainPaths* wird vom Suchdienst ignoriert, getestet unter 25H2.)

## Opera ohne Cookie-Banner, Popups und Split Screen

**Doppelklick auf `manual/Opera-PopupBlocker.cmd`** â€“ jederzeit wiederholbar. Schaltet *Split Screen* ab (zwei Tabs nebeneinander in einem Fenster, auch nicht mehr per Tab-Ziehen; Ã¼ber `manual/opera_prefs.py`, braucht Python), setzt die Filterlisten von uBlock Origin per Richtlinie (Standardlisten, EasyList Germany, Cookie-Hinweise, Newsletter, Overlays, sonstige StÃ¶rer) und startet Opera neu. Fehlt uBlock Origin noch, Ã¶ffnet sich die Seite im Opera-Add-on-Store: einmal â€žZu Opera hinzufÃ¼genâ€œ klicken, Opera neu starten.

Cookie-Banner werden nur ausgeblendet, nichts wird akzeptiert. Funktioniert eine Seite danach nicht richtig: uBlock-Symbol â†’ groÃŸer Schalter, dann gilt fÃ¼r diese Seite keine Filterung.

## Eigene Startseite fÃ¼r Opera (`opera-startseite/`)

Neuer Tab ohne Werbung: Uhr, Google-Suche (Adressen wie `192.168.0.1` Ã¶ffnen direkt) und deine Kacheln in Gruppen; bei GerÃ¤ten im Heimnetz zeigt ein Punkt, ob sie erreichbar sind.

Unten auf der Seite lÃ¶scht **ðŸ§¹ Verlauf lÃ¶schen** (nach einer RÃ¼ckfrage) den ganzen Browserverlauf, also die Liste HISTORY in der Adressleiste. Anmeldungen und Cookies bleiben. Die Google-SuchvorschlÃ¤ge beim Tippen (SUGGESTIONS) schaltet `manual/Opera-Startseite.cmd` ab (`search.suggest_enabled`).

Einrichten: **Doppelklick auf `manual/Opera-StartseiteBeimStart.cmd`**, danach Opera Ã¼ber StartmenÃ¼ oder Desktop starten. TrÃ¤gt in alle Opera-VerknÃ¼pfungen (StartmenÃ¼, Desktop, Taskleiste) die Seite als Startadresse und die Erweiterung aus `opera-startseite` ein (`--load-extension`). Die Erweiterung ersetzt jeden neuen Tab (Strg+T, â€ž+â€œ) durch die eigene Seite, weil Opera den Neuen Tab offiziell nicht Ã¼bernehmen lÃ¤sst. Tabs der letzten Sitzung kommen trotzdem wieder. RÃ¼ckgÃ¤ngig: `manual\Opera-StartseiteBeimStart.cmd -Undo`. Gilt nicht, wenn Opera Ã¼ber einen Link aus einem anderen Programm startet; dann kommt Operas eigener Neuer Tab. Auch wenn Opera Ã¼ber einen angeklickten Link startet (Mail, Chat, anderes Programm), lÃ¤dt es die Erweiterung: das Skript trÃ¤gt sie zusÃ¤tzlich in den Link-Befehl `OperaStable` in der Registry ein (HKCU). Nach einem Opera-Update, das diesen Befehl zurÃ¼cksetzt, das Skript erneut starten.

Operas eigene Kacheln (Speed Dial mit Partnerwerbung wie Temu, Booking, OTTO) ganz aus: Die Einstellung `startpage.hide_speeddial` ist geschÃ¼tzt und lÃ¤sst sich nicht in die Datei `Preferences` schreiben. Gesetzt wurde sie Ã¼ber Operas Einstellungsseite (`chrome.settingsPrivate`, Opera mit `--remote-debugging-port` gestartet).

Kacheln Ã¤ndern: [`opera-startseite/tiles.js`](opera-startseite/tiles.js) bearbeiten, dann neuen Tab Ã¶ffnen.

## Apps entfernen

`scripts/Apps-Remove.ps1` entfernt alle Apps aus [`config/apps-remove.json`](config/apps-remove.json) â€“ fÃ¼r alle Benutzer und aus dem Windows-Abbild, damit sie fÃ¼r neue Benutzer nicht wiederkommen. Nicht installierte Apps werden Ã¼bersprungen.

App hinzufÃ¼gen: Paketnamen in die Liste `remove` eintragen. Namen finden:

```powershell
Get-AppxPackage | Where-Object { -not $_.IsFramework } | Select-Object Name | Sort-Object Name
```

Platzhalter sind erlaubt, z. B. `"Microsoft.Xbox*"`. Einzeln testen (als Admin): `.\scripts\Apps-Remove.ps1 -WhatIf`

Entfernte Apps lassen sich Ã¼ber den Microsoft Store neu installieren.

### Leistung & USB (`scripts/`, lÃ¤uft automatisch in `Customize.cmd`)

`Customize.cmd` ist die Ein-Klick-LÃ¶sung nach einer Neuinstallation: Registry, Apps entfernen und zusÃ¤tzlich

- `Usb-VBoxUSBMon-Off.ps1`: VirtualBox-USB-Filtertreiber aus (Maus-/TastaturverzÃ¶gerung),
- `Defender-CpuLimit.ps1`: Defender-Scans hÃ¶chstens 10 % CPU, niedrige PrioritÃ¤t, nur im Leerlauf,
- `Power-MaxPerformance.ps1`: am Netzteil maximale Leistung, kein Standby, USB und GerÃ¤te nie abschalten.
- `Desktop-Shortcuts.ps1`: Desktop-Symbole fÃ¼r Opera, GridCraft, WordCraft, DeckCraft, ScreenCraft (nur wenn installiert und noch keins da ist) sowie `Herunterfahren.bat`, `Neustart.bat` und `Opera-Verlauf-loeschen.bat`,
- `Opera-Google-Start.ps1`: Opera startet mit google.de und kopiert die Erweiterung `opera-google-newtab` nach `C:\tools` (jeder neue Tab soll google.de Ã¶ffnen; `--load-extension` ist in einem Testprofil nicht angesprungen, also nach dem Opera-Neustart prÃ¼fen),
- `Search-CpuLimit.ps1`: Windows-Suche (SearchIndexer, SearchProtocolHost, SearchFilterHost) hart auf 5 % CPU begrenzt (Startup-Task mit Job-Object, Kopie in `%ProgramData%\WinCustAdp`) plus Idle-CPU- und sehr niedrige I/O-PrioritÃ¤t,

Die Skripte in `manual/` (Edge entfernen, Opera-Startseite â€¦) bleiben bewusst einzeln, weil sie von Vorbedingungen abhÃ¤ngen.

## Manuelle Skripte (`manual/`)

Diese Skripte fÃ¼hrt `Customize.cmd` **nicht** aus. Jedes wird einzeln per Doppelklick auf seine `.cmd`-Datei gestartet, fragt nach Admin-Rechten und lÃ¤sst das Fenster offen, bis du Enter drÃ¼ckst.

| Starter | Wirkung |
|---|---|
| `Edge-Remove.cmd` | Deinstalliert Microsoft Edge samt Autostart und VerknÃ¼pfungen und sperrt die Neuinstallation Ã¼ber Edge Update. WebView2 bleibt (brauchen Windows und viele Apps). |
| `Apps-Remove.cmd` | Entfernt die Apps aus `config/apps-remove.json` â€“ wie in Customize, nur einzeln. |
| `Usb-VBoxUSBMon-Off.cmd` | Schaltet den VirtualBox-USB-Filtertreiber `VBoxUSBMon` ab (Starttyp â€ždeaktiviertâ€œ, Treiber wird gestoppt). Der Filter sitzt im Weg jedes USB-GerÃ¤ts und kann Maus, Tastatur oder Headset verzÃ¶gern, auch wenn VirtualBox nicht lÃ¤uft. Nicht nutzen, wenn du USB-GerÃ¤te in VirtualBox brauchst; rÃ¼ckgÃ¤ngig: `sc.exe config VBoxUSBMon start= demand`. LÃ¤uft auch automatisch in `Customize.cmd`; dieser Starter ist nur zum einzelnen AusfÃ¼hren. |
| `Power-MaxPerformance.cmd` | Alles auf maximale Leistung am Netzteil: Energiesparplan â€žUltimativâ€œ (sonst â€žHÃ¶chstleistungâ€œ), CPU 100 %, Boost aggressiv, kein Standby/Ruhezustand, Display und Festplatte gehen nie aus, Deckel zu = nichts, USB-Energiesparen und PCIe-Link-Sparen aus, WLAN auf HÃ¶chstleistung, bei allen GerÃ¤ten â€žComputer darf GerÃ¤t ausschaltenâ€œ aus. Nur Netzbetrieb (Akku bleibt unverÃ¤ndert), Sicherung des alten Plans in `backups/`. Mehr WÃ¤rme und LÃ¼fterlÃ¤rm. LÃ¤uft auch automatisch in `Customize.cmd`; dieser Starter ist nur zum einzelnen AusfÃ¼hren. |
| `Defender-CpuLimit.cmd` | Begrenzt Defender-Scans auf 10 % CPU, niedrige PrioritÃ¤t, nur im Leerlauf. Der Echtzeitschutz bleibt unverÃ¤ndert. RÃ¼ckgÃ¤ngig: `Set-MpPreference -ScanAvgCPULoadFactor 50 -EnableLowCpuPriority $false`. LÃ¤uft auch automatisch in `Customize.cmd`; dieser Starter ist nur zum einzelnen AusfÃ¼hren. |
| `Search-CpuLimit.cmd` | Begrenzt die Windows-Suche hart auf 5 % CPU (Job-Object-Cap per Startup-Task `WinCustAdp-SearchCpuCap`) und setzt Idle-/I/O-PrioritÃ¤t per Image File Execution Options. Der Index dauert dadurch lÃ¤nger. RÃ¼ckgÃ¤ngig: Task lÃ¶schen und die `PerfOptions`-SchlÃ¼ssel der drei Search-EXEs entfernen. LÃ¤uft auch automatisch in `Customize.cmd`. |
| `Avira-Remove.cmd` | Deinstalliert alle Avira-Produkte, damit nur Microsoft Defender schÃ¼tzt, und prÃ¼ft danach, dass der Defender-Echtzeitschutz an ist. LÃ¤uft **nicht** in `Customize.cmd`. |
| `Start-AppList.cmd` | StartmenÃ¼ nur mit schlichter App-Liste (ohne Kategorien, â€žZuletzt hinzugefÃ¼gtâ€œ, Empfehlungen); lÃ¤dt das StartmenÃ¼ sofort neu. Ohne Admin-Rechte. |
| `Opera-Startseite.cmd` | Opera-Startseite ohne Werbung, nur eigene Kacheln: verschiebt Partner-Kacheln (Booking, Temu, OTTO, TUI, AliExpress â€¦) in den Papierkorb, damit Opera sie nicht wieder anlegt, schaltet Werbebenachrichtigungen, VorschlÃ¤ge, Shopping-Deals und â€žakzeptable Werbungâ€œ ab und legt die Kacheln aus [`config/opera-speeddial.json`](config/opera-speeddial.json) in dieser Reihenfolge an (selbst angelegte bleiben dahinter). SchlieÃŸt und startet Opera neu, braucht Python (installiert `cryptography` bei Bedarf). Ohne Admin-Rechte. |

**Edge erst am Ende entfernen:** Nach einer Neuinstallation ist Edge der einzige Weg, einen anderen Browser herunterzuladen. `Edge-Remove` bricht deshalb ab, solange kein anderer Browser installiert ist. Reihenfolge: anderen Browser installieren, dann `Edge-Remove.cmd`. Bringt ein groÃŸes Windows-Update Edge zurÃ¼ck, einfach erneut ausfÃ¼hren.

Nur anzeigen, was passieren wÃ¼rde: `manual\Edge-Remove.cmd -WhatIf`

Neues manuelles Skript: `.ps1` in `manual/` ablegen und eine `.cmd` daneben nach dem Muster von `Edge-Remove.cmd` anlegen.

## RÃ¼ckgÃ¤ngig machen

Jeder Lauf legt unter `backups/<Zeitstempel>/` den vorherigen Zustand der betroffenen SchlÃ¼ssel ab.
Die gewÃ¼nschte `.reg`-Datei dort per Doppelklick importieren.
Existierte ein SchlÃ¼ssel vorher nicht, gibt es keine Sicherung â€“ dann hilft der â€žUndoâ€œ-Hinweis in der Tweak-Datei.

## Branch-Namen

Neue Branches nur zweistufig als `xxx/yyy`, klein geschrieben: `xxx` = PrÃ¤fix (`feat`, `fix`, `docs`, `chore` â€¦ oder der Windows-Benutzer wie `hp840g6`), `yyy` = funktionaler Name, z. B. `feat/taskbar-tweaks`. Flache Namen (`fix-taskbar`) und tiefere (`feat/a/b`) werden beim Anlegen abgelehnt.

- **Regeln:** `.githooks/branch-rules.json`
- **Lokal beim Push:** einmal je Klon `tools\git_hooks_einrichten.bat` ausfÃ¼hren (oder `git config core.hooksPath .githooks`).
- **Auf GitHub (verbindlich):** Settings â†’ Rules â†’ Rulesets â†’ New ruleset â†’ **Import a ruleset** â†’ `.github/rulesets/branch-names.json`.
- Einzelnen Namen prÃ¼fen: `py .githooks/branch_check.py --name feat/taskbar-tweaks`

## Hinweis

`HKCU`-Tweaks gelten fÃ¼r das Konto, unter dem das Skript mit Admin-Rechten lÃ¤uft.
Wenn du als Standardbenutzer arbeitest und dich mit einem separaten Admin-Konto anmeldest, landen sie beim Admin-Konto.

## Opera-Einstellungen und Kacheln zwischen PCs abgleichen (`manual/`)

Das Repo ist die Quelle: Auf dem Referenz-PC liest `manual/Opera-Export.cmd` aus Opera die **Speed-Dial-Kacheln** ([`config/opera-speeddial.json`](config/opera-speeddial.json)), die **Lesezeichenleiste** ([`config/opera-bookmarks.json`](config/opera-bookmarks.json)) und einige Startseiten-/Adressleisten-Einstellungen ([`config/opera-prefs.json`](config/opera-prefs.json)), zeigt die Änderungen und fragt, ob sie auf den aktuellen Branch committet und gepusht werden (nie auf `main`). Opera darf dabei offen bleiben. Auf dem anderen PC holt `manual/Opera-Sync-Import.cmd` den Stand per `git pull` und fügt fehlende Kacheln, Lesezeichen und Einstellungen in Opera ein. Dazu fragt es, ob Opera geschlossen werden darf (Tabs kommen wieder), sichert die Profildateien (`*.wincustadp.bak`) und löscht nichts. `Opera-Sync-Import.cmd replace` setzt die Kacheln genau in der Reihenfolge der Liste (eigene Zusatzkacheln stehen dahinter). Beide brauchen Python (installiert `cryptography` bei Bedarf), keine Admin-Rechte.

Nicht enthalten: Passwörter, Cookies, Anmeldungen, Verlauf, Tokens, Erweiterungsdaten. Partnerwerbe-Kacheln werden nicht exportiert. Startseite und Neuer Tab (`Secure Preferences`) lassen sich nicht sauber schreiben und kommen weiter über die Verknüpfungs-Skripte (`Opera-Google-Start.ps1`, `Opera-StartseiteBeimStart.cmd`).

Grenzen: Der Abgleich läuft nur in eine Richtung (Referenz-PC → Repo → anderer PC) und nur auf Knopfdruck. Löschungen und Änderungen am Zielrechner wandern nicht zurück. Für echten Dauer-Abgleich in beide Richtungen ist **Opera Sync** (Opera-Konto, Einstellungen → Synchronisierung) die richtige Lösung für Lesezeichen und Speed Dial; das Repo-Skript ergänzt das nur für Dinge, die Opera Sync nicht liefert (Werbe-Aus-Einstellungen, eigene Startseite, reproduzierbare Einrichtung auf einem frischen PC).