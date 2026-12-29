# Omarchy 4.6 on Ubuntu 26.04 — installation kit

This folder reproduces the Omarchy configuration (Hyprland, Quickshell shell, themes, keybindings,
tools) on this ThinkPad P14s running Ubuntu 26.04. Each script is run by you, in order, after reading
it. The full analysis is in `REPORT.md`, the package-by-package detail in `MATRIX.md`.

## Principle

- The `basecamp/omarchy` repository (tag v4.6.3) is cloned into `~/omarchy` and exposed as
  `/usr/share/omarchy`, the path hardcoded across Omarchy. Its 702 `omarchy-*` commands are linked
  into `/usr/local/bin`. The themes' backgrounds, intros and loops, separate Arch packages since 4.6,
  are downloaded into the checkout.
- The scripts tied to pacman, Limine, Snapper and Plymouth are replaced by apt or no-op versions
  (`overrides/bin`), plus a few QML fixes, on a git branch `ubuntu` of the checkout: an Omarchy update
  is a merge of the new tag (see "Updating").
- Hyprland 0.57 and the whole hypr ecosystem come from the `cppiber/hyprland` PPA, which publishes
  for 26.04. Its Quickshell 0.3.1 is sufficient, without the patches Omarchy's own package carries.
- Omarchy's own apps (omacalc, omacut, omawrite, Files, Omaview, Plain, the screensaver, tensaku, herdr,
  cliamp, aether…) are installed from their official binaries or built from source, under `~/.local`
  wherever Omarchy does not hardcode a system path.
- Your current Hyprland config is backed up into `backups/`; `90-rollback.sh` restores it.

## Requirements

Ubuntu **26.04 LTS or later**, on amd64. The floor is not arbitrary: Hyprland 0.56 requires Lua 5.5 and
the Omarchy shell a recent Qt 6, and 24.04 LTS has neither (no `lua5.5`, Qt 6.4.2). The scripts check the
release and stop early on anything older. Nothing else is assumed: the keyboard layout, the OCR language
and the monitors all follow the system.

## One-shot install (fresh Ubuntu 26.04 LTS or later)

```
git clone <this kit> ~/omarchy-ubuntu && cd ~/omarchy-ubuntu
./install.sh                      # asks for sudo once; ~1 h 30 including builds
./install.sh --with-voxtype --with-pinta --ufw   # optional extras (--no-zsh to keep your own zsh config)
```

It asks five questions on the way, each with a sensible default, and remembers the answers in
`logs/answers.env` so a resumed run does not ask again:

| Question | Default | Step |
| --- | --- | --- |
| Install a browser for the web apps and hotkeys? | Google Chrome | 15 |
| Natural (inverted) touchpad scrolling? | no, as on Omarchy | 40 |
| Default terminal | foot, as on Omarchy | 40 |
| Save the monitors connected right now as a machine profile? | no | 40 |
| Which theme? | Tokyo Night, as on Omarchy | 50 |

`--defaults` answers all of them without asking, which is also what happens without a terminal, as in a
container or a CI job. `--reset` clears both the completed steps and the remembered answers.

`install.sh` runs the steps below in order, logs to `logs/install-<timestamp>.log`, and remembers completed
steps in `logs/done/`: re-run it after fixing a failure and it resumes. `--from=30`, `--only=21` and
`--reset` are available. Step 21 (builds) fails when any build fails; retry just those with
`ONLY="ttfx tzupdate" ./install.sh --only=21`. Then log out and pick the "Omarchy (Hyprland uwsm)" session.

The installer is tested in a clean container with `test/docker-test.sh` (see "Testing").

## Updating an installed system

```
cd ~/omarchy-ubuntu && git pull
./update.sh                      # asks for sudo; ~45 min including builds
./update.sh --from=merge         # resume at a step after fixing a failure (--only=43 for a single one)
```

`update.sh` brings the system to the release the kit targets (`OMARCHY_TAG` in `scripts/lib.sh`). It installs
the apt packages (11) and builds the apps (21 without Neovim, whose config stays yours, and 22) first, while
the installed release still runs, then merges the release into the checkout's
`ubuntu` branch with the kit's overrides (steps 30 and 31), runs the root side (42), updates hyprmoncfg
where it is in use (55), restarts the shell on the new release and runs the migrations that suit Ubuntu
(43). Log out and back in afterwards.

`omarchy update` on its own merges the latest upstream release and runs `apt upgrade`. That is enough for a
patch release; a release that adds apps or migrations needs the kit updated for it, then `update.sh`.

## Execution order (step by step)

| Step | Script | sudo | Time | Purpose |
| --- | --- | --- | --- | --- |
| 0 | `scripts/00-preflight.sh` | no | 10 s | Machine state, nothing is changed |
| 1 | `scripts/10-ppa-hyprland.sh` | yes | 3 min | PPAs (cppiber/hyprland, avengemedia/danklinux) + Hyprland 0.57, hyprsunset, portal, uwsm, Quickshell |
| 2 | `scripts/11-apt.sh` | yes | 10 min | ~145 apt packages (tools, GUI, build dependencies) |
| 2b | `scripts/15-chrome.sh` | yes | 1 min | Google Chrome (skipped when present; `--skip` to opt out) |
| — | log out / log in (optional) | | | validates Hyprland 0.57 with your current config |
| 3 | `scripts/20-prebuilt.sh` | yes (deb) | 5 min | aether, localsend, obsidian, tensaku, herdr, cliamp, try, mise, fonts |
| 4 | `scripts/21-build.sh` | no | 20-40 min | omacalc/omacut/omawrite, ttfx, tzupdate, share picker, gpu-screen-recorder, Neovim LazyVim |
| 4b | `scripts/22-omarchy-apps.sh` | yes | 25 min | Omarchy 4.5 and 4.6 apps from source: hype, monologue (static libjpeg-turbo 3), signed, gliff, disktree, Plain, Omaview, Files (folio), Fantasi, Flowtunes, omarchy-local-ai in `~/.local`; titlebars Hyprland plugin, OWE wallpaper engine, the screensaver and the qtengine Qt theme in `/usr` |
| 5 | `scripts/30-checkout.sh` | yes | 2 min | clone v4.6.3, theme backgrounds/intros/loops, `/usr/share/omarchy`, `/etc/omarchy.conf`, command links |
| 6 | `scripts/31-overrides.sh` | yes | 10 s | Ubuntu overrides + QML fix, committed on the `ubuntu` branch |
| 7 | `scripts/41-system.sh` | yes | 30 s | GDM session, uwsm, fonts, fcitx, systemd drop-ins, sudoers, lock-screen PAM |
| 7b | `scripts/42-omarchy-system.sh` | yes | 8 min | Root side of what releases since 4.5 added: BBR, ARP, fingerprint resume hook, system mise declarations, root-owned helpers; build deps; titlebars, OWE, screensaver, qtengine |
| — | `scripts/43-migrations.sh` (`update.sh` only) | apt | 1 min | Omarchy's migrations that suit Ubuntu, for a system updated from an earlier release |
| 8 | `scripts/40-user-configs.sh` | no | 30 s | Omarchy `~/.config`, input/monitor overrides, foot template, user services |
| 9 | `scripts/50-theme.sh` | no | 10 s | Tokyo Night theme and themed files |
| 9a | `scripts/55-hyprmoncfg.sh` | no | 2 min | hyprmoncfg multi-monitor manager: source build (`hyprmoncfg`, `hyprmoncfgd` daemon) and the Omarchy bar plugin `crmne.hyprmoncfg` (`--no-hyprmoncfg` to skip) |
| 9b | `scripts/25-voxtype.sh` (optional) | yes | 5 min | Voxtype AI dictation: official .deb, model by locale, CPU/GPU choice (or `--gpu`/`--cpu`), service |
| 9c | `scripts/26-superwhisper.sh` (optional, `--with-superwhisper`) | yes | 3 min | Superwhisper dictation instead of Voxtype: signed vendor bundle in `/opt/superwhisper`, Omarchy's installer makes it the default backend |
| 10 | `scripts/60-zsh.sh` (automatic for zsh users) | no | 30 s | Omarchy aliases and functions for zsh (`ls` with eza icons, `lt`, `n`, `tdl`…), Starship prompt |
| — | log out → session "Omarchy (Hyprland uwsm)" | | | |

Options: `41-system.sh --ufw --docker` (Omarchy-style firewall and Docker), `20-prebuilt.sh --with-pinta`.
`install.sh --with-cjk` adds the Chinese, Japanese and Korean input engines (fcitx5); `install.sh --with-superwhisper` runs step 26.
When a script needs sudo and you drive it from Claude Code, run it with the `!` prefix.

## Testing

```
test/docker-test.sh            # fresh ubuntu:26.04 container, unprivileged sudo user, full ./install.sh
test/docker-test.sh --resume   # re-run in the same container (completed steps skipped)
test/docker-test.sh --shell    # inspect
test/docker-test.sh --rm       # clean up
test/health.sh                 # inside the Omarchy session: login-path health check (no sudo, no changes)
```

Inside a container the scripts detect the missing session and skip what needs one (systemd user units are
enabled through `wants/` symlinks instead, no `hyprctl reload`, no `gsettings`). Everything else, from the
PPAs to the theme rendering, runs for real.

## After the installation

### Machine-specific settings

The kit ships generic defaults: every monitor uses its preferred mode, the keyboard layout comes from
`/etc/default/keyboard`, and Omarchy moves the keys an AZERTY layout cannot type to their keycodes itself.

Fixed monitor layouts live in `hypr/machines/<machine>/`, applied by step 40 only when the DMI identity
matches the patterns in that directory's `match` file. With a Hyprland session running and nothing on
file for your hardware, step 40 offers to write one from the monitors as they are currently wired. By
hand it is two files:

```
mkdir -p hypr/machines/my-laptop
echo "XPS 13 9350" > hypr/machines/my-laptop/match      # matched against product_name / product_family
$EDITOR hypr/machines/my-laptop/monitors.lua            # hl.monitor / hl.workspace_rule rules
```

Profiles are not tracked by git, since they describe one person's desk. See `hypr/machines/README.md`.

For layouts that should follow whatever you plug in, use hyprmoncfg (step 55) instead: it stores a
profile per setup and applies it on hotplug, lid and resume.

- `SUPER + Space` opens the Omarchy menu, `SUPER + K` lists the keybindings.
- `omarchy` in a terminal gives the full CLI; `omarchy update` merges the next release and runs
  `apt upgrade` (see "Updating an installed system").
- Your files: `~/.config/hypr/{monitors,input,bindings,looknfeel,autostart}.lua`,
  `~/.config/omarchy/shell.json`. The defaults live in `/usr/share/omarchy/default`, do not edit them.
- Rollback: `scripts/90-rollback.sh` (add `--purge-ppa` to go back to Hyprland 0.53.3).

## Lessons learned while installing (already handled by the scripts)

- PPA packages `libhyprcursor1` and `libudis86.1` clash with Ubuntu's `libhyprcursor0` / `libudis86-0`
  (same files, no `Replaces`): script 10 force-overwrites those two.
- Ubuntu's sudo has no regex rules: the timezone sudoers uses a wildcard.
- Ubuntu's Docker packages conflict with docker-ce plugins: script 11 skips them when docker exists.
- Qt 6.10's QML parser reserves `transient`: the notifications service is patched by script 31.
- `qt6-svg-plugins` is required for the panel icons.
- foot 1.25 lacks `[colors-dark]`: script 31 patches the screensaver config and the theme template, plus a user template in `themed/`.
- Only `flags.lua` may be seeded in `~/.local/state/omarchy/toggles/hypr/`, otherwise gaps and borders vanish.
- Ubuntu's `rustup` package ships no toolchain: the scripts run `rustup default stable` when `cargo` is unusable.
- The PPA Quickshell embeds its QML modules in the binary; the preflight checks the binary, not the filesystem.
- The hyprmoncfg plugin installs its backend from the AUR; on Ubuntu the kit builds it from source, and its "Install hyprmoncfg" button is routed to that build through the `omarchy-pkg-aur-add` override.
- The shell's lock IPC can get stuck reporting the session as locked after an unlock, which silently disables locking; step 31 patches the lock service and `omarchy-system-lock` verifies the session really secured.
- Omarchy's shell aliases live in bash by default; zsh users need `60-zsh.sh` (now automatic) or `ls` shows no icons.
- `hyprpolkitagent.service` must be masked, per user and globally (the PPA enables it for every user, GDM's greeter included), or the Omarchy shell's own polkit agent cannot register and the greeter crashes it at every start.
- Leftover packaged units of a previous desktop (swaync, waybar, hyprpaper…) are masked, not just disabled, and a user D-Bus service file blocks the activation of other notification daemons; otherwise swaync takes the notification name whenever the shell restarts. Fcitx's "Wayland diagnose" notice is hidden.
- Google Chrome ≥ 154 writes fontconfig caches that Ubuntu's fontconfig misreads, and Qt 6.10 then crashes on the first fallback glyph (Quickshell six times at login, no bar): step 41 installs a fontconfig rule rejecting WOFF/WOFF2 web-font containers.
- Omarchy's first-run must be able to enable every unit it lists, and each of its steps must succeed, or it retries at every login and re-provisions the user (blank `~/.XCompose`): step 40 installs the unit list from the checkout, does the Ubuntu-safe parts of `omarchy finalize user` itself and marks it done; step 41 installs the speaker-tuning limiter where a tuning applies.
- In Omarchy, uwsm starts every XDG autostart entry: blueman, nm-tray and update-notifier (apport dialogs) are masked there; GNOME still launches them.
- Omarchy's passwordless default keyring (made for SDDM autologin) is not created: GDM unlocks Ubuntu's encrypted `login` keyring, and a passwordless default would store new secrets unencrypted, in GNOME too. One created by an earlier kit is left in place (Chrome's key lives there): give it a password in Passwords and Keys (seahorse).
- Ubuntu's uwsm reads `uwsm/env`, not `env.d/`: script 41 installs `/etc/xdg/uwsm/env` (Omarchy env + `~/.local/bin` in PATH).
- Qt 6.10's QML parser also reserves `native`, `long` and `short` (Qt 6.11 dropped that): script 31 renames the
  shell's locals, script 22 those of Fantasi and Flowtunes, which otherwise start with an empty window.
- The omacom apps' `bin/build` also builds their test suites, written against Arch's newer Qt: the kit builds
  the app's own target only.
- Upstream cuts some releases from a branch of their own (v4.5.0 is no ancestor of v4.6.x), so a textual merge
  of the next tag conflicts in hundreds of files: `omarchy-ubuntu-merge-release` then takes the release's tree
  as it is and applies step 31 again.
- Since 4.6 the themes' backgrounds, intros and loops are Arch packages, no longer files of the repository:
  step 30 downloads them into the checkout, under a local git exclude.
- 4.6 installs the coding agents and CLI tools (claude, codex, gh…) as Arch packages instead of lazy mise
  shims: the kit keeps 4.5's mise declarations (`overrides/mise`), installed by script 42.
- Omarchy's migrations assume pacman and files of the `omarchy-settings` package: script 43 runs a reviewed
  list of them, keeps the Ubuntu apps Omarchy replaces (Nautilus, Evince, imv, mpv) installed, and leaves the
  rest alone.
- Files refuses plugins that other users may change, and Ubuntu's umask leaves them group-writable: script 22
  tightens `~/.local/share/folio`.
- The hyprmoncfg plugin follows the shell's API: the 4.6 shell needs plugin 2.18 and backend 1.24 or later,
  which step 55 brings.

## Contents

```
README.md            this file
REPORT.md            full feasibility analysis
MATRIX.md            the 150 Omarchy packages and their Ubuntu equivalent
install.sh           one-shot, resumable installer
update.sh            brings an installed system to the release the kit targets
scripts/             steps 00 → 90 (+ shared lib.sh)
test/docker-test.sh  clean-container test of install.sh
test/health.sh       login-path health check, run in the Omarchy session
overrides/bin/       29 omarchy-* scripts rewritten for apt / no-op, plus the Ubuntu lock-screen PAM
overrides/pkgmap.txt Arch → apt package name map
overrides/mise/      system mise declarations of the coding agents and CLI tools (Arch packages upstream)
overrides/fontconfig/ web-font reject rule (Chrome cache-12 vs Qt 6.10 crash)
hypr/                generic monitors, input, bindings, looknfeel, autostart
hypr/machines/       fixed layouts applied when the DMI identity matches (not tracked; see its README)
themed/              theme templates adapted to Ubuntu (foot 1.25)
dl/ build/ logs/     downloads, builds, logs (created on use)
backups/             your replaced configs, timestamped
```
