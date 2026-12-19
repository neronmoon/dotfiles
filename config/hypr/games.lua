-- WoW Forever (arm64 Wine, see setup.sh): Wine names the game window after its
-- exe. It is tagged as a game (Omarchy's game rules: idle inhibit, touchpad
-- while typing).
--
-- Fullscreen only while it has focus. Maximized it sits below the top bar
-- while the game still renders for the whole screen (GxMaximize sizes it to
-- the monitor), so the picture is shifted; fullscreen fixes that but hides the
-- bar and the dock. So it is fullscreen while focused and maximized (bar and
-- dock visible, picture shifted, nobody plays it then) otherwise. Never a
-- plain window: the game keeps rendering for the whole screen and only a
-- corner of the picture fits. WoW maximizes its window itself right after it
-- maps (GxMaximize), so on open it is fullscreened again once it has settled.
local CLASS = "wow-arm64.exe"
o.window("^wow-arm64\\.exe$", { tag = "+game" })

local function is_wow(w) return w ~= nil and w.class == CLASS end

-- Hyprland fullscreen modes: 1 maximized, 2 fullscreen.
local function set_fullscreen(w, on)
  local want = on and 2 or 1
  if (w.fullscreen or 0) == want then return end
  hl.dispatch(hl.dsp.window.fullscreen({
    window = "address:" .. w.address, mode = on and "fullscreen" or "maximized", action = "set",
  }))
end

local function sync(active)
  for _, w in ipairs(hl.get_windows()) do
    if is_wow(w) and w.address then
      set_fullscreen(w, active ~= nil and active.address == w.address)
    end
  end
end

-- Debounced: a focus that flickers away and back (a toggle that hides and
-- shows windows, a popup) would resize the game twice in a row, and DXVK has
-- crashed in such a quick swapchain resize. Act only on where focus settled.
local pending = 0
hl.on("window.active", function()
  pending = pending + 1
  local mine = pending
  hl.timer(function()
    if mine == pending then sync(hl.get_active_window()) end
  end, { type = "oneshot", timeout = 400 })
end)

hl.on("window.open", function(window)
  if not is_wow(window) then return end
  for _, delay in ipairs({ 300, 1500, 4000 }) do
    hl.timer(function() sync(hl.get_active_window()) end, { type = "oneshot", timeout = delay })
  end
end)

-- Окна игры onlyup, которые запускает агент (tools/bg.sh ставит app id "onlyup-agent"):
-- плавают справа поверх всего и не забирают фокус ни при открытии, ни при активации.
-- Обычный запуск игры (класс "love") это правило не трогает.
o.window("^onlyup-agent$", {
  float = true,
  no_initial_focus = true,
  focus_on_activate = false,
  size = { "(monitor_h*0.36)", "(monitor_h*0.55)" },
  move = { "(monitor_w-window_w-24)", "(monitor_h*0.06)" },
  no_dim = true,
})
