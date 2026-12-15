-- Change the default Omarchy look'n'feel.

-- Opt another application in to Omarchy's standard transparency.
-- Find its class with: hyprctl clients
-- o.transparent_window("my-app")
-- o.transparent_window("my-app", "0.9 0.85") -- Custom active/inactive opacity.

-- No gaps between windows or around the screen edges.
hl.config({
  general = {
    gaps_in = 0,
    gaps_out = 0,
    border_size = 0,
  },
})

-- A soft shadow that falls downward, as on macOS. Omarchy's floating mode turns
-- on a heavier, even one (range 16, 0x35 black) only when no shadow is set yet.
-- The offset pushes it under the window: of the 20 px blur only 6 px show
-- above the top edge, faintly; the sides and the bottom keep it. Omarchy sets
-- its own after this file loads, so ours goes on again right after.
local function soft_shadow()
  hl.config({
    decoration = {
      shadow = {
        enabled = true,
        range = 20,
        render_power = 3,
        offset = { 0, 14 },
        color = "rgba(00000024)",
      },
    },
  })
end
soft_shadow()
hl.timer(soft_shadow, { timeout = 1, type = "oneshot" })
hl.on("config.reloaded", soft_shadow)

-- https://wiki.hypr.land/Configuring/Basics/Variables/#general
-- hl.config({
--   general = {
--     -- No gaps between windows or borders.
--     gaps_in = 0,
--     gaps_out = 0,
--     border_size = 0,
--
--     -- Change to niri-like side-scrolling layout.
--     layout = "scrolling",
--   },
-- })

-- https://wiki.hypr.land/Configuring/Basics/Variables/#decoration
-- hl.config({
--   decoration = {
--     -- Use round window corners.
--     rounding = 8,
--
--     -- Dim unfocused windows (0.0 = no dim, 1.0 = fully dimmed).
--     dim_inactive = true,
--     dim_strength = 0.15,
--   },
-- })

-- https://wiki.hypr.land/Configuring/Basics/Variables/#animations
-- No animations: windows appear, move and close at once (no zoom-in as an app opens).
hl.config({
  animations = {
    enabled = false,
  },
})

-- https://wiki.hypr.land/Configuring/Basics/Variables/#layout
-- hl.config({
--   layout = {
--     -- Avoid overly wide single-window layouts on wide screens.
--     single_window_aspect_ratio = { 1, 1 },
--   },
-- })

-- https://wiki.hypr.land/Configuring/Layouts/Scrolling-Layout/
-- hl.config({
--   scrolling = {
--     -- See only one column per screen instead of two.
--     column_width = 0.97,
--   },
-- })
