# WinCustAdp

Customizes Windows 11 with a double-click: classic context menu, plain Start menu, search without web results, unwanted apps removed and more. The affected registry keys are backed up first. It also brings its own start page for Opera and an animated desktop background.

![Custom Opera start page with clock, search and tiles](docs/images/opera-startseite.png)

![Animated desktop background](docs/images/live-hintergrund.png)

## Key points

- One file per customization in `registry/` and `scripts/`, switched off with `_` in front of the name
- Single scripts to double-click in `manual/`
- Installs programs and the author's own tools one after another with `tools/tools-installieren.bat`
- Backup and log for every run

## Start

Double-click `Customize.cmd` and confirm the administrator rights. To only show what would happen, without changing anything:

```powershell
.\Customize.ps1 -WhatIf
```

All customizations, Opera and undoing changes: [manual (German)](docs/handbuch.md).
