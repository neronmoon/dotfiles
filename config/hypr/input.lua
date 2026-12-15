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

-- Three-finger drag takes over three-finger swipes, so Omarchy's three-finger
-- up/down gestures are unset; the Quake console moves to a four-finger swipe up.
hl.gesture({ fingers = 3, direction = "up", action = "unset" })
hl.gesture({ fingers = 3, direction = "down", action = "unset" })
hl.gesture({ fingers = 4, direction = "up", action = "special", workspace_name = "qconsole" })

-- Scrolling from the Mac trackpad felt faster than on macOS itself. macOS already
-- applies its own speed and momentum, so slow the guest down by a quarter:
-- the pinch touchpad from Omarchy's touchpad default of 0.4, the tablet's wheel from 1.0.
-- Cursor speed on the Mac trackpad (libinput speed, -1..1; default 0). Scrolling
-- doesn't follow it: its speed is scroll_factor above.
local TRACKPAD = { name = "apple-spi-trackpad", sensitivity = 0.05 }
hl.device(TRACKPAD)

-- Trackpad off while typing: any key that isn't part of a shortcut turns the
-- trackpad off until no key has been pressed for TYPING_PAUSE ms. libinput's own
-- disable-while-typing lets go after 0.2-0.5 s, too soon for a palm.
-- Keys held with Ctrl (Cmd), Super (Ctrl) or Alt (Option) are shortcuts and leave it on.
local TYPING_PAUSE = 700
local MODIFIERS = { [29] = true, [97] = true, [125] = true, [126] = true, [56] = true, [100] = true }
local NEUTRAL = { [42] = true, [54] = true, [58] = true } -- Shift, Caps Lock: not typing by themselves
local held, typing, generation = {}, false, 0

local function trackpad(enabled)
  if typing == not enabled then return end
  typing = not enabled
  _G.trackpad_off_for_typing = typing
  hl.device({ name = TRACKPAD.name, sensitivity = TRACKPAD.sensitivity, enabled = enabled })
end

hl.on("input.keyboard.key", function(code, _, state)
  if MODIFIERS[code] then
    held[code] = state ~= 0 or nil
    return
  end
  if state == 0 or NEUTRAL[code] or next(held) then return end
  generation = generation + 1
  local mine = generation
  trackpad(false)
  hl.timer(function()
    if mine == generation then trackpad(true) end
  end, { type = "oneshot", timeout = TYPING_PAUSE })
end)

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
