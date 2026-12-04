#!/usr/bin/env bash
# Download the upstream files this port is built from and check their SHA-256.
# Nothing from these projects is redistributed in this repository.
set -euo pipefail
. "$(dirname "$0")/env.sh"
mkdir -p "$B11_UPSTREAM" && cd "$B11_UPSTREAM"

X96=https://github.com/danielhuici/android_device_shenzhen_amedia_x96air_p2/releases/download/v1
GAPPS=https://github.com/MindTheGapps/15.0.0-arm-ATV/releases/download/MindTheGapps-15.0.0-arm-ATV-20261128_212350

fetch() { # url sha256
  local f; f="$(basename "$1")"
  [ -f "$f" ] || curl -fL -C - -o "$f" "$1"
  echo "$2  $f" | sha256sum -c -
}

fetch "$X96/$INSTALL_IMG" 9edd058847a945837acf35e2b2505af52efe1350050778df1f63cfe84287fdcf
fetch "$X96/$ROM_ZIP"     47a07b06dde5295a14366fc4d8befeb4b24ecd5dac97f671b28607caa436446f
fetch "$GAPPS/$GAPPS_ZIP" ce5a5728da92072e630688382d8be72b28eeb0eb8bc5bbfae58e57da474fa289
echo "upstream files ready in $B11_UPSTREAM"
