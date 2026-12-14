// Your tiles. Add, remove or reorder lines here, then reload the
// extension in opera://extensions (circle arrow) or just open a new tab.
// local: true = shows a green/red dot whether the device or program answers.
const GROUPS = [
  {
    title: "Zuhause",
    tiles: [
      // netmonitor.html starts NetMonitor if needed, then shows the dashboard.
      { name: "NetMonitor",    url: "netmonitor.html", check: "http://127.0.0.1:8765/", icon: "📶", local: true },
      { name: "SolarMonitor",  url: "https://wikischwemler-ops.github.io/SolarMonitor/", icon: "☀️" },
      { name: "Aufzug",        url: "http://127.0.0.1:8770/",               icon: "🛗", local: true },
      { name: "GoveeRemote",   url: "http://goveeremote.local/",            icon: "💡", local: true },
      { name: "Router D-Link", url: "http://192.168.0.1/",                  icon: "🛜", local: true },
      { name: "Speedport",     url: "http://192.168.2.1/",                  icon: "🌐", local: true }
    ]
  },
  {
    title: "Sport",
    tiles: [
      { name: "Garmin Dashboard",   url: "https://wikischwemler-ops.github.io/MySportDashBoard/", icon: "📊" },
      { name: "Garmin Connect",     url: "https://connect.garmin.com/modern/", icon: "⌚" },
      { name: "SportEvent Monitor", url: "https://wikischwemler-ops.github.io/sportevent-registration-monitor/", icon: "🏁" }
    ]
  },
  {
    title: "Werkzeuge",
    tiles: [
      { name: "SearchRadar", url: "https://wikischwemler-ops.github.io/SearchRadar/", icon: "🔎" },
      { name: "Kleinanzeigen", url: "https://www.kleinanzeigen.de/",              icon: "🏷️" },
      { name: "WhatsApp",    url: "https://web.whatsapp.com/",                      icon: "💬" },
      { name: "GitHub",      url: "https://github.com/wikischwemler-ops",           icon: "🐙" },
      { name: "Claude",      url: "https://claude.ai/",                             icon: "✳️" }
    ]
  }
];
