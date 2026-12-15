-- Window buttons on the left in macOS order and colors: close (red),
-- minimize (yellow), maximize (green), then the app's icon and name. Omarchy's tile button is dropped: every
-- window floats (floating.lua).
-- Omarchy adds its titlebar buttons once the titlebar plugin loads
-- (default/hypr/workspace-modes.lua) and the plugin can't remove or reorder
-- them, so the add_button calls are intercepted here. Loaded before Omarchy's
-- defaults. Omarchy sets up the titlebar late (from toggles.lua, after the user
-- files), so the left alignment is applied here too, right after its buttons.

local ORDER = { "close", "minimize", "maximize", "tile" }
local SKIP = { tile = true }
local COLORS = {
  close = "rgb(ff5f57)",
  minimize = "rgb(febc2e)",
  maximize = "rgb(28c840)",
}

local function wrap_buttons(bars)
  if not bars or bars._mac_wrapped or type(bars.add_button) ~= "function" then
    return
  end
  local original_add = bars.add_button
  local pending = {}

  bars.add_button = function(button)
    if type(button) ~= "table" or not button.shape then
      return original_add(button)
    end
    pending[button.shape] = button
    for _, shape in ipairs(ORDER) do
      if not pending[shape] then
        return
      end
    end
    -- All four arrived: add them in macOS order.
    for _, shape in ipairs(ORDER) do
      local b = pending[shape]
      if not SKIP[shape] then
        -- Smaller dots to fit the thinner bar.
        b.size = 14
        if COLORS[shape] then
          b.fg_color = COLORS[shape]
        end
        original_add(b)
      end
    end
    pending = {}
    -- After the buttons, as in macOS apps' toolbars: the app's icon and name, left-aligned.
    hl.config({ plugin = { hyprbars = {
      -- Thinner than Omarchy's 30 px (keep TITLEBAR_HEIGHT in rectangle.lua in step).
      bar_height = 24,
      bar_button_padding = 6,
      bar_buttons_alignment = "left",
      bar_text_align = "left",
      bar_app_icon = true,
      bar_title_enabled = true,
      -- Same as the app name in the top bar (neronmoon.active-app): bold monospace.
      bar_text_font = "JetBrainsMono Nerd Font",
      bar_text_size = 12,
      bar_text_weight = "bold",
    } } })
  end
  bars._mac_wrapped = true
end

if hl.plugin and type(hl.plugin.load) == "function" then
  local original_load = hl.plugin.load
  hl.plugin.load = function(...)
    local result = original_load(...)
    pcall(wrap_buttons, hl.plugin.hyprbars)
    return result
  end
end
