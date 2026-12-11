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
drop("SUPER + mouse_down")
drop("SUPER + mouse_up")

-- Three- and four-finger horizontal swipes switched workspaces / moved the window.
for _, fingers in ipairs({ 3, 4 }) do
  hl.gesture({ fingers = fingers, direction = "left", action = "unset" })
  hl.gesture({ fingers = fingers, direction = "right", action = "unset" })
end
