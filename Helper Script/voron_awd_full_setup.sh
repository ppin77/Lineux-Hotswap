#!/bin/bash
# =====================================================================
# Full installer for the Voron AWD setup of this branch
# (Voron 2.4 AWD, fixed dock, BTC, Cartographer, Mata v1.5 - no AFC)
#
# Run it ON THE PRINTER from a clone of this repository:
#   git clone -b voron-cnc-carriage-v2 https://github.com/ppin77/Lineux-Hotswap.git
#   bash "Lineux-Hotswap/Helper Script/voron_awd_full_setup.sh" --dry-run
#   bash "Lineux-Hotswap/Helper Script/voron_awd_full_setup.sh"
#
# Installs:
#   - klipper_auto_speed (pinned version + auto_speed_awd.patch)
#   - motors-sync (pinned version)
#   - dock_locate_calibrate.py
#   - Mata v1.5 modules (calls mata_printer_setup.sh)
# Checks only: Cartographer plugin, fluidd.cfg
#
# Options:
#   --with-config   also copy the sample config to ~/printer_data/config.
#                   Existing files are backed up first, then REPLACED.
#   --no-restart    do not restart Klipper / Moonraker
#   --dry-run       only show what would be done
# =====================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
SAMPLE="$REPO_DIR/Klipper/Sample Config Fixed Dock"
PATCH="$SCRIPT_DIR/auto_speed_awd.patch"
EXTRAS="$HOME/klipper/klippy/extras"
CONFIG="$HOME/printer_data/config"
PYENV="$HOME/klippy-env/bin/python"
STAMP="$(date +%Y%m%d-%H%M%S)"

AS_DIR="$HOME/klipper_auto_speed"
AS_URL="https://github.com/Anonoei/klipper_auto_speed.git"
AS_REF="6331531"
MS_DIR="$HOME/motors-sync"
MS_URL="https://github.com/MRX8024/motors-sync.git"
MS_REF="efa045c"

WITH_CONFIG=0
DO_RESTART=1
DRY=0

while [ $# -gt 0 ]; do
  case "$1" in
    --with-config) WITH_CONFIG=1 ;;
    --no-restart)  DO_RESTART=0 ;;
    --dry-run)     DRY=1 ;;
    -h|--help)     sed -n '2,26p' "$0"; exit 0 ;;
    *) echo "Unknown option: $1 (see --help)"; exit 1 ;;
  esac
  shift
done

info() { echo "  $*"; }
step() { echo; echo "== $*"; }
warn() { echo "  WARNING: $*"; }
die()  { echo; echo "ERROR: $*"; exit 1; }
run()  { if [ "$DRY" = 1 ]; then echo "  [dry-run] $*"; else "$@"; fi; }

# keep "git status" of Klipper clean (moonraker update manager)
exclude() {
  local excl="$HOME/klipper/.git/info/exclude"
  [ -f "$excl" ] || return 0
  grep -qxF "$1" "$excl" || run sh -c "echo '$1' >> '$excl'"
}

# clone a module at a tested version; an existing checkout is left as it is
clone_pinned() {  # dir url ref
  if [ -d "$1/.git" ]; then
    info "$1 exists - version is not changed"
  else
    run git clone -q "$2" "$1"
    run git -C "$1" reset -q --hard "$3"
    info "cloned $2 at $3"
  fi
}

[ "$DRY" = 1 ] && echo "*** DRY RUN - nothing is changed ***"

# ---------------------------------------------------------------------
step "Checks"
[ "$(id -u)" -ne 0 ] || die "Do not run this script as root."
[ -d "$SAMPLE" ] || die "Repository files not found. Run the script from a clone of the repository."
[ -f "$PATCH" ]  || die "$PATCH not found"
[ -d "$EXTRAS" ] || die "Klipper not found ($EXTRAS)"
[ -d "$CONFIG" ] || die "Config folder not found ($CONFIG)"
state=$(curl -s -m 3 "http://localhost:7125/printer/objects/query?print_stats=state" 2>/dev/null | grep -o '"state": *"[a-z]*"' | grep -o '[a-z]*"$' | tr -d '"' || true)
if [ "$state" = "printing" ] || [ "$state" = "paused" ]; then
  die "The printer is $state - run the script when it is idle."
fi
info "ok"

# ---------------------------------------------------------------------
step "klipper_auto_speed (AWD changes)"
clone_pinned "$AS_DIR" "$AS_URL" "$AS_REF"
if [ -d "$AS_DIR/.git" ]; then
  if git -C "$AS_DIR" apply --reverse --check "$PATCH" 2>/dev/null; then
    info "patch already applied"
  elif git -C "$AS_DIR" apply --check "$PATCH" 2>/dev/null; then
    run git -C "$AS_DIR" apply "$PATCH"
    info "applied $(basename "$PATCH")"
  else
    warn "patch does not fit $AS_DIR (other version or local changes) - not applied"
  fi
else
  info "[dry-run] would apply $(basename "$PATCH")"
fi
warn "the patch disables the 'Printer must be homed first' check: always G28 before AUTO_SPEED"
run mkdir -p "$EXTRAS/autospeed"
run ln -sfn "$AS_DIR/auto_speed.py" "$EXTRAS/auto_speed.py"
for f in __init__ funcs main move wrappers; do
  run ln -sfn "$AS_DIR/autospeed/$f.py" "$EXTRAS/autospeed/$f.py"
done
exclude klippy/extras/auto_speed.py
exclude klippy/extras/autospeed/
if [ -x "$PYENV" ]; then
  "$PYENV" -c "import matplotlib" 2>/dev/null || run "$PYENV" -m pip install matplotlib
else
  warn "$PYENV not found - install matplotlib by hand"
fi

# ---------------------------------------------------------------------
step "motors-sync"
if [ -e "$EXTRAS/motors_sync.py" ]; then
  info "already installed"
else
  clone_pinned "$MS_DIR" "$MS_URL" "$MS_REF"
  info "running the motors-sync installer (may ask for your password)"
  run bash "$MS_DIR/install.sh"
fi

# ---------------------------------------------------------------------
step "dock_locate_calibrate.py"
src="$SAMPLE/Helper Script/dock_locate_calibrate.py"
if [ -f "$EXTRAS/dock_locate_calibrate.py" ] && cmp -s "$src" "$EXTRAS/dock_locate_calibrate.py"; then
  info "already up to date"
else
  run cp "$src" "$EXTRAS/dock_locate_calibrate.py"
  info "copied to $EXTRAS"
fi
exclude klippy/extras/dock_locate_calibrate.py

# ---------------------------------------------------------------------
step "Sample config"
if [ "$WITH_CONFIG" = 0 ]; then
  info "skipped - add --with-config to copy it (replaces existing files, with backup)"
else
  while IFS= read -r rel; do
    src="$SAMPLE/$rel"
    dst="$CONFIG/$rel"
    # saved offsets belong to one machine: create empty, never overwrite
    if [ "$(basename "$rel")" = "tool_offsets_saved.cfg" ]; then
      [ -f "$dst" ] || { run mkdir -p "$(dirname "$dst")"; run touch "$dst"; info "created empty $rel"; }
      continue
    fi
    if [ -f "$dst" ] && cmp -s "$src" "$dst"; then continue; fi
    if [ -f "$dst" ]; then run cp -p "$dst" "$dst.bak-$STAMP"; info "backup: $rel.bak-$STAMP"; fi
    run mkdir -p "$(dirname "$dst")"
    run cp "$src" "$dst"
    info "installed $rel"
  done < <(cd "$SAMPLE" && find . -name '*.cfg' ! -path './Helper Script/*' | sed 's|^\./||' | sort)
fi
[ -e "$CONFIG/fluidd.cfg" ] || warn "fluidd.cfg is missing (printer.cfg includes it) - install Fluidd or its config"

# ---------------------------------------------------------------------
step "Mata v1.5"
if [ -n "$(find "$CONFIG" -maxdepth 3 -name btc_variables.cfg 2>/dev/null)" ]; then
  args=(--no-restart)
  [ "$DRY" = 1 ] && args+=(--dry-run)
  MATA_SRC_CFG="$SAMPLE/toolchanger" bash "$SCRIPT_DIR/mata_printer_setup.sh" "${args[@]}"
else
  warn "no btc_variables.cfg in $CONFIG - copy the config first (--with-config), then run again"
fi

# ---------------------------------------------------------------------
step "Cartographer"
if [ -x "$PYENV" ] && "$PYENV" -m pip show cartographer3d-plugin >/dev/null 2>&1; then
  info "plugin installed"
else
  warn "Cartographer plugin not found - install it: https://docs.cartographer3d.com"
fi

# ---------------------------------------------------------------------
step "Restart"
if [ "$DO_RESTART" = 0 ] || [ "$DRY" = 1 ] || [ "$WITH_CONFIG" = 1 ]; then
  info "not restarted."
  info "When the values are checked: sudo systemctl restart klipper moonraker"
else
  info "restarting Klipper and Moonraker (asks for your password)"
  sudo systemctl restart klipper moonraker
fi

if [ "$WITH_CONFIG" = 1 ]; then
cat <<'EOF'

IMPORTANT - the copied config contains the values of ANOTHER machine.
Change these before you home or print (see "Voron AWD Full Setup.txt"):
  MCU serials / CAN UUIDs, pins, motor currents, travel limits,
  dock positions, tool offsets, PID values and the SAVE_CONFIG block.
EOF
fi
echo
echo "Done."
