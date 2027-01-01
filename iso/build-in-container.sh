#!/bin/bash
# Runs as root inside debian:bookworm (see .github/workflows/iso.yml).
# Input: /work = repository checkout. Output: /work/out/DiscordOS-6.22-amd64.iso
set -euxo pipefail

SRC=/work
OUT=/work/out
WORK=/build

mkdir -p "$OUT"
export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y --no-install-recommends \
  ca-certificates \
  live-build debootstrap \
  grub-efi-amd64-bin grub-efi-amd64-signed shim-signed mtools \
  isolinux syslinux-common xorriso squashfs-tools

rm -rf "$WORK"
mkdir -p "$WORK"
cd "$WORK"

# Live image: Debian bookworm amd64, BIOS + UEFI boot, systemd.
lb config noauto \
  --distribution bookworm \
  --architectures amd64 \
  --initsystem systemd \
  --binary-images iso-hybrid \
  --bootloaders "syslinux grub-efi" \
  --linux-flavours amd64 \
  --archive-areas "main" \
  --debian-installer none \
  --memtest none \
  --iso-application "DiscordOS 6.22 Blurple" \
  --iso-volume "DISCORDOS_6_22" \
  --iso-publisher "DiscordOS" \
  --bootappend-live "boot=live components console=tty0 console=ttyS0,115200"

# Rootfs overlay from the repo plus the current index.html.
cp -a "$SRC/iso/package-lists" config/
cp -a "$SRC/iso/includes.chroot" config/
# Auto-boot after 3 s instead of waiting forever at the boot menu.
cp -a "$SRC/iso/bootloaders" config/
mkdir -p config/includes.chroot/usr/share/discordos
cp "$SRC/index.html" config/includes.chroot/usr/share/discordos/index.html
chmod 0755 config/includes.chroot/usr/local/bin/discordos-kiosk

# Build; the log goes to the artifact so a failed run can be diagnosed from GitHub.
set +x
if ! lb build 2>&1 | tee "$OUT/build.log"; then
  echo "::group::last 80 lines of build.log"
  tail -n 80 "$OUT/build.log"
  echo "::endgroup::"
  exit 1
fi
set -x

iso=$(ls -1 "$WORK"/*.iso | head -n 1)
install -m 0644 "$iso" "$OUT/DiscordOS-6.22-amd64.iso"
cd "$OUT"
sha256sum DiscordOS-6.22-amd64.iso | tee sha256.txt
ls -lh DiscordOS-6.22-amd64.iso
