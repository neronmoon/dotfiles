-- Each window remembers its keyboard layout, like macOS's "automatically switch to
-- a document's input source": leaving a window saves the layout it was on, coming
-- back switches to it. A window with nothing saved yet keeps the current layout.
-- Per window, not per app: two terminals keep their own layouts. Until logout.

local saved = {}
local current = nil
-- The switch below runs asynchronously; if focus moves on before it lands, the
-- layout read back is still the old one. Remember what was asked for.
local pending = nil

-- The physical keyboard's layout. Fcitx5's virtual keyboard is "main" but keeps
-- its own index, so it is skipped.
local function layout_index()
  local fallback
  for _, d in ipairs(hl.get_devices() or {}) do
    if d.type == "keyboard" and d.active_layout_index then
      if not (d.name or ""):match("^hl%-virtual") and (d.name or ""):match("keyboard") then
        return d.active_layout_index
      end
      fallback = fallback or d.active_layout_index
    end
  end
  return fallback
end

hl.on("window.active", function(window)
  local address = window and window.address or nil
  -- The same window can be reported active twice in a row: nothing changed.
  if address == current then return end
  local index = layout_index()
  if pending and index == pending.from then index = pending.to end
  pending = nil
  if current and index then saved[current] = index end
  current = address
  local want = current and saved[current]
  if want and index and want ~= index then
    pending = { from = index, to = want }
    hl.exec_cmd("hyprctl switchxkblayout all " .. want)
  end
end)

hl.on("window.close", function(window)
  if window and window.address then saved[window.address] = nil end
end)
