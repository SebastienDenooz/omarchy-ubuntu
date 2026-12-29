#!/bin/bash
# Step 43 — Omarchy's migrations, for an install updated from an earlier release (after 'omarchy update').
# Omarchy brings an updated install in line with migrations/<timestamp>.sh. They are written for Arch (pacman,
# Limine, files of the omarchy-settings package, hardware quirks Ubuntu's kernel has its own answer to), so
# Ubuntu's omarchy-migrate is a stub. This step runs the ones that suit Ubuntu, listed below, once each, and
# leaves the others alone. A fresh install has nothing to migrate: step 40 marks them all as done.
# Re-runnable: a migration that fails stays pending. Some install packages through apt and ask for sudo.
. "$(dirname "$0")/lib.sh"
(( EUID != 0 )) || die "run this as your user, not with sudo"
[[ -d $OMARCHY_SYS/migrations ]] || die "run 30-checkout.sh first"
omarchy_env
state="$HOME/.local/state/omarchy/migrations"
mkdir -p "$state"

# Omarchy 4.6 (from 4.5). Left out: hardware of other machines, boot and kernel setup, memory and power tuning
# shipped in omarchy-settings, Chrome's managed policies, and the move of the coding agents from mise to Arch
# packages (step 42 keeps the mise declarations).
UBUNTU_MIGRATIONS=(
  1792902457 1793108054 1793179949 1793461630 1793467369 1793563475 1794068501 1794165002 1794330979 1794341736
  1794344676 1794351944 1794387387 1794390043 1794393156 1794396478 1794401477 1794472964 1794484010 1794495065
  1794518371 1794642577 1794644424 1794763180 1794774234 1794775358 1794839007 1794931275 1794988405 1795004054
  1795023056 1795080474 1795093470 1795093910 1795113315 1795181196 1795191169 1795200237 1795263097 1795277141
  1795294173 1795354646 1795372675 1795376239 1795380483 1795602376 1795618765 1795743653 1795777042 1795778751
  1795785360 1795799308 1795870526 1795961905 1795963011 1795964473 1795967957 1796064502 1796068910 1796068911
  1796121281 1796123140 1796124612 1796126326 1796128215 1796163594 1796213685 1797249403
)

# Upstream removes Nautilus (and what depends on it) through pacman before it makes Files the file manager.
# Here Nautilus stays, since GNOME uses it: only the switch to Files is made.
migration_1794330979() {
  omarchy-pkg-add folio
  local mimeapps="$HOME/.config/mimeapps.list" shell_json="$HOME/.config/omarchy/shell.json"
  [[ ! -f $mimeapps ]] || sed --follow-symlinks -i 's/org\.gnome\.Nautilus\.desktop/folio.desktop/g' "$mimeapps"
  [[ ! -f $shell_json ]] || sed --follow-symlinks -i 's/"org\.gnome\.Nautilus"/"folio"/' "$shell_json"
}

# The apps Omarchy replaces (Evince, imv, mpv) stay installed: they are Ubuntu's, and other sessions use them.
shims=$(mktemp -d)
trap 'rm -rf "$shims"' EXIT
printf '#!/bin/bash\necho "kept on Ubuntu (not removed): $*"\n' >"$shims/omarchy-pkg-drop"
chmod +x "$shims/omarchy-pkg-drop"

say "User units"
install_omarchy_user_units
mapfile -t user_units < <(first_run_units)
if has_user_systemd; then
  systemctl --user daemon-reload
  for u in "${user_units[@]}"; do
    systemctl --user is-enabled --quiet "$u" 2>/dev/null && continue
    if [[ -f $HOME/.config/systemd/user/$u ]] || user_unit_shipped "$u"; then
      systemctl --user enable --now "$u" >/dev/null 2>&1 && ok "enabled: $u" || warn "could not enable $u"
    else
      warn "$u is shipped nowhere (step 22 or 42 not run?)"
    fi
  done
  ok "units of default/systemd/user installed"
else
  skip "enabling units (no user manager): they start with the next session"
fi

say "Keybindings"
# Omarchy 4.6 binds SUPER + code:49 (the key left of 1) to the Quake console, and binds / and . by keycode on
# AZERTY. The bindings.lua the kit installed before bound those keys as well, and Hyprland runs every bind of
# a key: an empty scratchpad opened over the console (a dimmed screen with nothing on it), and monitor scaling
# stepped twice. Only those lines change; the rest of the file is yours.
bindings="$HOME/.config/hypr/bindings.lua"
if [[ -f $bindings ]] && grep -qE '^\s*o\.bind\("SUPER \+ ((SHIFT \+ )?code:49|(ALT \+ )?code:61|CTRL \+ code:60)"' "$bindings"; then
  cp -a "$bindings" "$bindings.bak.$(date +%s)"
  sed -i -E \
    -e '/^\s*-- Scratchpad \(SUPER \+ grave\)/d' \
    -e '/^\s*o\.bind\("SUPER \+ (SHIFT \+ )?code:49",.*scratchpad/d' \
    -e 's/^(\s*)o\.bind\("SUPER \+ ((ALT \+ )?code:61|CTRL \+ code:60)"/\1o.rebind("SUPER + \2"/' "$bindings"
  hypr_reload
  ok "bindings.lua: SUPER + code:49 left to the Quake console, / and . keycodes rebound once (backup next to it)"
else
  ok "bindings.lua has no key bound twice"
fi

say "Migrations"
ran=0; failed=()
for id in "${UBUNTU_MIGRATIONS[@]}"; do
  file="$OMARCHY_SYS/migrations/$id.sh"
  [[ -f $file && ! -f $state/$id.sh ]] || continue   # retired by a later release, or already run
  rc=0
  if declare -F "migration_$id" >/dev/null; then
    info "$(sed -n 's/^echo "\(.*\)"$/\1/p' "$file" | head -1)"
    ( set -e; PATH="$shims:$PATH"; "migration_$id" ) >"$LOGS/43-$id.log" 2>&1 || rc=$?
  else
    PATH="$shims:$PATH" OMARCHY_PATH="$OMARCHY_PATH" bash -euo pipefail "$file" >"$LOGS/43-$id.log" 2>&1 </dev/null || rc=$?
    info "$(head -1 "$LOGS/43-$id.log")"
  fi
  if (( rc == 0 )); then
    touch "$state/$id.sh"; ran=$((ran + 1))
  elif (( rc == 75 )); then   # upstream's "not yet": waits for something an Arch package ships
    skip "$id waits for a package Ubuntu does not have"
  else
    failed+=("$id"); warn "$id failed (exit $rc) → $LOGS/43-$id.log"
  fi
done
ok "$ran migrations run"
if (( ${#failed[@]} )); then
  warn "still pending: ${failed[*]}. Fix the cause (steps 22 and 42 build what some of them expect), then re-run."
  exit 1
fi
