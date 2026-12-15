-- WoW Forever (arm64 Wine, see setup.sh): Wine names the game window after its
-- exe. Mark it as a game (Omarchy's game rules: idle inhibit, touchpad while
-- typing) and open it truly fullscreen. Maximized it sits below the top bar,
-- while the game still renders for the whole screen, so the picture is shifted.
o.window("^wow-arm64\\.exe$", { tag = "+game", fullscreen = true })
