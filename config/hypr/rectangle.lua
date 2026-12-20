local TITLEBAR_HEIGHT = 24

local function usable_area(monitor)
  local width = math.floor(monitor.width / monitor.scale)
  local height = math.floor(monitor.height / monitor.scale)
  if (monitor.transform or 0) % 2 == 1 then
    width, height = height, width
  end
  local reserved = monitor.reserved or {}
  return {
    x = (monitor.x or 0) + (reserved.left or 0),
    y = (monitor.y or 0) + (reserved.top or 0),
    width = width - (reserved.left or 0) - (reserved.right or 0),
    height = height - (reserved.top or 0) - (reserved.bottom or 0),
  }
end

local function has_tag(window, name)
  for _, tag in ipairs(window.tags or {}) do
    if tag:gsub("%*$", "") == name then
      return true
    end
  end
  return false
end

local function place(window, share_x, share_width)
  if not window or not window.monitor or not window.monitor.width then
    return
  end
  -- A maximized window (hypr/maximized.lua) stops being one; the snap places it.
  if nm_max and nm_max.is(window) then nm_max.restore(window, true) end
  local function apply()
    local area = usable_area(window.monitor)
    local titlebar = hl.plugin and hl.plugin.hyprbars and not has_tag(window, "chromium-based-browser") and not has_tag(window, "self-framed") and TITLEBAR_HEIGHT or 0
    hl.dispatch(hl.dsp.window.resize({
      x = math.floor(area.width * share_width),
      y = area.height - titlebar,
      relative = false,
      window = window,
    }))
    local width = math.floor(area.width * share_width)
    local left = area.x + math.floor(area.width * share_x)
    if share_x + share_width > 0.999 then
      left = area.x + area.width - width
    end
    hl.dispatch(hl.dsp.window.move({
      x = left,
      y = area.y + titlebar,
      relative = false,
      window = window,
    }))
  end
  if window.floating then
    apply()
  else
    hl.dispatch(hl.dsp.window.float({ action = "on", window = window }))
    hl.timer(apply, { type = "oneshot", timeout = 1 })
  end
end

local function snap(share_x, share_width)
  return function()
    place(hl.get_active_window(), share_x, share_width)
  end
end

-- Rectangle's "Repeated commands: cycle sizes on half actions": pressing a half again
-- on the same window walks 1/2 -> 2/3 -> 3/4 -> 1/4 -> 1/3 -> 1/2.
local CYCLE = { 1 / 2, 2 / 3, 3 / 4, 1 / 4, 1 / 3 }
local last_half = {}

local function pair(value)
  if type(value) ~= "table" then return nil end
  return value.x or value[1], value.y or value[2]
end

-- Whether the window still sits where the last half action put it (not moved by hand since).
local function still_placed(window, share_x, share_width)
  local x = pair(window.at)
  local width = pair(window.size)
  if not x or not width or not window.monitor then return true end
  local area = usable_area(window.monitor)
  local expected = area.x + math.floor(area.width * share_x)
  if share_x + share_width > 0.999 then
    expected = area.x + area.width - math.floor(area.width * share_width)
  end
  return math.abs(x - expected) <= 4
    and math.abs(width - math.floor(area.width * share_width)) <= 4
end

local function half(side)
  return function()
    local window = hl.get_active_window()
    if not window then return end
    local index = 1
    local prev = last_half
    if prev.address == window.address and prev.side == side then
      local width = CYCLE[prev.index]
      local x = side == "left" and 0 or 1 - width
      if still_placed(window, x, width) then
        index = prev.index % #CYCLE + 1
      end
    end
    local width = CYCLE[index]
    place(window, side == "left" and 0 or 1 - width, width)
    last_half = { address = window.address, side = side, index = index }
  end
end

o.rebind("CTRL + SHIFT + comma", "Left half, repeat to cycle sizes", half("left"))
o.rebind("CTRL + SHIFT + period", "Right half, repeat to cycle sizes", half("right"))
-- Maximize as the green button does (hypr/maximized.lua): the top bar becomes the window's header.
o.rebind("CTRL + SHIFT + M", "Maximize", function()
  local window = hl.get_active_window()
  if window and nm_max then nm_max.toggle(window) end
end)
o.rebind("CTRL + SHIFT + bracketright", "Next display", o.workspaces.move_window_to_monitor("r"))
o.rebind("CTRL + SHIFT + bracketleft", "Previous display", o.workspaces.move_window_to_monitor("l"))

-- Vivaldi is a Chromium browser Omarchy doesn't list: tag it so it gets no extra
-- titlebar over its own tab strip (and the other browser rules), like Chrome. Only the
-- browser window: its web apps (vivaldi-<host>__-Default) have no tab strip and keep
-- Omarchy's titlebar, like Chrome's.
o.window("^(vivaldi-stable|Vivaldi-flatpak)$", { tag = "+chromium-based-browser" })
if hl.plugin and hl.plugin.hyprbars then
  -- Never a titlebar, maximized or not: Vivaldi has its own buttons in the tab strip.
  hl.window_rule({ match = { class = "^(vivaldi-stable|Vivaldi-flatpak)$" }, ["hyprbars:no_bar"] = true })
end

-- New windows open at the size the app asks for, placed by Omarchy (not maximized);
-- an app reopening where it was closed (window-memory.lua) is left there.

local function send_once(mods, key)
  return function()
    hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "down" }))
    hl.timer(function()
      hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "up" }))
    end, { timeout = 50, type = "oneshot" })
  end
end

-- then_backspace: select to the line start, then delete it (Cmd+Backspace in GUI apps).
local function terminal_or(term_mods, term_key, other_mods, other_key, then_backspace)
  return function()
    local window = hl.get_active_window()
    if window and has_tag(window, "terminal") then
      send_once(term_mods, term_key)()
    elseif other_key then
      send_once(other_mods, other_key)()
      if then_backspace then
        hl.timer(function() send_once("", "BackSpace")() end, { timeout = 80, type = "oneshot" })
      end
    end
  end
end

o.rebind("CTRL + LEFT", "Line start (Cmd+Left)", terminal_or("CTRL", "A", "", "Home"))
o.rebind("CTRL + RIGHT", "Line end (Cmd+Right)", terminal_or("CTRL", "E", "", "End"))
-- Cmd+Up / Cmd+Down: to the top / bottom of the page or text, as on a Mac (Ctrl+Home / Ctrl+End);
-- with Shift — select to there. Terminals get the keys as they are.
o.rebind("CTRL + UP", "Top of page (Cmd+Up)", terminal_or("CTRL", "Up", "CTRL", "Home"))
o.rebind("CTRL + DOWN", "Bottom of page (Cmd+Down)", terminal_or("CTRL", "Down", "CTRL", "End"))
o.rebind("CTRL + SHIFT + UP", "Select to top (Cmd+Shift+Up)", terminal_or("CTRL + SHIFT", "Up", "CTRL + SHIFT", "Home"))
o.rebind("CTRL + SHIFT + DOWN", "Select to bottom (Cmd+Shift+Down)", terminal_or("CTRL + SHIFT", "Down", "CTRL + SHIFT", "End"))
o.rebind("CTRL + BACKSPACE", "Delete to line start (Cmd+Backspace)", terminal_or("CTRL", "U", "SHIFT", "Home", true))
o.rebind("CTRL + K", "Clear terminal (Cmd+K)", terminal_or("CTRL", "L", "CTRL", "K"))

-- Option keys edit by word like on a Mac. GUI apps on Linux use Ctrl for that; terminals
-- (bash/readline) understand Alt+Backspace and Alt+B / Alt+F themselves.
-- Held down they repeat, word after word, like any key.
local REPEAT = { repeating = true }
o.rebind("ALT + BACKSPACE", "Delete word (Option+Backspace)", terminal_or("ALT", "BackSpace", "CTRL", "BackSpace"), REPEAT)
o.rebind("ALT + DELETE", "Delete next word (Option+Delete)", terminal_or("ALT", "D", "CTRL", "Delete"), REPEAT)
o.rebind("ALT + LEFT", "Word left (Option+Left)", terminal_or("ALT", "B", "CTRL", "Left"), REPEAT)
o.rebind("ALT + RIGHT", "Word right (Option+Right)", terminal_or("ALT", "F", "CTRL", "Right"), REPEAT)
o.rebind("ALT + SHIFT + LEFT", "Select word left", terminal_or("ALT", "B", "CTRL + SHIFT", "Left"), REPEAT)
o.rebind("ALT + SHIFT + RIGHT", "Select word right", terminal_or("ALT", "F", "CTRL + SHIFT", "Right"), REPEAT)
