-- One workspace only: no keys or gestures that switch or move to other workspaces.
-- The bar's workspace widget is removed in omarchy/shell.json.
-- Special workspaces (scratchpad, Quake console, app-toggle's hidden) stay.
local function drop(keys)
  hl.unbind(keys)
  if _G.bind_registry then _G.bind_registry[keys:gsub("%s+", ""):upper()] = nil end
end

-- Physical Ctrl (Super) + 1..0, with Shift and Shift+Alt: switch / move window.
for workspace = 1, 10 do
  local key = "code:" .. tostring(workspace + 9)
  drop("SUPER + " .. key)
  drop("SUPER + SHIFT + " .. key)
  drop("SUPER + SHIFT + ALT + " .. key)
end

-- Super+Tab / Super+Shift+Tab already pass Ctrl+Tab to apps (app-toggle.lua).
drop("SUPER + CTRL + TAB")
-- Moving a whole workspace to another monitor would swap the monitors' own ones.
for _, dir in ipairs({ "LEFT", "RIGHT", "UP", "DOWN" }) do drop("SUPER + SHIFT + ALT + " .. dir) end
drop("SUPER + mouse_down")
drop("SUPER + mouse_up")

-- Anything else that lands on another workspace (a script, a launcher, a stray
-- dispatch) is pulled back: windows go to their monitor's first workspace, and
-- the screen returns to it. Each monitor keeps its own first workspace
-- (default/hypr/monitor-workspaces.lua).
local function regular(ws)
  return ws and not ws.special and (ws.id or 0) >= 1
end

local function home(monitor)
  return o.workspaces.workspace_id(monitor, 1)
end

local function sweep()
  for _, window in ipairs(hl.get_windows()) do
    local ws = window.workspace
    if regular(ws) and ws.monitor then
      local id = home(ws.monitor)
      if ws.id ~= id then
        hl.dispatch(hl.dsp.window.move({ workspace = tostring(id), follow = false, window = window }))
      end
    end
  end
  local monitor = hl.get_active_monitor()
  local active = monitor and monitor.active_workspace
  if regular(active) and active.id ~= home(monitor) then
    hl.dispatch(hl.dsp.focus({ workspace = tostring(home(monitor)) }))
  end
end

local function later()
  hl.timer(sweep, { type = "oneshot", timeout = 50 })
end
hl.on("workspace.active", later)
hl.on("window.open", later)
hl.on("window.move_to_workspace", later)
later()

-- Three- and four-finger horizontal swipes switched workspaces / moved the window.
for _, fingers in ipairs({ 3, 4 }) do
  hl.gesture({ fingers = fingers, direction = "left", action = "unset" })
  hl.gesture({ fingers = fingers, direction = "right", action = "unset" })
end
