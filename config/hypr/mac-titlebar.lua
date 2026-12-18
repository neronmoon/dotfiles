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
        -- Filled round dots as in macOS (and in the top bar over a maximized window,
        -- neronmoon.window-controls): the color is the face, the glyph shows dark on hover.
        b.size = 12
        if COLORS[shape] then
          b.bg_color = COLORS[shape]
          b.fg_color = "rgba(00000080)"
        end
        original_add(b)
      end
    end
    pending = {}
    -- After the buttons, as in macOS apps' toolbars: the app's icon and name, left-aligned.
    hl.config({ plugin = { hyprbars = {
      -- Thinner than Omarchy's 30 px (keep TITLEBAR_HEIGHT in rectangle.lua in step).
      bar_height = 24,
      bar_button_padding = 8,
      -- Round faces: half the button size; glyphs only under the pointer.
      button_rounding = 6,
      icon_on_hover = true,
      bar_buttons_alignment = "left",
      bar_text_align = "left",
      bar_app_icon = true,
      bar_title_enabled = true,
      -- As macOS window titles: SF Pro semibold (fonts: system/fontconfig/49-zz-apple.conf).
      bar_text_font = "SF Pro",
      bar_text_size = 12,
      bar_text_weight = "semibold",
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
