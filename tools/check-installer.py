"""Say why an installer ZIP must not go to the tablet, or print the size of its
largest member.

Usage: check-installer.py INSTALLER.zip

It reads the list of the ZIP and the installer script, not the root.
gts9uwifi-test-zip reads everything.
"""

import re
import sys
import zipfile

# TWRP's unzip holds a whole member in memory before it writes the first byte.
LIMIT = 2 << 30
SCRIPT = "META-INF/com/google/android/update-binary"
MEMBERS = ("boot.img", "init_boot.img", "vendor_boot.img", "dtbo.img", "SHA256SUMS", "boot-set.sh", "restore.sh", SCRIPT)


def main():
    name = sys.argv[1]

    def refuse(text):
        sys.exit(f"DO NOT USE {name}: {text}")

    try:
        archive = zipfile.ZipFile(name)
    except (OSError, zipfile.BadZipFile) as error:
        refuse(f"it is not a readable ZIP ({error})")
    size = {i.filename: i.file_size for i in archive.infolist()}
    for member in MEMBERS:
        if member not in size:
            refuse(f"it has no {member}")
    script = archive.read(SCRIPT).decode()
    if not re.search(r"^target=(userdata|linuxroot)$", script, re.M):
        refuse("it names no target")
    pieces = sorted(n for n in size if re.fullmatch(r"root\.\d+", n))
    if not pieces:
        refuse("it has no root.000")
    if [int(n[5:]) for n in pieces] != list(range(len(pieces))):
        refuse(f"the pieces of its root have a gap: {pieces[0]} to {pieces[-1]}, {len(pieces)} pieces")
    large = max(size, key=size.get)
    if size[large] > LIMIT:
        refuse(f"{large} has {size[large] / 2**30:.1f} GiB. TWRP holds each member in memory; the limit here is {LIMIT >> 30} GiB")
    total = sum(size[n] for n in pieces)
    told = re.search(r"^root_bytes=(\d+)$", script, re.M)
    if not told or int(told[1]) != total:
        refuse(f"its pieces have {total} bytes, but its installer expects {told[1] if told else 'nothing'}")
    print(size[large])


main()
