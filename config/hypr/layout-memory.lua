-- Each app remembers its keyboard layout, like macOS's "automatically switch to a
-- document's input source": leaving an app saves the layout it was on, coming back
-- switches to it. An app with nothing saved yet keeps the current layout.
-- Remembered per app (window class) until logout.

local saved = {}
local current = nil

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
  local index = layout_index()
  if current and index then saved[current] = index end
  current = window and window.class ~= "" and window.class or nil
  local want = current and saved[current]
  if want and index and want ~= index then
    hl.exec_cmd("hyprctl switchxkblayout all " .. want)
  end
end)
