.pragma library

// Only digits, operators and brackets reach the evaluator, so it can't run code.
function calculate(query) {
  var expr = String(query).trim().replace(/,/g, ".").replace(/×/g, "*").replace(/÷/g, "/").replace(/\^/g, "**")
  if (expr.length === 0 || !/^[0-9+\-*/().%\s]+$/.test(expr) || !/[+\-*/%]/.test(expr) || !/[0-9]/.test(expr)) return null
  try {
    var value = Function('"use strict"; return (' + expr + ')')()
    if (typeof value !== "number" || !isFinite(value)) return null
    return String(Math.round(value * 1e10) / 1e10)
  } catch (e) {
    return null
  }
}

var ALIASES = {
  "$": "USD", "usd": "USD", "доллар": "USD", "доллара": "USD", "долларов": "USD", "бакс": "USD", "бакса": "USD", "баксов": "USD",
  "€": "EUR", "eur": "EUR", "евро": "EUR",
  "₽": "RUB", "rub": "RUB", "руб": "RUB", "рубль": "RUB", "рубля": "RUB", "рублей": "RUB", "р": "RUB",
  "₫": "VND", "vnd": "VND", "донг": "VND", "донга": "VND", "донгов": "VND",
  "£": "GBP", "gbp": "GBP", "фунт": "GBP", "фунтов": "GBP",
  "¥": "CNY", "cny": "CNY", "юань": "CNY", "юаней": "CNY",
  "₸": "KZT", "kzt": "KZT", "тенге": "KZT",
  "₺": "TRY", "try": "TRY", "лира": "TRY", "лир": "TRY",
  "aed": "AED", "дирхам": "AED", "дирхамов": "AED",
  "thb": "THB", "бат": "THB", "батов": "THB",
  "gel": "GEL", "лари": "GEL",
  "jpy": "JPY", "иена": "JPY", "иен": "JPY",
  "usdt": "USD"
}

// The currencies shown when the query names only the source one.
var DEFAULT_TARGETS = ["RUB", "USD", "EUR", "VND"]

function currencyCode(word, rates) {
  var w = String(word || "").toLowerCase()
  if (ALIASES[w]) return ALIASES[w]
  var upper = w.toUpperCase()
  if (/^[A-Z]{3}$/.test(upper) && rates && rates[upper] !== undefined) return upper
  return null
}

// "100 usd", "100$ в руб", "5 000,5 eur to rub", "$100 rub"
function parseConversion(query, rates) {
  var q = String(query).trim().toLowerCase().replace(/(\d)[\s\xa0](?=\d{3}\b)/g, "$1")
  var m = q.match(/^([^\d\s]{1,8})?\s*(\d+(?:[.,]\d+)?)\s*([^\d\s]{1,10})?(?:\s+(?:to|in|в|во|на|=)?\s*([^\d\s]{1,10}))?$/)
  if (!m) return null
  var amount = parseFloat(m[2].replace(",", "."))
  if (!isFinite(amount)) return null
  var from = currencyCode(m[1], rates) || currencyCode(m[3], rates)
  if (!from) return null
  var toWord = m[4] || (m[1] && m[3] ? m[3] : null)
  var to = toWord ? currencyCode(toWord, rates) : null
  if (toWord && !to) return null
  return { amount: amount, from: from, to: to }
}

function formatAmount(value) {
  var digits = value >= 1 ? 2 : 6
  var fixed = value.toFixed(digits).replace(/\.?0+$/, "")
  var parts = fixed.split(".")
  parts[0] = parts[0].replace(/\B(?=(\d{3})+(?!\d))/g, " ")
  return parts.join(".")
}

// rates: units of each currency per 1 USD.
function convert(query, rates) {
  if (!rates) return []
  var c = parseConversion(query, rates)
  if (!c || rates[c.from] === undefined) return []
  var targets = c.to ? [c.to] : DEFAULT_TARGETS.filter(function(t) { return t !== c.from })
  var rows = []
  for (var i = 0; i < targets.length; i++) {
    var t = targets[i]
    if (rates[t] === undefined) continue
    var value = c.amount / rates[c.from] * rates[t]
    rows.push({ title: formatAmount(value) + " " + t, subtitle: formatAmount(c.amount) + " " + c.from + " =", value: value.toFixed(2) })
  }
  return rows
}

// Bounded, validated: only a "success" answer whose rates are positive numbers keyed by 3-letter codes.
function parseRates(text) {
  if (!text || text.length > 200000) return null
  var data
  try { data = JSON.parse(text) } catch (e) { return null }
  if (!data || data.result !== "success" || typeof data.rates !== "object") return null
  var rates = {}
  var count = 0
  for (var code in data.rates) {
    var v = data.rates[code]
    if (/^[A-Z]{3}$/.test(code) && typeof v === "number" && isFinite(v) && v > 0) { rates[code] = v; count++ }
    if (count > 400) break
  }
  return rates.USD === 1 ? rates : null
}

// --- Vault (Bitwarden CLI, "bw serve" on 127.0.0.1:8087) ---

var ID_RE = /^[0-9a-fA-F-]{36}$/

function isId(id) {
  return ID_RE.test(String(id || ""))
}

function clip(text, max) {
  var s = String(text == null ? "" : text)
  return s.length > max ? s.slice(0, max) : s
}

var TYPE_LOGIN = 1
var TYPE_NOTE = 2

function folderMap(folders) {
  var map = {}
  var list = Array.isArray(folders) ? folders : []
  for (var i = 0; i < list.length && i < 1000; i++) {
    if (list[i] && list[i].id) map[list[i].id] = clip(list[i].name, 100)
  }
  return map
}

// The list keeps only what the rows show; secrets are fetched per action.
function summarize(items, folders) {
  var names = folderMap(folders)
  var out = []
  var list = Array.isArray(items) ? items : []
  for (var i = 0; i < list.length && out.length < 10000; i++) {
    var it = list[i]
    if (!it || !isId(it.id) || !it.name) continue
    var login = it.login || {}
    var uris = Array.isArray(login.uris) ? login.uris : []
    out.push({
      id: it.id,
      name: clip(it.name, 200),
      user: clip(login.username, 200),
      folder: it.folderId ? (names[it.folderId] || "") : "",
      type: it.type,
      favorite: !!it.favorite,
      hasTotp: !!login.totp,
      uri: clip(uris.length > 0 && uris[0] ? uris[0].uri : "", 2000)
    })
  }
  out.sort(function(a, b) { return (b.favorite - a.favorite) || a.name.localeCompare(b.name) })
  return out
}

function score(item, words) {
  var hay = (item.name + " " + item.user + " " + item.folder + " " + item.uri).toLowerCase()
  var total = 0
  for (var i = 0; i < words.length; i++) {
    var at = hay.indexOf(words[i])
    if (at < 0) return -1
    total += item.name.toLowerCase().indexOf(words[i]) === 0 ? 0 : (at === 0 ? 1 : 2)
  }
  return total
}

function filterVault(items, query, limit) {
  var words = String(query || "").toLowerCase().split(/\s+/).filter(function(w) { return w.length > 0 })
  if (words.length === 0) return items.slice(0, limit)
  var hits = []
  for (var i = 0; i < items.length; i++) {
    var s = score(items[i], words)
    if (s >= 0) hits.push({ s: s, item: items[i] })
  }
  hits.sort(function(a, b) { return a.s - b.s || (b.item.favorite - a.item.favorite) || a.item.name.localeCompare(b.item.name) })
  return hits.slice(0, limit).map(function(h) { return h.item })
}

// Custom fields as "name: value" lines; hidden fields (type 1) keep their type on edit.
function fieldsToText(fields) {
  var list = Array.isArray(fields) ? fields : []
  return list.filter(function(f) { return f && (f.type === 0 || f.type === 1) })
             .map(function(f) { return clip(f.name, 200) + ": " + clip(f.value, 2000) }).join("\n")
}

function textToFields(text, previous) {
  var types = {}
  var prev = Array.isArray(previous) ? previous : []
  var kept = []
  for (var i = 0; i < prev.length; i++) {
    if (!prev[i]) continue
    if (prev[i].type === 0 || prev[i].type === 1) types[prev[i].name] = prev[i].type
    else kept.push(prev[i])
  }
  var out = []
  var lines = String(text || "").split("\n")
  for (var j = 0; j < lines.length; j++) {
    var line = lines[j]
    var at = line.indexOf(":")
    if (at <= 0) continue
    var name = line.slice(0, at).trim()
    if (!name) continue
    out.push({ name: name, value: line.slice(at + 1).trim(), type: types[name] !== undefined ? types[name] : 0, linkedId: null })
  }
  return out.concat(kept)
}

// One item from GET /object/item/:id, flattened for the details view and the form.
function itemToForm(it, folders) {
  if (!it || typeof it !== "object") return null
  var names = folderMap(folders)
  var login = it.login || {}
  var uris = Array.isArray(login.uris) ? login.uris : []
  return {
    id: clip(it.id, 40),
    type: it.type,
    name: clip(it.name, 200),
    user: clip(login.username, 200),
    password: clip(login.password, 1000),
    totp: clip(login.totp, 500),
    hasTotp: !!login.totp,
    uris: uris.map(function(u) { return clip(u && u.uri, 2000) }).filter(function(u) { return u.length > 0 }).slice(0, 20),
    folder: it.folderId ? (names[it.folderId] || "") : "",
    favorite: !!it.favorite,
    notes: clip(it.notes, 20000),
    fieldsText: fieldsToText(it.fields)
  }
}

// Builds the item to POST or PUT. "base" is the item as fetched (edit) or null (new):
// everything the form doesn't show (organization, password history, passkeys) stays as it was.
function formToItem(base, form, folderId) {
  var it = base ? JSON.parse(JSON.stringify(base)) : {
    organizationId: null, collectionIds: null, folderId: null, type: form.type, name: "", notes: null,
    favorite: false, fields: [], login: null, secureNote: null, card: null, identity: null, reprompt: 0
  }
  it.name = form.name
  it.notes = form.notes ? form.notes : null
  it.favorite = !!form.favorite
  it.folderId = folderId || null
  it.fields = textToFields(form.fieldsText, base ? base.fields : [])
  if (it.type === TYPE_LOGIN) {
    var login = it.login || { fido2Credentials: [] }
    var oldUris = Array.isArray(login.uris) ? login.uris : []
    login.username = form.user || null
    login.password = form.password || null
    login.totp = form.totp || null
    login.uris = form.uris.map(function(u) {
      for (var i = 0; i < oldUris.length; i++) if (oldUris[i] && oldUris[i].uri === u) return oldUris[i]
      return { match: null, uri: u }
    })
    it.login = login
  } else if (it.type === TYPE_NOTE) {
    it.secureNote = it.secureNote || { type: 0 }
  }
  return it
}

function splitUris(text) {
  return String(text || "").split(/[\n\s]+/).map(function(u) { return u.trim() }).filter(function(u) { return u.length > 0 }).slice(0, 20)
}

function isWebUri(uri) {
  return /^https?:\/\//i.test(String(uri || ""))
}

// Answers from bw serve: {success, data} or {success:false, message}.
function apiData(text) {
  if (!text || text.length > 50000000) return { ok: false, message: "empty answer" }
  var d
  try { d = JSON.parse(text) } catch (e) { return { ok: false, message: "bad answer" } }
  if (!d || d.success !== true) return { ok: false, message: clip(d && d.message ? d.message : "request failed", 300), raw: { needCode: !!(d && d.needCode) } }
  return { ok: true, data: d.data }
}

// --- System commands: rows matched by the start of any keyword ---

var SYSTEM_COMMANDS = [
  {
    id: "appearance",
    title: "system.appearance",
    subtitle: "system.appearanceSub",
    glyph: "󰔎",
    command: ["sh", "-c", "exec \"$HOME/.local/bin/appearance-toggle\""],
    keywords: ["toggle", "system", "appearance", "dark", "light", "mode", "theme",
               "тема", "темная", "тёмная", "светлая", "оформление", "внешний", "вид", "режим", "ночной"]
  },
  {
    id: "dnd",
    title: "system.dnd",
    subtitle: "system.dndSub",
    glyph: "",
    command: ["omarchy-toggle-notification-silencing"],
    keywords: ["dnd", "do", "not", "disturb", "focus", "silence", "notifications",
               "не", "беспокоить", "фокус", "тишина", "уведомления", "без"]
  },
  {
    id: "stay-awake",
    title: "system.stayAwake",
    subtitle: "system.stayAwakeSub",
    glyph: "\u{F0F4}",
    command: ["omarchy-toggle-idle", "toggle"],
    keywords: ["stay", "awake", "caffeine", "amphetamine", "coffee", "sleep", "idle", "lock",
               "не", "засыпать", "спать", "сон", "бодрствовать", "кофе", "блокировка", "экран"]
  },
  {
    id: "logout",
    title: "system.logout",
    subtitle: "system.logoutSub",
    glyph: "\u{F0343}",
    command: ["omarchy-system", "logout"],
    keywords: ["logout", "log", "out", "sign", "signout", "session", "system",
               "выйти", "выход", "логаут", "разлогиниться", "сеанс", "сессия"]
  },
  {
    id: "reboot",
    title: "system.reboot",
    subtitle: "system.rebootSub",
    glyph: "\u{F0709}",
    command: ["omarchy-system", "reboot"],
    keywords: ["reboot", "restart", "system", "перезагрузка", "перезагрузить", "рестарт", "ребут"]
  },
  {
    id: "shutdown",
    title: "system.shutdown",
    subtitle: "system.shutdownSub",
    glyph: "\u{F0425}",
    command: ["omarchy-system", "shutdown"],
    keywords: ["shutdown", "shut", "down", "power", "off", "poweroff", "turn", "system",
               "выключить", "выключение", "завершить", "работу", "шатдаун"]
  }
]

// VPN profiles (config/bin/vpn list): "vpn", "впн" or the start of a profile name.
function matchVpn(profiles, query) {
  var q = String(query || "").toLowerCase().trim()
  if (q.length < 2) return []
  var words = q.split(/\s+/)
  var vpnWord = /^(vp|vpn|вп|впн)$/.test(words[0]) || /^(vpn|впн)/.test(words[0])
  var rest = vpnWord ? words.slice(1).join(" ") : q
  return (profiles || []).filter(function(p) {
    var name = String(p.name || "").toLowerCase()
    return rest.length === 0 ? vpnWord : name.indexOf(rest) === 0 || (vpnWord && name.indexOf(rest) >= 0)
  })
}

function matchCommands(query) {
  var words = String(query || "").toLowerCase().split(/\s+/).filter(function(w) { return w.length > 0 })
  if (words.length === 0) return []
  return SYSTEM_COMMANDS.filter(function(c) {
    return words.every(function(w) {
      return c.keywords.some(function(k) { return k.indexOf(w) === 0 })
    })
  })
}

// --- Omarchy keybindings (what Ctrl+K used to list): "omarchy-menu-keybindings --records"
// gives "<KEYS>  → <description>\t<dispatcher>\t<arg>" per binding.

// Omarchy names the keys as Hyprland sees them; Cmd and Ctrl are swapped in this VM,
// so SUPER is the physical Ctrl and CTRL the physical Cmd.
var MAC_KEYS = { SUPER: "⌃", CTRL: "⌘", CONTROL: "⌘", ALT: "⌥", SHIFT: "⇧" }

function macShortcut(keys) {
  var parts = String(keys || "").replace(/\s*\+\s*/g, " ").split(/\s+/).filter(function(p) { return p.length > 0 })
  var mods = "", rest = []
  for (var i = 0; i < parts.length; i++) {
    var p = parts[i].toUpperCase()
    if (MAC_KEYS[p]) mods += MAC_KEYS[p]
    else rest.push(parts[i].length === 1 ? parts[i].toUpperCase() : parts[i].charAt(0).toUpperCase() + parts[i].slice(1).toLowerCase())
  }
  return mods + rest.join(" ")
}

function parseBindings(raw) {
  var lines = String(raw || "").split("\n")
  var out = []
  var seen = {}
  for (var i = 0; i < lines.length && out.length < 1000; i++) {
    var line = lines[i]
    var arrow = line.indexOf("→")
    if (arrow < 0) continue
    var keys = line.slice(0, arrow).trim()
    var fields = line.slice(arrow + 1).split("\t")
    var title = fields[0].trim().replace(/\s*\((?:Ctrl|Cmd)\+[^)]*\)$/, "")
    var dispatcher = (fields[1] || "").trim()
    var arg = fields.slice(2).join("\t")
    // Super+letter bindings are wrapped by hypr/terminal-keys.lua and report no dispatcher;
    // they run through _G.terminal_key_action there.
    var letter = (keys.match(/^SUPER \+ ([A-Z])$/) || [])[1] || ""
    if (!title || (!dispatcher && !letter)) continue
    if (/^keybindings$/i.test(title)) continue
    var id = title.toLowerCase()
    if (seen[id]) continue
    seen[id] = true
    out.push({ title: title, keys: macShortcut(keys), dispatcher: dispatcher, arg: arg, letter: letter })
  }
  return out
}

function matchBindings(list, query, limit) {
  var words = String(query || "").toLowerCase().split(/\s+/).filter(function(w) { return w.length > 0 })
  if (words.length === 0 || String(query).trim().length < 2) return []
  var hits = []
  for (var i = 0; i < list.length; i++) {
    var title = list[i].title.toLowerCase()
    var titleWords = title.split(/[^a-zа-яё0-9]+/)
    var score = 0, ok = true
    for (var w = 0; w < words.length && ok; w++) {
      if (titleWords.some(function(t) { return t.indexOf(words[w]) === 0 })) score += title.indexOf(words[w]) === 0 ? 0 : 1
      else if (title.indexOf(words[w]) >= 0) score += 2
      else ok = false
    }
    if (ok) hits.push({ s: score, b: list[i] })
  }
  hits.sort(function(a, b) { return a.s - b.s || a.b.title.localeCompare(b.b.title) })
  return hits.slice(0, limit).map(function(h) { return h.b })
}

// The command that runs a binding, delayed a moment so the spotlight is gone
// and the action lands on the window that was active before it.
function bindingCommand(b) {
  var run = b.dispatcher
    ? ["omarchy-menu-keybindings", "--dispatch", b.dispatcher, b.arg]
    : ["hyprctl", "dispatch", "_G.terminal_key_action(\"" + b.letter + "\")"]
  return ["sh", "-c", "sleep 0.15; exec \"$@\"", "sh"].concat(run)
}

// Physical letter keys, read from the xkb keycode so they work on any layout.
var ROWS = [[24, "QWERTYUIOP"], [38, "ASDFGHJKL"], [52, "ZXCVBNM"]]

function letterOf(scanCode) {
  for (var r = 0; r < ROWS.length; r++) {
    var i = scanCode - ROWS[r][0]
    if (i >= 0 && i < ROWS[r][1].length) return ROWS[r][1][i]
  }
  return ""
}
