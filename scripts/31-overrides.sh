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
# 'native' is reserved too (Omarchy 4.5): BackgroundIntro.qml fails to parse and the whole shell refuses to load.
# QML files only: the word is fine in the plain JavaScript modules (monitor/Model.js), which name other fields.
for f in $(grep -rlE '\bvar native = ' "$OMARCHY_CHECKOUT/shell" --include='*.qml'); do
  sed -i -E 's/\bvar native = /var nativeSize = /; s/\bnative\.(width|height)\b/nativeSize.\1/g; s/\bnative (&&|===) /nativeSize \1 /g' "$f"
  ok "${f#"$OMARCHY_CHECKOUT"/}: 'native' variable renamed"
done

say "foot 1.25 fixes (Ubuntu ships foot < 1.26)"
# foot 1.26 introduced [colors-dark]/[colors-light]; foot 1.25 rejects the section and ignores the theme.
sed -i 's/^\[colors-dark\]/[colors]/' "$OMARCHY_CHECKOUT/default/themed/foot.ini.tpl"
ok "foot.ini.tpl uses [colors]"

say "First-run provisioning on Ubuntu"
# OMARCHY_USER_NAME/EMAIL come from Omarchy's Arch installer; fall back to the git identity instead of "".
f="$OMARCHY_CHECKOUT/install/user/xcompose.sh"
sed -i 's|: "\$OMARCHY_USER_NAME"$|: "${OMARCHY_USER_NAME:-$(git config --global user.name)}"|; s|: "\$OMARCHY_USER_EMAIL"$|: "${OMARCHY_USER_EMAIL:-$(git config --global user.email)}"|' "$f"
ok "XCompose identity falls back to git"

say "Shell launcher: say so on screen when it gives up"
# Upstream only logs the give-up; without a bar, nothing on screen tells why the desktop looks empty.
f="$OMARCHY_CHECKOUT/bin/omarchy-launch-shell"
grep -q 'hyprctl notify' "$f" || sed -i '/logger -t omarchy-shell "Giving up on the Omarchy shell/a\    hyprctl notify 3 30000 0 "Omarchy shell keeps crashing: journalctl --user -t omarchy-shell, then omarchy-restart-shell" >/dev/null 2>\&1 || true' "$f"
ok "omarchy-launch-shell: on-screen notice on give-up"

say "Commit on the ubuntu branch"
# Only what this script wrote: new overrides and the map, plus its edits to tracked files. Not whatever else sits
# untracked in the checkout (editor and agent folders).
git -C "$OMARCHY_CHECKOUT" add -A bin ubuntu
git -C "$OMARCHY_CHECKOUT" add -u
git -C "$OMARCHY_CHECKOUT" -c user.name=omarchy-ubuntu -c user.email=kit@localhost commit -qm "Ubuntu overrides (omarchy-ubuntu kit)" >/dev/null || info "nothing to commit"
# A checkout that is not the one behind /usr/share/omarchy (a worktree, a test) has no commands to expose.
if [[ $(readlink -f "$OMARCHY_SYS") == "$(readlink -f "$OMARCHY_CHECKOUT")" ]]; then link_bins; else info "not the system checkout: command links left alone"; fi
ok "done"
