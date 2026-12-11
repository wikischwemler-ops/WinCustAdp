// Clock, search (address or Google), tiles and online dots for local devices.

function tick() {
  const now = new Date();
  document.getElementById("clock").textContent =
    now.toLocaleTimeString("de-DE", { hour: "2-digit", minute: "2-digit" });
  document.getElementById("date").textContent =
    now.toLocaleDateString("de-DE", { weekday: "long", day: "numeric", month: "long" });
}
tick();
setInterval(tick, 10000);

// Typing an address (example.com, 192.168.0.1, http://…) opens it directly,
// anything else goes to Google.
document.getElementById("search").addEventListener("submit", (e) => {
  const q = e.target.q.value.trim();
  if (!q) { e.preventDefault(); return; }
  const looksLikeUrl = /^(https?:\/\/)?(localhost|[\w-]+(\.[\w-]+)+|\d{1,3}(\.\d{1,3}){3})(:\d+)?(\/\S*)?$/i;
  if (looksLikeUrl.test(q) && !q.includes(" ")) {
    e.preventDefault();
    location.href = /^https?:\/\//i.test(q) ? q : "http://" + q;
  }
});

async function online(url) {
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), 2500);
  try {
    await fetch(url, { mode: "no-cors", cache: "no-store", signal: ctrl.signal });
    return true;
  } catch {
    return false;
  } finally {
    clearTimeout(timer);
  }
}

const root = document.getElementById("groups");
for (const group of GROUPS) {
  const section = document.createElement("section");
  const h = document.createElement("h2");
  h.textContent = group.title;
  const grid = document.createElement("div");
  grid.className = "grid";
  for (const t of group.tiles) {
    const a = document.createElement("a");
    a.className = "tile";
    a.href = t.url;
    a.title = t.url;
    const icon = document.createElement("span");
    icon.className = "icon";
    icon.textContent = t.icon || t.name[0];
    const name = document.createElement("span");
    name.className = "name";
    name.textContent = t.name;
    a.append(icon, name);
    if (t.local) {
      const dot = document.createElement("span");
      dot.className = "dot";
      a.append(dot);
      online(t.check || t.url).then((ok) => {
        dot.classList.add(ok ? "on" : "off");
        dot.title = ok ? "erreichbar" : "nicht erreichbar";
      });
    }
    grid.append(a);
  }
  section.append(h, grid);
  root.append(section);
}
