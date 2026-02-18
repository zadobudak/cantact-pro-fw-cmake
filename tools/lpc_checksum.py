#!/usr/bin/env python3
"""
Patch LPC vector table checksum for NXP LPC54616 (and compatible LPC MCUs).

The LPC boot ROM requires a valid checksum at offset 0x1C (vector table entry 7).
The checksum is the 2's complement of the sum of entries 0-6, making the total
sum of entries 0-7 equal to zero.

Usage: python3 lpc_checksum.py <firmware.bin>
"""
import struct
import sys


def patch_checksum(binary_path):
    with open(binary_path, 'r+b') as f:
        data = f.read(28)
        if len(data) < 28:
            print(f"Error: binary too small ({len(data)} bytes)", file=sys.stderr)
            sys.exit(1)

        vectors = struct.unpack('<7I', data)
        checksum = (0 - sum(vectors)) & 0xFFFFFFFF

        f.seek(0x1C)
        f.write(struct.pack('<I', checksum))

    print(f"LPC checksum patched at offset 0x1C: 0x{checksum:08X}")


if __name__ == '__main__':
    if len(sys.argv) != 2:
        print(f"Usage: {sys.argv[0]} <firmware.bin>", file=sys.stderr)
        sys.exit(1)
    patch_checksum(sys.argv[1])
