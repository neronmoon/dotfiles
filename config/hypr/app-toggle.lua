local toggle = os.getenv("HOME") .. "/.local/bin/app-toggle "
local editor = os.getenv("HOME") .. "/.local/bin/editor-toggle "

o.bind("ALT + S", "Toggle current editor", editor .. "toggle")
o.rebind("SUPER + ALT + SHIFT + M", "Next editor", editor .. "next")
o.bind("ALT + X", "Toggle Cursor", toggle .. "cursor cursor")
o.bind("ALT + E", "Toggle Telegram", toggle .. "org.telegram.desktop flatpak run org.telegram.desktop")
-- Private web apps by name (addresses in ~/.config/omarchy-private/webapps).
o.bind("ALT + T", "Toggle Time", os.getenv("HOME") .. "/.local/bin/webapp-toggle Time")

-- Cmd+T (Ctrl+T here) in a web app window opens a new tab in a full Chrome
-- window. In Time it does nothing instead; every other window gets Ctrl+T as
-- before. The window class comes from Time's address in the private webapps
-- file (vivaldi-<host>__-Default: web apps open in Vivaldi), so the address stays out of this repo.
local function webapp_class(name)
  local file = io.open(os.getenv("HOME") .. "/.config/omarchy-private/webapps", "r")
  if not file then return nil end
  for line in file:lines() do
    local app, url = line:match("^([^|]+)|([^|]+)")
    if app == name and url then
      file:close()
      local host = url:gsub("^%a+://", ""):gsub("/.*$", "")
      return "vivaldi-" .. host .. "__-Default"
    end
  end
  file:close()
  return nil
end

local time_class = webapp_class("Time")
if time_class then
  hl.bind("CTRL + T", function()
    local window = hl.get_active_window()
    if window and window.class == time_class then return end
    hl.dispatch(hl.dsp.send_key_state({ mods = "CTRL", key = "T", state = "down" }))
    hl.timer(function()
      hl.dispatch(hl.dsp.send_key_state({ mods = "CTRL", key = "T", state = "up" }))
    end, { timeout = 30, type = "oneshot" })
  end, { description = "New tab (Cmd+T), nothing in Time" })
end
o.bind("ALT + A", "Toggle browser", toggle .. "'vivaldi-stable' omarchy-launch-browser")
o.bind("ALT + D", "Toggle terminal", toggle .. "'foot|com.mitchellh.ghostty|Alacritty|kitty' omarchy-launch-terminal")
-- The Mac sends Caps Lock as F13 (hidutil). XKB maps that key to XF86Tools, not F13, so bind it by keycode.
o.bind("code:191", "Switch keyboard layout (Caps Lock via Mac)", "hyprctl switchxkblayout all next")
hl.unbind("SUPER + SHIFT + O")
o.rebind("CTRL + SPACE", "Switch keyboard layout (Cmd+Space)", "hyprctl switchxkblayout all next")

-- Cmd+Tab like macOS. Cmd and Ctrl are swapped in input.lua, so the physical Cmd
-- key arrives as Ctrl: hold it, press Tab to walk the open apps, release to switch
-- (the release is caught by app-switcher-wait-release, Hyprland cannot see it after Tab).
local switcher = function(name) return hl.dsp.global("neronmoon:app-switcher." .. name) end
hl.unbind("CTRL + TAB")
hl.unbind("CTRL + SHIFT + TAB")
hl.bind("CTRL + TAB", switcher("next"), { description = "App switcher (Cmd+Tab)" })
hl.bind("CTRL + SHIFT + TAB", switcher("previous"), { description = "App switcher, backwards (Cmd+Shift+Tab)" })

-- The physical Ctrl key is Super now, so hand Ctrl+Tab to the app as on a Mac (next tab).
local function pass_ctrl_tab(mods)
  return function()
    hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = "Tab", state = "down" }))
    hl.timer(function()
      hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = "Tab", state = "up" }))
    end, { timeout = 50, type = "oneshot" })
  end
end
o.rebind("SUPER + TAB", "Next tab (Ctrl+Tab)", pass_ctrl_tab("CTRL"))
o.rebind("SUPER + SHIFT + TAB", "Previous tab (Ctrl+Shift+Tab)", pass_ctrl_tab("CTRL + SHIFT"))

-- Cmd+Q quits the app (all its windows), like macOS. Physical Cmd arrives as Ctrl.
o.rebind("CTRL + Q", "Quit app (Cmd+Q)", os.getenv("HOME") .. "/.local/bin/app-quit")

-- Option+P: Bitwarden vault in Spotlight (Raycast's rbw search on the Mac).
o.bind("ALT + P", "Vault (Option+P)", hl.dsp.global("neronmoon:spotlight.vault"))
