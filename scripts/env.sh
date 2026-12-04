# Source this file: . scripts/env.sh
# Paths shared by every script. Everything large, private or third-party lives under local/ (git-ignored).
B11_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
B11_LOCAL="${B11_LOCAL:-$B11_ROOT/local}"
B11_TOOLS="$B11_LOCAL/tools"
B11_UPSTREAM="$B11_LOCAL/upstream"   # downloaded ROM files (scripts/fetch-upstream.sh)
B11_WORK="$B11_LOCAL/work"           # unpacked intermediates
B11_OUT="$B11_LOCAL/out"             # built images and zips
B11_BACKUP="$B11_LOCAL/backup"       # partition dumps of YOUR box: private, never share

# Amlogic USB tools from https://github.com/khadas/utils (scripts/setup-tools.sh)
UPDATE="$B11_TOOLS/khadas-utils/aml-flash-tool/tools/linux-x86/update"
PACKER="$B11_TOOLS/khadas-utils/aml-flash-tool/tools/linux-x86/aml_image_v2_packer"
# `update` is a 32-bit-era binary linked against libusb-0.1; dtc may not be installed system-wide.
DTC="$(command -v dtc || echo "$B11_TOOLS/dtc-local/usr/bin/dtc")"
BROTLI="$(command -v brotli || echo "$B11_TOOLS/brotli-local/usr/bin/brotli")"
export LD_LIBRARY_PATH="$B11_TOOLS/libusb-compat/usr/lib/x86_64-linux-gnu:$B11_TOOLS/dtc-local/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

ROM_ZIP="lineage-22.2-20260611-UNOFFICIAL-x96air_p2.zip"
INSTALL_IMG="aml_install_package.img"
GAPPS_ZIP="MindTheGapps-15.0.0-arm-ATV-minimal-20261128_212528.zip"   # the Android TV variant; the phone variant's Play Store refuses to run
export B11_ROOT B11_LOCAL B11_TOOLS B11_UPSTREAM B11_WORK B11_OUT B11_BACKUP UPDATE PACKER DTC BROTLI ROM_ZIP INSTALL_IMG GAPPS_ZIP
