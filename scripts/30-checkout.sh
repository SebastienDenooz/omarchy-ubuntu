#!/bin/bash
# Step 30 — Omarchy checkout ($OMARCHY_TAG in lib.sh) in ~/omarchy, exposed as /usr/share/omarchy (the path expected
# everywhere), plus the theme backgrounds, intros and loops that Arch installs there from separate packages.
. "$(dirname "$0")/lib.sh"
need git sudo

say "Cloning basecamp/omarchy ($OMARCHY_TAG)"
if [[ -e $OMARCHY_CHECKOUT/.git ]]; then   # a directory, or a file in a worktree
  ok "already cloned: $OMARCHY_CHECKOUT"
else
  git clone https://github.com/basecamp/omarchy.git "$OMARCHY_CHECKOUT"
fi
git -C "$OMARCHY_CHECKOUT" fetch --force --tags origin   # --force: upstream moves pre-release tags
if git -C "$OMARCHY_CHECKOUT" rev-parse --verify -q ubuntu >/dev/null; then
  ok "existing 'ubuntu' branch kept ($(git -C "$OMARCHY_CHECKOUT" describe --tags --always))"
else
  git -C "$OMARCHY_CHECKOUT" checkout -b ubuntu "$OMARCHY_TAG"
  ok "'ubuntu' branch created from $OMARCHY_TAG"
fi

say "Theme backgrounds, intros and loops ($THEME_ASSETS_VER)"
# Since 4.6 they are the Arch packages omarchy-themes-backgrounds, -intros and -loops, not files of the repository:
# they land under each theme's backgrounds/ in the checkout, kept out of git by a local exclude.
exclude=$(git -C "$OMARCHY_CHECKOUT" rev-parse --path-format=absolute --git-path info/exclude)
mkdir -p "${exclude%/*}"
grep -qxF 'themes/*/backgrounds/' "$exclude" 2>/dev/null || echo 'themes/*/backgrounds/' >>"$exclude"
for kind in backgrounds intros loops; do
  dir="$BUILD/omarchy-themes-$kind-$THEME_ASSETS_VER"
  fetch "https://github.com/omacom/omarchy-themes-$kind/archive/refs/tags/v$THEME_ASSETS_VER.tar.gz" "$DL/omarchy-themes-$kind-$THEME_ASSETS_VER.tar.gz"
  rm -rf "$dir"; tar xzf "$DL/omarchy-themes-$kind-$THEME_ASSETS_VER.tar.gz" -C "$BUILD"
  [[ $kind == backgrounds ]] && sub="" || sub="$kind/"
  n=0
  while IFS= read -r f; do
    rel=${f#"$dir"/}; theme=${rel%%/*}
    [[ -d $OMARCHY_CHECKOUT/themes/$theme ]] || continue
    install -Dm644 "$f" "$OMARCHY_CHECKOUT/themes/$theme/backgrounds/$sub${rel#*/}"; n=$((n+1))
  done < <(find "$dir" -mindepth 2 -type f)
  rm -rf "$dir"
  ok "$kind: $n files"
done

say "System exposure"
sudo ln -sfn "$OMARCHY_CHECKOUT" "$OMARCHY_SYS";                       ok "$OMARCHY_SYS → $OMARCHY_CHECKOUT"
printf 'export OMARCHY_PATH="%s"\n' "$OMARCHY_SYS" | sudo tee /etc/omarchy.conf >/dev/null; ok "/etc/omarchy.conf"
sudo install -m644 "$OMARCHY_CHECKOUT/etc/profile.d/omarchy.sh" /etc/profile.d/omarchy.sh; ok "/etc/profile.d/omarchy.sh"
link_bins
info "Next: ./31-overrides.sh (Ubuntu adaptations), then 41 (system) and 40 (user configs)."
