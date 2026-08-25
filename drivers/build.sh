#!/usr/bin/env bash
# builds the three out-of-tree pieces the DM display needs, against the exact
# kernel of the image. Outputs to ./out: ili9881d.ko, goodix_ts.ko,
# reTerminal-DM.dtbo
#
# KVER must match `uname -r` of the target image (without -default suffix in
# the package version). Repos/credentials come from the export described in
# ../kiwi/README.md.
set -euo pipefail

KVER="${KVER:-6.12.0-160000.37.1}"
SEEED_COMMIT="${SEEED_COMMIT:-d8370e5919f809e0f91afa2a2349535714676385}"
HERE="$(cd "$(dirname "$0")" && pwd)"
ZYPP="${HERE}/../kiwi/zypp"

mkdir -p "${HERE}/out"
if [ ! -d "${HERE}/seeed-src" ]; then
  git clone --depth 50 https://github.com/Seeed-Studio/seeed-linux-dtoverlays "${HERE}/seeed-src"
  git -C "${HERE}/seeed-src" checkout "${SEEED_COMMIT}"
  # third-party code: pinned on purpose, read the diff before bumping
fi

podman run --rm \
  -v "${ZYPP}/repos.d:/seed:ro" \
  -v "${ZYPP}/credentials.d:/etc/zypp/credentials.d:ro" \
  -v "${HERE}/seeed-src:/src" \
  -v "${HERE}/out:/out" \
  registry.suse.com/bci/bci-base:16.0 bash -c "
set -e
cp /seed/*.repo /etc/zypp/repos.d/ && sed -i '/^service=/d' /etc/zypp/repos.d/*.repo
zypper -n --gpg-auto-import-keys refresh >/dev/null
# gawk is not optional, the arm64 Makefile needs it (see ../notes.md)
zypper -n in --no-recommends gcc make dtc gawk \
  kernel-default-devel-${KVER} kernel-source-${KVER}
KOBJ=/usr/src/linux-obj/aarch64/default
KSRC=\$(ls -d /usr/src/linux-6.12* | grep -v obj | head -1)

make -C \$KOBJ M=/src/modules/ili9881d modules
cp /src/modules/ili9881d/ili9881d.ko /out/

# goodix is mainline but the SLM kernel doesn't ship it, so build it OOT
# from the SUSE kernel sources (module name is goodix_ts since ~5.16)
mkdir -p /tmp/goodix
cp \$KSRC/drivers/input/touchscreen/goodix.c \
   \$KSRC/drivers/input/touchscreen/goodix.h \
   \$KSRC/drivers/input/touchscreen/goodix_fwupload.c /tmp/goodix/
printf 'obj-m := goodix_ts.o\ngoodix_ts-y := goodix.o goodix_fwupload.o\n' > /tmp/goodix/Makefile
make -C \$KOBJ M=/tmp/goodix modules
cp /tmp/goodix/goodix_ts.ko /out/

cpp -nostdinc -I \$KSRC/include -I /src/include -undef -x assembler-with-cpp \
  /src/overlays/rpi/reTerminal-DM-overlay.dts /tmp/overlay.pre.dts
dtc -@ -I dts -O dtb -o /out/reTerminal-DM.dtbo /tmp/overlay.pre.dts
ls -la /out/
"
