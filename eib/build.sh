#!/usr/bin/env bash
# builds kiosk-rpi.raw. Run from this directory on the aarch64 build host.
# expects:
#   base-images/SL-Micro.aarch64-6.2-RaspberryPi.raw   (from ../kiwi)
#   ../kiosk-container built and saved:
#     podman build --arch arm64 -t <registry>/kiosk-cage:arm64 ../kiosk-container
#     podman save -o os-files/var/lib/kiosk-images/kiosk-cage.tar <registry>/kiosk-cage:arm64
#     (tag must match the Image= line in the quadlet)
# On macOS run everything through a podman named volume, the EIB loop mounts
# do not survive virtiofs. See ../notes.md.
set -euo pipefail

EIB_IMAGE="registry.suse.com/edge/3.6/edge-image-builder:1.3.3.1"
HERE="$(cd "$(dirname "$0")" && pwd)"

[ -f "${HERE}/base-images/SL-Micro.aarch64-6.2-RaspberryPi.raw" ] || {
  echo "missing base image, build kiwi/ first"; exit 1; }
[ -f "${HERE}/os-files/var/lib/kiosk-images/kiosk-cage.tar" ] || {
  echo "missing kiosk container tar, see header"; exit 1; }
grep -q CHANGEME "${HERE}/iso-definition.yaml" && {
  echo "set the root password hash and ssh key in iso-definition.yaml"; exit 1; }

podman run --rm --privileged -v "${HERE}:/eib" "${EIB_IMAGE}" \
  build --definition-file iso-definition.yaml

ls -lh "${HERE}/kiosk-rpi.raw"
