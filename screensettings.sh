#!/usr/bin/env bash
# screensettings.sh: stop GNOME blanking, locking, sleeping or showing notifications.
# Run as the signage user. install-user.sh runs it for you.

set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

require_not_root
use_user_session

gsettings set org.gnome.desktop.session idle-delay 0
gsettings set org.gnome.desktop.screensaver lock-enabled false
gsettings set org.gnome.desktop.notifications show-banners false
gsettings set org.gnome.settings-daemon.plugins.power sleep-inactive-ac-type 'nothing'

echo "Screen blanking, locking, sleep and notifications are off for $(id -un)"
