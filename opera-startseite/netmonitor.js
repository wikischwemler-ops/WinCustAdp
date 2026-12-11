// Opens the NetMonitor dashboard. If NetMonitor is not running yet, starts
// it through the netmonitor:// link (registered by NetMonitor's
// tools\windows_einrichten.cmd), waits until it answers, then goes there.
const DASHBOARD = "http://127.0.0.1:8765/";

async function running() {
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), 1500);
  try {
    await fetch(DASHBOARD + "api/state", { mode: "no-cors", cache: "no-store", signal: ctrl.signal });
    return true;
  } catch {
    return false;
  } finally {
    clearTimeout(timer);
  }
}

(async () => {
  if (await running()) { location.replace(DASHBOARD); return; }
  document.getElementById("launch").src = "netmonitor://start";
  for (let i = 0; i < 45; i++) {
    await new Promise((r) => setTimeout(r, 1000));
    if (await running()) { location.replace(DASHBOARD); return; }
  }
  document.getElementById("title").textContent = "NetMonitor ließ sich nicht starten";
  document.getElementById("msg").innerHTML =
    "Im NetMonitor-Ordner einmal <code>tools\\windows_einrichten.cmd</code> ausführen " +
    "oder <code>NetMonitor.cmd</code> per Doppelklick starten, dann diese Seite neu laden.";
})();
