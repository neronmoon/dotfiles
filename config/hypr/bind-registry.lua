-- Remember what every keybinding does, so terminal-keys.lua can wrap Omarchy's
-- Super+letter bindings without knowing them in advance. Loaded before Omarchy's defaults.
_G.bind_registry = _G.bind_registry or {}
local original_bind = hl.bind
hl.bind = function(keys, dispatcher, opts)
  if type(keys) == "string" then
    _G.bind_registry[keys:gsub("%s+", ""):upper()] = { dispatcher = dispatcher, opts = opts }
  end
  return original_bind(keys, dispatcher, opts)
end

-- hl.dsp.send_key_state looks key names up in the active layout, so "C" or "Home"
-- fail with "key not found" on the Russian layout. Physical codes work on any
-- layout, so every name is turned into its xkb code (evdev + 8) here, which also
-- covers Omarchy's own bindings that send keys.
local KEYCODES = {
  ESCAPE = 9, BACKSPACE = 22, TAB = 23, RETURN = 36, ENTER = 36, SPACE = 65,
  HOME = 110, UP = 111, PRIOR = 112, PAGE_UP = 112, LEFT = 113, RIGHT = 114,
  END = 115, DOWN = 116, NEXT = 117, PAGE_DOWN = 117, INSERT = 118, DELETE = 119,
  MINUS = 20, EQUAL = 21, BRACKETLEFT = 34, BRACKETRIGHT = 35, SEMICOLON = 47,
  APOSTROPHE = 48, GRAVE = 49, BACKSLASH = 51, COMMA = 59, PERIOD = 60, SLASH = 61,
}
local letters = { "QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM" }
local row_start = { 24, 38, 52 }
for row, chars in ipairs(letters) do
  for i = 1, #chars do KEYCODES[chars:sub(i, i)] = row_start[row] + i - 1 end
end
local digits = "1234567890"
for i = 1, #digits do KEYCODES[digits:sub(i, i)] = 9 + i end

local original_send_key_state = hl.dsp.send_key_state
hl.dsp.send_key_state = function(args)
  if type(args) == "table" and type(args.key) == "string" and not args.key:match("^code:") then
    local code = KEYCODES[args.key:upper()]
    if code then
      local copy = {}
      for k, v in pairs(args) do copy[k] = v end
      copy.key = "code:" .. code
      args = copy
    end
  end
  return original_send_key_state(args)
end
