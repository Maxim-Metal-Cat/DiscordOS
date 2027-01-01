# Start the DiscordOS kiosk session on the first virtual console.
# Debian live-config autologins the live user on tty1, and on an installed
# system the user logs in there after boot, so this login shell brings up X.
if [ -z "$DISPLAY" ] && [ -z "$DISCORDOS_KIOSK" ] && [ "$(tty 2>/dev/null)" = "/dev/tty1" ]; then
  export DISCORDOS_KIOSK=1
  # Installed system with the optional real Discord package: let the user pick.
  if [ -x /usr/bin/discord ] && [ -t 0 ]; then
    printf '\nDiscordOS: 1 - рабочий стол DiscordOS, 2 - настоящий Discord [1]: '
    read -r discordos_choice
    if [ "$discordos_choice" = "2" ]; then
      startx /usr/local/bin/discordos-discord -- :0 -nolisten tcp vt1
      return 0 2>/dev/null || exit 0
    fi
  fi
  while true; do
    startx /usr/local/bin/discordos-kiosk -- :0 -nolisten tcp vt1
    sleep 2
  done
fi
