// Opera ignores "chrome_url_overrides.newtab" and opens its own Speed Dial
// for every new tab (Ctrl+T, "+" button). So: every new tab that shows
// Opera's start page is replaced by our own page.
const PAGE = chrome.runtime.getURL("newtab.html");
// Opera's start page shows up as chrome://startpage/ or chrome://startpageshared/
// (a new tab carries it in pendingUrl right away).
const OPERA_START = /^(chrome|opera):\/\/(startpage|newtab|speeddial)\w*/i;
// The Opera shortcut opens this page as a file (file:///…/opera-startseite/newtab.html).
// It is swapped for the extension copy, because only that one may delete the history.
const FILE_PAGE = /^file:\/\/\/.*\/opera-startseite\/newtab\.html$/i;

// Only a tab that is definitely Opera's start page. A tab without an address
// is NOT one: web pages (chats, mail) open links as an empty tab first and
// fill in the address a moment later; replacing those lost the link.
function isStartPage(url) {
  return !!url && (OPERA_START.test(url) || FILE_PAGE.test(url));
}

async function replace(tab) {
  try {
    await chrome.tabs.update(tab.id, { url: PAGE });
  } catch {
    // Opera does not let extensions load anything into its start page tab:
    // open our page in its place and close the start page tab.
    await chrome.tabs.create({ url: PAGE, index: tab.index, windowId: tab.windowId, active: tab.active });
    await chrome.tabs.remove(tab.id).catch(() => {});
  }
}

chrome.tabs.onCreated.addListener((tab) => {
  // Links opened in a new tab carry their address in pendingUrl.
  if (isStartPage(tab.pendingUrl || tab.url)) replace(tab);
});

chrome.tabs.onUpdated.addListener((tabId, info, tab) => {
  if (info.url && (OPERA_START.test(info.url) || FILE_PAGE.test(info.url))) replace(tab);
});

// Start page tabs that were already open (restored session) are replaced too.
async function sweep() {
  for (const tab of await chrome.tabs.query({})) {
    const url = tab.pendingUrl || tab.url;
    if (url && (OPERA_START.test(url) || FILE_PAGE.test(url))) replace(tab);
  }
}
chrome.runtime.onStartup.addListener(sweep);
chrome.runtime.onInstalled.addListener(sweep);

// Toolbar button opens the start page in a new tab.
chrome.action.onClicked.addListener(() => chrome.tabs.create({ url: PAGE }));
