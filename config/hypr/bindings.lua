-- Keep only your personal keybinding overrides here. Add new bindings with
-- o.bind or replace defaults with o.rebind.

-- See current bindings and descriptions:
--   omarchy menu keybindings --print

-- To disable every Omarchy default binding, set this in
-- ~/.config/hypr/hyprland.lua before require("default.hypr.omarchy"), then add
-- only the bindings you want below:
--   omarchy_default_bindings = false

-- To disable only the preinstalled app/webapp bindings, set this in the same
-- place in ~/.config/hypr/hyprland.lua:
--   omarchy_preinstalled_bindings = false

-- Add a new binding. xdg-terminal-exec opens the default terminal.
-- o.bind("SUPER + SHIFT + R", "SSH", "xdg-terminal-exec -e ssh your-server")

-- Change an existing binding. o.rebind takes the same arguments as o.bind.
-- This example replaces the default file manager with Flea.
-- o.rebind("SUPER + SHIFT + F", "File manager", { launch = "flea" })

-- Disable a default binding without replacing it.
-- hl.unbind("SUPER + SHIFT + B")

-- Logitech MX Keys examples:
-- o.bind("SUPER + H", nil, "voxtype record toggle")
-- o.bind("SUPER + PERIOD", nil, { panel = "omarchy.emojis" })

-- Ctrl (Super) + Space opens the spotlight; Cmd+Space switches layout (app-toggle.lua).
o.rebind("SUPER + SPACE", "Spotlight (Ctrl+Space)", hl.dsp.global("neronmoon:spotlight.toggle"))

-- Ctrl (Super) + K: the keybindings menu is gone, its actions are in the spotlight.
-- In Ghostty Ctrl+K still reaches the shell (ghostty/config sends ^K).
hl.unbind("SUPER + K")
if _G.bind_registry then _G.bind_registry["SUPER+K"] = nil end

-- Brightness down past the lowest step turns the built-in screen's backlight off, as on a Mac
-- (config/bin/brightness-display); brightness up turns it back on.
o.rebind("XF86MonBrightnessDown", "Brightness down", "$HOME/.local/bin/brightness-display 5%-", { locked = true, repeating = true })
o.rebind("XF86MonBrightnessUp", "Brightness up", "$HOME/.local/bin/brightness-display +5%", { locked = true, repeating = true })

require("hypr.app-toggle")
require("hypr.rectangle")
require("hypr.screenshots")
require("hypr.workspaces")
require("hypr.floating")
require("hypr.lid")
require("hypr.folio-keys")
