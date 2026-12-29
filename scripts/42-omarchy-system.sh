#!/bin/bash
# Step 42 — Omarchy on Ubuntu, root side of what releases since 4.5 added: the parts of their migrations that
# need sudo (Ubuntu's omarchy-migrate is a stub), the build dependencies of the apps of step 22, and those of
# its apps that live in system paths (titlebars plugin, OWE, screensaver, qtengine). Re-runnable.
# The user-level migrations of an install updated from an earlier release are step 43.
. "$(dirname "$0")/lib.sh"
(( EUID != 0 )) || die "run this as your user, not with sudo: it asks for sudo itself (builds and ~/.local must stay yours)"
sudo -v || die "sudo is required"

say "apt: build dependencies of the Omarchy apps, and their runtime tools"
# hyprland-plugin-deps (PPA): the dev packages matching the PPA's Hyprland, for the titlebars plugin.
# The KDE Frameworks dev packages are qtengine's, as is the portal platform theme it opens file dialogs
# through; podman and crun run the local models.
apt_install libturbojpeg0-dev libpoppler-qt6-dev libqpdf-dev libmpv-dev qt6-pdf-dev nasm rustup \
  hyprland-plugin-deps source-highlight trash-cli pipewire-libcamera \
  qt6-shadertools-dev qt6-base-private-dev libarchive-dev libxkbcommon-dev libfontconfig-dev \
  extra-cmake-modules libkf6colorscheme-dev libkf6config-dev libkf6iconthemes-dev \
  papers ghostscript udisks2 python3-yaml podman crun x11-xserver-utils qt6-xdgdesktopportal-platformtheme
ok "packages installed"

say "Rust toolchain (gliff, screensaver)"
rustup default stable >/dev/null && ok "$(rustc --version)"

say "TCP congestion control: BBR with fq pacing (migration 1789294350)"
# Only the network lines of upstream's 99-omarchy-sysctl.conf: its zram tuning (swappiness=150...) is wrong
# with Ubuntu's swap file.
printf 'net.ipv4.tcp_mtu_probing=1\nnet.core.default_qdisc=fq\nnet.ipv4.tcp_congestion_control=bbr\n' |
  sudo tee /etc/sysctl.d/99-omarchy-sysctl.conf >/dev/null
sudo sysctl -q -p /etc/sysctl.d/99-omarchy-sysctl.conf && ok "$(sysctl -n net.ipv4.tcp_congestion_control) + $(sysctl -n net.core.default_qdisc)"

say "ARP answered per interface (migration 1791147791: dock Ethernet + Wi-Fi on one network)"
sudo install -m644 "$OMARCHY_SYS/etc/sysctl.d/90-omarchy-arp.conf" /etc/sysctl.d/90-omarchy-arp.conf
sudo sysctl -q -p /etc/sysctl.d/90-omarchy-arp.conf && ok "arp_ignore=1 arp_announce=2"

say "Fingerprint resume hook (migration 1791125650)"
if [[ -f /etc/pam.d/omarchy-lock-fingerprint ]]; then
  OMARCHY_PATH=$OMARCHY_SYS bash "$OMARCHY_SYS/migrations/1791125650.sh" && ok "fprintd restarts after resume"
else
  skip "no fingerprint lock screen configured"
fi

say "System mise declarations (coding agents and CLI tools as lazy shims)"
# Omarchy 4.6 installs these as Arch packages (claude-code, openai-codex, github-cli...), which Ubuntu does not
# have: the kit keeps the declarations 4.5 shipped in omarchy-settings, so the commands appear on first use.
sudo install -Dm644 -t /etc/mise/conf.d "$KIT_DIR"/overrides/mise/*.toml
ok "$(ls /etc/mise/conf.d | tr '\n' ' ')"

say "Command links and root-owned privileged helpers (browser theme policy, DNS)"
"$OMARCHY_SYS/bin/omarchy-ubuntu-link-bins" && ok "/usr/local/bin links, /usr/bin helpers"

say "Apps of step 22 that live in system paths (titlebars plugin, OWE, screensaver, qtengine)"
ONLY=system "$KIT_DIR/scripts/22-omarchy-apps.sh"
