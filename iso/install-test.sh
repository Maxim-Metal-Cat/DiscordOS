#!/usr/bin/env bash
# Unattended end-to-end install test: boots the ISO in QEMU, starts the Debian
# installer with /cdrom/preseed.cfg (typed into the syslinux command line),
# lets it install DiscordOS (Debian 12 + Linux Mint Cinnamon desktop) and the
# optional Discord onto a
# blank 8 GiB disk, then mounts the disk on the host and checks the result.
#
# Usage: iso/install-test.sh <iso> <outdir>
# Env: INSTALL_TIMEOUT seconds (default 2100), SHOT_INTERVAL seconds (default 30).
# Needs: qemu-system-x86_64, imagemagick (convert), sfdisk, and sudo if not root.
set -euo pipefail

iso=$(readlink -f "$1")
out="$2"
timeout_s="${INSTALL_TIMEOUT:-2700}"
shot_every="${SHOT_INTERVAL:-30}"
# Appended to the "Start installer" kernel command line (3rd menu entry, so
# Down, Down, Tab). No console= here: with a serial console in the cmdline
# debian-installer moves its whole UI to it and the VGA screenshots go blank.
preseed_args="preseed/file=/cdrom/preseed.cfg auto=true priority=critical"

mkdir -p "$out"
out=$(cd "$out" && pwd)
mon="$out/monitor.sock"
disk="$out/disk.img"
rm -f "$mon" "$disk"
truncate -s 8G "$disk"

accel=(-accel tcg,thread=multi -cpu max)
if [ -w /dev/kvm ]; then
  accel=(-enable-kvm -cpu host)
  echo "install-test: using KVM"
else
  echo "install-test: /dev/kvm not writable, using TCG software emulation (slow)"
fi

qemu-system-x86_64 \
  -m 2048 -smp 2 "${accel[@]}" \
  -drive "file=$disk,format=raw,if=ide" \
  -cdrom "$iso" -boot "order=c,once=d" \
  -display none -vga std \
  -monitor "unix:$mon,server,nowait" \
  -serial "file:$out/serial.log" \
  -daemonize -pidfile "$out/qemu.pid"

# monitor <hmp command>...: each argument is one HMP command line.
monitor() {
  python3 - "$mon" "$@" <<'PY'
import os, socket, sys, time
delay = float(os.environ.get("MON_DELAY", "0.3"))
s = socket.socket(socket.AF_UNIX)
s.settimeout(5)
s.connect(sys.argv[1])
time.sleep(0.3)
def drain():
    try:
        s.recv(65536)
    except Exception:
        pass
drain()
for cmd in sys.argv[2:]:
    s.sendall((cmd + "\n").encode())
    time.sleep(delay)
    drain()
s.close()
PY
}

# type_text <text>: sends characters as QEMU sendkey names (a-z, A-Z, space, / . = ,).
type_text() {
  local text="$1" ch name arg i
  local -a args=()
  for ((i = 0; i < ${#text}; i++)); do
    ch="${text:i:1}"
    case "$ch" in
      ' ') name=spc ;;
      '/') name=slash ;;
      .) name=dot ;;
      =) name=equal ;;
      ,) name=comma ;;
      [A-Z]) name="shift-${ch,,}" ;;
      *) name="$ch" ;;
    esac
    args+=("sendkey $name")
  done
  MON_DELAY=0.08 monitor "${args[@]}"
}

shot() {
  monitor "screendump $out/$1.ppm"
  for _ in 1 2 3 4 5; do
    [ -s "$out/$1.ppm" ] && break
    sleep 1
  done
  if [ -s "$out/$1.ppm" ]; then
    convert "$out/$1.ppm" "$out/$1.png" 2>/dev/null || true
    rm -f "$out/$1.ppm"
  fi
}

# The syslinux menu is vesamenu (graphical): booting switches QEMU from the
# 720x400 text console to a larger framebuffer. Wait for that instead of
# guessing a delay, so the keystrokes land in the menu, not in the BIOS.
menu_ppm="$out/.menu.ppm"
menu_ready=0
prev=""
deadline=$((SECONDS + 90))
while [ $SECONDS -lt $deadline ]; do
  if [ -s "$out/serial.log" ]; then
    echo "install-test: kernel booted before the menu was reached"
    break
  fi
  monitor "screendump $menu_ppm" 2>/dev/null || true
  sleep 0.4
  cur=$(awk 'NR==2 {print $1 "x" $2}' "$menu_ppm" 2>/dev/null || true)
  if [ -n "$cur" ] && [ "$cur" != "720x400" ] && [ "$cur" = "$prev" ]; then
    menu_ready=1
    break
  fi
  prev="$cur"
done
rm -f "$menu_ppm"

if [ "$menu_ready" = 1 ]; then
  shot 00-boot-menu
  sleep 1
  monitor "sendkey down" "sendkey down" "sendkey tab"
  sleep 1
  type_text " $preseed_args"
  shot 01-installer-cmdline
  monitor "sendkey ret"
  echo "install-test: started installer with preseed args"
else
  shot 00-menu-not-found
  echo "install-test: boot menu not detected"
  monitor quit || true
  sleep 2
  kill "$(cat "$out/qemu.pid" 2>/dev/null)" 2>/dev/null || true
  exit 1
fi

# preseed.cfg's early_command writes this marker to the serial port; it only
# appears if the installer really fetched and parsed the preseed file via the
# kernel args we typed. Without it the install would wait at the first
# question for half an hour (until INSTALL_TIMEOUT), so stop early instead.
cmdline_ok=0
for _ in $(seq 1 240); do
  if LC_ALL=C grep -aq 'DISCORDOS_PRESEED_OK' "$out/serial.log" 2>/dev/null; then
    cmdline_ok=1
    break
  fi
  sleep 1
done
if [ "$cmdline_ok" != 1 ]; then
  shot 02-no-preseed-args
  echo "install-test: preseed file was not applied (no marker on the serial port)"
  monitor quit || true
  sleep 2
  kill "$(cat "$out/qemu.pid" 2>/dev/null)" 2>/dev/null || true
  exit 1
fi
echo "install-test: installer read the preseed file"

installed=0
t=0
shots=0
while [ "$t" -lt "$timeout_s" ]; do
  if [ "$t" -gt 0 ] && [ $((t % shot_every)) -eq 0 ]; then
    shots=$((shots + 1))
    shot "$(printf 'install-%02d' "$shots")"
    # The postinst writes /var/log/discordos-installer.log with this marker.
    if LC_ALL=C grep -a -q -m1 DISCORDOS_INSTALL_DONE "$disk"; then
      installed=1
      echo "install-test: install marker found on disk at ${t}s"
      break
    fi
  fi
  sleep 1
  t=$((t + 1))
done

if [ "$installed" = 1 ]; then
  # The postinst marker appears before finish-install, which still runs
  # update-initramfs and reboots into the installed system (GRUB, then the
  # lightdm login screen of the Cinnamon desktop). Give that time and photograph it.
  for i in 1 2 3 4 5 6 7 8 9 10; do
    sleep 60
    shot "9$((i % 10))-after-install-${i}min"
  done
  # ACPI power button: if the installed system is up, systemd shuts it down
  # cleanly, so the filesystem is consistent when we mount it below.
  monitor "system_powerdown" || true
  for _ in $(seq 1 60); do
    kill -0 "$(cat "$out/qemu.pid" 2>/dev/null)" 2>/dev/null || break
    sleep 2
  done
else
  shot 99-timeout
  echo "install-test: marker not found within ${timeout_s}s"
fi

monitor quit || true
sleep 2
kill "$(cat "$out/qemu.pid" 2>/dev/null)" 2>/dev/null || true
rm -f "$mon" "$out/qemu.pid"

# ---- inspect the installed system on the host ----
if [ "$(id -u)" = 0 ]; then sudo=(); else sudo=(sudo); fi
mnt="$out/mnt"
mkdir -p "$mnt"
off=$(sfdisk -J "$disk" | python3 -c '
import json, sys
p = json.load(sys.stdin)["partitiontable"]["partitions"][0]
print(int(p["start"]) * 512)')
# mount(8) does not take "offset=" as a separate option word; losetup is
# explicit and works on every util-linux version.
loopdev=$("${sudo[@]}" losetup --find --show --read-only --offset "$off" "$disk")
"${sudo[@]}" mount -o ro,noload "$loopdev" "$mnt" \
  || "${sudo[@]}" mount -o ro "$loopdev" "$mnt" \
  || { echo "FAIL: cannot mount the installed partition"; exit 1; }

fail=0
check() { # check <description> <command...>
  local desc="$1"; shift
  if "${sudo[@]}" "$@" >/dev/null 2>&1; then
    echo "PASS: $desc"
  else
    echo "FAIL: $desc"
    fail=1
  fi
}

echo "---- /var/log/discordos-installer.log ----"
"${sudo[@]}" cat "$mnt/var/log/discordos-installer.log" || true
echo "---- checks ----"
check "log says discordos-installer: ok" \
  grep -aq '^discordos-installer: ok$' "$mnt/var/log/discordos-installer.log"
check "dpkg: discord installed" \
  awk -v RS= '/^Package: discord$/ && /Status: install ok installed/' "$mnt/var/lib/dpkg/status"
check "discord.list is non-empty" \
  test -s "$mnt/var/lib/dpkg/info/discord.list"
check "/usr/bin/discord symlink exists" test -L "$mnt/usr/bin/discord"
check "/usr/share/discord/discord exists" test -f "$mnt/usr/share/discord/discord"
check "systemctl was restored (ELF, not the install stub)" \
  sh -c '! head -c 2 "$1" | grep -q "#!"' sh "$mnt/usr/bin/systemctl"
check "discord menu entry is installed" \
  test -s "$mnt/usr/share/applications/discord.desktop"
check "dpkg: lightdm installed" \
  awk -v RS= '/^Package: lightdm$/ && /Status: install ok installed/' "$mnt/var/lib/dpkg/status"
check "dpkg: cinnamon installed" \
  awk -v RS= '/^Package: cinnamon$/ && /Status: install ok installed/' "$mnt/var/lib/dpkg/status"
check "dpkg: nemo installed" \
  awk -v RS= '/^Package: nemo$/ && /Status: install ok installed/' "$mnt/var/lib/dpkg/status"
check "dpkg: slick-greeter installed" \
  awk -v RS= '/^Package: slick-greeter$/ && /Status: install ok installed/' "$mnt/var/lib/dpkg/status"
check "dpkg: chromium installed" \
  awk -v RS= '/^Package: chromium$/ && /Status: install ok installed/' "$mnt/var/lib/dpkg/status"
check "Cinnamon session is present" \
  test -x "$mnt/usr/bin/cinnamon-session"
check "lightdm starts the Cinnamon session" \
  grep -aq 'user-session=cinnamon' "$mnt/etc/lightdm/lightdm.conf.d/70-linuxmint.conf"
check "lightdm does not autologin the live user" \
  sh -c '! grep -Eq "^[[:space:]]*autologin-user=user" "$1"' sh "$mnt/etc/lightdm/lightdm.conf"
check "no leftover kiosk files in the installed system" \
  sh -c 'test ! -e "$1/usr/share/discordos/index.html" && test ! -e "$1/etc/profile.d/zz-discordos-kiosk.sh"' sh "$mnt"
check "user discordos exists" \
  grep -aq '^discordos:' "$mnt/etc/passwd"
check "GRUB is installed" test -s "$mnt/boot/grub/grub.cfg"
check "kernel 6.12 is installed" \
  sh -c 'ls "$1"/boot/vmlinuz-6.12* >/dev/null 2>&1' sh "$mnt"
check "GRUB boots the 6.12 kernel" \
  grep -aq 'vmlinuz-6.12' "$mnt/boot/grub/grub.cfg"
check "multi-user.target.wants exists" \
  test -d "$mnt/etc/systemd/system/multi-user.target.wants"
check "/etc/os-release says DiscordOS 6.22" \
  grep -aq '^PRETTY_NAME="DiscordOS 6.22"' "$mnt/etc/os-release"
check "/etc/lsb-release says DiscordOS 6.22 (Blurple)" \
  grep -aq '^DISTRIB_DESCRIPTION="DiscordOS 6.22 (Blurple)"' "$mnt/etc/lsb-release"
check "hostname is discordos" grep -qx 'discordos' "$mnt/etc/hostname"
check "DiscordOS wallpaper is installed" \
  test -s "$mnt/usr/share/backgrounds/discordos/wallpaper.png"
check "DiscordOS menu icon is installed" \
  test -s "$mnt/usr/share/icons/hicolor/256x256/apps/discordos.png"
check "Mint-Y and the DiscordOS wallpaper are compiled into the GSettings schemas" \
  sh -c 'grep -aq Mint-Y-Aqua "$1" && grep -aq backgrounds/discordos/wallpaper.png "$1"' sh \
    "$mnt/usr/share/glib-2.0/schemas/gschemas.compiled"
check "Cinnamon menu uses the DiscordOS icon" \
  grep -aq '"default": "discordos"' \
    "$mnt/usr/share/cinnamon/applets/menu@cinnamon.org/settings-override.json"
check "Linux Mint repo is kept in the installed system" \
  grep -aq 'packages.linuxmint.com/ faye main' "$mnt/etc/apt/sources.list.d/discordos-mint.list"
check "Linux Mint signing key is installed" \
  test -s "$mnt/etc/apt/trusted.gpg.d/discordos-mint.key.gpg"
check "slick-greeter uses the DiscordOS wallpaper" \
  grep -aq '^background=/usr/share/backgrounds/discordos/wallpaper.png' \
    "$mnt/etc/lightdm/slick-greeter.conf"
check "GRUB_DISTRIBUTOR is DiscordOS" \
  grep -aq '^GRUB_DISTRIBUTOR="DiscordOS"' "$mnt/etc/default/grub"
check "GRUB background is the DiscordOS wallpaper" \
  grep -aq '^GRUB_BACKGROUND="/usr/share/backgrounds/discordos/wallpaper.png"' "$mnt/etc/default/grub"
check "GRUB config embeds the DiscordOS background" \
  grep -aq 'background_image' "$mnt/boot/grub/grub.cfg"
check "GRUB menu entry says DiscordOS" \
  grep -aq 'DiscordOS' "$mnt/boot/grub/grub.cfg"
check "no leftover installer apt source" \
  test ! -e "$mnt/etc/apt/sources.list.d/discordos-cdrom.list"

"${sudo[@]}" umount "$mnt" || true
"${sudo[@]}" losetup -d "$loopdev" || true
rmdir "$mnt" 2>/dev/null || true

if [ "$fail" != 0 ] || [ "$installed" != 1 ]; then
  echo "install-test: FAILED"
  exit 1
fi
echo "install-test: PASSED"
