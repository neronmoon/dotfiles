// A web app (Time) runs in its own Vivaldi profile (config/bin/vivaldi), so its
// window stays out of the main browser's session and closed-tab stack. A link
// clicked there would open a tabbed window of that profile; instead it goes to
// the main Vivaldi through the native host config/bin/vivaldi-open-in-browser,
// and the tab here is closed. Only tabs in normal windows move: the app window
// itself and popups (sign-in) stay.
const HOST = 'org.neronmoon.open_in_browser'
const moved = new Set()

async function move(tab, url) {
  if (!url || !/^https?:/.test(url) || moved.has(tab.id)) return
  let win
  try {
    win = await chrome.windows.get(tab.windowId)
  } catch {
    return
  }
  if (win.type !== 'normal') return
  moved.add(tab.id)
  chrome.runtime.sendNativeMessage(HOST, { url }, () => {
    if (chrome.runtime.lastError) {
      // No host: keep the tab here rather than lose the link.
      console.warn('open-links-in-browser:', chrome.runtime.lastError.message)
      moved.delete(tab.id)
      return
    }
    closeTab(tab)
  })
}

// The tab goes, and its window too when nothing of the web is left there:
// Vivaldi puts its welcome page into the first tabbed window of a new profile.
// The window is checked before the tab goes: Vivaldi replaces a window's last
// closed tab with its Start Page, so closing the tab first left an empty
// "Start Page" window behind.
async function closeTab(tab) {
  const others = await chrome.tabs.query({ windowId: tab.windowId }).catch(() => [])
  const web = others.some((t) => t.id !== tab.id && /^https?:/.test(t.pendingUrl || t.url || ''))
  if (!web) {
    const ok = await chrome.windows.remove(tab.windowId).then(() => true, () => false)
    if (ok) return
  }
  await chrome.tabs.remove(tab.id).catch(() => {})
}

chrome.tabs.onCreated.addListener((tab) => move(tab, tab.pendingUrl || tab.url))
chrome.tabs.onUpdated.addListener((id, change, tab) => {
  if (change.url) move(tab, change.url)
})
chrome.tabs.onRemoved.addListener((id) => moved.delete(id))
