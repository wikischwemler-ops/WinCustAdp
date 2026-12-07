// Toolbar button opens the start page in a new tab (fallback if Opera keeps
// its own Speed Dial for new tabs).
chrome.action.onClicked.addListener(() => {
  chrome.tabs.create({ url: chrome.runtime.getURL("newtab.html") });
});
