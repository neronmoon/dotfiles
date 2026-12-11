-- Screenshots on the macOS keys. Cmd and Ctrl are swapped in input.lua, so the
-- physical Cmd is CTRL here and the physical Ctrl is SUPER. Number keys go by
-- key code so they work in the Russian layout too (code:12 = 3, 13 = 4, 14 = 5).
-- Omasnap is called directly (not omarchy-capture-screenshot, which adds --notify)
-- so a shot leaves a floating preview, like macOS: drag it into Telegram or any app.
o.rebind("CTRL + SHIFT + code:12", "Screenshot: full screen, preview to drag (Cmd+Shift+3)", "omasnap fullscreen")
o.rebind("CTRL + SHIFT + code:13", "Screenshot: area or window, preview to drag (Cmd+Shift+4)", "omasnap smart")
o.rebind("SUPER + CTRL + SHIFT + code:12", "Screenshot: full screen to clipboard (Ctrl+Cmd+Shift+3)", "omasnap --copy fullscreen")
o.rebind("SUPER + CTRL + SHIFT + code:13", "Screenshot: area or window to clipboard (Ctrl+Cmd+Shift+4)", "omasnap --copy smart")
o.rebind("CTRL + SHIFT + code:14", "Screenshot and recording menu (Cmd+Shift+5)", { menu = "capture" })
