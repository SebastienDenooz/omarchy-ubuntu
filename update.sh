#!/bin/bash
# Omarchy on Ubuntu — brings an installed system to the release this kit targets (OMARCHY_TAG in scripts/lib.sh).
#
#   ./update.sh                  full update (asks for sudo; ~45 min including builds)
#   ./update.sh --from=merge     resume at a step: 11-apt 21-build 22-omarchy-apps merge 30-checkout 31-overrides
#                                42-omarchy-system 55-hyprmoncfg restart 43-migrations
#   ./update.sh --only=43        run a single step
#
# The packages a release newly needs and the apps come first, while the installed release still runs: a failed
# build stops the update before anything changed. Then the release is merged into the checkout's ubuntu branch
# with the kit's overrides, the root side follows, the shell restarts on the new release (the migrations talk
# to it) and the migrations run. Logs go to logs/update-<timestamp>.log.
set -euo pipefail
KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$KIT_DIR"
. scripts/lib.sh
mkdir -p logs
LOG="logs/update-$(date +%Y%m%d-%H%M%S).log"

STEPS=(11-apt 21-build 22-omarchy-apps merge 30-checkout 31-overrides 42-omarchy-system 55-hyprmoncfg restart 43-migrations restart)
from=""; only=""
for a in "$@"; do
  case $a in
    --from=*) from=${a#*=} ;;
    --only=*) only=${a#*=} ;;
    -h|--help) sed -n '2,12p' "$0"; exit 0 ;;
    *) echo "unknown option: $a" >&2; exit 2 ;;
  esac
done

run_step() {
  case $1 in
    21-build) ONLY=update bash scripts/21-build.sh ;;               # not nvim: its step replaces your Neovim config
    22-omarchy-apps) ONLY=user bash scripts/22-omarchy-apps.sh ;;   # step 42 builds the system ones
    merge)
      if [[ $(git -C "$OMARCHY_CHECKOUT" describe --tags --abbrev=0) == "$OMARCHY_TAG" ]]; then
        echo "    the checkout is already on $OMARCHY_TAG"
      else
        git -C "$OMARCHY_CHECKOUT" fetch --force --tags origin
        OMARCHY_PATH="$OMARCHY_CHECKOUT" OMARCHY_UBUNTU_KIT="$KIT_DIR" bash overrides/bin/omarchy-ubuntu-merge-release "$OMARCHY_TAG"
      fi ;;
    55-hyprmoncfg)   # only where the multi-monitor manager is in use
      if [[ -d $HOME/.config/omarchy/plugins/crmne.hyprmoncfg ]]; then bash scripts/55-hyprmoncfg.sh
      else echo "    hyprmoncfg is not installed (install.sh --no-hyprmoncfg): nothing to update"; fi ;;
    restart)
      if has_hyprland; then "$OMARCHY_SYS/bin/omarchy-restart-shell" || true; else echo "    no Hyprland session: nothing to restart"; fi ;;
    *) bash "scripts/$1.sh" ;;
  esac
}

echo "Omarchy on Ubuntu — update to $OMARCHY_TAG · log: $LOG"
[[ $EUID -eq 0 ]] && { echo "Run as your normal user (sudo is requested when needed)." >&2; exit 1; }
[[ -d $OMARCHY_CHECKOUT/.git ]] || { echo "No Omarchy checkout in $OMARCHY_CHECKOUT: this is a fresh system, run ./install.sh." >&2; exit 1; }
sudo -v 2>/dev/null || true   # ask for the password once, up front
[[ -t 0 && -t 1 ]] && export KIT_INTERACTIVE=1

started=0
for s in "${STEPS[@]}"; do
  n=${s%%-*}
  if [[ -n $only ]]; then [[ $n == "$only" || $s == "$only" ]] || continue; fi
  if [[ -n $from && $started -eq 0 ]]; then [[ $n == "$from" || $s == "$from" ]] && started=1 || continue; fi
  printf '\n\033[1;36m######## %s ########\033[0m\n' "$s" | tee -a "$LOG"
  if ! run_step "$s" 2>&1 | tee -a "$LOG"; then
    printf '\n\033[1;31mStep %s failed. Fix the cause, then resume with ./update.sh --from=%s\033[0m\n' "$s" "$n"
    exit 1
  fi
done
printf '\n\033[1;32mOmarchy is on %s.\033[0m Log out and back in for the session to start from the new release.\n' "$("$OMARCHY_SYS/bin/omarchy-version" 2>/dev/null || echo "$OMARCHY_TAG")"
