#!/bin/bash
# Step 21 — Builds the Omarchy tools that have no Ubuntu package. Everything installs under ~/.local.
# Each block is independent: a failure does not stop the others (summary at the end).
# ONLY="ttfx nvim" restricts the run to the named steps (handy to retry a failure).
. "$(dirname "$0")/lib.sh"
rust_ready || die "cargo unusable (rustup default stable)"
need git cargo go qmake6 make

OMACALC_VER=0.4.2; OMACUT_VER=0.8.4; OMAWRITE_VER=0.7.9
TTFX_VER=0.5.1; TZUPDATE_VER=3.1.0; HPSP_VER=0.2.1
OMASNAP_VER=1.27.0
declare -A RESULT
run_step() { # run_step NAME function
  local name=$1 fn=$2
  say "$name"
  # Subshell with errexit, as a bare statement (bash ignores set -e under if/||/&&): the first failing
  # command fails the step, not only its last one; set +e around it keeps one failed step from ending the run.
  local rc; set +e; ( set -e; "$fn" ) >"$LOGS/21-$name.log" 2>&1; rc=$?; set -e
  if (( rc == 0 )); then RESULT[$name]=OK; ok "$name (log: $LOGS/21-$name.log)"
  else RESULT[$name]=FAILED; warn "$name failed → $LOGS/21-$name.log"; fi
}
clone_tag() { # clone_tag URL TAG DIR
  rm -rf "$3"; git clone --depth 1 --recurse-submodules --branch "$2" "$1" "$3"
}

# omarchy-pkgs holds omacalc's .desktop/.svg and the omarchy-nvim overlay
omarchy_pkgs

build_oma() { # build_oma NAME VERSION  (Omarchy's Qt6 apps: cmake → build/NAME)
  local name=$1 ver=$2
  clone_tag "https://github.com/omacom-io/$name" "v$ver" "$BUILD/$name"
  # The app's own target, not bin/build's "all": the test suites follow Arch's newer Qt and break on Ubuntu's.
  cmake -S "$BUILD/$name" -B "$BUILD/$name/build" -DCMAKE_BUILD_TYPE=Release >/dev/null
  cmake --build "$BUILD/$name/build" --target "$name" -j"$(nproc)"
  install -Dm755 "$BUILD/$name/build/$name" "$HOME/.local/bin/$name"
  local desk svg
  desk=$(find "$BUILD/$name/pkgbuild" "$BUILD/omarchy-pkgs/pkgbuilds/$name" -name "$name.desktop" 2>/dev/null | head -1)
  svg=$(find "$BUILD/$name/pkgbuild" "$BUILD/omarchy-pkgs/pkgbuilds/$name" -name "$name.svg" 2>/dev/null | head -1)
  [[ -n $desk ]] && install -Dm644 "$desk" "$HOME/.local/share/applications/$name.desktop"
  [[ -n $svg ]]  && install -Dm644 "$svg"  "$HOME/.local/share/icons/hicolor/scalable/apps/$name.svg"
}
step_omacalc()  { build_oma omacalc  "$OMACALC_VER"; }
step_omacut()   { build_oma omacut   "$OMACUT_VER"; }
step_omawrite() { build_oma omawrite "$OMAWRITE_VER"; }

step_omasnap() { # Omarchy 4.5 screenshot overlay: Print Screen runs omasnap (cmake; needs layer-shell-qt, libdeflate)
  local src="$BUILD/omasnap-$OMASNAP_VER"
  fetch "https://github.com/omacom/omasnap/archive/refs/tags/v$OMASNAP_VER.tar.gz" "$DL/omasnap-$OMASNAP_VER.tar.gz"
  rm -rf "$src"; tar xzf "$DL/omasnap-$OMASNAP_VER.tar.gz" -C "$BUILD"
  cmake -S "$src" -B "$src/build" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$HOME/.local"
  cmake --build "$src/build" --parallel
  cmake --install "$src/build"
}

step_ttfx()     { cargo +stable install --locked --root "$HOME/.local" --git https://github.com/omacom-io/ttfx --tag "v$TTFX_VER"; }
step_tzupdate() { cargo +stable install --locked --root "$HOME/.local" --git https://github.com/cdown/tzupdate --tag "$TZUPDATE_VER"; }

step_share_picker() { # screen-share picker with previews (xdph portal) — needs Rust nightly
  rustup toolchain install nightly --profile minimal
  clone_tag https://github.com/WhySoBad/hyprland-preview-share-picker "v$HPSP_VER" "$BUILD/hyprland-preview-share-picker"
  ( cd "$BUILD/hyprland-preview-share-picker" && cargo +nightly build --release --locked )
  install -Dm755 "$BUILD/hyprland-preview-share-picker/target/release/hyprland-preview-share-picker" "$HOME/.local/bin/hyprland-preview-share-picker"
  mkdir -p "$HOME/.local/share/hyprland-preview-share-picker"
  "$HOME/.local/bin/hyprland-preview-share-picker" schema > "$HOME/.local/share/hyprland-preview-share-picker/schema.json" || true
}

step_gpu_screen_recorder() { # screen recording (meson); gsr-kms-server needs cap_sys_admin (set by script 41)
  rm -rf "$BUILD/gpu-screen-recorder"
  git clone --depth 1 https://repo.dec05eba.com/gpu-screen-recorder "$BUILD/gpu-screen-recorder"
  ( cd "$BUILD/gpu-screen-recorder" && meson setup build --prefix="$HOME/.local" --buildtype=release && ninja -C build && ninja -C build install )
  sudo -n setcap cap_sys_admin+ep "$HOME/.local/bin/gsr-kms-server" 2>/dev/null || warn "setcap on gsr-kms-server deferred to script 41 (needs sudo)"
}

step_nvim() { # equivalent of the omarchy-nvim package: LazyVim + Omarchy overlay + dynamic theme
  local pk="$BUILD/omarchy-pkgs/pkgbuilds/omarchy-nvim" nv="$HOME/.config/nvim" f
  backup_path "$nv"; backup_path "$HOME/.local/share/nvim"; backup_path "$HOME/.local/state/nvim"; backup_path "$HOME/.cache/nvim"
  git clone --depth 1 https://github.com/LazyVim/starter "$nv"; rm -rf "$nv/.git"
  # Where the package's PKGBUILD puts each file of the overlay.
  install -Dm644 "$pk/options.lua" "$nv/lua/config/options.lua"
  install -Dm644 "$pk/remote_clipboard.lua" "$nv/lua/config/remote_clipboard.lua"
  for f in all-themes disable-news-alert lualine-transparent omarchy-theme-hotreload snacks-animated-scrolling-off; do
    install -Dm644 "$pk/$f.lua" "$nv/lua/plugins/$f.lua"
  done
  install -Dm644 "$pk/transparency.lua" "$nv/plugin/after/transparency.lua"
  install -Dm644 "$pk/lazyvim.json" "$nv/lazyvim.json"
  ln -sfn "$HOME/.local/state/omarchy/current/theme/neovim.lua" "$nv/lua/plugins/theme.lua"
  nvim --headless "+Lazy! sync" +qa || true
}

# ONLY=update: everything but nvim, whose step replaces the Neovim config (an update keeps yours).
ALL_STEPS="omacalc omacut omawrite omasnap ttfx tzupdate share_picker gpu_screen_recorder nvim"
case ${ONLY:-} in
  "") STEPS=$ALL_STEPS ;;
  update) STEPS=${ALL_STEPS% nvim} ;;
  *) STEPS=$ONLY ;;
esac
for s in $STEPS; do
  run_step "$s" "step_$s"
done

say "Summary"
failures=0
for k in "${!RESULT[@]}"; do printf '    %-22s %s\n' "$k" "${RESULT[$k]}"; [[ ${RESULT[$k]} == FAILED ]] && failures=$((failures+1)); done
info "Not built (optional): usage (CLI completions), omarchy-emacs/fish. Voxtype: script 25."
if (( failures )); then
  warn "$failures build(s) failed: check the logs above, then retry only those with e.g. ONLY=\"ttfx tzupdate\" ./install.sh --only=21"
  exit 1
fi
