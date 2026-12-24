# Device info (CPU-Z, reported by owner)

| Field | Value |
|---|---|
| SoC | MediaTek Helio G85, MT6769V/CZ |
| CPU | 2x Cortex-A75 @ 2.0 GHz + 6x Cortex-A55 @ 1.8 GHz |
| Model | M682-EA |
| Manufacturer | PIXPEAK |
| Board | g85l_254_v2_edp_wuxga_14_k419_hscz |
| Android | 16 (API 36) |
| Security patch | 2026-08-05 |
| Bootloader | Unknown |
| Build ID | M682-EEEA_20260915 |
| Java VM | ART 2.1.0 |
| Kernel arch | aarch64 |
| Kernel | 6.6.102-android15-8-maybe-dirty-4k (VOS16A) |

## Live ADB probe (2026-12-24)

| Field | Value |
|---|---|
| adb serial | <REDACTED-SERIAL> |
| product / model / device | M682-EEA / M682_EEA / M682-EEA |
| ro.board.platform / ro.hardware | **mt6768** (MT6768/69 family) |
| fingerprint | PIXPEAK/M682-EEA/M682-EEA:16/20260618/VOS16A:user/release-keys |
| verifiedbootstate | **green** |
| ro.boot.flash.locked | **1 (LOCKED)** |
| vbmeta.device_state | **locked** |
| slot_suffix | **_a** (A/B device) |
| sys.oem_unlock_allowed | **(empty — not populated by this build)** |
| ro.oem_unlock_supported | (empty) |
| ro.secureboot.lockstate | (empty) |
| Partition scheme | A/B dynamic, **init_boot_a/_b present** → GKI init_boot device |
| kernel (uname) | Linux 6.6.102-android15-8-maybe-dirty-4k #1 SMP PREEMPT aarch64 Toybox (4KB page) |

### Reading
- **GKI A/B init_boot device** → root = patch **init_boot.img** with KernelSU/Magisk, flash to active slot (_a). Not boot.img.
- **Currently locked** (expected). `seccfg`, `lk_a/b`, `preloader_a/b`, `vbmeta*` all present — standard modern MTK layout.
- **Caveat:** `sys.oem_unlock_allowed` is *empty*, not `1`. Many cheap MTK builds don't populate this prop and let the bootloader read the unlock-allow flag from frp directly, so empty ≠ blocked. **Authoritative test is `fastboot getvar unlocked` / whether `flashing unlock` is accepted.**

## fastboot getvar all (2026-12-24)

| Flag | Value | Meaning |
|---|---|---|
| unlocked | **no** | locked now (expected) |
| secure | yes | secure boot on |
| warranty | yes | — |
| kernel | **lk** | **legacy LK fastboot** — the mode that accepts `flashing unlock` |
| is-userspace | no | not fastbootd → good, unlock works here |
| product | g85l_254_v2_edp_wuxga_14_k419_hscz | |
| current-slot | a | slot a is active + successful |
| has-slot:init_boot | yes | GKI init_boot A/B confirmed |
| max-download-size | 0x8000000 (128 MB) | flash chunk limit |
| version-bootloader | g85l_254_v2_edp_wuxga_14_k419_hscz-f9d9 | |
| version-baseband | MOLY.LR12A.R3.MP.V345.3 | |
| init_boot_a/_b size | 0x800000 (8 MB) | partition to patch |
| super size | 0x240000000 (9 GB) | dynamic partitions |
| userdata size | ~0x1a924f8000 (~106 GB) | wiped on unlock |

Full log: `probe-output/fastboot-getvar-*.txt`. No explicit unlock-token/`get_unlock_ability` field exposed; with OEM-unlock enabled + lk fastboot, `flashing unlock` is expected to prompt for on-device volume-key confirmation.
