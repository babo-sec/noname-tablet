# PIXPEAK M682 — Rootability Assessment

_Date: 2026-12-24. Based on owner-supplied CPU-Z recon + online research._

## 1. What the device actually is

- **Brand:** PIXPEAK — a whitelabel/no-name Amazon-marketplace brand (Spain/Germany/Italy listings). No official support site, no developer program, no published firmware.
- **Model:** M682-EA (this 14" class unit). PIXPEAK's other models (M820, X608, etc.) are 10"–10.6". The M682 14" WUXGA variant has **no retail listing or spec sheet found online** — it is very new/obscure.
- **SoC:** MediaTek Helio G85, **MT6769V/CZ** (2× A75 + 6× A55, Mali-G52). An MT6768/9 family part.
- **Board:** `g85l_254_v2_edp_wuxga_14_k419_hscz` — a generic MediaTek ODM reference board string:
  - `g85l` = Helio G85 "L" board family
  - `edp_wuxga_14` = 14" 1920×1200 eDP panel
  - `k419` = panel/platform revision, `hscz` = ODM/customer tag
  - This is a classic shared-ODM board used across many rebadged tablets.
- **Software:** Android 16 (API 36) userspace on a **GKI kernel 6.6.102-android15-8** (Android 15 kernel branch). `maybe-dirty` = out-of-tree kernel changes. Security patch 2026-08-05.
- **Bootloader: "Unknown"** in CPU-Z — CPU-Z usually can't read MTK lock state, so this is not conclusive either way.

## 2. Possible root paths (in order of preference)

### A. Standard fastboot unlock + patch init_boot  — *try first*
1. Settings → About → tap Build number 7× → Developer options.
2. Look for **OEM unlocking** toggle. **If it's missing or permanently greyed out, the vendor fused unlocking off** — this is common on cheap tablets and is the single biggest gate. — ✅ **CONFIRMED PRESENT & ENABLED by owner (2026-12-24).** The main gate is open; Path A is now the primary route.
3. `adb reboot bootloader` → `fastboot flashing unlock` (or `fastboot oem unlock`).
4. GKI device on this kernel almost certainly has **init_boot** — root by patching `init_boot.img` with Magisk/KernelSU, not `boot.img`. KernelSU supports GKI kernels ≥5.10, so 6.6 qualifies *in principle*.
- **Blocker:** step 4 needs the **stock init_boot image**, which requires stock firmware you don't have (see §3).

### B. MediaTek BROM / mtkclient (seccfg unlock)  — *fallback*
- Route: enter BROM mode (volume-key combo or test points) → `mtkclient` → erase metadata/userdata/md_udc → seccfg unlock.
- **Reality for Helio G85 on recent Android:** mixed-to-poor. Reports show BROM frequently **locked/blocked** and the **preloader patched** on newer G85 devices; mtkclient support for G85 is inconsistent (works on older units, fails on newer ones). Some success only via older forks or **Penumbra**.
- Requires finding/building a matching **DA (Download Agent)** file, which for an obscure board is itself a hunt.

### C. Decompile-LK / custom bootloader route
- The one documented G85 unlock precedent (Moto G23) required decompiling the `lk` bootloader after BROM/preloader were locked. Device-specific, expert-level, not a recipe.

## 3. The real blocker: no firmware, no safety net

- **No stock ROM / scatter file exists online** for M682 / this board / VOS16A build. Confirmed by multiple targeted searches.
- Without a full firmware dump you have **no recovery path** if a flash goes wrong → high, effectively unrecoverable **brick risk** on a device nobody else has.
- Mitigation before *anything* destructive: if you can reach BROM/preloader read mode, use mtkclient/SP Flash Tool to **read-back and archive every partition** first. That dump becomes your firmware backup *and* your source for init_boot.

## 3b. BROM probe result (2026-12-24) — DECISIVE, very favorable

mtkclient connected via **BROM mode** and read the full GPT. Target config `0xe0`:

| Fuse | State | Consequence |
|---|---|---|
| **SBC** (Secure Boot Check) | **False** | BROM accepts unsigned Download Agents |
| **SLA** (Serial Link Auth) | **False** | no auth to open the serial link |
| **DAA** (DA Auth) | **False** | DA not authenticated |
| Root cert required | True | (not enforced without SBC) |

- CPU `MT6768/MT6769 (Helio P65/G85 k68v1)`, HW code `0x707`, HW ver `0xca00`.
- ME_ID / SOC_ID captured in the handshake log.
- mtkclient printed `Device is in BROM-Mode. Bypassing security` and patched `hash_check` / `get_vfy_policy` in the preloader → **full read/write via BROM with no authentication.**
- `secure: yes` in fastboot refers to AVB/verified-boot at the Android level, NOT BROM security — those are independent, and BROM security is **off**.

**Implications:**
1. **Effectively unbrickable** — as long as we hold a full partition backup, any bad flash can be repaired over BROM (which needs no unlock and no working bootloader).
2. **Two unlock routes:** (a) `fastboot flashing unlock`, or (b) mtkclient **seccfg unlock over BROM** (no fastboot needed, and re-lockable by writing seccfg back).
3. Full backup is trivial and is the next step.

## 4. Verdict

- **Plausible but not confirmed, and risky.** This is a brand-new, undocumented, zero-community device. No one has published an unlock/root for it.
- **Feasibility hinges on two unknowns you can check in minutes:**
  1. ✅ Is the **OEM unlocking** toggle present and togglable? — **YES, confirmed present and enabled.** Path A is viable pending the `getvar` lock check.
  2. Does the device drop into **BROM mode**, and can mtkclient read it? (Path B fallback / backup route.)
- **Unlocking wipes the device.** Verified-boot warning at every boot afterward is expected.

## 5. Recommended next concrete steps (non-destructive first)

1. Enable Developer options; report whether **OEM unlocking** exists and is enabled-able.
2. Install `adb`/`fastboot` (platform-tools) on this Linux box — not yet present.
3. `adb devices` → `adb reboot bootloader` → `fastboot getvar all` (capture `unlocked`, `current-slot`, product). Non-destructive.
4. Test BROM: power off, run `mtkclient` while plugging in with vol-up/down held; see if it handshakes. **Read-only `r` dump** of partitions if it does — do NOT unlock/erase yet.
5. Only after a full partition backup exists, decide on Path A vs B.

_Open items: confirm panel/variant before trusting any firmware; locate a matching DA file for mtkclient._
