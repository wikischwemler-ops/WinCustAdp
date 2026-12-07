// Toolbar button opens the start page in a new tab.
// Opera ignores "chrome_url_overrides.newtab" and hides its Speed Dial tab
// from extensions, so new tabs keep Opera's own page; that page is cleaned
// up by manual/Opera-Startseite.cmd instead.
chrome.action.onClicked.addListener(() => {
  chrome.tabs.create({ url: chrome.runtime.getURL("newtab.html") });
});
