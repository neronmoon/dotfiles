-- Screenshots on the macOS keys. Cmd and Ctrl are swapped in input.lua, so the
-- physical Cmd is CTRL here and the physical Ctrl is SUPER. Number keys go by
-- key code so they work in the Russian layout too (code:12 = 3, 13 = 4, 14 = 5).
-- Cmd+Shift+3/4 go through config/bin/mac-screenshot: the shot is saved to
-- /tmp/screenshots and a thumbnail (plugin neronmoon.screenshot) slides in at the
-- bottom right; drag it into an app, or leave it and it slides away.
o.rebind("CTRL + SHIFT + code:12", "Screenshot: full screen, thumbnail to drag (Cmd+Shift+3)", "mac-screenshot fullscreen")
-- Cmd+Shift+4 is area only, as on macOS: in omasnap's smart mode the hover over
-- windows kept swallowing the first three-finger drag. Window shots: Cmd+Shift+5.
o.rebind("CTRL + SHIFT + code:13", "Screenshot: area, thumbnail to drag (Cmd+Shift+4)", "mac-screenshot region")
o.rebind("SUPER + CTRL + SHIFT + code:12", "Screenshot: full screen to clipboard (Ctrl+Cmd+Shift+3)", "omasnap --copy fullscreen")
o.rebind("SUPER + CTRL + SHIFT + code:13", "Screenshot: area or window to clipboard (Ctrl+Cmd+Shift+4)", "omasnap --copy smart")
o.rebind("CTRL + SHIFT + code:14", "Screenshot and recording menu (Cmd+Shift+5)", { menu = "capture" })
