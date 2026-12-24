#!/usr/bin/env bash
# Non-destructive recon for the PIXPEAK M682 tablet.
# Does NOT unlock, erase, or write anything. Read-only probing only.
set -uo pipefail

TOOLS="$(cd "$(dirname "$0")/.." && pwd)/tools"
ADB="$TOOLS/platform-tools/adb"
FASTBOOT="$TOOLS/platform-tools/fastboot"
OUT="$(cd "$(dirname "$0")/.." && pwd)/probe-output"
mkdir -p "$OUT"
STAMP="$(date +%Y%m%d-%H%M%S)"
LOG="$OUT/probe-$STAMP.txt"

say(){ echo -e "\n=== $* ===" | tee -a "$LOG"; }
run(){ echo "\$ $*" | tee -a "$LOG"; "$@" 2>&1 | tee -a "$LOG"; }

echo "PIXPEAK M682 non-destructive probe — $STAMP" | tee "$LOG"

# ---------------------------------------------------------------------------
# STAGE 1: ADB (device booted normally, USB debugging ON)
#   On the tablet: Settings > About > tap Build number x7, then
#   Developer options > enable USB debugging, and accept the RSA prompt.
# ---------------------------------------------------------------------------
say "STAGE 1 — ADB"
run "$ADB" kill-server
run "$ADB" start-server
run "$ADB" devices -l

say "1a. Build / bootloader-relevant props"
for p in ro.product.manufacturer ro.product.model ro.product.device \
         ro.product.board ro.board.platform ro.hardware \
         ro.build.fingerprint ro.build.version.release ro.build.version.sdk \
         ro.build.version.security_patch ro.boot.verifiedbootstate \
         ro.boot.flash.locked ro.boot.vbmeta.device_state \
         ro.boot.slot_suffix ro.boot.hwver sys.oem_unlock_allowed \
         ro.oem_unlock_supported ro.secureboot.lockstate; do
  echo -n "$p = " | tee -a "$LOG"; "$ADB" shell getprop $p 2>&1 | tee -a "$LOG"
done

say "1b. Can OEM unlocking even be allowed? (0=blocked by carrier/vendor, 1=allowed)"
run "$ADB" shell getprop sys.oem_unlock_allowed

say "1c. A/B slots + partition layout (which partitions exist: boot vs init_boot)"
run "$ADB" shell ls -l /dev/block/by-name/
run "$ADB" shell getprop ro.boot.slot_suffix

say "1d. Kernel"
run "$ADB" shell uname -a

# ---------------------------------------------------------------------------
# STAGE 2: FASTBOOT (bootloader mode)
#   adb reboot bootloader  — or power + vol-up. Read-only getvar.
#   NOTE: do NOT run 'flashing unlock' here. That wipes the device.
# ---------------------------------------------------------------------------
say "STAGE 2 — FASTBOOT (read-only getvar)"
echo "Reboot to bootloader now? This only reboots; it does not modify anything." | tee -a "$LOG"
read -r -p "Type 'yes' to 'adb reboot bootloader' and probe, anything else to skip: " ans
if [ "$ans" = "yes" ]; then
  run "$ADB" reboot bootloader
  sleep 5
  run "$FASTBOOT" devices
  say "2a. getvar all (unlocked, current-slot, product, etc.)"
  run "$FASTBOOT" getvar all
  echo "Leaving device in bootloader. To return to Android: $FASTBOOT reboot" | tee -a "$LOG"
else
  echo "Skipped fastboot stage." | tee -a "$LOG"
fi

echo -e "\nSaved to $LOG"
echo "NOTE: mtkclient BROM read-back is a separate, manual step (see probe-brom.md)."
