#!/usr/bin/env bash
# install-system.sh: stage 1 of setup. Run once with sudo on a fresh Ubuntu machine.
#   sudo ./install-system.sh
# Safe to run again: it skips or overwrites anything already done.

set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

if [ "$(id -u)" -ne 0 ]; then
  echo "Error: run this with sudo: sudo ./install-system.sh"
  exit 1
fi

load_conf

echo "==> Installing packages"
apt-get update
apt-get install -y mpv openssh-server

echo "==> Signage user"
if id "$SIGNAGE_USER" >/dev/null 2>&1; then
  echo "User $SIGNAGE_USER already exists"
else
  echo "Creating $SIGNAGE_USER. Choose a password when asked."
  adduser --gecos "" "$SIGNAGE_USER"
fi
SIGNAGE_HOME="$(getent passwd "$SIGNAGE_USER" | cut -d: -f6)"

echo "==> Auto-login"
GDM_CONF=/etc/gdm3/custom.conf

set_gdm_key() {
  local key="$1" value="$2"
  if grep -qE "^[#[:space:]]*${key}[[:space:]]*=" "$GDM_CONF"; then
    sed -i -E "s|^[#[:space:]]*${key}[[:space:]]*=.*|${key}=${value}|" "$GDM_CONF"
  else
    sed -i "/^\[daemon\]/a ${key}=${value}" "$GDM_CONF"
  fi
}

if [ -f "$GDM_CONF" ]; then
  grep -q '^\[daemon\]' "$GDM_CONF" || printf '\n[daemon]\n' >> "$GDM_CONF"
  set_gdm_key AutomaticLoginEnable true
  set_gdm_key AutomaticLogin "$SIGNAGE_USER"
  echo "Auto-login set for $SIGNAGE_USER"
else
  echo "Warning: $GDM_CONF not found. Turn on auto-login in Settings > Users instead."
fi

echo "==> Video folder"
mkdir -p "$VIDEO_DIR"
chown -R "$SIGNAGE_USER:$SIGNAGE_USER" "$VIDEO_DIR"
echo "$VIDEO_DIR is ready"

echo "==> Copying scripts to $SIGNAGE_HOME/signage"
TARGET="$SIGNAGE_HOME/signage"
if [ "$REPO_DIR" != "$TARGET" ]; then
  mkdir -p "$TARGET"
  cp -a "$REPO_DIR/." "$TARGET/"
fi
chown -R "$SIGNAGE_USER:$SIGNAGE_USER" "$TARGET"
chmod +x "$TARGET"/*.sh

echo "==> Turning off release-upgrade prompts"
if [ -f /etc/update-manager/release-upgrades ]; then
  sed -i -E 's/^Prompt=.*/Prompt=never/' /etc/update-manager/release-upgrades
fi

cat <<EOF

Stage 1 done. Next:
  1. Set BIOS AC Recovery to Power On (in the BIOS setup, usually F2 or Del at boot), if not done already.
  2. Reboot:  sudo reboot
  3. After $SIGNAGE_USER auto-logs in, run stage 2:
       sudo -iu $SIGNAGE_USER $TARGET/install-user.sh
EOF
