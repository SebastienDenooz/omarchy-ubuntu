#!/bin/bash
# Step 31 — Replaces the Omarchy scripts tied to pacman/limine/snapper with apt or no-op versions, and
# patches the QML the Ubuntu Qt cannot parse, on the checkout's 'ubuntu' git branch (re-runnable after an update).
. "$(dirname "$0")/lib.sh"
[[ -d $OMARCHY_CHECKOUT/bin ]] || die "run 30-checkout.sh first"

say "Copying overrides into $OMARCHY_CHECKOUT/bin"
n=0
for f in "$KIT_DIR"/overrides/bin/*; do
  install -m755 "$f" "$OMARCHY_CHECKOUT/bin/$(basename "$f")"; n=$((n+1))
done
mkdir -p "$OMARCHY_CHECKOUT/ubuntu"
install -m644 "$KIT_DIR/overrides/pkgmap.txt" "$OMARCHY_CHECKOUT/ubuntu/pkgmap.txt"
ok "$n scripts + package name map"

say "QML fixes for Ubuntu's Qt 6.10"
# 'transient' is a reserved word for the Qt 6.10 QML parser: the notifications service refuses to load.
f="$OMARCHY_CHECKOUT/shell/plugins/notifications/Service.qml"
if grep -q 'var transient = false' "$f"; then
  sed -i -E 's/\bvar transient = false\b/var isTransient = false/; s/\btransient = !!\(/isTransient = !!(/; s/\{ transient = false \}/{ isTransient = false }/; s/return transient \|\|/return isTransient ||/' "$f"
  ok "notifications/Service.qml: 'transient' variable renamed"
else
  ok "notifications/Service.qml already fixed"
fi

say "foot 1.25 fixes (Ubuntu ships foot < 1.26)"
# foot 1.26 introduced [colors-dark]/[colors-light]; foot 1.25 rejects the section and the screensaver
# terminal shows the error instead of the animation.
for f in default/foot/screensaver.ini default/themed/foot.ini.tpl; do
  sed -i 's/^\[colors-dark\]/[colors]/' "$OMARCHY_CHECKOUT/$f"
done
ok "screensaver.ini and foot.ini.tpl use [colors]"

say "First-run provisioning on Ubuntu"
# Omarchy's first login runs omarchy-provision-user. On Ubuntu it aborted (set -e) on chromium.desktop, which does
# not exist here (step 40 sets the browser), so first-run failed and re-ran at every login, blanking ~/.XCompose.
f="$OMARCHY_CHECKOUT/bin/omarchy-provision-user"
sed -i 's#^\(env -u BROWSER xdg-settings set default-web-browser chromium\.desktop\)$#\1 2>/dev/null || true#' "$f"
# OMARCHY_USER_NAME/EMAIL come from Omarchy's Arch installer; fall back to the git identity instead of "".
f="$OMARCHY_CHECKOUT/install/user/xcompose.sh"
sed -i 's|: "\$OMARCHY_USER_NAME"$|: "${OMARCHY_USER_NAME:-$(git config --global user.name)}"|; s|: "\$OMARCHY_USER_EMAIL"$|: "${OMARCHY_USER_EMAIL:-$(git config --global user.email)}"|' "$f"
ok "provision-user: browser step non-fatal; XCompose identity falls back to git"

say "Shell launcher: say so on screen when it gives up"
# Upstream only logs the give-up; without a bar, nothing on screen tells why the desktop looks empty.
f="$OMARCHY_CHECKOUT/bin/omarchy-launch-shell"
grep -q 'hyprctl notify' "$f" || sed -i '/logger -t omarchy-shell "Giving up on the Omarchy shell/a\    hyprctl notify 3 30000 0 "Omarchy shell keeps crashing: journalctl --user -t omarchy-shell, then omarchy-restart-shell" >/dev/null 2>\&1 || true' "$f"
ok "omarchy-launch-shell: on-screen notice on give-up"

say "Commit on the ubuntu branch"
git -C "$OMARCHY_CHECKOUT" add -A
git -C "$OMARCHY_CHECKOUT" -c user.name=omarchy-ubuntu -c user.email=kit@localhost commit -qm "Ubuntu overrides (omarchy-ubuntu kit)" || info "nothing to commit"
link_bins
ok "done"
