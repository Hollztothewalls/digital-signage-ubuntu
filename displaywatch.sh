#!/usr/bin/env bash
# displaywatch.sh: restart every signage screen after a display connects or disconnects.
# Runs as the displaywatch user service. It reads SCREEN_COUNT from signage.conf
# and restarts every screen that has a service, so it doesn't need editing when
# the number of screens changes.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

udevadm monitor --udev --subsystem-match=drm | while read -r line; do
  if [[ "$line" == *change* ]]; then
    sleep 10                                  # allows display to wake up fully
    while read -t 1 -r _; do :; done          # ignore obligatory display start malarky

    load_conf                                 # pick up any change to SCREEN_COUNT
    screens=()
    for ((i = 1; i <= SCREEN_COUNT; i++)); do
      # only screens that setscreen.sh has set up
      if [ -f "$SERVICE_DIR/screen$i.service" ]; then
        screens+=("screen$i.service")
      fi
    done
    if [ ${#screens[@]} -gt 0 ]; then
      systemctl --user restart "${screens[@]}"
    fi
  fi
done
