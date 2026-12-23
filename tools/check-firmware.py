"""Check that a directory has every firmware file of the tablet.

Usage: check-firmware.py FIRMWARE LIST    (LIST = firmware-files.txt)
"""

import struct
import sys
from pathlib import Path

errors = []


def segments(mdt):
    """Yield (number, size) of each segment that an .mdt file lists."""
    data = mdt.read_bytes()
    if data[:4] != b"\x7fELF":
        errors.append(f"{mdt.name} is not an ELF header")
        return
    wide = data[4] == 2
    offset = struct.unpack_from("<Q", data, 32)[0] if wide else struct.unpack_from("<I", data, 28)[0]
    size, count = struct.unpack_from("<2H", data, 54 if wide else 42)
    for number in range(count):
        entry = offset + number * size
        yield number, struct.unpack_from("<Q", data, entry + 32)[0] if wide else struct.unpack_from("<I", data, entry + 16)[0]


def main():
    firmware = Path(sys.argv[1])
    lines = [line for line in Path(sys.argv[2]).read_text().splitlines() if line and not line.startswith("#")]
    for name, user in (line.split(" | ") for line in lines):
        file = firmware / name
        if not file.is_file() or file.is_symlink() or not file.stat().st_size:
            errors.append(f"{name} is missing ({user})")
            continue
        note = ""
        if name.endswith(".mdt"):
            need = {number: size for number, size in segments(file) if size}
            for number, size in need.items():
                part = file.with_suffix(f".b{number:02d}")
                if not part.is_file() or part.stat().st_size != size:
                    errors.append(f"{part.name} is missing or has another size than {size}")
            note = f", {len(need)} segments"
        print(f"ok {name}{note} ({user})")
    if errors:
        sys.exit("\n".join(["THE FIRMWARE IS NOT COMPLETE:"] + errors))


main()
