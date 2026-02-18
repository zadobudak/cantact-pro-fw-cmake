#!/bin/bash
# vendor_sdk.sh - Copies only the SDK files needed to build cantact-pro-fw
# Run this from the cantact-pro-fw-cmake/ directory with the full SDK alongside:
#   cd cantact-pro-fw-cmake && bash vendor_sdk.sh
#
# Source SDK is expected at ../SDK_25_06_00_LPC54616J512 (relative to this script).
# Output goes into sdk/ inside this directory.

set -e

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
SRC="$( cd "$SCRIPT_DIR/../SDK_25_06_00_LPC54616J512" && pwd )"
DST="$SCRIPT_DIR/sdk"

if [ ! -d "$SRC" ]; then
    echo "ERROR: SDK not found at $SRC"
    echo "Please place the SDK at ../SDK_25_06_00_LPC54616J512 relative to this script."
    exit 1
fi

echo "Vendoring SDK from: $SRC"
echo "Destination:        $DST"
echo ""

rm -rf "$DST"
mkdir -p "$DST"

# ---- CMSIS Core headers (Cortex-M4 register definitions, intrinsics) ----
echo "[1/6] CMSIS/Core/Include..."
mkdir -p "$DST/CMSIS/Core"
cp -r "$SRC/CMSIS/Core/Include" "$DST/CMSIS/Core/"

# ---- Components used by OSA and debug console ----
echo "[2/6] components/lists, osa, uart..."
mkdir -p "$DST/components"
cp -r "$SRC/components/lists" "$DST/components/"
cp -r "$SRC/components/osa"   "$DST/components/"
cp -r "$SRC/components/uart"  "$DST/components/"

# ---- LPC54616 device (headers, drivers, startup, linker script) ----
# Skip: cmsis_drivers/, mcuxpresso/, project_template/, template/
echo "[3/6] devices/LPC54616/..."
mkdir -p "$DST/devices/LPC54616"

# Root-level device files (.c, .h, .cmake)
cp "$SRC/devices/LPC54616/"*.c     "$DST/devices/LPC54616/" 2>/dev/null || true
cp "$SRC/devices/LPC54616/"*.h     "$DST/devices/LPC54616/" 2>/dev/null || true
cp "$SRC/devices/LPC54616/"*.cmake "$DST/devices/LPC54616/" 2>/dev/null || true

# Subdirectories we actually need
for subdir in drivers gcc periph utilities; do
    cp -r "$SRC/devices/LPC54616/$subdir" "$DST/devices/LPC54616/"
done

# ---- USB device middleware (device stack only, no host/PD) ----
echo "[4/6] middleware/usb (device only)..."
mkdir -p "$DST/middleware/usb"

# USB config headers (device/ip3511hs only)
mkdir -p "$DST/middleware/usb/config/device/ip3511hs"
cp "$SRC/middleware/usb/config/device/ip3511hs/"* "$DST/middleware/usb/config/device/ip3511hs/"

# USB common include headers
cp -r "$SRC/middleware/usb/include" "$DST/middleware/usb/"

# USB device stack source + class framework
cp -r "$SRC/middleware/usb/device" "$DST/middleware/usb/"

# Only the cmake module files actually consumed by config.cmake
for f in \
    middleware_usb_common_header.cmake \
    middleware_usb_device_common_header.cmake \
    middleware_usb_device_controller_driver.cmake \
    middleware_usb_device_ip3511hs.cmake \
    middleware_usb_device_ip3511hs_config_header.cmake \
    middleware_usb_device_stack.cmake; do
    cp "$SRC/middleware/usb/$f" "$DST/middleware/usb/"
done

# ---- CMake toolchain files ----
echo "[5/6] tools/cmake_toolchain_files..."
mkdir -p "$DST/tools/cmake_toolchain_files"
cp "$SRC/tools/cmake_toolchain_files/armgcc.cmake"      "$DST/tools/cmake_toolchain_files/"
cp "$SRC/tools/cmake_toolchain_files/mcux_config.cmake" "$DST/tools/cmake_toolchain_files/"

echo "[6/6] Done."
echo ""
du -sh "$DST"
echo "Vendored SDK is ready at: $DST"
