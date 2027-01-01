# Start the DiscordOS kiosk session on the first virtual console.
# Debian live-config autologins the live user on tty1, so this login shell
# is the one that brings up X and Chromium.
if [ -z "$DISPLAY" ] && [ -z "$DISCORDOS_KIOSK" ] && [ "$(tty 2>/dev/null)" = "/dev/tty1" ]; then
  export DISCORDOS_KIOSK=1
  while true; do
    startx /usr/local/bin/discordos-kiosk -- :0 -nolisten tcp vt1
    sleep 2
  done
fi
