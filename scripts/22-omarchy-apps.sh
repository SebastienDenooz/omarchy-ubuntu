#!/bin/bash
# Step 22 — The apps Omarchy added in 4.5 and 4.6 (Arch packages built from omacom sources), built for Ubuntu.
#   ~/.local (no sudo): hype, monologue, signed, gliff, disktree, plain, omaview, folio (Files), fantasi,
#     flowtunes, omarchy-local-ai
#   /usr (sudo, paths hardcoded by Omarchy): omarchy-hyprland-titlebars, owe + owe-lockfeed, omarchy-screensaver,
#     the qtengine Qt platform theme
# Each block is independent: a failure does not stop the others (summary at the end).
# ONLY="hype owe" restricts the run to the named steps, ONLY=user or ONLY=system to one of the two groups.
# Versions follow omarchy-pkgs' PKGBUILDs.
. "$(dirname "$0")/lib.sh"
(( EUID != 0 )) || die "run this as your user, not with sudo: it asks for sudo itself (builds and ~/.local must stay yours)"
need cmake ninja meson
export PATH="$HOME/.cargo/bin:$PATH"   # rustup proxies (gliff)

HYPE_VER=0.7.1; MONOLOGUE_VER=0.4.1; SIGNED_VER=0.3.2; GLIFF_VER=0.5.1; DISKTREE_VER=0.11.0
PLAIN_VER=0.4.3; OMAVIEW_VER=0.1.2; FOLIO_VER=0.8.7; FANTASI_VER=0.3.4; FLOWTUNES_VER=0.4.1; LOCAL_AI_VER=0.27.0
TITLEBARS_VER=0.7.4; OWE_VER=0.2.22; SCREENSAVER_VER=1.3.1; QTENGINE_VER=0.2.4
JPEGTURBO_VER=3.2.1; JPEGTURBO_SHA256=c27ad72a68da151177929aa969ae773a2da5ac2af9ce946079314fdac8cece7f
QML_LIBDIR=lib/$(dpkg-architecture -qDEB_HOST_MULTIARCH 2>/dev/null || echo x86_64-linux-gnu)
declare -A RESULT

run_step() { # run_step NAME function
  local name=$1 fn=$2
  say "$name"
  # Subshell with errexit, as a bare statement (bash ignores set -e under if/||/&&): the first failing
  # command fails the step, not only its last one; set +e around it keeps one failed step from ending the run.
  local rc; set +e; ( set -e; "$fn" ) >"$LOGS/22-$name.log" 2>&1; rc=$?; set -e
  if (( rc == 0 )); then RESULT[$name]=OK; ok "$name (log: $LOGS/22-$name.log)"
  else RESULT[$name]=FAILED; warn "$name failed → $LOGS/22-$name.log"; fi
}

unpack() { # unpack NAME VERSION URL → $BUILD/NAME-VERSION (GitHub tag tarball)
  fetch "$3" "$DL/$1-$2.tar.gz"
  rm -rf "$BUILD/$1-$2"; tar xzf "$DL/$1-$2.tar.gz" -C "$BUILD"
}

install_desktop() { # install_desktop SRC_DIR NAME — .desktop + icon from the project's pkgbuild/ folder
  install -Dm644 "$1/pkgbuild/$2.desktop" "$HOME/.local/share/applications/$2.desktop"
  install -Dm644 "$1/pkgbuild/$2.svg" "$HOME/.local/share/icons/hicolor/scalable/apps/$2.svg"
}

omacom_build() { # omacom_build SRC NAME — what the project's bin/build does, for the app's own target only: the
  # test suites it also builds follow Arch's newer Qt and break on Ubuntu's.
  # Ubuntu's Qt 6.10 still reserves Java's type names in QML (6.11 dropped that) and refuses to load a file that
  # names a local after one: rename them, on code lines only.
  local f
  for f in $(grep -rlE '\b(const|let|var) (long|short) = ' "$1" --include='*.qml'); do
    sed -i -E '/^[[:space:]]*\/\//! s/\b(long|short)\b/\1Wave/g' "$f"
  done
  cmake -S "$1" -B "$1/build" -DCMAKE_BUILD_TYPE=Release >/dev/null
  cmake --build "$1/build" --target "$2" -j"$(nproc)"
}

qt_app() { # qt_app NAME VERSION — omacom Qt apps: build/NAME, launcher and icon from pkgbuild/
  local src="$BUILD/$1-$2"
  unpack "$1" "$2" "https://github.com/omacom/$1/archive/refs/tags/v$2.tar.gz"
  omacom_build "$src" "$1"
  install -Dm755 "$src/build/$1" "$HOME/.local/bin/$1"
  install_desktop "$src" "$1"
}
step_hype()      { qt_app hype "$HYPE_VER"; }
step_monologue() { # needs the libjpeg-turbo 3 API (tj3*); Ubuntu ships 2.1: link a private static 3.x
  local jt="$BUILD/libjpeg-turbo-$JPEGTURBO_VER"
  fetch "https://github.com/libjpeg-turbo/libjpeg-turbo/releases/download/$JPEGTURBO_VER/libjpeg-turbo-$JPEGTURBO_VER.tar.gz" "$DL/libjpeg-turbo-$JPEGTURBO_VER.tar.gz"
  echo "$JPEGTURBO_SHA256  $DL/libjpeg-turbo-$JPEGTURBO_VER.tar.gz" | sha256sum -c --quiet
  rm -rf "$jt"; tar xzf "$DL/libjpeg-turbo-$JPEGTURBO_VER.tar.gz" -C "$BUILD"
  cmake -S "$jt" -B "$jt/build" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$jt/prefix" \
    -DCMAKE_INSTALL_LIBDIR=lib -DENABLE_SHARED=OFF -DCMAKE_POSITION_INDEPENDENT_CODE=ON
  cmake --build "$jt/build"; cmake --install "$jt/build"
  PKG_CONFIG_PATH="$jt/prefix/lib/pkgconfig" qt_app monologue "$MONOLOGUE_VER"
}
step_signed()    { qt_app signed "$SIGNED_VER"; }
step_plain()     { qt_app plain "$PLAIN_VER"; }   # config-file editor, the default editor of new 4.6 installs

cmake_app() { # cmake_app NAME VERSION — omacom apps with install rules: installed into ~/.local
  local src="$BUILD/$1-$2"
  unpack "$1" "$2" "https://github.com/omacom/$1/archive/refs/tags/v$2.tar.gz"
  omacom_build "$src" "$1"
  cmake --install "$src/build" --prefix "$HOME/.local"
}
step_omaview()   { cmake_app omaview "$OMAVIEW_VER"; }      # picture viewer and media player (replaces imv and mpv)
step_folio() { # Files (replaces Nautilus), also the file chooser portal
  cmake_app folio "$FOLIO_VER"
  chmod -R go-w "$HOME/.local/share/folio"   # it refuses plugins that others may change (Ubuntu's umask is 002)
}
step_fantasi()   { cmake_app fantasi "$FANTASI_VER"; }      # image maker over the local models
step_flowtunes() { cmake_app flowtunes "$FLOWTUNES_VER"; }  # endless music over the local models

step_local_ai() { # recipes and engine for local models (agents panel); Python, nothing to build
  local src="$BUILD/omarchy-local-ai-$LOCAL_AI_VER" dest="$HOME/.local/share/omarchy-local-ai"
  unpack omarchy-local-ai "$LOCAL_AI_VER" "https://github.com/omacom/omarchy-local-ai/archive/refs/tags/v$LOCAL_AI_VER.tar.gz"
  rm -rf "$dest"; mkdir -p "$dest"
  cp -a "$src"/{catalog.toml,best.toml,recipes,runtimes,reviews,measurements,agent_local.py} "$dest/"
  install -m755 "$src/omarchy-local-ai" "$dest/omarchy-local-ai"
  ln -sfn "$dest/omarchy-local-ai" "$HOME/.local/bin/omarchy-local-ai"
}

step_gliff() { # Hyprland remote desktop over SSH (Rust; nasm for openh264)
  local src="$BUILD/gliff-$GLIFF_VER" bin
  command -v cargo >/dev/null || { echo "cargo missing: rustup default stable"; return 1; }
  unpack gliff "$GLIFF_VER" "https://github.com/omacom/gliff/archive/refs/tags/v$GLIFF_VER.tar.gz"
  ( cd "$src" && CARGO_TARGET_DIR=target cargo +stable build --locked --release )
  for bin in gliff gliff-server gliff-probe; do install -Dm755 "$src/target/release/$bin" "$HOME/.local/bin/$bin"; done
  install_desktop "$src" gliff
}

step_disktree() { # disk space treemap (prebuilt release binary)
  local dir="$BUILD/disktree-$DISKTREE_VER" src
  fetch "https://github.com/tobi/disktree/releases/download/v$DISKTREE_VER/disktree-$DISKTREE_VER-x86_64-linux.tar.gz" "$DL/disktree-$DISKTREE_VER.tar.gz"
  rm -rf "$dir"; mkdir -p "$dir"; tar xzf "$DL/disktree-$DISKTREE_VER.tar.gz" -C "$dir"
  src="$dir/disktree-$DISKTREE_VER-x86_64-linux"
  install -Dm755 "$src/disktree" "$HOME/.local/bin/disktree"
  sed -e 's|@BINDIR@/||' -e "s|@VERSION@|$DISKTREE_VER|" "$src/disktree.desktop.in" > "$HOME/.local/share/applications/disktree.desktop"
  install -Dm644 "$src/disktree.svg" "$HOME/.local/share/icons/hicolor/scalable/apps/disktree.svg"
}

step_titlebars() { # Hyprland plugin: titlebars on floating workspaces, built against the installed Hyprland's own
  # headers (PPA hyprland package + hyprland-plugin-deps). Hyprland rejects a plugin built for another version and
  # the PPA upgrades it independently, so an apt hook rebuilds it whenever Hyprland's headers change.
  local tar="$DL/omarchy-hyprland-titlebars-$TITLEBARS_VER.tar.gz"
  fetch "https://github.com/omacom/omarchy-hyprland-titlebars/archive/refs/tags/v$TITLEBARS_VER.tar.gz" "$tar"
  sudo install -Dm644 "$tar" /usr/src/omarchy-hyprland-titlebars.tar.gz
  sudo install -Dm755 "$KIT_DIR/overrides/titlebars/rebuild" /usr/lib/omarchy-hyprland-titlebars/rebuild
  sudo install -Dm644 "$KIT_DIR/overrides/titlebars/99-omarchy-titlebars" /etc/apt/apt.conf.d/99-omarchy-titlebars
  sudo /usr/lib/omarchy-hyprland-titlebars/rebuild --force
}

step_owe() { # wallpaper engine (video backgrounds) + lock screen feed QML module
  local src="$BUILD/owe-$OWE_VER"
  unpack owe "$OWE_VER" "https://github.com/omacom/owe/archive/refs/tags/v$OWE_VER.tar.gz"
  meson setup "$src/build" "$src" -Dbuildtype=release -Dprefix=/usr
  ninja -C "$src/build"
  sudo ninja -C "$src/build" install
  sudo install -Dm755 "$src/hooks/owe-idle" /usr/bin/owe-idle
  sudo install -Dm644 "$src/hooks/theme-set.d/10-owe-sync" /usr/share/owe/10-owe-sync
  sed 's|%h/.local/bin/owed|/usr/bin/owed|' "$src/systemd/owed.service" | sudo tee /usr/lib/systemd/user/owed.service >/dev/null
  # owe-lockfeed, at Ubuntu's Qt QML path (the PKGBUILD's lib/qt6/qml is Arch's)
  cmake -S "$src/qml-plugin" -B "$src/build-lockfeed" -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR="$QML_LIBDIR"
  cmake --build "$src/build-lockfeed" --parallel
  sudo cmake --install "$src/build-lockfeed"
}

step_screensaver() { # native Wayland screensaver; Omarchy runs it from this path
  local src="$BUILD/omarchy-screensaver-$SCREENSAVER_VER"
  command -v cargo >/dev/null || { echo "cargo missing: rustup default stable"; return 1; }
  unpack omarchy-screensaver "$SCREENSAVER_VER" "https://github.com/omacom/omarchy-screensaver/archive/refs/tags/v$SCREENSAVER_VER.tar.gz"
  ( cd "$src" && CARGO_TARGET_DIR=target cargo +stable build --locked --release )
  sudo install -Dm755 "$src/target/release/omarchy-launch-screensaver" /usr/lib/omarchy-screensaver/omarchy-screensaver
}

step_qtengine() { # Qt 6 platform theme (QT_QPA_PLATFORMTHEME=qtengine): Qt apps follow the Omarchy theme
  local src="$BUILD/qtengine-$QTENGINE_VER"
  fetch "https://github.com/kossLAN/qtengine/archive/$QTENGINE_VER/qtengine-$QTENGINE_VER.tar.gz" "$DL/qtengine-$QTENGINE_VER.tar.gz"
  rm -rf "$src"; tar xzf "$DL/qtengine-$QTENGINE_VER.tar.gz" -C "$BUILD"
  cmake -S "$src" -B "$src/build" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_SKIP_INSTALL_RPATH=ON \
    -DBUILD_QT5=OFF -DQT6_PLUGINDIR="$QML_LIBDIR/qt6/plugins"
  cmake --build "$src/build"
  sudo cmake --install "$src/build"
}

USER_STEPS="hype monologue signed gliff disktree plain omaview folio fantasi flowtunes local_ai"
SYSTEM_STEPS="titlebars owe screensaver qtengine"
case ${ONLY:-} in
  "") STEPS="$USER_STEPS $SYSTEM_STEPS" ;;
  user) STEPS=$USER_STEPS ;;
  system) STEPS=$SYSTEM_STEPS ;;
  *) STEPS=$ONLY ;;
esac
# The system installs run sudo with their output in a log: ask for the password once, up front.
for s in $STEPS; do
  [[ " $SYSTEM_STEPS " == *" $s "* ]] && { sudo -v || die "sudo is needed for: $SYSTEM_STEPS (or run with ONLY=...)"; break; }
done
for s in $STEPS; do run_step "$s" "step_$s"; done

update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
say "Summary"
for s in "${!RESULT[@]}"; do info "$s: ${RESULT[$s]}"; done
[[ " ${RESULT[*]} " != *" FAILED "* ]]
