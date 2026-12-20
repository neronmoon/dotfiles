-- Cmd+Shift+G in Files (Folio) opens "go to folder" like in Finder: Folio's own key
-- for typing a path is Ctrl+L. Cmd is CTRL here (input.lua swaps Cmd and Ctrl).
-- In every other app Cmd+Shift+G reaches the app unchanged.
local function send(mods, key)
  hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "down" }))
  hl.timer(function()
    hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "up" }))
  end, { timeout = 30, type = "oneshot" })
end

hl.bind("CTRL + SHIFT + G", function()
  local window = hl.get_active_window()
  if window and window.class == "folio" then
    send("CTRL", "L")
  else
    send("CTRL SHIFT", "G")
  end
end, { description = "Go to folder in Files (Cmd+Shift+G)" })
