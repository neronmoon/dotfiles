-- Extra autostart processes.
-- o.launch_on_start("my-service")

-- Realtime priority for Hyprland through rtkit (config/bin/hyprland-rt): the cursor keeps up with 120 Hz.
o.exec_on_start("hyprland-rt")
