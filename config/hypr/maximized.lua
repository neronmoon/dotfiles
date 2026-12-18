-- A maximized window has no titlebar of its own: the top bar is its header.
-- Its close/minimize/maximize buttons move to the bar (neronmoon.window-controls),
-- and dragging the bar's empty space pulls the window out of maximized
-- (the cloned bar, neronmoon.bar). Loaded after toggles.lua, which loads hyprbars.

local TAG = "maximized"

local function has_tag(window, name)
  for _, tag in ipairs(window.tags or {}) do
    if tag:gsub("%*$", "") == name then return true end
  end
  return false
end

local function is_maximized(window)
  local state = window.fullscreen
  if type(state) == "table" then state = state.internal or state.mode or state[1] end
  return state == 1 or state == "maximized"
end

local function sync(window)
  if not window or not window.address then return end
  local want = is_maximized(window)
  if want ~= has_tag(window, TAG) then
    hl.dispatch(hl.dsp.window.tag({ tag = (want and "+" or "-") .. TAG, window = window }))
  end
end

if hl.plugin and hl.plugin.hyprbars then
  hl.window_rule({ match = { tag = TAG }, ["hyprbars:no_bar"] = true })
end

hl.on("window.fullscreen", function(window)
  hl.timer(function() sync(window) end, { type = "oneshot", timeout = 1 })
end)

hl.on("config.reloaded", function()
  for _, window in ipairs(hl.get_windows()) do sync(window) end
end)
