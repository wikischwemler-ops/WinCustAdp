# WinCustAdp

Full manual. Short version: [README.md](../README.md)

One-click customizations for Windows 11.

## Run it

**Double-click `Customize.cmd`** – done.

The script asks for admin rights, backs up the affected registry keys, imports all registry tweaks, runs all scripts and restarts Explorer.

Options (through PowerShell):

```powershell
.\Customize.ps1 -WhatIf              # only show, change nothing
.\Customize.ps1 -NoRestartExplorer   # do not restart Explorer
.\Customize.ps1 -NoPause             # do not wait for Enter at the end
```

## Structure

```
WinCustAdp/
├── Customize.cmd   One-click starter (double-click)
├── Customize.ps1   Master script, runs everything
├── registry/       .reg files, one function per file
├── scripts/        .ps1 files for everything .reg cannot do
├── config/         Lists for the scripts, e.g. apps to remove
├── live-hintergrund/ Animated desktop background and lock screen picture
├── manual/         Scripts to run one by one with a double-click (not in Customize)
├── tools/          Helpers for the repo itself (not run by Customize.ps1); tools-installieren.bat + tools.json download and install Git, Notepad++, Opera and the Craft tools
├── .githooks/      Check of branch names on push
├── .github/        GitHub ruleset for branch names
├── backups/        (automatic) registry backup per run
└── logs/           (automatic) log per run
```

Order: first all `registry/*.reg`, then all `scripts/*.ps1`, each alphabetically.
Files that start with `_` are skipped (templates or disabled tweaks).

## Adding a new tweak

**Registry:** copy `registry/_Template.reg` and name it after its function:
`<area>-<function>-<state>.reg`, e.g. `Taskbar-Widgets-Off.reg`.
Every file needs a comment on what it does and how to undo it.

**Script:** copy `scripts/_Template.ps1`, e.g. `Apps-RemoveBloatware.ps1`.

To disable a tweak: rename the file with `_` in front.

## Included tweaks

| File | Effect |
|---|---|
| `Explorer-AutoSuggest-Off.reg` | No suggestion list in the address bar / Run dialog |
| `Explorer-InlineAutoComplete-Off.reg` | No inline completion of paths while typing |
| `Explorer-ClassicContextMenu-On.reg` | A right-click shows the classic, complete context menu at once |
| `Explorer-NewTextDocument-On.reg` | Right-click → New → *Text Document* is back (missing if Notepad is not installed) |
| `Start-AppList-Clean.reg` | Start menu: plain alphabetical app list instead of category tiles, without "Recently added", recommendations and account notes |
| `Gaming-GameBar-Off.reg` | Game Bar / game recording off; no more Microsoft Store window "ms-gamingoverlay" when starting games (e.g. Zwift) after `Apps-Remove.ps1` has removed the Xbox Game Bar |
| `Opera-PopupBlocker-On.reg` | Opera: uBlock Origin hides cookie banners, newsletter and discount popups (filter lists by policy; install uBlock Origin once, see below) |
| `Search-Web-Off.reg` | Search without web/Bing results |
| `Search-Policy-AppsSettingsOnly.reg` | Policies for all users: no web, Bing and Microsoft Store results, no suggestions, no cloud content, no search highlights, no location, no Cortana/Copilot in the search. Takes effect after signing out and in. |
| `Search-Permissions.reg` | *Search permissions*: SafeSearch off, no cloud results (Microsoft/work account), no search history, no search highlights |
| `Search-Indexing-Classic.reg` | *Searching Windows*: indexing "Classic" (only libraries and desktop), ignore power settings when indexing |
| `Search-Indexer-Off.reg` | Windows search service (indexing) off: the taskbar search finds only apps and settings, no files |

After that, the search finds only apps and settings. Searching inside an Explorer folder still works but is slower without the index; the Outlook search can also become slower. Switch it back on (as admin): `sc config WSearch start= delayed-auto` and `sc start WSearch`. (Taking only single folders out of the index does not work reliably through the registry: the search service ignores the policy *PreventIndexingCertainPaths*, tested on 25H2.)

## Opera without cookie banners, popups and split screen

**Double-click `manual/Opera-PopupBlocker.cmd`** – can be repeated at any time. It switches *Split Screen* off (two tabs side by side in one window, also no longer by dragging a tab; through `manual/opera_prefs.py`, needs Python), sets the filter lists of uBlock Origin by policy (default lists, EasyList Germany, cookie notices, newsletters, overlays, other annoyances) and restarts Opera. If uBlock Origin is still missing, its page in the Opera add-on store opens: click "Add to Opera" once, restart Opera.

Cookie banners are only hidden, nothing is accepted. If a page does not work properly afterwards: uBlock symbol → large switch, then this page is not filtered.

## Your own start page for Opera (`opera-startseite/`)

![Custom Opera start page with circuit board background, clock, search and tiles](images/opera-startseite.png)

New tab without ads: clock, Google search (addresses such as `192.168.0.1` open directly) and your tiles in groups; for devices in the home network, a dot shows whether they are reachable.

At the bottom of the page, **🧹 Verlauf löschen** (delete history) deletes the whole browser history after a confirmation, i.e. the HISTORY list in the address bar. Sign-ins and cookies stay. `manual/Opera-Startseite.cmd` switches off the Google search suggestions while typing (SUGGESTIONS, `search.suggest_enabled`).

Set up: **double-click `manual/Opera-StartseiteBeimStart.cmd`**, then start Opera from the Start menu or desktop. It enters the page as the start address and the extension from `opera-startseite` into all Opera shortcuts (Start menu, desktop, taskbar) (`--load-extension`). The extension replaces every new tab (Ctrl+T, "+") with your own page, because Opera officially does not let the new tab be taken over. Tabs of the last session still come back. Undo: `manual\Opera-StartseiteBeimStart.cmd -Undo`. Opera also loads the extension when it starts through a clicked link (mail, chat, another program): the script additionally enters it into the link command `OperaStable` in the registry (HKCU). After an Opera update that resets this command, Opera's own new tab appears in that case; run the script again.

Switching off Opera's own tiles (Speed Dial with partner ads such as Temu, Booking, OTTO) entirely: the setting `startpage.hide_speeddial` is protected and cannot be written into the `Preferences` file. It was set through Opera's settings page (`chrome.settingsPrivate`, Opera started with `--remote-debugging-port`).

Changing tiles: edit [`opera-startseite/tiles.js`](../opera-startseite/tiles.js), then open a new tab.

## Live background (`live-hintergrund/`)
![Animated electronics background: chip with glowing circuit traces](images/live-hintergrund.png)
*Animated desktop background: light pulses run outwards from the chip.*
- **On:** double-click `manual/Live-Hintergrund.cmd`. A borderless Chrome window shows `live-hintergrund/index.html` behind the desktop symbols. Main screen only, needs Google Chrome, nothing else to install.
- **Off:** `manual/Live-Hintergrund-Aus.cmd` restores the normal background picture.
- **Lock screen:** `manual/Sperrbildschirm.cmd` sets `live-hintergrund/hintergrund.png` (2560×1440) as a still picture; Windows allows no animation there. The previous picture is not backed up; change it under Settings › Personalization › Lock screen.
Start it again after signing in anew (no autostart). The Chrome window runs all the time and needs some performance.
## Syncing Opera settings and tiles between PCs (`manual/`)
The repo is the source: on the reference PC, `manual/Opera-Export.cmd` reads the **Speed Dial tiles** ([`config/opera-speeddial.json`](../config/opera-speeddial.json)), the **bookmarks bar** ([`config/opera-bookmarks.json`](../config/opera-bookmarks.json)) and some start page/address bar settings ([`config/opera-prefs.json`](../config/opera-prefs.json)) from Opera, shows the changes and asks whether they should be committed to the current branch and pushed (never to `main`). Opera may stay open. On the other PC, `manual/Opera-Sync-Import.cmd` fetches the state with `git pull` and adds missing tiles, bookmarks and settings to Opera. For this it asks whether Opera may be closed (tabs come back), backs up the profile files (`*.wincustadp.bak`) and deletes nothing. `Opera-Sync-Import.cmd replace` puts the tiles exactly in the order of the list (your own additional tiles come after them). Both need Python (installs `cryptography` if needed), no admin rights.
Not included: passwords, cookies, sign-ins, history, tokens, extension data. Partner ad tiles are not exported. Start page and new tab (`Secure Preferences`) cannot be written cleanly and still come from the shortcut scripts (`Opera-Google-Start.ps1`, `Opera-StartseiteBeimStart.cmd`).
Limits: the sync runs in one direction only (reference PC → repo → other PC) and only at the press of a button. Deletions and changes on the target computer do not travel back. For a real permanent sync in both directions, **Opera Sync** (Opera account, Settings → Synchronization) is the right solution for bookmarks and Speed Dial; the repo script only adds what Opera Sync does not provide (ad-off settings, own start page, reproducible setup on a fresh PC).
## Installing tools (`tools/`)
**Double-click `tools/tools-installieren.bat`** to download the tools from [`tools/tools.json`](../tools/tools.json) and start the installers **one after another** (each waits for the previous one): 7-Zip, .NET Desktop Runtime, Git, Git Extensions, Notepad++, Opera, ScreenCraft, YT MPx Loader as well as WordCraft, DeckCraft, VectorCraft, GridCraft and PDFCraft (`storytold/…`). From GitHub it takes the **latest release** as a Windows 64-bit installer, otherwise the official download address. It checks the SHA-256 checksum of the release, and for `.exe` installers also the digital signature (the author's own programs without a signature only with a verified SHA-256 checksum). It needs admin rights and asks for them itself. The installers are then in `tools/downloads/` (not in Git), the installation logs too.
**Logic per tool:** not installed → install; same (or newer) version installed → do nothing; newer version available → update. For fixed addresses without a version (e.g. Opera), the version is read from the downloaded file and only then compared.
**One tool never breaks the series.** If a link is **not reachable** (no network, page gone, GitHub request limit, download breaks off), the tool is **skipped – not an error**. Real problems (wrong SHA-256 checksum, invalid signature, installer fails or takes longer than `timeoutMinutes`, default 20) are reported as errors, the series continues anyway. At the end there is an **HTML report** in `logs/tools-installieren-<date>.html` (result per tool, versions, log) that opens in the browser. The return value is non-zero only for real errors. GitHub allows 60 requests per hour without sign-in (one run needs about 12); with the environment variable `GITHUB_TOKEN` it is 5000.
An entry in `tools.json` has `source` (`github` with `repo` and `asset` as a regex on the file name, or `url`), `installArgs` and `displayName` (recognizes the installed version). A new tool is a new entry, the description of all fields is in the file. The default is a silent installation (`/qn` for `.msi`); if you want to see the installation wizard, remove the arguments from `installArgs`.
```powershell
tools\tools-installieren.bat -Pruefen                  # only show: version, size, installed yes/no
tools\tools-installieren.bat -Nur wordcraft,gridcraft   # only these tools
```
Programs by others are not in the repo. If you want TreeSizeFree, mp3_tag and AnyDesk copied to `C:\tools` as well, put them into `tools/` yourself as folders `TreeSizeFree`, `mp3_tag` and `anydesk` (not in Git); if they are missing, the step is skipped.

The SHA-256 checksum comes from the GitHub release itself and protects against a damaged download, not against a manipulated release.
## Removing apps

`scripts/Apps-Remove.ps1` removes all apps from [`config/apps-remove.json`](../config/apps-remove.json) – for all users and from the Windows image, so that they do not come back for new users. Apps that are not installed are skipped.

Add an app: enter the package name in the `remove` list. Find names:

```powershell
Get-AppxPackage | Where-Object { -not $_.IsFramework } | Select-Object Name | Sort-Object Name
```

Wildcards are allowed, e.g. `"Microsoft.Xbox*"`. Test it on its own (as admin): `.\scripts\Apps-Remove.ps1 -WhatIf`

Removed apps can be installed again from the Microsoft Store.

### Performance and USB (`scripts/`, runs automatically in `Customize.cmd`)

`Customize.cmd` is the one-click solution after a fresh installation: registry, removing apps and additionally

- `Usb-VBoxUSBMon-Off.ps1`: VirtualBox USB filter driver off (mouse/keyboard delay),
- `Usb-PowerSaving-Off.ps1`: USB, mouse, keyboard and Bluetooth power saving permanently off, on mains **and** on battery; a startup task sets it again after every restart (against mouse freezes),
- `Defender-CpuLimit.ps1`: Defender scans at most 10 % CPU, low priority, only when idle,
- `Power-MaxPerformance.ps1`: maximum performance on mains power, no standby, never switch off USB and devices.
- `Desktop-Shortcuts.ps1`: desktop symbols for Opera, GridCraft, WordCraft, DeckCraft, ScreenCraft (only if installed and not there yet) as well as `Herunterfahren.bat` (shut down), `Neustart.bat` (restart) and `Opera-Verlauf-loeschen.bat` (delete Opera history),
- `Opera-Google-Start.ps1`: Opera starts with google.de and copies the extension `opera-google-newtab` to `C:\tools` (every new tab should open google.de; `--load-extension` did not take effect in a test profile, so check after restarting Opera),
- `Search-CpuLimit.ps1`: Windows Search (SearchIndexer, SearchProtocolHost, SearchFilterHost) hard-limited to 5 % CPU (startup task with a job object, copy in `%ProgramData%\WinCustAdp`) plus idle CPU and very low I/O priority,

The scripts in `manual/` (remove Edge, Opera start page …) deliberately stay separate because they depend on preconditions.

## Manual scripts (`manual/`)

`Customize.cmd` does **not** run these scripts. Each is started separately with a double-click on its `.cmd` file, asks for admin rights if needed and leaves the window open until you press Enter.

| Starter | Effect |
|---|---|
| `Edge-Remove.cmd` | Uninstalls Microsoft Edge with its autostart and shortcuts and blocks reinstallation through Edge Update. WebView2 stays (Windows and many apps need it). |
| `Apps-Remove.cmd` | Removes the apps from `config/apps-remove.json` – as in Customize, only on its own. |
| `Usb-VBoxUSBMon-Off.cmd` | Switches off the VirtualBox USB filter driver `VBoxUSBMon` (start type "disabled", driver is stopped). The filter sits in the path of every USB device and can delay mouse, keyboard or headset even when VirtualBox is not running. Do not use it if you need USB devices in VirtualBox; undo: `sc.exe config VBoxUSBMon start= demand`. Also runs automatically in `Customize.cmd`; this starter is only for running it on its own. |
| `Usb-PowerSaving-Off.cmd` | Switches off power saving for USB and input devices permanently: "USB selective suspend" and USB 3 link power management off in **all** power plans (mains and battery), driver-wide `DisableSelectiveSuspend = 1`, "Allow the computer to turn off this device" off for mouse/keyboard/HID, USB hubs and Bluetooth, and the device flags for idle/suspend set to 0. The startup task `WinCustAdp-UsbPowerSaving-Off` (SYSTEM, copy in `%ProgramData%\WinCustAdp`) sets the device settings again at every start, because Windows updates and new devices reset them. Restart recommended. Undo: see the header of `scripts/Usb-PowerSaving-Off.ps1`. Also runs automatically in `Customize.cmd`. |
| `Mouse-Diagnose.cmd` | Diagnosis for mouse delay, changes nothing: mouse type (USB, receiver, Bluetooth), devices with errors, state of USB power saving, errors of the last 3 days (USB, HID, Bluetooth, graphics, hardware), top CPU users as well as interrupt and DPC load over 5 seconds. Best started while the mouse hangs. Result: `logs\mouse-diagnose-<time>.txt`, opens in the editor. |
| `Usb-Filter-Check.cmd` | Shows every driver between mouse/keyboard and Windows, changes nothing: class filters (Mouse, Keyboard, HID, USB), the complete driver stack of every mouse/keyboard down to the USB controller with device filters, manufacturer and signature of every filter, all running non-Microsoft kernel drivers, known USB capture and redirection drivers (USBPcap, VirtualBox, VMware, usbipd, HidHide …) and running programs that could set mouse hooks. Result: `logs\usb-filter-check-<time>.txt`. |
| `Dock-Check.cmd` | Checks dock and USB tree, changes nothing: complete tree from every USB controller with manufacturer, VID:PID and firmware revision of every hub, devices with errors including problem code and port location, Thunderbolt and dock devices, when hubs/receivers last disconnected and connected, and USB/Thunderbolt errors of the last 7 days. Result: `logs\dock-check-<time>.txt`. |
| `Power-MaxPerformance.cmd` | Everything at maximum performance on mains power: power plan "Ultimate" (otherwise "High performance"), CPU 100 %, boost aggressive, no standby/hibernation, display and disk never switch off, closing the lid = nothing, USB power saving and PCIe link power management off, Wi-Fi at maximum performance, "Allow the computer to turn off this device" off for all devices. Mains only (battery stays unchanged), backup of the old plan in `backups/`. More heat and fan noise. Also runs automatically in `Customize.cmd`; this starter is only for running it on its own. |
| `Live-Hintergrund.cmd` / `Live-Hintergrund-Aus.cmd` | Start / stop the animated desktop background. Without admin rights. |
| `Sperrbildschirm.cmd` | Set the electronics picture as the lock screen. Without admin rights. |
| `Defender-CpuLimit.cmd` | Limits Defender scans to 10 % CPU, low priority, only when idle. Real-time protection stays unchanged. Undo: `Set-MpPreference -ScanAvgCPULoadFactor 50 -EnableLowCpuPriority $false`. Also runs automatically in `Customize.cmd`; this starter is only for running it on its own. |
| `Search-CpuLimit.cmd` | Hard-limits Windows Search to 5 % CPU (job object cap through the startup task `WinCustAdp-SearchCpuCap`) and sets idle/I/O priority through Image File Execution Options. Indexing takes longer as a result. Undo: delete the task and remove the `PerfOptions` keys of the three search EXEs. Also runs automatically in `Customize.cmd`. |
| `Avira-Remove.cmd` | Uninstalls all Avira products so that only Microsoft Defender protects the PC, and then checks that Defender's real-time protection is on. Does **not** run in `Customize.cmd`. |
| `Start-AppList.cmd` | Start menu with only a plain app list (without categories, "Recently added", recommendations); reloads the Start menu at once. Without admin rights. |
| `Opera-Startseite.cmd` | Opera start page without ads, only your own tiles: moves partner tiles (Booking, Temu, OTTO, TUI, AliExpress …) to the recycle bin so that Opera does not create them again, switches off ad notifications, suggestions, shopping deals and "acceptable ads" and creates the tiles from [`config/opera-speeddial.json`](../config/opera-speeddial.json) in this order (tiles you created yourself stay after them). Closes and restarts Opera, needs Python (installs `cryptography` if needed). Without admin rights. |
| `OperaCleanUp.bat` | Slims Opera down, standalone (PowerShell only, no Python, no admin rights): closes Opera, backs up `Preferences`, `Secure Preferences` and `Local State` to `%USERPROFILE%\OperaCleanUp-Backup\<time>\`, disables the extensions named in [`config/opera-cleanup.json`](../config/opera-cleanup.json) (Rich Hints Agent, Continue On Support, G App Launcher, Browser Operator, Opera AI, Web AI, Opera One Obsidian, Opera Shopping, NetMonitor, Opera ad blocker …; uBlock Origin stays), switches off translator, suggestions and campaigns (AI, sidebar, shopping, wallet only if the key exists in the profile) and **deletes** Code Cache, GPUCache, Service Worker and Cache. Shows switches that are not covered yet so that you can add them to the config. Only show: `-WhatIf`. Undo (extensions/settings): `OperaCleanUp.bat -Undo`; Opera rebuilds deleted caches itself. On the main PC the loading time dropped from 7.4 s to 0.9 s. |
| `WSL-Setup.cmd` | Sets up WSL 2 with Ubuntu under `D:\WSL\Ubuntu`: Windows features, WSL, Ubuntu, Linux user (name = Windows user in lower case), `/etc/wsl.conf`, package update and basic tools (git, curl, build-essential). If a restart is needed, the script continues by itself after the next sign-in. You type the Linux password directly into Linux; the script neither sees nor stores it. Can be started several times: finished steps are skipped. Options: `-LinuxUser name`, `-InstallPath D:\…`, `-SpeicherGB 8 -Prozessoren 4` (writes `.wslconfig`), `-SudoOhnePasswort`. Log: `D:\WSL\WSL_einrichten.log`. |
| `Router-USB-FTP.cmd` | Creates the USB sticks on the D-Link router (FTP, `192.168.0.1`) as the network address *Router-USB* under "This PC" and opens them. Explorer asks for the password when it is opened for the first time (tick "Save password"); there is none in the script. The script asks for the user name or takes it from `Router-USB-FTP.cmd -User Name`. Without admin rights. SAMBA (SMB1) is off on the router. |

**Remove Edge only at the end:** After a fresh installation, Edge is the only way to download another browser. `Edge-Remove` therefore aborts as long as no other browser is installed. Order: install another browser, then `Edge-Remove.cmd`. If a large Windows update brings Edge back, just run it again.

Only show what would happen: `manual\Edge-Remove.cmd -WhatIf`

New manual script: put the `.ps1` into `manual/` and create a `.cmd` next to it on the pattern of `Edge-Remove.cmd`.

## Undoing changes

Every run stores the previous state of the affected keys under `backups/<time stamp>/`.
Import the `.reg` file you need there with a double-click.
If a key did not exist before, there is no backup – then the "Undo" note in the tweak file helps.

## Branch names

New branches have exactly two levels, `xxx/yyy`, in lower case: `xxx` = prefix (`feat`, `fix`, `docs`, `chore` … or the Windows user in lower case), `yyy` = functional name, e.g. `feat/taskbar-tweaks`. Flat names (`fix-taskbar`) and deeper ones (`feat/a/b`) are rejected when created.

- **Rules:** `.githooks/branch-rules.json`
- **Locally on push:** run `tools\git_hooks_einrichten.bat` once per clone (or `git config core.hooksPath .githooks`).
- **On GitHub (binding):** Settings → Rules → Rulesets → New ruleset → **Import a ruleset** → `.github/rulesets/branch-names.json`.
- Check a single name: `py .githooks/branch_check.py --name feat/taskbar-tweaks`

## Note

`HKCU` tweaks apply to the account under which the script runs with admin rights.
If you work as a standard user and sign in with a separate admin account, they end up with the admin account.
