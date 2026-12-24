# Rooting the PIXPEAK M682 (no-name Helio G85 Android 16 tablet)

A full, reproducible write-up of unlocking and rooting a cheap, undocumented
whitelabel Android tablet — from zero public information to a working Magisk
root — using MediaTek BROM mode and `mtkclient`.

> **Status: ✅ Completed — device rooted (Magisk v31.1, `uid=0`).**

---

## ⚠️ Disclaimer

This documents what was done on **my own device**, for learning and repair/control
of hardware I own. Unlocking the bootloader **can wipe your data**, trips the
verified-boot state (permanent orange warning), and may void your warranty.
Flashing the wrong image can brick a device. **Do this only on hardware you own,
and only if you understand the steps.** No warranty — see [LICENSE](LICENSE).

Nothing here redistributes the vendor's firmware. The raw dumps contain
device-unique secrets (IMEI, DRM keys, calibration, serials) and are **not** part
of this repo — see [Security & privacy](#security--privacy).

---

## The device

| | |
|---|---|
| Marketing name | PIXPEAK M682 (14" WUXGA tablet) |
| Model / build | `M682-EEA` · `...VOS16A` (Android 16, API 36) |
| SoC | MediaTek Helio G85, **MT6769V/CZ** (MT6768/69 family, `k68v1`) |
| Board | `g85l_254_v2_edp_wuxga_14_k419_hscz` |
| Partition scheme | A/B dynamic, GKI, **`init_boot`** (not `boot`) |
| Kernel | `6.6.102-android15-8` (GKI, aarch64) |

There is **no** public spec sheet, firmware, or community thread for this exact
model — the whole point of this write-up.

## TL;DR — why it was easy

The MediaTek BROM reported **SBC / SLA / DAA all disabled** (`Target config 0xe0`).
That means the boot ROM accepts unsigned Download Agents with no authentication, so
`mtkclient` has full read/write over USB **even with the bootloader locked and
secure boot "on" at the Android level.** Consequences:

- The device is **effectively unbrickable** given a full partition backup.
- Bootloader unlock can be done over BROM (`seccfg`), and is **re-lockable**.
- Rooting is the standard GKI flow: patch `init_boot` with Magisk, flash it.

## Repository layout

```
.
├── README.md               ← you are here
├── docs/
│   ├── device-info.md         live adb/fastboot/BROM probe output (sanitized)
│   ├── rootability-assessment.md  research + the decisive BROM fuse reading
│   └── recovery.md            restore / re-lock / survive-OTA guide
├── scripts/
│   ├── probe.sh               non-destructive adb+fastboot recon
│   └── probe-brom.md          mtkclient setup + read-only BROM handshake/backup
├── LICENSE
└── .gitignore                 keeps firmware dumps & secrets out of git
                               (firmware-backup/, tools/, magisk/, probe-output/)
```

The git-ignored directories are recreated as you follow the steps:
`tools/` (platform-tools + mtkclient + venv), `firmware-backup/` (your dumps),
`magisk/` (the APK + patched image), `probe-output/` (logs).

## Prerequisites

- A Linux host (this was done on Ubuntu 26.04).
- [Android platform-tools](https://developer.android.com/tools/releases/platform-tools) → `tools/platform-tools/`
- [mtkclient](https://github.com/bkerler/mtkclient) in a venv → `tools/mtkclient/`, `tools/venv/`
- [Magisk](https://github.com/topjohnwu/Magisk/releases) APK (v31.1 used here)
- A data-capable USB cable.

## The method

### 1. Recon (non-destructive)
Enable Developer options → USB debugging, then:
```bash
scripts/probe.sh
```
Captures build props, lock state, slot layout, and `fastboot getvar all`.
Key findings: GKI `init_boot` A/B device, `kernel: lk` (legacy fastboot — accepts
`flashing unlock`), `unlocked: no`, OEM-unlocking toggle present & enabled.
Full output in [docs/device-info.md](docs/device-info.md).

### 2. BROM probe + full backup (read-only first)
Set up udev/libusb and do a read-only handshake — see
[scripts/probe-brom.md](scripts/probe-brom.md). The handshake revealed the open
BROM (SBC/SLA/DAA off). Then dump every partition except userdata as a safety net
**and** as the source of the stock `init_boot`:
```bash
cd tools/mtkclient
python mtk.py rl ../../firmware-backup --skip userdata
```
→ 50 partitions, ~11 GB (incl. `init_boot_a`, `boot`, `super`, `vbmeta*`, `seccfg`).

### 3. Unlock the bootloader (destructive — wipes on most devices)
Over BROM (re-lockable):
```bash
cd tools/mtkclient
python mtk.py da seccfg unlock
```
→ `verifiedbootstate=orange`, `flash.locked=0`, `device_state=unlocked`.
*(On this unit the `seccfg` route did not force a userdata wipe — don't count on
that; back up your data.)*

### 4. Root with Magisk (GKI init_boot flow)
```bash
adb install magisk/Magisk-v31.1.apk
adb push firmware-backup/init_boot_a.bin /sdcard/Download/init_boot_stock.img
```
In the Magisk app → **Install → Select and Patch a File** → pick `init_boot_stock.img`.
Pull the result and flash it to the active slot:
```bash
adb pull /sdcard/Download/magisk_patched-XXXXX.img magisk/
adb reboot bootloader
fastboot flash init_boot magisk/magisk_patched-XXXXX.img
fastboot reboot
```

### 5. Verify
```bash
adb shell su -c id
# uid=0(root) gid=0(root) groups=0(root) context=u:r:magisk:s0   ✅
```

## Recovery / re-lock / OTA

See **[docs/recovery.md](docs/recovery.md)** — restoring a single partition,
full stock restore via `mtk.py wl`, re-locking with `seccfg lock`, and the (important)
procedure for surviving system OTAs on an A/B device where only slot `a` is patched.

## Security & privacy

The raw dumps in `firmware-backup/` and the logs in `probe-output/` contain
**device-unique secrets** — IMEI (`modem`/`nvram`), attestation/DRM keys
(`tee`/`otp`), calibration (`proinfo`/`nvdata`), lock state (`seccfg`), and the
SoC's `SOC_ID`/`ME_ID`/serial. The [`.gitignore`](.gitignore) excludes all of them,
and the serial has been redacted from `docs/`. **Do not commit or share these.**
If you fork/publish, double-check `git status` before your first push.

## Credits

- [mtkclient](https://github.com/bkerler/mtkclient) by bkerler — the tool that makes open-BROM MediaTek devices accessible.
- [Magisk](https://github.com/topjohnwu/Magisk) by topjohnwu — the root solution.
