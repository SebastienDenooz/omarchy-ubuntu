#!/bin/bash
# Step 26 (optional, ./install.sh --with-superwhisper) — Superwhisper dictation, Omarchy 4.5's alternative to
# Voxtype. Reproduces Omarchy's superwhisper-bin package (vendor bundle in /opt/superwhisper, launcher, user
# service, fcitx5 addon), then runs Omarchy's own installer, which makes it the default dictation backend.
# Voxtype stays installed but its service is turned off (25-voxtype.sh re-enables it).
. "$(dirname "$0")/lib.sh"
(( EUID != 0 )) || die "run this as your user, not with sudo: it asks for sudo itself"
need curl zstd

SW_VER=1.3.1
SW_SHA256=464a732ca6c928d3f2b8bb94687176a75ca2b09c186333d34d94d051ccb5f0e4
PKG="$BUILD/omarchy-pkgs/pkgbuilds/superwhisper-bin"   # launcher, unit, desktop files, setup-user, signing key
PUBKEY_SHA256=0672b5230ed6390f9168eaea009c6ce1e8838f0961a87888d9073d1e1db5267d
omarchy_pkgs
[[ -f $PKG/PKGBUILD ]] || die "superwhisper-bin recipe not found in omarchy-pkgs"

say "Dependencies"
apt_install minisign python3-gi python3-gi-cairo gir1.2-gtk-4.0 gir1.2-atspi-2.0 gir1.2-gtk4layershell-1.0 \
  at-spi2-core libnotify-bin librsvg2-common mesa-vulkan-drivers wl-clipboard ffmpeg foot
ok "installed"

say "Superwhisper $SW_VER bundle (checksum + vendor signature)"
url="https://tux.superwhisper.com/x86_64/v$SW_VER/superwhisper-omarchy-x86_64-$SW_VER.tar.zst"
archive="$DL/superwhisper-$SW_VER-x86_64.tar.zst"
fetch "$url" "$archive"; fetch "$url.minisig" "$archive.minisig"
echo "$SW_SHA256  $archive" | sha256sum -c --quiet || die "checksum mismatch: $archive"
echo "$PUBKEY_SHA256  $PKG/linux-release.pub" | sha256sum -c --quiet || die "unexpected signing key in omarchy-pkgs"
minisign -Vm "$archive" -x "$archive.minisig" -p "$PKG/linux-release.pub" >/dev/null || die "signature verification failed"
src="$BUILD/superwhisper-$SW_VER"; rm -rf "$src"; mkdir -p "$src"; tar --zstd -xf "$archive" -C "$src"
bundle="$src/superwhisper-omarchy-x86_64-$SW_VER"
[[ $(< "$bundle/VERSION") == "$SW_VER" ]] || die "bundle version mismatch"
ok "verified"

# The PKGBUILD's prepare(): Qt 6.12 adds a Color type that shadows Omarchy's palette singleton in the
# vendor's panel; qualify it as Commons.Color (a no-op on older Qt, kept for later upgrades).
python3 -I - "$bundle/app/assets/omarchy-plugin/superwhisper-panel" <<'PYTHON'
from pathlib import Path
import re
import sys

for path in Path(sys.argv[1]).glob("*.qml"):
  original = path.read_text()
  updated = re.sub(r"(?<![\w.])Color\b", "Commons.Color", original)
  if updated != original:
    alias = r"(?m)^import qs\.Commons(?: [0-9.]+)? as Commons[ \t]*$"
    if not re.search(alias, updated):
      updated, imports = re.subn(r"(?m)^(import qs\.Commons(?: [0-9.]+)?[ \t]*)$", r"\1\nimport qs.Commons as Commons", updated, count=1)
      if imports != 1:
        raise SystemExit(f"Cannot qualify palette import in {path}")
    if len(re.findall(alias, updated)) != 1 or re.search(r"(?<![\w.])Color\b", updated):
      raise SystemExit(f"Invalid palette references in {path}")
    path.write_text(updated)
PYTHON

say "Installing (the PKGBUILD's package())"
sudo rm -rf /opt/superwhisper
sudo install -dm755 /opt/superwhisper
sudo cp -a --no-preserve=ownership "$bundle/app/." /opt/superwhisper/
sudo rm -f /opt/superwhisper/scripts/omarchy-menu-rows.py   # Omarchy owns its Dictation menu
sudo install -Dm755 "$PKG/superwhisper" /usr/bin/superwhisper
sudo install -Dm644 "$PKG/superwhisper.service" /usr/lib/systemd/user/superwhisper.service
sudo install -Dm644 "$PKG/superwhisper.desktop" /usr/share/applications/superwhisper.desktop
sudo install -Dm644 "$PKG/superwhisper-url.desktop" /usr/share/applications/superwhisper-url.desktop
sudo install -Dm755 "$PKG/setup-user" /usr/share/superwhisper/setup-user
sudo install -Dm644 "$bundle/app/assets/linux-status/SuperwhisperTUI.ttf" /usr/share/fonts/superwhisper/SuperwhisperTUI.ttf
for size in 16 32 64 128 256 512 1024; do
  sudo install -Dm644 "$bundle/app/assets/app-icon/$size.png" "/usr/share/icons/hicolor/${size}x${size}/apps/superwhisper.png"
done
sudo install -dm755 /usr/share/fcitx5/addon
sed 's|@LIBRARY@|/opt/superwhisper/lib/fcitx5/libsuperwhisper-fcitx5|' "$bundle/app/assets/fcitx5/superwhisper.conf.in" |
  sudo tee /usr/share/fcitx5/addon/superwhisper.conf >/dev/null
sudo fc-cache -f /usr/share/fonts/superwhisper >/dev/null 2>&1 || true
sudo gtk-update-icon-cache -q /usr/share/icons/hicolor 2>/dev/null || true
ok "/opt/superwhisper, /usr/bin/superwhisper, user service, fcitx5 addon"

if ! has_user_systemd || ! has_hyprland; then
  skip "Superwhisper setup needs the Hyprland session: run 'omarchy-install-dictation-superwhisper' after login"
  exit 0
fi

say "Voxtype off (Superwhisper replaces it)"
systemctl --user disable --now voxtype.service 2>/dev/null && ok "voxtype.service disabled" || skip "voxtype.service not present"

say "Omarchy setup: service, shortcuts, default dictation backend"
omarchy-install-dictation-superwhisper
ok "Superwhisper is the dictation backend · its settings window is open to pick a model"
