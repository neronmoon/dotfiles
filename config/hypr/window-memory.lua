-- Apps open where they were closed, as on macOS. Omarchy places a new floating
-- window where it would have tiled (alone it fills the screen), so each app's
-- last position and size are remembered by window class and given back the
-- next time it opens. Only an app's first window is restored: a second window,
-- or a dialog or media viewer with the same class, opens as Omarchy places it.
-- Saved in ~/.local/state/hypr-window-geometry, one "class<TAB>x<TAB>y<TAB>w<TAB>h" per line.

local STATE = os.getenv("HOME") .. "/.local/state/hypr-window-geometry"
local saved = {}

local function load()
  local file = io.open(STATE, "r")
  if not file then return end
  for line in file:lines() do
    local class, x, y, w, h = line:match("^(.-)\t(-?%d+)\t(-?%d+)\t(%d+)\t(%d+)$")
    if class and not class:lower():match("%.exe$") then
      saved[class] = { x = tonumber(x), y = tonumber(y), w = tonumber(w), h = tonumber(h) }
    end
  end
  file:close()
end

local function store()
  local file = io.open(STATE, "w")
  if not file then return end
  for class, g in pairs(saved) do
    file:write(class, "\t", g.x, "\t", g.y, "\t", g.w, "\t", g.h, "\n")
  end
  file:close()
end

local function xy(v)
  if type(v) ~= "table" then return nil end
  return v.x or v[1], v.y or v[2]
end

-- An ordinary window, floating and not fullscreen, on a normal workspace or
-- put away: hidden by app-toggle (Option+letter) or minimized to the dock keeps
-- the spot it will come back to.
local PUT_AWAY = { ["special:hidden"] = true, ["special:minimized"] = true }
local function ordinary(window)
  if not window or not window.class or window.class == "" or not window.floating then return false end
  if (window.fullscreen or 0) ~= 0 or window.pinned then return false end
  local ws = window.workspace
  if not ws then return false end
  if ws.special then return PUT_AWAY[ws.name] == true end
  return (ws.id or 0) >= 1
end

local function same_class(class, except)
  local n = 0
  for _, other in ipairs(hl.get_windows() or {}) do
    if other.class == class and other.address ~= except then n = n + 1 end
  end
  return n
end

-- Remember an app's window only while it is the app's only one, so a dialog
-- or a second window does not take the main window's place.
local function remember(window)
  if not ordinary(window) or same_class(window.class, window.address) > 0 then return false end
  -- Wine windows (class "something.exe") size themselves; a remembered size
  -- squeezes Battle.net's login page and keeps Wine's helper windows around.
  if window.class:lower():match("%.exe$") then return false end
  local x, y = xy(window.at)
  local w, h = xy(window.size)
  if not (x and y and w and h) or w < 50 or h < 50 then return false end
  local g = saved[window.class]
  if g and g.x == x and g.y == y and g.w == w and g.h == h then return false end
  saved[window.class] = { x = x, y = y, w = w, h = h }
  return true
end

local function snapshot()
  local changed = false
  for _, window in ipairs(hl.get_windows() or {}) do
    if remember(window) then changed = true end
  end
  if changed then store() end
end

-- The saved spot only if it still fits on the window's monitor.
local function fits(window, g)
  local m = window.monitor
  if not m or not m.width or not m.scale then return false end
  local mw, mh = math.floor(m.width / m.scale), math.floor(m.height / m.scale)
  local mx, my = m.x or 0, m.y or 0
  return g.x >= mx and g.y >= my and g.x + g.w <= mx + mw and g.y + g.h <= my + mh
end

load()

-- rectangle.lua maximizes new app windows; it leaves alone one this restores.
_G.window_memory_restores = function(window)
  local class = window and window.class
  return class ~= nil and saved[class] ~= nil and same_class(class, window.address) == 0
end

hl.on("window.close", function(window)
  if remember(window) then store() end
end)

-- Moves and resizes have no event of their own, so look every few seconds;
-- closing still saves the last spot at once.
hl.timer(snapshot, { timeout = 3000, type = "repeat" })

-- Each remembered app gets a window rule that floats its window at the saved
-- size and spot from its first frame, so it opens in place instead of opening
-- full and then jumping. While the app has a window open the rule is off, so a
-- second window or a dialog opens as Omarchy places it; it comes back, with the
-- spot the app was closed at, when its last window goes.
local function rule_name(class)
  return "window-memory:" .. class
end

local function escape(class)
  -- Only what is special outside a bracket: a hyphen stays as it is.
  return (class:gsub("[%^%$%(%)%.%[%]%*%+%?|\\{}]", "\\%0"))
end

-- Declared through Omarchy's o.window the first time, which also lists the app
-- as floating on its own, so Omarchy's open rule (which sizes and places every
-- new window) passes it over; later changes reuse the rule's name.
local declared = {}

local function enable_rule(class)
  local g = saved[class]
  if not g then return end
  local rule = {
    name = rule_name(class),
    enabled = true,
    float = true,
    size = g.w .. " " .. g.h,
    move = g.x .. " " .. g.y,
  }
  if declared[class] then
    rule.match = { class = "^" .. escape(class) .. "$" }
    hl.window_rule(rule)
  else
    declared[class] = true
    o.window("^" .. escape(class) .. "$", rule)
  end
end

local function disable_rule(class)
  if declared[class] then
    hl.window_rule({ name = rule_name(class), enabled = false })
  end
end

for class in pairs(saved) do
  enable_rule(class)
  if same_class(class) > 0 then disable_rule(class) end
end

hl.on("window.open", function(window)
  local class = window and window.class
  if not class or not saved[class] then return end
  disable_rule(class)
  -- A spot from another monitor layout may no longer fit: then let Omarchy place it.
  local g = saved[class]
  if same_class(class, window.address) ~= 0 then return end
  if not fits(window, g) then
    hl.timer(function()
      hl.dispatch(hl.dsp.window.center({ window = window }))
    end, { type = "oneshot", timeout = 100 })
    return
  end
  -- Some apps size their first window themselves (Vivaldi and other Chromium
  -- browsers restore their own last size), and Hyprland then centers it. Put
  -- such a window on its spot right after it opens.
  -- The window may be gone (and its address cleared) before the timer fires,
  -- as Wine's short-lived windows are: keep the address from the open event.
  local address = window.address
  if not address then return end
  local function settle()
    local current = hl.get_window and hl.get_window("address:" .. address)
    if not current or not ordinary(current) then return end
    local x, y = xy(current.at)
    local w, h = xy(current.size)
    if math.abs(x - g.x) + math.abs(y - g.y) + math.abs(w - g.w) + math.abs(h - g.h) <= 4 then return end
    hl.dispatch(hl.dsp.window.resize({ x = g.w, y = g.h, relative = false, window = current }))
    hl.dispatch(hl.dsp.window.move({ x = g.x, y = g.y, relative = false, window = current }))
  end
  hl.timer(settle, { type = "oneshot", timeout = 80 })
  hl.timer(settle, { type = "oneshot", timeout = 600 })
end)

hl.on("window.destroy", function(window)
  local class = window and window.class
  if class and saved[class] and same_class(class, window.address) == 0 then
    enable_rule(class)
  end
end)
