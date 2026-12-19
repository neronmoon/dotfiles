-- Maximized windows, macOS style: a maximized window fills the screen under the
-- top bar and has no titlebar of its own: the top bar is its header. Its
-- close/minimize/restore buttons show in the bar (neronmoon.window-controls), and
-- dragging the bar's empty space pulls it out (the cloned bar, neronmoon.bar).
--
-- Hyprland's own maximized state is a fullscreen mode: one window per workspace,
-- and focusing another window hands it over. So maximized here is a tag and a
-- size instead, any number of windows at once. Whatever asks Hyprland to
-- maximize (the green button, a titlebar double click, an app) is turned into it.
-- Loaded after toggles.lua, which loads hyprbars.
--
-- From outside (the bar, keys): hyprctl dispatch '(function() nm_max.restore("0x…") return hl.dsp.exec_cmd("true") end)()'

local TAG = "maximized"
local saved = {}

local function has_tag(window, name)
  for _, tag in ipairs(window.tags or {}) do
    if tag:gsub("%*$", "") == name then return true end
  end
  return false
end

local function pair(value)
  if type(value) ~= "table" then return nil end
  return value.x or value[1], value.y or value[2]
end

local function key(address)
  return tostring(address or ""):gsub("^0x", ""):lower()
end

local function find(address)
  local wanted = key(address)
  for _, window in ipairs(hl.get_windows()) do
    if key(window.address) == wanted then return window end
  end
  return nil
end

local function usable_area(monitor)
  local width = math.floor(monitor.width / monitor.scale)
  local height = math.floor(monitor.height / monitor.scale)
  if (monitor.transform or 0) % 2 == 1 then width, height = height, width end
  local reserved = monitor.reserved or {}
  return {
    x = (monitor.x or 0) + (reserved.left or 0),
    y = (monitor.y or 0) + (reserved.top or 0),
    width = width - (reserved.left or 0) - (reserved.right or 0),
    height = height - (reserved.top or 0) - (reserved.bottom or 0),
  }
end

local function fullscreen_state(window)
  local state = window.fullscreen
  if type(state) == "table" then state = state.internal or state.mode or state[1] end
  if state == "maximized" then return 1 end
  return tonumber(state) or 0
end

local function geometry(window, x, y, w, h)
  hl.dispatch(hl.dsp.window.resize({ x = w, y = h, relative = false, window = window }))
  hl.dispatch(hl.dsp.window.move({ x = x, y = y, relative = false, window = window }))
end

local M = {}

-- Browsers with their own tab strip and buttons (Vivaldi, Chrome: tagged in
-- rectangle.lua / by Omarchy) maximize the same way, but never have a titlebar
-- and get no buttons in the top bar (neronmoon.window-controls checks this tag).
-- Their web apps aren't tagged and get the buttons.
function M.excluded(window)
  return window ~= nil and has_tag(window, "chromium-based-browser")
end

function M.is(window)
  return window ~= nil and has_tag(window, TAG)
end

function M.maximize(window)
  if type(window) ~= "table" and type(window) ~= "userdata" then window = find(window) end
  if not window or not window.monitor or not window.monitor.width then return end
  -- Already maximized: only fit it to the screen again, keeping the size to restore.
  if not M.is(window) then
    local x, y = pair(window.at)
    local w, h = pair(window.size)
    if x and w then saved[key(window.address)] = { x = x, y = y, w = w, h = h } end
  end
  if not window.floating then
    hl.dispatch(hl.dsp.window.float({ action = "on", window = window }))
  end
  hl.dispatch(hl.dsp.window.tag({ tag = "+" .. TAG, window = window }))
  local area = usable_area(window.monitor)
  geometry(window, area.x, area.y, area.width, area.height)
end

-- keep_place: only take the state away (a half snap places it itself).
function M.restore(window, keep_place)
  if type(window) ~= "table" and type(window) ~= "userdata" then window = find(window) end
  if not window or not M.is(window) then return end
  hl.dispatch(hl.dsp.window.tag({ tag = "-" .. TAG, window = window }))
  hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = window }))
  if keep_place then return end
  local g = saved[key(window.address)]
  -- A size as big as the screen (a window that opened maximized, or was stretched
  -- by hand) is no size to come back to.
  if g and window.monitor and window.monitor.width then
    local area = usable_area(window.monitor)
    if g.w >= area.width - 8 and g.h >= area.height - 40 then g = nil end
  end
  if not g and window.monitor and window.monitor.width then
    local area = usable_area(window.monitor)
    local w, h = math.floor(area.width * 0.7), math.floor(area.height * 0.75)
    g = { x = area.x + math.floor((area.width - w) / 2), y = area.y + math.floor((area.height - h) / 2), w = w, h = h }
  end
  saved[key(window.address)] = nil
  if g then geometry(window, g.x, g.y, g.w, g.h) end
end

-- Whether the window still fills the screen under the bar, as maximize left it.
local function fills(window)
  if not window.monitor or not window.monitor.width then return true end
  local area = usable_area(window.monitor)
  local x, y = pair(window.at)
  local w, h = pair(window.size)
  if not x or not w then return true end
  return math.abs(x - area.x) <= 4 and math.abs(y - area.y) <= 4
    and math.abs(w - area.width) <= 4 and math.abs(h - area.height) <= 4
end

-- A maximized window moved or resized by hand (Vivaldi by its tab strip, any
-- window with Super + drag) is filled out again first; only one that still
-- fills the screen goes back to its size from before.
function M.toggle(window)
  if type(window) ~= "table" and type(window) ~= "userdata" then window = find(window) end
  if not window then return end
  if M.is(window) and fills(window) then M.restore(window) else M.maximize(window) end
end

nm_max = M

-- Hyprland's maximized state, from any source, becomes ours.
local function adopt(window)
  if not window or fullscreen_state(window) ~= 1 then return end
  hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized", action = "unset", window = window }))
  hl.timer(function()
    M.maximize(find(window.address) or window)
  end, { type = "oneshot", timeout = 30 })
end

if hl.plugin and hl.plugin.hyprbars then
  hl.window_rule({ match = { tag = TAG }, ["hyprbars:no_bar"] = true })
  -- Browsers with their own tab strip: never a titlebar. Here, after toggles.lua,
  -- because Omarchy's own rule for them ("csd": a bar whenever the browser stops
  -- drawing its frame) is set there, after the user files, and would win.
  hl.window_rule({ match = { tag = "chromium-based-browser" }, ["hyprbars:no_bar"] = true })
end

hl.on("window.fullscreen", function(window)
  hl.timer(function() adopt(find(window.address) or window) end, { type = "oneshot", timeout = 1 })
end)

-- The focused window comes to the front, as on macOS, however it got focus
-- (Cmd+Tab, the dock, a notification, a focus dispatch): screen-sized windows
-- would otherwise hide it.
hl.on("window.active", function(window)
  if window and window.address and window.floating then
    hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = window }))
  end
end)

hl.on("window.close", function(window)
  if window then saved[key(window.address)] = nil end
end)

hl.on("config.reloaded", function()
  for _, window in ipairs(hl.get_windows()) do adopt(window) end
end)
