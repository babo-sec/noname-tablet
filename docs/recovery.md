# Recovery, re-lock & OTA guide

> `$REPO` = the repository root on your machine. The raw partition images referred
> to here live in `firmware-backup/` (git-ignored) — keep a copy somewhere safe.

The SoC's BROM security is **off** (SBC/SLA/DAA all disabled), so this device is
effectively **unbrickable**: BROM mode needs no working bootloader and no unlock.
As long as you have `firmware-backup/`, you can always get back to stock.

## Enter BROM mode
1. Power the tablet **fully off**, unplug USB.
2. Start the mtkclient command you want (below).
3. **Hold Vol-Up + Vol-Down and plug USB in.** Black screen is normal (BROM drives no display).
   Run **one** mtkclient process at a time — multiple instances fight over the port.

## Restore a single partition (e.g. undo root)
Return `init_boot` to stock (removes Magisk, device boots clean):
```bash
# via fastboot (bootloader unlocked):
fastboot flash init_boot $REPO/firmware-backup/init_boot_a.bin
# or via BROM:
cd $REPO/tools/mtkclient
python mtk.py w init_boot $REPO/firmware-backup/init_boot_a.bin
```

## Restore everything (full stock)
```bash
cd $REPO/tools/mtkclient
python mtk.py wl $REPO/firmware-backup   # writes back every dumped partition
```
`super.bin` is large; let it finish. `userdata` was not dumped, so a factory
reset may be needed afterward.

## Re-lock the bootloader (return to stock-locked)
Do this **only after** restoring stock `init_boot`/boot/vbmeta — re-locking a
device with modified boot images can make it refuse to boot.
```bash
cd $REPO/tools/mtkclient
python mtk.py da seccfg lock
```
`verifiedbootstate` returns to `green`, `flash.locked` to `1`. (The `seccfg`
route on this unit did **not** wipe userdata on state change, but don't rely on
that — back up user data first.)

## OTA system updates — read before accepting
This is an A/B device and **slot `b`'s `init_boot` is still stock** (only slot
`a` was patched). A system OTA will:
- write the new system to the **inactive** slot and switch to it → **root is lost**, and
- may fail verification or refuse to apply because `init_boot_a` is modified.

Safe approach when an OTA appears:
1. In Magisk, use **Uninstall → Restore Images** first (puts stock boot images back), **or**
   `fastboot flash init_boot firmware-backup/init_boot_a.bin`.
2. Apply the OTA, let it reboot to the new slot.
3. Re-patch: Magisk → patch the **new** slot's `init_boot`, flash it, reboot.
   (Pull the new stock `init_boot` first — the old backup no longer matches the new build.)

## Notes specific to this unit
- Magisk did **not** auto-show superuser prompts for adb shell; grants were added
  manually in the Magisk app. If apps silently fail to get root, grant Magisk the
  **notifications** and **display-over-other-apps** permissions so prompts appear.
- The orange "device is unlocked" warning at every boot is normal and harmless.
- `preloader_b` could not be read (kernel/SELinux-locked); `preloader_a` is backed
  up and the a/b preloaders are effectively identical.
