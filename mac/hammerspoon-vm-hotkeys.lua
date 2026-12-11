local vmPausedHotkeys = {}
vmHotkeyWatcher = hs.application.watcher.new(function(name, event)
  if name ~= "Try Omarchy" then return end
  if event == hs.application.watcher.activated then
    for _, hk in ipairs(hs.hotkey.getHotkeys()) do
      hk:disable()
      table.insert(vmPausedHotkeys, hk)
    end
  elseif event == hs.application.watcher.deactivated then
    for _, hk in ipairs(vmPausedHotkeys) do hk:enable() end
    vmPausedHotkeys = {}
  end
end)
vmHotkeyWatcher:start()