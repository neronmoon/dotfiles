local toggle = os.getenv("HOME") .. "/.local/bin/app-toggle "
local editor = os.getenv("HOME") .. "/.local/bin/editor-toggle "

o.bind("ALT + S", "Toggle current editor", editor .. "toggle")
o.rebind("SUPER + ALT + SHIFT + M", "Next editor", editor .. "next")
o.bind("ALT + X", "Toggle Cursor", toggle .. "cursor cursor")
o.bind("ALT + E", "Toggle Telegram", toggle .. "org.telegram.desktop flatpak run org.telegram.desktop")
-- Private web apps by name (addresses in ~/.config/omarchy-private/webapps).
o.bind("ALT + T", "Toggle Time", os.getenv("HOME") .. "/.local/bin/webapp-toggle Time")
o.bind("ALT + A", "Toggle browser", toggle .. "'vivaldi.*' omarchy-launch-browser")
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
