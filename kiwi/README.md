# base image

The Edge 3.6 kiwi-builder has a native RaspberryPi profile (raw image, MBR,
RPi firmware installed on the ESP). No custom kiwi description needed.

Needs an aarch64 build host, no cross-build. A mac with a rootful podman
machine works (tech preview per the Edge docs), an arm64 linux box too.

    # 1. get the SL Micro 6.2 aarch64 repos once, in a throwaway container
    #    (regcode must be the Arm one, they are per-arch)
    podman run --rm -v $PWD/zypp:/out registry.suse.com/bci/bci-base:16.0 bash -c '
      zypper -n in -y suseconnect-ng
      suseconnect -p SL-Micro/6.2/aarch64 -r <REGCODE>
      cp -r /etc/zypp/repos.d /etc/zypp/credentials.d /out/'
    # drop the SLE_BCI*.repo files from the export, they pollute the build

    # 2. selinux permissive in the podman VM (see notes.md)
    podman machine ssh "sudo setenforce 0"

    # 3. build, output on a NAMED VOLUME, patched script overlaid
    podman volume create kiwi-out
    podman run --rm --privileged \
      -v $PWD/defs:/micro-sdk/defs:ro \
      -v $PWD/zypp/repos.d:/micro-sdk/repos/ \
      -v $PWD/zypp/credentials.d:/etc/zypp/credentials.d:ro \
      -v kiwi-out:/tmp/output \
      registry.suse.com/edge/3.6/kiwi-builder:10.2.29.1 build-image -p RaspberryPi

defs/ = the container's /micro-sdk/defs with editbootinstall_rpi.patch applied
(extract them once with `podman run --rm <kiwi-builder> sh -c 'tar c -C /micro-sdk defs' | tar x`).
The patch fixes a /dev/mapper/loop0 assumption that breaks on any host where
kpartx doesn't create a whole-disk mapper node. First run fails on the loop
device self test, just rerun.

Output: SL-Micro.aarch64-6.2.raw, ~3.8G, feed it to ../eib/.
