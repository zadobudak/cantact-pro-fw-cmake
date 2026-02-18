#!/bin/bash
# Requires: arm-none-eabi-gcc in PATH and ARMGCC_DIR set to the toolchain root.
# Example: ARMGCC_DIR=/usr bash armgcc/build_release.sh
#          (when arm-none-eabi-gcc lives at /usr/bin/arm-none-eabi-gcc)

# Exit on error
set -e

if [ -z "$ARMGCC_DIR" ]; then
    # Auto-detect: find the prefix that contains bin/arm-none-eabi-gcc
    GCC_BIN=$(which arm-none-eabi-gcc 2>/dev/null)
    if [ -n "$GCC_BIN" ]; then
        export ARMGCC_DIR="$(dirname "$(dirname "$GCC_BIN")")"
        echo "Auto-detected ARMGCC_DIR=$ARMGCC_DIR"
    else
        echo "ERROR: arm-none-eabi-gcc not found. Install it or set ARMGCC_DIR."
        exit 1
    fi
fi

# Get the directory where the script is located
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
PROJECT_DIR="$( cd "$SCRIPT_DIR/.." && pwd )"

echo "Building CANtact Pro Firmware (Release)..."
echo "Project directory: $PROJECT_DIR"

# Configure CMake
cmake -DCMAKE_BUILD_TYPE=release \
      -DCMAKE_TOOLCHAIN_FILE="${PROJECT_DIR}/sdk/tools/cmake_toolchain_files/armgcc.cmake" \
      -G "Unix Makefiles" \
      -S "$PROJECT_DIR" \
      -B "$PROJECT_DIR/build/release"

# Build
cmake --build "$PROJECT_DIR/build/release" -j$(nproc)

echo ""
echo "Build complete!"
echo "Output: $PROJECT_DIR/build/release/firmware.bin"
