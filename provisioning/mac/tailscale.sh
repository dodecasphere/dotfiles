#!/usr/bin/env bash

#
# Tailscale via the open source CLI daemon, not the cask. The cask's system
# extension is refused by system policy on managed Macs
# (OSSystemExtensionErrorForbiddenBySystemPolicy). The brew formula runs
# `tailscaled` as a root LaunchDaemon on a plain utun interface instead.
#
# `sudo brew services start` writes /Library/LaunchDaemons/sh.brew.tailscale.plist
# (RunAtLoad + KeepAlive), so the daemon survives reboots and starts before
# login. Nothing else is needed to start it automatically.
#
# Replacing the old cask on an existing Mac is a one-off by hand:
#   brew uninstall --cask --zap tailscale-app
#

formula "tailscale"

doing "Tailscale daemon..."
if launchctl print system/sh.brew.tailscale &>/dev/null; then
  echo "tailscaled already running as a LaunchDaemon, skipping"
else
  sudo brew services start tailscale
fi

# tailscaled needs a moment to open its socket after starting.
sleep 2
if tailscale ip -4 &>/dev/null; then
  echo "tailscale already logged in"
elif [ "yes" = "$(ask_yes_or_no "Log this Mac into your tailnet now (prints an auth URL)?")" ]; then
  tailscale up
else
  echo "Run \`tailscale up\` later to join the tailnet."
fi
