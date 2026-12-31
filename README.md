# WinCustAdp

Passt Windows 11 mit einem Doppelklick an: klassisches Kontextmenü, schlichtes Startmenü, Suche ohne Web-Treffer, unerwünschte Apps entfernt und mehr. Vorher werden die betroffenen Registry-Schlüssel gesichert. Dazu gibt es eine eigene Startseite für Opera und einen animierten Desktop-Hintergrund.

![Eigene Opera-Startseite mit Uhr, Suche und Kacheln](docs/images/opera-startseite.png)

![Animierter Desktop-Hintergrund](docs/images/live-hintergrund.png)

## Starten

`Customize.cmd` doppelklicken und die Administratorrechte bestätigen. Nur anzeigen, ohne etwas zu ändern:

```powershell
.\Customize.ps1 -WhatIf
```

## Kurz gesagt

- Eine Datei je Anpassung in `registry/` und `scripts/`, abschalten durch `_` vor dem Namen
- Einzelne Skripte zum Doppelklicken in `manual/`
- Installiert Programme und die eigenen Tools nacheinander mit `tools/tools-installieren.bat`
- Sicherung und Protokoll zu jedem Lauf

Alle Anpassungen, Opera und Rückgängigmachen: [Handbuch](docs/handbuch.md).
