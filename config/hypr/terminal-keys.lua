-- Cmd and Ctrl are swapped (input.lua), so the physical Ctrl key is Super, and Omarchy
-- binds many Super+letter keys (Super+C copy, Super+W close...). In Ghostty the physical
-- Ctrl+letter must reach the shell like on a Mac (Ctrl+C, Ctrl+R, Ctrl+W, the Ctrl+A prefix),
-- so there we hand Super+letter to Ghostty, which turns it into the control character
-- (ghostty/config). Everywhere else the Omarchy binding runs as before.
local function is_ghostty(window)
  return window and window.class == "com.mitchellh.ghostty"
end

local function send_super(key)
  hl.dispatch(hl.dsp.send_key_state({ mods = "SUPER", key = key, state = "down" }))
  hl.timer(function()
    hl.dispatch(hl.dsp.send_key_state({ mods = "SUPER", key = key, state = "up" }))
  end, { timeout = 30, type = "oneshot" })
end

local registry = _G.bind_registry or {}
-- The Omarchy actions behind the wrapped Super+letter keys, so the spotlight can
-- run them by name: hyprctl dispatch '_G.terminal_key_action("F")'.
local actions = {}
_G.terminal_key_action = function(key)
  local action = actions[key]
  if type(action) == "function" then
    action()
    return hl.dsp.exec_cmd("true")
  end
  return action or hl.dsp.exec_cmd("true")
end
local letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
for i = 1, #letters do
  local key = letters:sub(i, i)
  local keys = "SUPER + " .. key
  local entry = registry["SUPER+" .. key]
  if entry and entry.dispatcher then
    local original = entry.dispatcher
    actions[key] = original
    local opts = {}
    for k, v in pairs(entry.opts or {}) do opts[k] = v end
    opts.description = (opts.description or key) .. " (Ctrl+" .. key .. " in Ghostty)"
    hl.unbind(keys)
    hl.bind(keys, function()
      if is_ghostty(hl.get_active_window()) then
        send_super(key)
      elseif type(original) == "function" then
        original()
      else
        hl.dispatch(original)
      end
    end, opts)
  end
end
