#!/bin/bash

# Exit on error
set -e

# Get the directory where the script is located
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
PROJECT_DIR="$( cd "$SCRIPT_DIR/.." && pwd )"

echo "Building CANtact Pro Firmware (Release)..."
echo "Project directory: $PROJECT_DIR"

# Configure CMake
cmake -DCMAKE_BUILD_TYPE=release \
      -DCMAKE_TOOLCHAIN_FILE="${PROJECT_DIR}/../SDK_25_06_00_LPC54616J512/tools/cmake_toolchain_files/armgcc.cmake" \
      -G "Unix Makefiles" \
      -S "$PROJECT_DIR" \
      -B "$PROJECT_DIR/build/release"

# Build
cmake --build "$PROJECT_DIR/build/release" -j$(nproc)

echo ""
echo "Build complete!"
echo "Output: $PROJECT_DIR/build/release/firmware.bin"
