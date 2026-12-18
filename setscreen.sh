#!/usr/bin/env bash
# setscreen.sh: point one screen at a video and (re)start it. Works for any screen number.
# Usage:   ./setscreen.sh <screen number> <video file>
# Example: ./setscreen.sh 2 /path/to/media/menu.mp4
# Run as the signage user (not sudo). Only that screen restarts.

set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

require_not_root
load_conf

if [ $# -ne 2 ]; then
  echo "Usage: $0 <screen number> <video file>"
  exit 1
fi

SCREEN="$1"
if ! [[ "$SCREEN" =~ ^[1-9][0-9]*$ ]] || [ "$SCREEN" -gt "$SCREEN_COUNT" ]; then
  echo "Error: screen number must be between 1 and $SCREEN_COUNT."
  exit 1
fi

if [ ! -f "$2" ]; then
  echo "Error: file not found: $2"
  exit 1
fi
VIDEO="$(realpath "$2")"   # systemd needs a full path

use_user_session

write_screen_service "$SCREEN" "$VIDEO"
systemctl --user daemon-reload
systemctl --user enable "screen$SCREEN.service"
systemctl --user restart "screen$SCREEN.service"

echo "Screen $SCREEN is now playing: $VIDEO"
