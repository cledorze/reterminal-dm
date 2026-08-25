# notes, roughly chronological

## 2026-08-19, building the base image on a mac (podman machine)

Three traps in a row, all reproducible:

1. kiwi output dir on a virtiofs mount (the mac filesystem) -> the bootstrap
   rpm phase dies on the very first noarch package. xattr/hardlink semantics.
   Put /tmp/output on a podman named volume, always.
2. setfiles errors "Invalid argument" during the SELinux relabel: the SL Micro
   policy contexts are unknown to the Fedora CoreOS policy inside the podman
   VM. `podman machine ssh "sudo setenforce 0"` fixes it (matches the
   documented "disable SELinux on the build host" prereq). Does not survive a
   VM restart.
3. editbootinstall_rpi.sh assumes the whole-disk loop device is
   /dev/mapper/loopN. In the podman VM kpartx only creates the partition
   mappings, /dev/mapper/loop0 doesn't exist, the script dies after having
   already copied the firmware. Patch in kiwi/ - does the MBR-id dance on the
   raw file instead of the loop device. Should go upstream to the Edge team.

Also: the first container run always fails with "Early loop device test
failed, please retry". Documented, just rerun.

And you need gawk in the build container for out-of-tree modules, otherwise
gcc errors out with "missing argument to -mstack-protector-guard-offset"
(the arm64 Makefile computes the offset with awk, empty result without it).

## regcodes

SL Micro subscriptions are per architecture. An x86_64 code 422s on
SL-Micro/6.2/aarch64 with a misleading "does not include the requested
product". Generate the Arm one.

## what the SUSE image actually ships on the ESP

Did not expect this: the vfat partition has the complete RPi firmware set,
all downstream DTBs (bcm2708..bcm2711) and 291 .dtbo overlays, config.txt
chainloads u-boot. config.txt says to use extraconfig.txt for local changes
and that file is included at the end, so that's where our dtoverlay line
goes. The kernel provably receives the firmware-patched downstream tree
(the __symbols__ node has i2c_csi_dsi etc), so Seeed's stock overlay applies
as-is. No need for the trimmed overlay or build-time fdtoverlay merge I had
planned.

Note SUSE deliberately disables v3d on pi4 (dtoverlay=disable-v3d), so
chromium renders in software. Good enough for the demo, revisit later.

## kernel modules

- kernel 6.12.0-160000.37-default, matching kernel-default-devel is in the
  SL-Micro-6.2-Pool repo. Good.
- goodix (touch) is NOT in the SL Micro kernel despite being "supported" in
  supported.conf. No kernel-default-extra either. Built out of tree from
  kernel-source (kernel-devel only has headers, the .c files are in
  kernel-source). Module is called goodix_ts these days.
- modules load with the usual out-of-tree/unsigned taint. Sign them in the
  rpm eventually.

## bench validation without the panel (same day)

DT-declared devices instantiate whether hardware answers or not, so a bare
RPi4 validates almost everything:
- overlay applied -> panel node (gjx,gjx101c7) under dsi1 and gt9271@5d under
  /soc/i2c0mux/i2c@1 both present in /proc/device-tree after reboot
- insmod ili9881d: probes, then "Couldn't get our reset GPIO" and defers
  (its reset pin sits on the absent pca9535 expander). Healthy.
- pca953x probes at boot and fails -121 (no ack). Healthy too.

Then the screen went black and stayed black: with the panel node present but
never probing, vc4 never completes its component bind and the ONLY drm device
is simpledrm. cage was happily rendering into a framebuffer nobody displays.
So: overlay commented out on the bench, and on the DM remember that a failing
panel probe = zero video output, recovery through ssh or by editing
extraconfig.txt on the card from another machine.

## u-boot XHCI roulette

Intermittent freeze at the u-boot stage (teal screen), "Unexpected XHCI event
TRB, skipping..." / "WARN halted endpoint". Not media related (two byte-exact
flashes, bs=4m and bs=1m, same behavior; and the next power cycle booted
fine). The u-boot VL805 probe is just fragile. Suspects: VL805 firmware age,
PSU margin. rpi-eeprom-update to try. The DM has the same u-boot, keep in
mind at the booth.

## misc

- macOS + CrowdStrike: right after dd finishes, falcon grabs the fresh ESP
  and blocks diskutil eject. force unmount works.
- ssh to the freshly booted image: agent offers too many keys, force with
  -o IdentitiesOnly=yes -i <key>. And obviously put a key you still own in
  the image definition (yes.)
- RPi4 EEPROMs since 2020-09 boot USB mass-storage by default (BOOT_ORDER
  0xf41), so a USB key works as boot media with the SD slot empty. The DM
  itself is eMMC via usbboot, different story.
