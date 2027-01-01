#!/usr/bin/env bash
# Boots the built ISO headless in QEMU and saves periodic VGA screenshots as PNG.
# Usage: iso/smoke-test.sh <iso> <outdir>
# Env: SMOKE_SHOTS (default 18), SMOKE_INTERVAL seconds (default 20).
set -euo pipefail

iso="$1"
out="$2"
shots="${SMOKE_SHOTS:-18}"
interval="${SMOKE_INTERVAL:-20}"

mkdir -p "$out"
# QEMU chdirs to / when daemonised, so every path handed to it must be absolute.
out=$(cd "$out" && pwd)
mon="$out/monitor.sock"
rm -f "$mon"

accel=(-accel tcg,thread=multi -cpu max)
if [ -w /dev/kvm ]; then
  accel=(-enable-kvm -cpu host)
  echo "smoke: using KVM"
else
  echo "smoke: /dev/kvm not writable, using TCG software emulation (slow)"
fi

qemu-system-x86_64 \
  -m 2048 -smp 2 "${accel[@]}" \
  -cdrom "$iso" -boot d -no-reboot \
  -display none -vga std \
  -monitor "unix:$mon,server,nowait" \
  -serial "file:$out/serial.log" \
  -daemonize -pidfile "$out/qemu.pid"

screendump() {
  python3 - "$mon" "$1" <<'PY'
import socket, sys, time
s = socket.socket(socket.AF_UNIX)
s.settimeout(5)
s.connect(sys.argv[1])
time.sleep(0.5)
try:
    s.recv(4096)
except Exception:
    pass
s.sendall(("screendump %s\n" % sys.argv[2]).encode())
time.sleep(1.5)
try:
    print(s.recv(4096).decode(errors="replace"), end="")
except Exception:
    pass
s.close()
PY
}

for i in $(seq 1 "$shots"); do
  sleep "$interval"
  name=$(printf 'shot-%02d' "$i")
  screendump "$out/$name.ppm" || true
  if [ -s "$out/$name.ppm" ]; then
    convert "$out/$name.ppm" "$out/$name.png" || true
    rm -f "$out/$name.ppm"
    echo "smoke: saved $out/$name.png"
  fi
done

kill "$(cat "$out/qemu.pid")" 2>/dev/null || true
rm -f "$out/monitor.sock" "$out/qemu.pid"
ls -l "$out"
echo "smoke: done"
