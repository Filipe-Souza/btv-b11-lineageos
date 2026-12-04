#!/usr/bin/env bash
# Fetch the host tools into local/tools without root (Debian/Ubuntu x86_64):
#   - khadas/utils: Amlogic `update` USB tool and `aml_image_v2_packer`
#   - libusb-0.1-4: runtime library the `update` binary needs
#   - device-tree-compiler (+ libfdt1): only if `dtc` is not already installed
#   - brotli: only if not already installed (needed for the shareable burn image)
set -euo pipefail
. "$(dirname "$0")/env.sh"
mkdir -p "$B11_TOOLS" && cd "$B11_TOOLS"

[ -d khadas-utils ] || git clone --depth 1 https://github.com/khadas/utils.git khadas-utils

if [ ! -e libusb-compat/usr/lib/x86_64-linux-gnu/libusb-0.1.so.4 ]; then
  mkdir -p libusb-compat && (cd libusb-compat && apt download libusb-0.1-4 && dpkg-deb -x libusb-0.1-4_*.deb .)
fi

if ! command -v dtc >/dev/null && [ ! -x dtc-local/usr/bin/dtc ]; then
  mkdir -p dtc-local && (cd dtc-local && apt download device-tree-compiler libfdt1 && for d in *.deb; do dpkg-deb -x "$d" .; done)
fi

if ! command -v brotli >/dev/null && [ ! -x brotli-local/usr/bin/brotli ]; then
  mkdir -p brotli-local && (cd brotli-local && apt download brotli && dpkg-deb -x brotli_*.deb .)
fi

. "$B11_ROOT/scripts/env.sh"
"$UPDATE" 2>&1 | head -1
"$DTC" --version
command -v zip unzip python3 >/dev/null || echo "WARNING: zip, unzip and python3 are also required"
echo "tools ready in $B11_TOOLS"
