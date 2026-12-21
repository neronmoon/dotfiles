#!/bin/bash
# Recreates this Omarchy setup on a fresh Try Omarchy VM or a native install.
# Run inside Omarchy as the normal user, from wherever the repo is cloned:
#   bash setup.sh
# Idempotent: safe to run again. See AGENTS.md for the whole procedure.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")" && pwd)
SRC=$ROOT/config
# Inside Try Omarchy (VM on a Mac) or on real hardware.
IS_VM=false
[[ -d /usr/lib/try-omarchy ]] && IS_VM=true

for item in alacritty btop fcitx5 foot ghostty git hypr kitty lazygit nvim omarchy owe tmux starship.toml bash uwsm; do
  [[ -e $SRC/$item ]] || continue
  target=$HOME/.config/$item
  if [[ -e $target && ! -L $target ]]; then
    mv "$target" "$target.bak.$(date +%s)"
  fi
  ln -sfn "$SRC/$item" "$target"
done

mkdir -p "$HOME/.local/bin"
for f in "$SRC"/bin/*; do
  ln -sfn "$f" "$HOME/.local/bin/$(basename "$f")"
done

# Instructions for every coding agent: Omarchy links ~/.agents/AGENTS.md into
# each harness (~/.claude/CLAUDE.md and the rest), so it points here.
mkdir -p "$HOME/.agents"
if [[ -e $HOME/.agents/AGENTS.md && ! -L $HOME/.agents/AGENTS.md ]]; then
  mv "$HOME/.agents/AGENTS.md" "$HOME/.agents/AGENTS.md.bak.$(date +%s)"
fi
ln -sfn "$SRC/agents/AGENTS.md" "$HOME/.agents/AGENTS.md"

grep -q 'config/bash/mac.sh' "$HOME/.bashrc" ||
  printf '\n%s\n' '[[ -r ~/.config/bash/mac.sh ]] && source ~/.config/bash/mac.sh' >>"$HOME/.bashrc"

# SSH keys, ~/.ssh/config and private shell/git settings from the Mac: they live
# in private/ (gitignored, only on the Mac and in the VM's shared folder).
private=$ROOT/private
if [[ -d $private/ssh ]]; then
  install -d -m 700 "$HOME/.ssh"
  for f in "$private"/ssh/*; do
    case $f in *.pub) mode=644 ;; *) mode=600 ;; esac
    install -m "$mode" "$f" "$HOME/.ssh/"
  done
fi
install -d -m 700 "$HOME/.config/omarchy-private"
for f in bash.sh gitconfig gitconfig-work webapps openrouter-key; do
  if [[ -f $private/$f ]]; then install -m 600 "$private/$f" "$HOME/.config/omarchy-private/$f"; fi
done
# Bitwarden account (email) for the spotlight vault, and the VPN profiles: private too.
if [[ -f $private/vault.json && ! -f $HOME/.config/neronmoon-spotlight/vault.json ]]; then
  install -d -m 700 "$HOME/.config/neronmoon-spotlight"
  install -m 600 "$private/vault.json" "$HOME/.config/neronmoon-spotlight/vault.json"
fi
# Private Vivaldi extensions (config/bin/vivaldi loads them): replaced on every run.
if [[ -d $private/browser-extensions ]]; then
  rm -rf "$HOME/.config/omarchy-private/browser-extensions"
  cp -a "$private/browser-extensions" "$HOME/.config/omarchy-private/browser-extensions"
fi
if [[ -d $private/vpn && ! -e $HOME/.config/vpn ]]; then
  cp -a "$private/vpn" "$HOME/.config/vpn"
  chmod 700 "$HOME/.config/vpn"
fi
systemctl --user enable --now ssh-agent.socket || true
sudo pacman -S --needed --noconfirm autossh

# Floating windows everywhere (Rectangle-style), including workspaces that already have windows.
layouts=$HOME/.local/state/omarchy/workspace-layouts
mkdir -p "$layouts"
printf '%s\n' 'o.workspace_mode({ default = "floating" })' >"$layouts/default.lua"
for f in "$layouts"/[0-9]*.lua; do
  [[ -e $f ]] && sed -i 's/mode = "[a-z]*"/mode = "floating"/' "$f"
done

# SSH from the Mac into the VM only; a native install doesn't open sshd.
# The Mac's keys come from GitHub (github.com/neronmoon.keys).
if $IS_VM; then
  mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
  touch "$HOME/.ssh/authorized_keys" && chmod 600 "$HOME/.ssh/authorized_keys"
  while read -r key; do
    [[ $key == ssh-* ]] || continue
    grep -qF "$key" "$HOME/.ssh/authorized_keys" || printf '%s\n' "$key" >>"$HOME/.ssh/authorized_keys"
  done < <(curl -fsSL https://github.com/neronmoon.keys || true)
fi

# Cmd+Tab switcher watches the keyboard for the Cmd release (config/bin/app-switcher-wait-release).
sudo install -m 0644 "$ROOT/system/71-keyboard-uaccess.rules" /etc/udev/rules.d/71-keyboard-uaccess.rules
sudo udevadm control --reload
sudo udevadm trigger --subsystem-match=input --action=change

# libinput quirk: a finger grazing the Mac trackpad doesn't stop the cursor
# (system/local-overrides.quirks). Read when the session starts.
sudo install -Dm0644 "$ROOT/system/local-overrides.quirks" /etc/libinput/local-overrides.quirks
# Patched libinput (instant three-finger drag, no jump on the first move), pinned (config/bin/libinput-patched).
"$HOME/.local/bin/libinput-patched"
# Windows opaque (Omarchy makes them 0.985 see-through): every redraw of a see-through
# window redraws what is under it too. Blur is off (looknfeel.lua).
omarchy hyprland window transparency opaque
# A plain white still background for rose-pine instead of the theme's video loop:
# nothing to decode and no wallpaper frames for Hyprland to redraw.
if [[ -f "$HOME/.local/state/omarchy/current/theme.name" && $(cat "$HOME/.local/state/omarchy/current/theme.name") == rose-pine ]]; then
  omarchy theme bg set "$SRC/omarchy/backgrounds/rose-pine/white.png"
fi
# rtkit grants Hyprland realtime with a 5 s RLIMIT_RTTIME (config/bin/hyprland-rt, run from autostart.lua).
sudo install -Dm0644 "$ROOT/system/hyprland-rt/rtkit-daemon.conf" /etc/systemd/system/rtkit-daemon.service.d/hyprland-rt.conf
sudo systemctl daemon-reload
sudo systemctl restart rtkit-daemon

# /tmp on disk, not in RAM (Arch's tmpfs filled memory with build leftovers).
# Wiped at boot like before, and daily of anything untouched for 2 days.
# The mount change takes effect after a reboot.
sudo systemctl mask tmp.mount
sudo install -Dm0644 "$ROOT/system/tmpfiles/tmp.conf" /etc/tmpfiles.d/tmp.conf
# Bigger connection tracking table with shorter timeouts for unanswered UDP and SYNs: a DHT crawler
# filled the default one and the kernel dropped packets (system/conntrack/90-conntrack.conf).
sudo install -Dm0644 "$ROOT/system/conntrack/conntrack.conf" /etc/modules-load.d/conntrack.conf
sudo install -Dm0644 "$ROOT/system/conntrack/90-conntrack.conf" /etc/sysctl.d/90-conntrack.conf
sudo modprobe nf_conntrack
sudo sysctl -q -p /etc/sysctl.d/90-conntrack.conf
# Hardware cursor on the Mac's display: aquamarine and Hyprland with the cursor-plane
# patches (config/bin/cursor-plane-build), switched on by config/uwsm/env.d/30-cursor-plane.
if ! $IS_VM; then
  "$HOME/.local/bin/cursor-plane-build"
fi
# macOS pointer and scroll curves for the trackpad (github.com/iam4x/omarchy-macbookpro-m1-trackpad):
# its install.sh writes config/hypr/macos-trackpad{,-settings}.lua (gitignored: no licence)
# and keeps the require hook already at the end of config/hypr/input.lua.
if ! $IS_VM; then
  trackpad=$HOME/.local/src/omarchy-macbookpro-m1-trackpad
  [[ -d $trackpad ]] || git clone -q https://github.com/iam4x/omarchy-macbookpro-m1-trackpad "$trackpad"
  "$trackpad/install.sh" || true
  # Pointer a notch slower than the Mac default (0.875 on the macOS scale).
  sed -i 's/^\(  tracking_speed = \).*/\10.6875,/' "$ROOT/config/hypr/macos-trackpad-settings.lua"
fi

# Ghostty uses Rex's font, Fira Code Retina. Arch's ttf-fira-code is a variable font
# without a separate Retina face, so install the static files kept in system/fonts.
mkdir -p "$HOME/.local/share/fonts"
cp "$ROOT"/system/fonts/*.ttf "$HOME/.local/share/fonts/"
fc-cache -f "$HOME/.local/share/fonts" >/dev/null

# Fonts as on macOS: SF Pro for the interface and the shell, SF Mono for monospace,
# New York for ui-serif. Apple's own files, built from system/apple-fonts (AUR
# apple-fonts fixed for Apple's repacked 2026-12-11 installers: bsdtar instead of
# 7z for the xar, new sha256sums; if Apple repacks again, update them there).
if ! pacman -Q apple-fonts &>/dev/null; then
  sudo pacman -S --needed --noconfirm 7zip
  (cd "$ROOT/system/apple-fonts" && makepkg -si --noconfirm)
fi
# Before Omarchy's 50-omarchy.conf, so the generics map to Apple's fonts (see the file).
sudo ln -sfn "$ROOT/system/fontconfig/49-zz-apple.conf" /etc/fonts/conf.d/49-zz-apple.conf
# SF Pro Shell: SF Pro Text a weight lighter for the Omarchy shell, which asks for bold everywhere.
python3 -I "$ROOT/system/fontconfig/make-sf-pro-shell.py" >/dev/null
fc-cache -f >/dev/null
gsettings set org.gnome.desktop.interface font-name 'SF Pro 11'
gsettings set org.gnome.desktop.interface document-font-name 'SF Pro 11'
gsettings set org.gnome.desktop.interface monospace-font-name 'SF Mono 10'

if $IS_VM; then
  sudo systemctl enable --now sshd
  sudo ufw allow 22/tcp
fi

# Ghostty is the terminal (Rex keys in config/ghostty).
sudo pacman -S --needed --noconfirm ghostty
omarchy default terminal ghostty >/dev/null 2>&1 ||
  printf '%s\n' com.mitchellh.ghostty.desktop >"$HOME/.config/xdg-terminals.list"

if pacman -Q superwhisper-bin &>/dev/null; then
  yes | omarchy remove dictation superwhisper
fi
# Removing Superwhisper drops pipewire-pulse with it, and Chrome needs it for sound.
sudo pacman -S --needed --noconfirm pipewire-pulse
systemctl --user enable --now pipewire-pulse.socket

if pacman -Q obsidian &>/dev/null; then
  sudo pacman -Rns --noconfirm obsidian
fi

# No Flatpak apps: Flathub's Mesa doesn't know the GPU driver (aurora), so they draw
# on the CPU (Telegram scrolled at 110% CPU).
# Telegram is Quill (github.com/shinycake/quill), installed by its own script into
# ~/.local/opt/quill. Its desktop entry (the installer's, rewritten on each install) gets
# the Telegram icon from config/icons and takes tg:// links. The local build with touchpad inertia
# (quill-smooth) and the own API keys in ~/.config/quill-api.env are set up by hand.
if [[ ! -x $HOME/.local/opt/quill/quill ]]; then
  curl -fsSL https://raw.githubusercontent.com/shinycake/quill/main/scripts/linux-web-install.sh | QUILL_NO_OPEN=1 bash
fi
for f in "$SRC"/icons/hicolor/*/apps/*.png; do
  rel=${f#"$SRC/icons/hicolor/"}
  mkdir -p "$HOME/.local/share/icons/hicolor/$(dirname "$rel")"
  cp "$f" "$HOME/.local/share/icons/hicolor/$rel"
done
sed -i 's/^Icon=quill$/Icon=telegram/' "$HOME/.local/share/applications/org.shinycake.quill.desktop"
xdg-mime default org.shinycake.quill.desktop x-scheme-handler/tg
rm -f "$HOME/.local/share/applications/userapp-Telegram Desktop-"*.desktop
if command -v flatpak >/dev/null; then
  for app in org.telegram.desktop com.vivaldi.Vivaldi; do
    flatpak info --user "$app" &>/dev/null && flatpak uninstall --user -y --noninteractive "$app"
  done
  flatpak uninstall --user --unused -y --noninteractive || true
  # With no user Flatpaks left, what remains in ~/.local/share/flatpak is a leftover
  # repo (~100 MB).
  if [[ -d $HOME/.local/share/flatpak && -z $(flatpak list --user --all --columns=application 2>/dev/null) ]]; then
    rm -rf "$HOME/.local/share/flatpak"
  fi
fi

# Vivaldi: the official build for this CPU, unpacked (config/bin/vivaldi-install). Not
# Flathub: Flatpak's Mesa can't drive the Asahi GPU, so pages were drawn on the CPU.
"$HOME/.local/bin/vivaldi-install"
# A profile left by the old Flatpak moves over once.
if [[ ! -e $HOME/.config/vivaldi && -d $HOME/.var/app/com.vivaldi.Vivaldi/config/vivaldi ]] && ! pgrep -f '/app/vivaldi/vivaldi' >/dev/null; then
  cp -a "$HOME/.var/app/com.vivaldi.Vivaldi/config/vivaldi" "$HOME/.config/vivaldi"
  rm -f "$HOME"/.config/vivaldi/Singleton*
fi

# Vivaldi as the default browser. Our desktop entry (Exec=vivaldi, a wrapper in config/bin)
# shadows a leftover Flatpak one, because Omarchy's launcher runs only the first word of Exec=.
mkdir -p "$HOME/.local/share/applications"
for f in "$SRC"/applications/*.desktop; do
  ln -sfn "$f" "$HOME/.local/share/applications/$(basename "$f")"
done
# vivaldi-stable.desktop: Omarchy opens web apps only in a browser whose entry it
# recognises by name (vivaldi*, chromium*...), else in Chrome.
env -u BROWSER XDG_CURRENT_DESKTOP= xdg-settings set default-web-browser vivaldi-stable.desktop

# Option alone must not open Vivaldi's menu: Option is the modifier of the app
# keys (Option+E, Option+T...), and on Linux Vivaldi opens its menu on a bare
# Alt press. Vivaldi rewrites Preferences on exit, so only while it is closed.
vivaldi_prefs=$HOME/.config/vivaldi/Default/Preferences
if [[ -f $vivaldi_prefs ]] && ! pgrep -x vivaldi-bin >/dev/null; then
  jq '.vivaldi.keyboard.shortcuts.alt_opens_menu = false' "$vivaldi_prefs" >"$vivaldi_prefs.tmp" && mv "$vivaldi_prefs.tmp" "$vivaldi_prefs"
fi
systemctl --user restart omarchy-browser-prewarm.service || true

omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
omarchy plugin enable neronmoon.app-switcher >/dev/null 2>&1 || true
omarchy plugin enable neronmoon.spotlight >/dev/null 2>&1 || true
omarchy plugin enable neronmoon.stay-awake >/dev/null 2>&1 || true
omarchy plugin enable neronmoon.clock >/dev/null 2>&1 || true
omarchy plugin enable neronmoon.screenshot >/dev/null 2>&1 || true
omarchy plugin enable neronmoon.expose >/dev/null 2>&1 || true
# Focused app's name and window title, left of the notch (bar layout is in omarchy/shell.json).
omarchy plugin enable neronmoon.active-app >/dev/null 2>&1 || true
omarchy plugin enable neronmoon.sysload >/dev/null 2>&1 || true
# Notifications: Omarchy's own, cloned and patched so they can be swiped away.
"$HOME/.local/bin/notifications-swipe" || true
# (its place on the bar, right after the fold arrow, is already in config/omarchy/shell.json)
# appearance-toggle (Spotlight: "Toggle System Appearance") is linked with the rest of config/bin above.

# mpv plays video and audio by default (instead of Omaview); pictures stay in Omaview.
xdg-mime default mpv.desktop $(sed -n 's/^MimeType=//p' /usr/share/applications/mpv.desktop | tr ';' '\n' | grep -E '^(video|audio)/')

# Everyday programs: torrents, the AWS CLI and the GitHub CLI.
sudo pacman -S --needed --noconfirm qbittorrent aws-cli-v2 github-cli
# Docker without sudo (Omarchy installs docker; takes effect at the next login).
if getent group docker >/dev/null; then sudo usermod -aG docker "$USER"; fi

# Time zone: Nha Trang, Vietnam (UTC+7).
[[ $(timedatectl show -p Timezone --value) == Asia/Ho_Chi_Minh ]] || sudo timedatectl set-timezone Asia/Ho_Chi_Minh

# Cursor: the official AppImage for this CPU, unpacked (config/bin/cursor-install).
"$HOME/.local/bin/cursor-install" || true
# Its settings, keys, snippets and extensions from the Mac (config/cursor).
"$HOME/.local/bin/cursor-settings" || true

# RSCode (VS Code rebuilt in Rust) with our fork (neronmoon/rscode, branch neronmoon: UI zoom, lower
# status bar): the release archive with the binary built from ~/code/rscode (system/rscode-neronmoon).
# Builds with Zig 0.17 (ghostty_vt) and needs openssl-3 (libssl.so.3).
zig=$HOME/.local/opt/zig-0.17.1
if [ ! -x "$zig/zig" ]; then
  mkdir -p "$HOME/.local/opt"
  curl -fsSL "https://ziglang.org/download/0.17.1/zig-$(uname -m)-linux-0.17.1.tar.xz" | tar -xJ -C "$HOME/.local/opt" \
    && mv "$HOME/.local/opt/zig-$(uname -m)-linux-0.17.1" "$zig" || echo "!! Zig 0.17.1 skipped" >&2
fi
[ -d "$HOME/code/rscode/.git" ] || git clone --depth 1 -b neronmoon https://github.com/neronmoon/rscode "$HOME/code/rscode"
if ! pacman -Q rscode-neronmoon &>/dev/null; then
  tmp=$(mktemp -d)
  cp "$ROOT/system/rscode-neronmoon/PKGBUILD" "$tmp/"
  (cd "$tmp" && makepkg -si --noconfirm --needed) || echo "!! RSCode skipped" >&2
  rm -rf "$tmp"
fi
# Cursor's settings, keys, snippets and extensions for RSCode too (config/bin/rscode-settings).
"$HOME/.local/bin/rscode-settings" || true

# TablePro (database client, GTK4): built from the release sources, as upstream's .rpm is
# (system/tablepro); upstream has only Ubuntu/Fedora packages and a Flatpak without the Asahi GPU.
if ! pacman -Q tablepro &>/dev/null; then
  tmp=$(mktemp -d)
  cp "$ROOT/system/tablepro/PKGBUILD" "$tmp/"
  (cd "$tmp" && makepkg -si --noconfirm --needed) || echo "!! TablePro skipped" >&2
  rm -rf "$tmp"
fi

# Beekeeper Studio: latest Linux ARM64 AppImage. Private repos need GH_TOKEN/GITHUB_TOKEN.
"$HOME/.local/bin/beekeeper-studio-install" || echo "!! Beekeeper Studio skipped: the fork is private, run gh auth login and setup.sh again" >&2
# k8sman (Kubernetes IDE): our Linux ARM64 build from GitHub Actions (config/bin/k8sman-install).
"$HOME/.local/bin/k8sman-install" || echo "!! k8sman skipped: run k8sman-install again" >&2
# kubectl: kube-oidc convert needs it (Skyeng clusters log in through Dex, see README).
sudo pacman -S --needed --noconfirm kubectl

# Omarchy's stock web apps are not wanted; only the private ones below stay.
for app in WhatsApp Basecamp HEY ChatGPT Discord X YouTube Netflix Spotify "Google Photos" "Google Maps" "Google Messages" "Google Contacts" Zoom; do
  [[ -f $HOME/.local/share/applications/$app.desktop ]] && OMARCHY_REMOVE_NOTIFY=false omarchy-webapp-remove "$app"
done

# Private web apps (work messengers and the like): their addresses stay out of
# this public repo, in ~/.config/omarchy-private/webapps, one per line:
#   Name|https://address|https://icon.png
if [[ -r $HOME/.config/omarchy-private/webapps ]]; then
  while IFS='|' read -r name url icon; do
    [[ -z $name || $name == \#* ]] && continue
    [[ -f $HOME/.local/share/applications/$name.desktop ]] || omarchy-webapp-install "$name" "$url" "$icon"
    # Web apps open in Vivaldi, whose app windows are vivaldi-<host>__-Default;
    # Omarchy writes Chrome's class into the entry.
    sed -i 's/^StartupWMClass=chrome-/StartupWMClass=vivaldi-/' "$HOME/.local/share/applications/$name.desktop"
  done <"$HOME/.config/omarchy-private/webapps"
fi

# Vault in Spotlight (Option+P): bwlite, our own small Bitwarden client
# (config/bin/bwlite). Started by its socket on first use, exits when idle and locked.
sudo pacman -S --needed --noconfirm python-cryptography python-argon2-cffi
mkdir -p "$HOME/.config/systemd/user"
for u in bwlite.socket bwlite.service; do ln -sfn "$SRC/systemd/user/$u" "$HOME/.config/systemd/user/$u"; done
"$HOME/.local/bin/bwlite" init
# VPN in the bar and the spotlight (config/bin/vpn, plugin neronmoon.vpn): OpenVPN
# through NetworkManager, which also sets the server's DNS for its own domains.
# Profiles are private: put them in ~/.config/vpn/ (see README, "VPN"), then this
# imports the ones NetworkManager doesn't know yet.
sudo pacman -S --needed --noconfirm networkmanager-openvpn
sudo systemctl reload NetworkManager || true
# DNS: Cloudflare in every Wi-Fi/Ethernet profile and in resolved.conf, but not as
# NetworkManager's global DNS (which the network panel's DNS buttons, omarchy dns, also set):
# that overrides the VPN's DNS too. New networks get it on their first connect
# (system/nm-dispatcher/90-dns-per-connection).
sudo systemctl disable --now omarchy-dns-vpn-safe.path 2>/dev/null || true
sudo rm -f /etc/systemd/system/omarchy-dns-vpn-safe.{path,service} /etc/NetworkManager/dispatcher.d/90-cloudflare-dns
sudo rm -f /etc/NetworkManager/conf.d/20-omarchy-dns.conf
sudo install -Dm0644 "$ROOT/system/resolved.conf" /etc/systemd/resolved.conf
sudo install -Dm0755 "$ROOT/system/nm-dispatcher/90-dns-per-connection" /etc/NetworkManager/dispatcher.d/90-dns-per-connection
sudo nmcli general reload conf || true
sudo systemctl reload systemd-resolved || true
sudo /etc/NetworkManager/dispatcher.d/90-dns-per-connection --all
"$HOME/.local/bin/vpn" import || true
omarchy plugin enable neronmoon.vpn >/dev/null 2>&1 || true
# Moon on the bar while Do Not Disturb is on (toggle: spotlight "Не беспокоить").
omarchy plugin enable neronmoon.dnd || true
# Stay Awake cup in the bar: holds a sleep inhibitor while it is on.
ln -sfn "$SRC/systemd/user/stay-awake-inhibit.service" "$HOME/.config/systemd/user/stay-awake-inhibit.service"
systemctl --user daemon-reload
systemctl --user enable --now bwlite.socket

# OpenViking: memory for Claude Code (README, "OpenViking"). Embeddings run locally
# (llama.cpp + Qwen3-Embedding-0.6B), the session parser on OpenRouter free models.
# The OpenRouter key is private: private/openrouter-key -> ~/.config/omarchy-private.
sudo pacman -S --needed --noconfirm uv mise-bin
uv tool install -q openviking==0.5.9 || true
mise install llama.cpp@13327
model=$HOME/.local/share/llama-models/Qwen3-Embedding-0.6B-Q8_0.gguf
[[ -s $model ]] || curl -fL --create-dirs -o "$model" \
  https://huggingface.co/Qwen/Qwen3-Embedding-0.6B-GGUF/resolve/main/Qwen3-Embedding-0.6B-Q8_0.gguf
"$HOME/.local/bin/openviking-config"
if [[ -f $private/openviking-ovcli.conf && ! -f $HOME/.openviking/ovcli.conf ]]; then
  install -m 600 "$private/openviking-ovcli.conf" "$HOME/.openviking/ovcli.conf"
fi
for u in llama-embed.service openviking.service; do ln -sfn "$SRC/systemd/user/$u" "$HOME/.config/systemd/user/$u"; done
systemctl --user daemon-reload
systemctl --user enable --now llama-embed.service openviking.service
if command -v claude >/dev/null; then
  claude plugin marketplace add https://docs.openviking.ai/dl/plugins/claude/marketplace.json >/dev/null 2>&1 || true
  claude plugin install openviking-memory@openviking >/dev/null 2>&1 || true
fi

# Native Mac only: battery. powertop is there to find what wakes the machine,
# and the kernel needs 7.3+ for apple-pmgr-misc (sleep on Pro/Max). The panel
# stays at 120 Hz on battery: an idle 60 Hz mode drew ~0.9 W more than 120 Hz
# (measured 2026-12-17) and the switch blinked the screen, so battery-refresh
# is gone; a machine that still has it gets it switched off here.
if ! $IS_VM; then
  systemctl --user disable --now battery-refresh.service 2>/dev/null || true
  rm -f "$HOME/.config/systemd/user/battery-refresh.service"
  sudo pacman -S --needed --noconfirm powertop
  # On AC Omarchy picks "performance", which pins every core at full clock even idle
  # (~28 W, SoC near 70°C). balanced scales the clock with the load.
  omarchy powerprofiles set ac balanced || true
  # Device tree overlays for m1n1 (system/dtb-overlays/<dtb prefix>/*.dts): the
  # PMP power coprocessor on for M1 Max (sleep and idle power), which the kernel's
  # device tree leaves disabled. Omarchy's update-m1n1 hook applies every .dtbo in
  # /usr/lib/omarchy-mac-boot/dtb-overlays; m1n1/boot.bin.pre-pmp on the system
  # ESP is the image from before, and update-m1n1 keeps boot.bin.old too.
  sudo pacman -S --needed --noconfirm dtc
  overlays_changed=false
  for dts in "$ROOT"/system/dtb-overlays/*/*.dts; do
    [[ -e $dts ]] || continue
    dtbo=/usr/lib/omarchy-mac-boot/dtb-overlays/$(basename "$(dirname "$dts")")/$(basename "${dts%.dts}").dtbo
    tmp=$(mktemp)
    dtc -q -@ -I dts -O dtb -o "$tmp" "$dts"
    if ! cmp -s "$tmp" "$dtbo"; then
      sudo install -D -m 0644 "$tmp" "$dtbo"
      overlays_changed=true
    fi
    rm -f "$tmp"
  done
  if $overlays_changed; then
    sudo sh -c '. /usr/share/asahi-scripts/functions.sh; mount_sys_esp /run/.system-efi
      [ -e /run/.system-efi/m1n1/boot.bin.pre-pmp ] || cp -p /run/.system-efi/m1n1/boot.bin /run/.system-efi/m1n1/boot.bin.pre-pmp
      umount /run/.system-efi'
    sudo update-m1n1
  fi
  kernel=$(uname -r)
  if [[ $(printf '%s\n' 7.3 "${kernel%%-*}" | sort -V | head -1) != 7.3 ]]; then
    echo "!! Kernel $kernel is older than 7.3: no apple-pmgr-misc, sleep on M1 Pro/Max drains the battery. Update the system." >&2
  fi
  # Deep sleep (suspend-to-RAM) instead of s2idle, for a kernel booted with
  # apple_sleep.deep=1 that has the T6001 sleep driver (aurora-silicon/linux PRs
  # 6147 and 6634). system/deep-sleep/apple-deep-sleep loads the SEP driver
  # (strictest xART guard), opts in to the "untested" commit and sets mem_sleep=deep,
  # at boot and before every suspend; on any other kernel it does nothing.
  sudo install -Dm0755 "$ROOT/system/deep-sleep/apple-deep-sleep" /usr/local/bin/apple-deep-sleep
  sudo install -Dm0644 "$ROOT/system/deep-sleep/apple-sep.conf" /etc/modprobe.d/apple-sep.conf
  sudo install -Dm0644 "$ROOT/system/deep-sleep/apple-deep-sleep.service" /etc/systemd/system/apple-deep-sleep.service
  sudo systemctl daemon-reload
  sudo systemctl enable apple-deep-sleep.service
  # Trail for a sleep that never comes back (system/deep-sleep/sleep-debug): PM debug
  # messages, a synced marker before each sleep, a report at the next boot.
  sudo install -Dm0755 "$ROOT/system/deep-sleep/sleep-debug" /usr/lib/systemd/system-sleep/sleep-debug
  sudo install -Dm0755 "$ROOT/system/deep-sleep/sleep-debug-check" /usr/local/bin/sleep-debug-check
  sudo install -Dm0644 "$ROOT/system/deep-sleep/sleep-debug-check.service" /etc/systemd/system/sleep-debug-check.service
  sudo systemctl daemon-reload
  sudo systemctl enable sleep-debug-check.service
  # Speakers on the sleep kernel: select the daemon's interface before speakersafetyd
  # takes the volume lock (system/speakers/select-volume-unlock.conf).
  sudo install -Dm0644 "$ROOT/system/speakers/select-volume-unlock.conf" /etc/systemd/system/speakersafetyd.service.d/60-select-volume-unlock.conf
  sudo systemctl daemon-reload
  sudo systemctl reset-failed speakersafetyd.service
  sudo systemctl restart speakersafetyd.service
  # Caps Lock only by holding the key 2 s; a tap and Shift + Caps switch layout (system/keyd/default.conf).
  sudo pacman -S --needed --noconfirm keyd
  sudo install -Dm0644 "$ROOT/system/keyd/default.conf" /etc/keyd/default.conf
  sudo systemctl enable keyd.service
  sudo keyd reload 2>/dev/null || sudo systemctl restart keyd.service
fi
# No GTK/libadwaita animations: new Ghostty tabs appear at once instead of sliding in.
gsettings set org.gnome.desktop.interface enable-animations false
# Standard text size (shell.toml [font] base-size 12): the screen's 3976x2572 mode
# (config/hypr/monitors.lua) already makes everything smaller. This is the GTK half.
gsettings set org.gnome.desktop.interface text-scaling-factor 1.0
# The account to sign in to (see README, "Vault"): ~/.config/neronmoon-spotlight/vault.json = {"email": "..."}

hyprctl reload >/dev/null && hyprctl configerrors
echo "Done. Log out and back in (or reboot) to pick up the floating layout everywhere."
