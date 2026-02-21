# CANtact Pro Firmware - CMake Build

This is the CMake-based build system for the CANtact Pro firmware, migrated from MCUXpresso IDE to use the NXP SDK 25.06.00 with CMake.

## Features

- **Dual CAN-FD channels** using MCAN controllers
- **USB interface** using GS_USB protocol (compatible with Linux SocketCAN)
- **CMake build system** - no IDE dependency
- **ARM GCC toolchain** - standard embedded toolchain

## Hardware

- **MCU:** NXP LPC54616J512 (Cortex-M4, 180MHz)
- **Flash:** 512KB
- **RAM:** 192KB
- **CAN:** Dual MCAN controllers with CAN-FD support
- **USB:** High-speed USB 2.0 device (LPCIP3511HS)

## Prerequisites

- ARM GCC toolchain (`arm-none-eabi-gcc`)
- CMake 3.10 or newer
- Make or Ninja build system
- NXP SDK 25.06.00 for LPC54616J512 (in parent directory)

## Building

### Debug Build

```bash
cd cantact-pro-fw-cmake
./armgcc/build_debug.sh
```

Output: `build/debug/firmware.bin`

### Release Build

```bash
cd cantact-pro-fw-cmake
./armgcc/build_release.sh
```

Output: `build/release/firmware.bin`

## Project Structure

```
cantact-pro-fw-cmake/
├── CMakeLists.txt              # Main build configuration
├── armgcc/
│   ├── flags.cmake             # Compiler/linker flags
│   ├── config.cmake            # SDK component selection
│   ├── build_debug.sh          # Debug build script
│   └── build_release.sh        # Release build script
├── source/                     # Application code
│   ├── main.c                  # Main application
│   ├── can.c/h                 # CAN driver wrapper
│   ├── gpio.c/h                # GPIO control
│   ├── usb_device_descriptor.c # USB descriptors
│   └── usb_device_config.h     # USB configuration
├── board/                      # Board support package
│   ├── pin_mux.c/h             # Pin multiplexing
│   ├── clock_config.c/h        # Clock configuration
│   ├── board.c/h               # Board initialization
│   └── peripherals.c/h         # Peripheral setup
└── usb_gs_usb/                 # GS_USB class driver
    ├── gs_usb_class.c/h        # GS_USB implementation
    └── gs_usb.h                # GS_USB protocol definitions
```

## Flashing

Use your preferred flashing tool:

### Using pyOCD
```bash
pyocd flash -t lpc54616 build/debug/firmware.bin
```

### Using J-Link
```bash
JLinkExe -device LPC54616J512 -if SWD -speed 4000 -autoconnect 1
loadbin build/debug/firmware.bin 0x0
r
g
exit
```

## Memory Layout

- **Flash:** 0x00000000 - 0x0007FFFF (512KB)
- **RAM:** 0x20000000 - 0x2002FFFF (192KB)
- **USB RAM:** 0x40100000 (8KB dedicated)

## SDK Integration

This project uses the NXP MCUXpresso SDK 25.06.00 with the following components:

- CMSIS Core for Cortex-M4
- MCAN driver for CAN-FD support
- USB device stack with IP3511HS controller driver
- Clock, Power, Reset, and GPIO drivers
- Operating System Abstraction (OSA) - bare metal mode

The SDK is referenced from `../SDK_25_06_00_LPC54616J512/`.

## License

See original project license.

## References

- [GS_USB Protocol](https://github.com/linux-can/can-utils)
- [CANtact Project](https://github.com/normaldotcom/cantact-fw)
- [NXP LPC54616 Product Page](https://www.nxp.com/products/processors-and-microcontrollers/arm-microcontrollers/general-purpose-mcus/lpc5400-cortex-m4/lpc546xx-54s6xx-high-performance-microcontrollers-with-ethernet-and-usb-high-speed-otg-on-chip-fs-phy:LPC546XX)
