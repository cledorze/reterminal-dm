# display drivers

What the DM panel needs and the rest of the OS doesn't have:

- ili9881d.ko - seeed's out-of-tree DSI panel driver (compatible
  gjx,gjx101c7). Not mainline, not in the rpi downstream kernel either
  (raspberrypi/linux PR #4622 closed unmerged).
- goodix_ts.ko - touch. Mainline driver, just not shipped in the SL Micro
  kernel, so built from the SUSE kernel sources.
- reTerminal-DM.dtbo - seeed's overlay, compiled as-is. Applies cleanly on
  the SUSE image because the ESP ships the rpi DOWNSTREAM device trees (all
  the labels it needs exist, i2c_csi_dsi included).

build.sh does all three in a bci container. KVER pins the kernel, keep it in
sync with the image.

## install on a running system (bench/test)

    scp out/reTerminal-DM.dtbo root@<ip>:/boot/efi/overlays/
    ssh root@<ip> 'echo dtoverlay=reTerminal-DM >> /boot/efi/extraconfig.txt'
    # modules: /lib/modules is read-only on SL Micro, for a quick test just
    # scp the .ko files and insmod them. Proper install goes through the
    # image build (or transactional-update + depmod when packaged as rpm).
    reboot

Expected on a board WITHOUT the panel: pca953x fails with -121 at boot,
ili9881d loads and waits on its reset gpio forever, and vc4 never binds so
there is NO video output at all (see the warning in the top README). That's
the healthy no-hardware signature, don't chase it.

On the DM: if the screen stays black, first check dmesg for the panel probe,
and keep the nerves trick in the back pocket (vc4 unload/reload with 500-1000
ms delays before starting the compositor, they needed it on the downstream
kernel: https://benswift.me/blog/2026/04/08/reterminal-dm-nerves-kiosk/).

Touch calibration once it's alive: the seeed libinput matrix is
"0 1.0 0 -1.0 0 1.0 0 0 1.0" (udev LIBINPUT_CALIBRATION_MATRIX rule).

todo: package the three artifacts as a versioned rpm keyed on the kernel
version, sign the modules, wire depmod + the extraconfig line into the EIB
build so the final image needs no manual step.
