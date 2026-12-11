.pragma library

// Hyprland clients (hyprctl clients -j) to one entry per app, most recently used first.
// A readable name for a window class with no desktop entry:
// org.telegram.desktop -> Telegram, com.mitchellh.ghostty -> Ghostty, google-chrome -> Google Chrome.
var GENERIC = ["desktop", "app", "application", "client", "gui", "bin"]
function prettyName(appClass) {
  var parts = String(appClass || "").split(".").filter(function(p) { return p && GENERIC.indexOf(p.toLowerCase()) === -1 })
  var base = parts.length > (String(appClass).indexOf(".") === -1 ? 0 : 1) ? parts[parts.length - 1] : String(appClass || "")
  return base.split(/[-_ ]+/).filter(function(w) { return w }).map(function(w) { return w.charAt(0).toUpperCase() + w.slice(1) }).join(" ")
}

function buildApps(clients) {
  var byClass = {}
  var order = []
  for (var i = 0; i < clients.length; i++) {
    var c = clients[i]
    if (!c || !c.class || !c.mapped) continue
    var app = byClass[c.class]
    if (!app) {
      app = byClass[c.class] = { appClass: c.class, address: c.address, recency: c.focusHistoryID, title: c.title }
      order.push(app)
    } else if (c.focusHistoryID < app.recency) {
      app.address = c.address
      app.recency = c.focusHistoryID
      app.title = c.title
    }
  }
  order.sort(function(a, b) { return a.recency - b.recency })
  return order
}
