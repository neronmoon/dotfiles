-- Every window floats, and there is no way to tile one.
-- Floating is the default layout (setup.sh writes workspace-layouts/default.lua);
-- here go the ways out of it. Ghostty maps Super+letter itself (ghostty/config),
-- so dropping these bindings keeps Ctrl+T / Ctrl+L working in the terminal.
local function drop(keys)
  hl.unbind(keys)
  if _G.bind_registry then _G.bind_registry[keys:gsub("%s+", ""):upper()] = nil end
end

drop("SUPER + T")          -- toggle floating/tiling
drop("SUPER + J")          -- toggle split (tiling only)
drop("SUPER + L")          -- cycle workspace layout
drop("SUPER + ALT + L")
drop("XF86Display")

-- Omarchy's pop-out toggles floating, so on a floating window it tiled it.
-- Keep the useful half: pin the window on top of the others.
o.rebind("SUPER + O", "Keep window on top", hl.dsp.window.pin({}))

-- Safety net: whatever tiles a window (a script, the IPC, an app's request),
-- float it straight back. Special workspaces and fullscreen windows are left alone.
local function refloat(window)
  if not window or window.floating then return end
  if (window.fullscreen or 0) ~= 0 then return end
  local ws = window.workspace
  if not ws or ws.special or (ws.id or 0) < 1 then return end
  hl.dispatch(hl.dsp.window.float({ action = "on", window = window }))
end
hl.on("window.update_state", refloat)
hl.on("window.open", function(window)
  hl.timer(function() refloat(window) end, { type = "oneshot", timeout = 100 })
end)
