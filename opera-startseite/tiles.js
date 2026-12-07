// Your tiles. Add, remove or reorder lines here, then reload the
// extension in opera://extensions (circle arrow) or just open a new tab.
// local: true = shows a green/red dot whether the device or program answers.
const GROUPS = [
  {
    title: "Zuhause",
    tiles: [
      { name: "NetMonitor",    url: "http://127.0.0.1:8765/",               icon: "📶", local: true },
      { name: "SolarMonitor",  url: "https://wikischwemler-ops.github.io/SolarMonitor/", icon: "☀️" },
      { name: "Aufzug",        url: "http://modellaufzug.local/api/info",   icon: "🛗", local: true },
      { name: "GoveeRemote",   url: "https://github.com/wikischwemler-ops/GoveeRemote", icon: "💡" },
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
      { name: "GitHub",      url: "https://github.com/wikischwemler-ops",           icon: "🐙" },
      { name: "Claude",      url: "https://claude.ai/",                             icon: "✳️" }
    ]
  }
];
