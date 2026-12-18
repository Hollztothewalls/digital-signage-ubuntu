# lib.sh: shared settings and helpers for the signage scripts.
# The other scripts source this file. Don't run it directly.

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONF="$REPO_DIR/signage.conf"
SERVICE_DIR="$HOME/.config/systemd/user"

# Load signage.conf and check its values.
load_conf() {
  if [ ! -f "$CONF" ]; then
    echo "Error: $CONF not found."
    echo "Create it with: cp $REPO_DIR/signage.conf.example $CONF"
    exit 1
  fi
  # shellcheck source=/dev/null
  source "$CONF"

  : "${SIGNAGE_USER:?SIGNAGE_USER is not set in signage.conf}"
  : "${SCREEN_COUNT:?SCREEN_COUNT is not set in signage.conf}"
  : "${VIDEO_DIR:?VIDEO_DIR is not set in signage.conf}"
  : "${DISPLAY_NUM:?DISPLAY_NUM is not set in signage.conf}"

  if ! [[ "$SCREEN_COUNT" =~ ^[1-9][0-9]*$ ]]; then
    echo "Error: SCREEN_COUNT in signage.conf must be a whole number greater than 0."
    exit 1
  fi
}

# Stop if the script was run as root or with sudo.
require_not_root() {
  if [ "$(id -u)" -eq 0 ]; then
    echo "Error: run this as the signage user, not as root or with sudo."
    exit 1
  fi
}

# Connect to the logged-in desktop session, so systemctl --user and
# gsettings work over SSH or from sudo -iu signage.
use_user_session() {
  export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
  export DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-unix:path=$XDG_RUNTIME_DIR/bus}"
  if [ ! -S "$XDG_RUNTIME_DIR/bus" ]; then
    echo "Error: $(id -un) isn't logged in to the desktop yet."
    echo "Wait for auto-login to finish, then run this again."
    exit 1
  fi
}

# Write screenN.service.
# Usage: write_screen_service <screen number> <video path>
write_screen_service() {
  local num="$1"
  local video="$2"
  local index=$((num - 1))   # mpv counts monitors from 0

  mkdir -p "$SERVICE_DIR"
  cat > "$SERVICE_DIR/screen$num.service" <<EOF
[Unit]
Description=Signage screen $num
After=graphical-session.target

[Service]
Environment=DISPLAY=$DISPLAY_NUM
ExecStart=/usr/bin/mpv --no-config --load-scripts=no --fs --screen=$index --fs-screen=$index --loop-file=inf --no-audio --no-osc --osd-level=0 --cursor-autohide=always --hwdec=auto --gpu-context=x11egl "$video"
Restart=always
RestartSec=5

[Install]
WantedBy=graphical-session.target
EOF
}
