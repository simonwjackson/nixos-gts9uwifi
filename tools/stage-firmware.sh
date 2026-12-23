# Take the firmware of the tablet out of the installation ZIP of the port into
# ./firmware, with the hashes in ./firmware.sha256. gts9uwifi-push-to-twrp sends it.
#
#   gts9uwifi-stage-firmware ubuntu-26.04-sm-x910-v2.1.0.zip
#
# You download that ZIP from the port's release page (docs/firmware.md). The files
# belong to Samsung and Qualcomm: never put them into Git, a cache or a public place.
umask 077
[ $# = 1 ] || stop "use: gts9uwifi-stage-firmware UBUNTU_ZIP"
[ -f "$1" ] || stop "$1 does not exist"
[ ! -e firmware ] || [ -f firmware.sha256 ] || stop "./firmware exists and this program did not make it. Use another directory"
tmp=$(mktemp -d ./firmware.XXXXXX)
trap 'rm -rf "$tmp"' EXIT

mapfile -t packages < <(unzip -Z1 "$1" | grep -E '^UPDATE/debs/ubuntu-gts9u-hardware_[^/]*_arm64\.deb$' || true)
[ "${#packages[@]}" = 1 ] || stop "$1 is not the installation ZIP of the port: it has ${#packages[@]} hardware packages"
unzip -p "$1" "${packages[0]}" > "$tmp/hardware.deb"
dpkg-deb --fsys-tarfile "$tmp/hardware.deb" | tar -x -C "$tmp" ./usr/lib/firmware
rm "$tmp/hardware.deb"
# No links in the result: the installer copies the files as they are.
cp -rL "$tmp/usr/lib/firmware" "$tmp/firmware"
python3 "$CHECK_FIRMWARE" "$tmp/firmware" "$FIRMWARE_FILES" || stop "nothing was changed"
(cd "$tmp/firmware" && find . -type f -printf '%P\0' | LC_ALL=C sort -z | xargs -0 sha256sum) > "$tmp/firmware.sha256"
rm -rf ./firmware
mv "$tmp/firmware" ./firmware
mv "$tmp/firmware.sha256" ./firmware.sha256
echo "STAGED: $(wc -l < firmware.sha256) files, $(du -sb firmware | cut -f1) bytes in ./firmware"
