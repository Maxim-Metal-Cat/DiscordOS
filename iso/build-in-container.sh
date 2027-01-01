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
  ca-certificates curl wget apt-utils cpio \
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
  --debian-installer live \
  --debian-installer-gui false \
  --memtest none \
  --iso-application "DiscordOS 6.22" \
  --iso-volume "DISCORDOS_6_22" \
  --iso-publisher "DiscordOS" \
  --bootappend-live "boot=live components console=tty0 console=ttyS0,115200"

# Root filesystem: Debian bookworm + Linux Mint "faye" packages for a Cinnamon
# desktop (iso/package-lists, iso/archives), then the DiscordOS branding overlay
# (iso/includes.chroot: wallpaper, /etc/os-release, live hostname/user name,
# Cinnamon menu icon, slick-greeter screen).
cp -a "$SRC/iso/package-lists" config/
cp -a "$SRC/iso/archives" config/
cp -a "$SRC/iso/includes.chroot" config/includes.chroot
# Boot menu waits 15 s (syslinux) / 10 s (GRUB): live desktop is selected by
# default; the menu is Live, Live fail-safe, Start installer.
cp -a "$SRC/iso/bootloaders" config/
cp -a "$SRC/iso/hooks" config/
# Unattended-install preseed; optional, the interactive installer ignores it.
mkdir -p config/includes.binary
cp "$SRC/iso/preseed.cfg" config/includes.binary/preseed.cfg

# Installer udeb: asks "Install Discord?" after live-installer has copied the
# system and pkgsel has installed the base packages.
cp -a "$SRC/iso/installer/discordos-installer" config/discordos-installer
mkdir -p config/packages.binary
dpkg-deb --root-owner-group --build config/discordos-installer \
  config/packages.binary/discordos-installer_1.0_all.udeb
rm -rf config/discordos-installer

# Real Discord client (official .deb, pinned version and checksum). It is
# installed into the live image (packages.chroot) and also sits in the ISO
# package pool (packages.binary), so the installer can add it to the installed
# system straight from the ISO without network.
mkdir -p config/packages.chroot
curl -fsSL -o config/packages.chroot/discord_1.0.177_amd64.deb \
  https://stable.dl2.discordapp.net/distro/app/stable/linux/x64/1.0.177/Discord.deb
echo "fa63dab2d34a6c45060930816adb97d32d224f6d02c0e3900231fa6352b60e71  config/packages.chroot/discord_1.0.177_amd64.deb" | sha256sum -c -
cp config/packages.chroot/discord_1.0.177_amd64.deb config/packages.binary/

# Kernel 6.12 LTS from Debian bookworm-backports. The live image gets it by
# version from the pin in iso/archives/discordos-kernel.pref; the installer
# (base-installer) has no backports mirror, so the same two packages also go
# into the ISO package pool: with them in pool/main the installer picks
# 6.12.95 over bookworm's 6.1 kernel.
KERNEL=6.12.95-1~bpo12+1
for deb in "linux-image-amd64_${KERNEL}_amd64.deb" \
           "linux-image-6.12.95+deb12-amd64_${KERNEL}_amd64.deb"; do
  curl -fsSL -o "config/packages.binary/$deb" \
    "http://deb.debian.org/debian/pool/main/l/linux-signed-amd64/$deb"
done
sha256sum -c - <<SUMS
4f440c12df7999107660c2f7140defeceab9142cf1cbc19b34679bc53a5eb70d  config/packages.binary/linux-image-amd64_${KERNEL}_amd64.deb
5e524b782be67cb0d6a2e7b51816a2ac519e573ef7324b9a63a4124365653ecc  config/packages.binary/linux-image-6.12.95+deb12-amd64_${KERNEL}_amd64.deb
SUMS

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
