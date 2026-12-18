#!/usr/bin/env bash
# install-user.sh: stage 2 of setup. Run as the signage user after install-system.sh
# and a reboot, once signage has auto-logged in.
#   From an admin account:  sudo -iu signage ~/signage/install-user.sh
#   As signage:             ~/signage/install-user.sh
# Safe to run again.

set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

require_not_root
load_conf

if [ "$(id -un)" != "$SIGNAGE_USER" ]; then
  echo "Error: run this as $SIGNAGE_USER, not $(id -un)."
  echo "Try: sudo -iu $SIGNAGE_USER $REPO_DIR/install-user.sh"
  exit 1
fi

use_user_session

echo "==> Desktop settings"
"$REPO_DIR/screensettings.sh"

echo "==> Display watcher"
chmod +x "$REPO_DIR/displaywatch.sh"
mkdir -p "$SERVICE_DIR"
sed "s|@REPO_DIR@|$REPO_DIR|g" "$REPO_DIR/systemd/displaywatch.service" \
  > "$SERVICE_DIR/displaywatch.service"
systemctl --user daemon-reload
systemctl --user enable displaywatch.service
systemctl --user restart displaywatch.service

cat <<EOF

Stage 2 done. Next:
  1. Copy the ads into $VIDEO_DIR
  2. Point each screen at its video. This creates and starts that screen's service:
       $REPO_DIR/setscreen.sh 1 $VIDEO_DIR/<ad>.mp4
       ...one line per screen, up to $SCREEN_COUNT
  3. Run the reboot, display and power-cut tests in README.md
EOF
