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

-- A wide, soft shadow that falls downward, as on macOS, lighter on unfocused
-- windows. Omarchy's floating mode turns on its own (range 16, 0x35 black) only
-- when no shadow is set yet. Hyprland draws the shadow as a solid rectangle
-- blurred past its edge, so an offset alone leaves a flat grey band under the
-- window; scale 0.97 tucks that solid part under the window and only the blur
-- shows. Omarchy sets its own after this file loads, so ours goes on again right after.
local function soft_shadow()
  hl.config({
    decoration = {
      shadow = {
        enabled = true,
        range = 60,
        render_power = 2,
        offset = { 0, 18 },
        scale = 0.97,
        color = "rgba(00000050)",
        color_inactive = "rgba(00000030)",
      },
    },
  })
end
soft_shadow()
hl.timer(soft_shadow, { timeout = 1, type = "oneshot" })
hl.on("config.reloaded", soft_shadow)

-- No blur at all. Every cursor move still renders a frame (even with the hardware
-- cursor, its position reaches the screen with that frame), and blur at 3456x2234
-- made frames miss the 120 Hz vblank: measured finger to screen (cursor-latency),
-- the cursor moved ~46 times a second with blur, ~75 without.
-- The Glassy dock toggle (default/hypr/glass.lua) turns blur on after this file,
-- so switch it off again right after, like the shadow above.
local function no_blur()
  hl.config({ decoration = { blur = { enabled = false } } })
end
no_blur()
hl.timer(no_blur, { timeout = 1, type = "oneshot" })
hl.on("config.reloaded", no_blur)

-- Slightly rounded window corners: 2 px. The theme (and omarchy hyprland corners)
-- set rounding after this file, so ours goes on again right after, like the shadow.
local function corners()
  hl.config({ decoration = { rounding = 2 } })
end
corners()
hl.timer(corners, { timeout = 1, type = "oneshot" })
hl.on("config.reloaded", corners)

-- Commits go out from aquamarine's commit thread once the GPU is done, and the
-- hardware cursor's position is taken right before that, not when rendering began.
hl.config({ render = { async_commit = true } })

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
-- Animations on, four times as fast as Omarchy's (speed is in tenths of a second, so
-- every speed is divided by 4; the curves come from Omarchy's looknfeel.lua). To turn them off:
-- hl.config({ animations = { enabled = false } })
for _, a in ipairs({
  { leaf = "global", speed = 8, bezier = "default" },
  { leaf = "border", speed = 4.31, bezier = "easeOutQuint" },
  { leaf = "windows", speed = 3.03, bezier = "easeOutQuint" },
  { leaf = "windowsIn", speed = 3.28, bezier = "easeOutQuint", style = "popin 87%" },
  { leaf = "windowsOut", speed = 1.19, bezier = "linear", style = "popin 87%" },
  { leaf = "fadeIn", speed = 1.38, bezier = "almostLinear" },
  { leaf = "fadeOut", speed = 1.17, bezier = "almostLinear" },
  { leaf = "fade", speed = 2.42, bezier = "quick" },
  { leaf = "layers", speed = 3.05, bezier = "easeOutQuint" },
  { leaf = "layersIn", speed = 3.2, bezier = "easeOutQuint", style = "fade" },
  { leaf = "layersOut", speed = 1.2, bezier = "linear", style = "fade" },
  { leaf = "fadeLayersIn", speed = 1.43, bezier = "almostLinear" },
  { leaf = "fadeLayersOut", speed = 1.11, bezier = "almostLinear" },
  { leaf = "specialWorkspaceIn", speed = 3, bezier = "easeOutQuint", style = "slide top" },
  { leaf = "specialWorkspaceOut", speed = 2, bezier = "easeOutQuint", style = "slide bottom" },
}) do
  a.enabled = true
  a.speed = a.speed / 4
  hl.animation(a)
end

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

-- Smaller cursor (Omarchy default is 24).
hl.env("XCURSOR_SIZE", "20")
hl.env("HYPRCURSOR_SIZE", "20")
