-- WoW Forever (arm64 Wine, see setup.sh): Wine names the game window after its
-- exe. Mark it as a game (Omarchy's game rules: idle inhibit, touchpad while
-- typing) and make it truly fullscreen. Maximized it sits below the top bar
-- while the game still renders for the whole screen, so the picture is shifted.
-- The open rule alone is not enough: WoW maximizes its window itself right
-- after it maps (GxMaximize), so fullscreen it again once it has settled.
local WOW = "^wow-arm64\\.exe$"
o.window(WOW, { tag = "+game", fullscreen = true })

hl.on("window.open", function(window)
  if not (window and window.class and window.class:match(WOW)) then return end
  local address = window.address
  if not address then return end
  for _, delay in ipairs({ 1000, 4000 }) do
    hl.timer(function()
      local w = hl.get_window and hl.get_window("address:" .. address)
      if not w or (w.fullscreen or 0) == 2 then return end
      hl.dispatch(hl.dsp.window.fullscreen({ window = w, mode = "fullscreen" }))
    end, { type = "oneshot", timeout = delay })
  end
end)
