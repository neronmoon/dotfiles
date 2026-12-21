-- Scale, resolution and arrangement are set from the monitor panel in the top
-- bar, as are refresh rate and rotation, and saved for each monitor in
-- ~/.local/state/omarchy/monitors/settings. This file is for what the panel
-- doesn't cover, and it loads after Omarchy's defaults. A choice made in the
-- panel still wins for that monitor, unless the panel's choices are switched
-- off below.
--
-- See https://wiki.hypr.land/Configuring/Basics/Monitors/
-- List current monitors and supported resolutions with: hyprctl monitors all

-- Ignore the monitor panel's saved choices, so this file alone sets every
-- monitor, such as to keep the same setup in your dotfiles across machines.
-- The panel's changes then last only until Hyprland reloads. With the panel
-- off, match a monitor by its description rather than the port it's in:
-- hl.monitor({ output = "desc:Dell Inc. DELL U2723QE", mode = "preferred", position = "auto", scale = 1.5 })
-- omarchy_monitor_panel_settings = false

-- Scale every monitor without a choice of its own (Omarchy picks "auto").
-- hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1.6 })

-- GTK and XWayland scale, a whole number (Omarchy sets 2 until a scale is
-- chosen in the panel, then follows the lowest monitor scale).
-- hl.env("GDK_SCALE", "1")

-- Keep a monitor off, such as the phantom output an Apple 6K XDR can show.
-- hl.monitor({ output = "DP-3", disabled = true })

-- Run a mode the panel doesn't offer: a resolution below 1080p or of another
-- shape, a fast rate at a resolution other than the current one, or a scale
-- outside its presets.
-- hl.monitor({ output = "DP-2", mode = "2560x1440@144", position = "auto", scale = 1.5 })

-- 10-bit color.
-- hl.monitor({ output = "DP-2", mode = "preferred", position = "auto", scale = 1, bitdepth = 10 })

-- Built-in MacBook panel in 10-bit. On Apple Silicon Omarchy maps colors into
-- the panel's EDID gamut (cm = "edid", default/hypr/wide-gamut.lua), and Hyprland
-- warns while the output stays 8-bit (XRGB8888). DCP handles XRGB2101010 fine.
--
-- Denser, like macOS's "More Space": the 3456x2234 panel runs the 3976x2572 mode
-- its DCP offers and squeezes into the panel, at scale 2 a 1988x1286 desktop
-- (1728x1117 at the native mode), everything 13% smaller in every app. A
-- fractional scale such as 1.75 can't be had on this panel: Hyprland wants a whole
-- logical size, and 3456x2234 divides evenly only at 1 and 2.
hl.monitor({ output = "eDP-1", mode = "3976x2572@120", position = "auto", scale = 2, bitdepth = 10 })

-- Variable refresh rate (Omarchy defaults to 2 = fullscreen only; 0 = off, 1 = always, 3 = fullscreen games/video).
-- hl.config({ misc = { vrr = 0 } })

-- ProMotion idle floor. On the aurora-silicon kernel (PR 3361, DCP firmware 13.5)
-- the panel's 120 Hz mode is always adaptive, like ProMotion on macOS: frames are
-- shown at the app's rate. VRR here only sets the lowest refresh when nothing is
-- drawn: 24 Hz with vrr = 1, 120 Hz with vrr = 0 (Omarchy's default).
hl.config({ misc = { vrr = 1 } })
