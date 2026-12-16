-- Keep only your personal input overrides here. Uncommented settings below
-- replace Omarchy's defaults.

-- English + Russian. Cmd and Ctrl are swapped: Cmd acts as Ctrl everywhere, the physical Ctrl key is Super (window manager).
-- Caps Lock switches the layout. In the VM the Mac sends it as F13 (hidutil), bound in app-toggle.lua,
-- and Shift + Caps Lock stays Compose. On a native install Caps Lock itself switches (grp:caps_toggle),
-- and Shift + Caps Lock is Caps Lock.
local vm = io.open("/usr/share/try-omarchy/version", "r")
if vm then vm:close() end
hl.config({
  input = {
    kb_layout = "us,ru",
    kb_variant = ",mac",
    kb_options = (vm and "omarchy:shift_caps_compose" or "grp:caps_toggle") .. ",ctrl:swap_lwin_lctl,ctrl:swap_rwin_rctl",
    -- Focus as on macOS: moving the cursor doesn't change the focused window, a click does.
    -- Scrolling and hover still go to the window under the cursor (2, not 0).
    follow_mouse = 2,
    touchpad = {
      -- macOS-style three-finger drag: three fingers on the trackpad hold the
      -- left button, so sliding them over a titlebar moves the window
      -- (and selects text, moves files, etc. elsewhere).
      drag_3fg = 1,
      -- Natural (macOS-style) scrolling: content follows the fingers.
      natural_scroll = true,
      -- Slower scrolling (Omarchy's default is 0.4).
      scroll_factor = 0.25,
    },
  },
})

-- The only trackpad gesture: four fingers up show every open window (Mission
-- Control, plugin neronmoon.expose). Omarchy's others are off: three-finger swipes
-- (three-finger drag takes them anyway), four-finger down (fullscreen); the
-- left/right ones are unset in workspaces.lua.
hl.gesture({ fingers = 3, direction = "up", action = "unset" })
hl.gesture({ fingers = 3, direction = "down", action = "unset" })
hl.gesture({ fingers = 4, direction = "down", action = "unset" })
hl.gesture({ fingers = 4, direction = "up", action = function() hl.dispatch(hl.dsp.global("neronmoon:expose.toggle")) end })

-- Scrolling from the Mac trackpad felt faster than on macOS itself. macOS already
-- applies its own speed and momentum, so slow the guest down by a quarter:
-- the pinch touchpad from Omarchy's touchpad default of 0.4, the tablet's wheel from 1.0.
-- Cursor speed on the Mac trackpad (libinput speed, -1..1; default 0). Scrolling
-- doesn't follow it: its speed is scroll_factor above.
local TRACKPAD = { name = "apple-spi-trackpad", sensitivity = 0.05 }
hl.device(TRACKPAD)

-- libinput ignores a touch that starts right after a key (disable while typing) for
-- as long as it lasts. config/bin/mac-screenshot turns that off while the area
-- selector is up, so a three-finger drag straight after Cmd+Shift+4 isn't lost.
-- hyprctl repl 'trackpad_dwt(false)' / 'trackpad_dwt(true)'
function trackpad_dwt(on)
  hl.device({ name = TRACKPAD.name, sensitivity = TRACKPAD.sensitivity, disable_while_typing = on })
end

-- The cursor stays where it is when a window gets focus (a click in the dock, Cmd+Tab,
-- the window overview), as on macOS; Hyprland would jump it into the window.
hl.config({ cursor = { no_warps = true } })

-- No middle-click paste of the last selected text, as on a Mac. A three-finger tap
-- is a middle click, and with three-finger drag lifting the fingers often counts as
-- one, so selected text kept landing in whatever was under the cursor.
hl.config({ misc = { middle_click_paste = false } })

hl.device({ name = "qemu-virtio-pinch-touchpad", scroll_factor = 0.3 })
hl.device({ name = "qemu-virtio-tablet", scroll_factor = 0.75 })

-- Keyboard layout and options.
-- See https://wiki.hypr.land/Configuring/Basics/Variables/#input
-- hl.config({
--   input = {
--     -- Use multiple keyboard layouts and switch between them with Left Alt + Right Alt.
--     kb_layout = "us,dk,eu",
--     kb_options = "omarchy:shift_caps_compose,grp:alts_toggle",
--
--     -- Use a specific keyboard variant if needed (e.g. intl for international keyboards).
--     kb_variant = "intl",
--
--     -- Change speed of keyboard repeat.
--     repeat_rate = 40,
--     repeat_delay = 250,
--
--     -- Start with numlock on by default.
--     numlock_by_default = true,
--
--     -- Increase sensitivity for mouse/trackpad (default: 0).
--     sensitivity = 0.35,
--
--     -- Turn off mouse acceleration (default: adaptive).
--     accel_profile = "flat",
--
--     touchpad = {
--       -- Use natural (inverse) scrolling.
--       natural_scroll = true,
--
--       -- Use two-finger clicks for right-click instead of lower-right corner.
--       clickfinger_behavior = true,
--
--       -- Control the speed of your scrolling.
--       scroll_factor = 0.4,
--
--       -- Enable the touchpad while typing.
--       disable_while_typing = false,
--
--       -- Left-click-and-drag with three fingers. Turn off Omarchy's
--       -- three-finger gestures with omarchy_default_gestures = false first.
--       drag_3fg = 1,
--
--       -- Make taps only click: a tap followed by a touch-and-move no longer
--       -- starts a drag or a text selection.
--       tap_and_drag = false,
--     },
--   },
-- })

-- Ignore the touchpad's three-finger tap. It is a middle click, which pastes
-- the last selected text in most apps. Limited to the touchpad, so a mouse's
-- middle button keeps working. Find your touchpad's name with: hyprctl devices
-- hl.bind("mouse:274", function() end, {
--   device = { inclusive = true, list = { "your-touchpad-name" } },
-- })

-- App-specific touchpad scroll speeds.
-- o.window("(Alacritty|kitty)", { scroll_touchpad = 1.5 })
-- o.window("foot", { scroll_touchpad = 2.0 })
-- o.window("com.mitchellh.ghostty", { scroll_touchpad = 0.2 })

-- Change one of Omarchy's touchpad gestures by unsetting it first, since
-- Hyprland rejects a second gesture on the same fingers and direction. This
-- makes a three-finger swipe move focus instead (helpful on scrolling layout).
-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Gestures/
-- hl.gesture({ fingers = 3, direction = "left", action = "unset" })
-- hl.gesture({ fingers = 3, direction = "right", action = "unset" })
-- hl.gesture({ fingers = 3, direction = "left", action = function() hl.dispatch(hl.dsp.focus({ direction = "l" })) end })
-- hl.gesture({ fingers = 3, direction = "right", action = function() hl.dispatch(hl.dsp.focus({ direction = "r" })) end })

-- >>> macos-trackpad >>>
-- macOS trackpad feel: see macos-trackpad.lua and macos-trackpad-settings.lua.
-- pcall: the module is written by setup.sh (gitignored), absent in the VM and before setup.
pcall(require, "hypr.macos-trackpad")
-- <<< macos-trackpad <<<

-- macos-trackpad scrolls 1:1 (scroll_factor 1.0), which felt too fast: scale it down
-- (0.5 and 0.35 still felt fast).
hl.device({ name = "apple-spi-trackpad", scroll_factor = 0.25 })
-- Chromium-based windows (Vivaldi) ignore scroll_factor: macos-trackpad gives them their
-- own scroll_touchpad rule, 0.75 of 1:1, so they scrolled twice as fast as everything
-- else. Same 0.25 of 1:1 there (Chromium multiplies touchpad scroll by 12).
o.window("^(chromium|brave-browser|google-chrome.*|vivaldi.*|helium.*|thorium.*|chrome-.*|brave-.*)$", { scroll_touchpad = 0.25 / 12 })
-- Telegram (Qt) scrolls by angle delta, which Qt makes 12x the touchpad pixels (as
-- Chromium does), so at the device's 0.25 it flew. The same 1/12 correction as the
-- browser, at twice the browser's speed (by feel).
o.window("^(org.telegram.desktop)$", { scroll_touchpad = 0.5 / 12 })
