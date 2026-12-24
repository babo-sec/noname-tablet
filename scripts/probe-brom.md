# BROM / mtkclient probing (manual, read-only first)

mtkclient talks to the MediaTek **BROM/Preloader** over USB — this works even when
ADB/fastboot don't, and is how we test whether the SoC's download mode is open.
**Everything below is read-only until you deliberately run an `e`/`w`/unlock command.**

## One-time host setup (needs sudo once)
mtkclient needs libusb + udev rules so a non-root user can claim the MTK USB port,
and the `modemmanager` service must not grab the port first.

```bash
sudo apt-get install -y libusb-1.0-0
sudo cp $REPO/tools/mtkclient/mtkclient/Setup/Linux/*.rules /etc/udev/rules.d/
sudo udevadm control --reload-rules && sudo udevadm trigger
sudo systemctl stop ModemManager 2>/dev/null; sudo systemctl disable ModemManager 2>/dev/null
```

## Entering BROM/Preloader mode
1. Power the tablet **completely off**.
2. Start the waiting command (below), THEN plug USB in while holding **Vol-Up + Vol-Down**
   (try each combo; some units need only Vol-Up, some need the device fully empty of charge,
   some only expose Preloader, which appears for ~1s on each plug-in).
3. `dmesg -w` in another terminal should show `MediaTek ... 0e8d:0003` (BROM) or `0e8d:2000` (Preloader).

## Read-only handshake test (does NOT modify the device)
```bash
VENV=$REPO/tools/venv
cd $REPO/tools/mtkclient
# Just print chip info and exit — safe:
$VENV/bin/python mtk.py printgpt          # reads the partition table only
```
If that prints the SoC (MT6769) and a GPT, the DA handshake works and a full backup is feasible.

## Full partition backup (STILL read-only — this is your safety net)
Do this BEFORE any unlock/erase. Needs free disk space (tens of GB).
```bash
mkdir -p $REPO/firmware-backup
cd $REPO/tools/mtkclient
$VENV/bin/python mtk.py rl $REPO/firmware-backup --skip userdata
```
`rl` = read-all-partitions-to-folder. `--skip userdata` keeps it to firmware (drop it to grab everything).
From this dump you get `init_boot.img` to patch with KernelSU/Magisk.

## STOP line — destructive, do not run until a full backup exists
- `mtk.py e metadata,userdata,md_udc` then `mtk.py da seccfg unlock`  ← this UNLOCKS and WIPES.
- `fastboot flashing unlock`                                          ← this UNLOCKS and WIPES.
Only after `firmware-backup/` contains a verified full dump.
