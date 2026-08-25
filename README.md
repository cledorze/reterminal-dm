# reterminal-dm

SUSE Linux Micro 6.2 as a fullscreen chromium kiosk on the Seeed reTerminal DM
(the 10.1" HMI panel built around a Raspberry Pi CM4). Started for a DIN-rail
demo. Everything here was tested on a plain RPi4 8GB with HDMI because the DM
itself is not on my desk yet, see the "what's proven" list below.

## tl;dr

The OS and the kiosk are the easy part. SL Micro 6.2 boots the CM4 out of the
box if you build the base image with the `RaspberryPi` profile of the Edge 3.6
kiwi-builder (it ships the RPi firmware and does the MBR conversion for you).
The kiosk is a podman quadlet running cage (wayland) + chromium, first boot is
air-gapped, wayvnc gives support a live view of the real screen on :5900.

The only real problem is the 10.1" DSI panel. Its driver (ili9881d, DT
compatible gjx,gjx101c7) exists only out-of-tree at Seeed, it is not in the
SUSE kernel, not in the RPi downstream kernel (their DT PR was closed
unmerged), not mainline. Touch is a Goodix GT9271 which IS mainline, but the
SL Micro kernel doesn't ship the module either. So both get built out of tree
against the exact image kernel, plus Seeed's DT overlay. All of that builds
and loads fine, details in drivers/.

## what's proven / not proven

proven on the bench (RPi4 8GB, no panel):
- base image build + EIB customization, boots to chromium on HDMI
- dtoverlay= lines in extraconfig.txt survive the firmware -> u-boot -> grub
  chain (the SUSE ESP actually carries the full RPi downstream DTBs and 291
  overlays, which was a good surprise)
- ili9881d.ko and goodix_ts.ko build against kernel 6.12.0-160000.37 and
  insmod clean; with no hardware attached they fail exactly as expected
  (pca9535 no-ack, panel waits for its reset gpio)

not proven, needs the actual device:
- the panel actually lighting up. Nobody has ever shown this panel on a
  mainline-ish kernel. The only non-RaspberryPiOS success I found (a
  nerves/buildroot kiosk) runs the rpi downstream kernel and still needed a
  vc4 unload/reload with 500-1000ms delays before the compositor. Expect
  friction here.
- touch, rotation (panel is portrait, overlay rotates 90), backlight

## the one thing to know before flashing the DM

If the overlay is active and the panel does not probe, vc4 never binds (it's
a component driver, it waits for every piece) and you get NO display at all,
not even HDMI. Screen stays black, machine is fine, ssh still works.
Recovery: mount the card (or ssh in) and comment the dtoverlay line in
extraconfig.txt on the ESP. Learned that one the hard way on the bench.

## layout

    kiwi/            base image build (SL Micro 6.2 RaspberryPi profile)
    eib/             image definition + kiosk quadlets + build wrapper
    kiosk-container/ cage + chromium + wayvnc container
    drivers/         panel/touch modules + overlay, build script and notes
    notes.md         every trap hit so far, dated

Passwords and ssh keys in eib/ are CHANGEME placeholders on purpose, set
yours before building. VNC password lives in /etc/kiosk/kiosk.env on the
running system, empty password = no vnc at all.

---

Personal lab work, not an official SUSE deliverable or support statement.
The out-of-tree panel driver and overlay come from
https://github.com/Seeed-Studio/seeed-linux-dtoverlays (fetched pinned by
drivers/build.sh, not vendored here).
