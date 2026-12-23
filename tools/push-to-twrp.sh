# Before the installer ZIP: put the SSH host key and the firmware in /tmp of the
# tablet in TWRP, compare each file, look at the ZIP on the card and free the
# target partition. /tmp is memory: this writes nothing to the storage, and a
# restart of TWRP empties it.
#
#   gts9uwifi-push-to-twrp ZIP FIRMWARE_DIR [HOST_KEY]
#
# ZIP is the file that you copied to the top of the microSD card, under the same
# name. FIRMWARE_DIR comes from gts9uwifi-stage-firmware. HOST_KEY is the private
# SSH key that the tablet will have, by default ./ssh_host_ed25519_key. When it
# does not exist, this makes one.
[ $# = 2 ] || [ $# = 3 ] || stop "use: gts9uwifi-push-to-twrp ZIP FIRMWARE_DIR [HOST_KEY]"
zip=$1 firmware=${2%/} key=${3:-./ssh_host_ed25519_key}
name=$(basename "$zip")
[ -f "$zip" ] || stop "$zip does not exist"
[ -d "$firmware" ] || stop "there is no directory $firmware. Run gts9uwifi-stage-firmware"
largest=$(python3 "$CHECK_INSTALLER" "$zip") || stop "nothing was sent"
target=$(unzip -p "$zip" META-INF/com/google/android/update-binary | sed -n 's/^target=//p')

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
hashes() { (cd "$1" && find . -type f -printf '%P\0' | LC_ALL=C sort -z | xargs -0 -r sha256sum); }
hashes "$firmware" > "$work/firmware"
[ -s "$work/firmware" ] || stop "$firmware is empty"
if [ -f "$firmware.sha256" ]; then
  cmp -s "$firmware.sha256" "$work/firmware" || stop "$firmware is not what $firmware.sha256 says. Run gts9uwifi-stage-firmware again"
fi
if [ ! -e "$key" ]; then
  (umask 077 && ssh-keygen -q -t ed25519 -N '' -C gts9uwifi -f "$key")
  echo "Made a new SSH host key for the tablet: $key. It is private. Keep it for the next installation."
fi
public=$(ssh-keygen -y -P '' -f "$key" 2>/dev/null) || stop "$key is not a private SSH key without a password"
[[ $public == ssh-ed25519\ * ]] || stop "$key is not an ed25519 key"

start=$SECONDS
require_twrp
tablet_sh "awk '\$2 == \"/tmp\" && \$3 == \"tmpfs\" { ok = 1 } END { exit !ok }' /proc/mounts" || stop "/tmp of this TWRP is not memory"
# `adb push DIR TARGET` puts DIR inside TARGET when that exists, so remove it first.
tablet_sh 'rm -rf /tmp/firmware /tmp/ssh_host_ed25519_key'
adb push "$firmware" /tmp/firmware > /dev/null || stop "adb could not send the firmware"
adb push "$key" /tmp/ssh_host_ed25519_key > /dev/null || stop "adb could not send the key"
tablet_sh 'chmod 600 /tmp/ssh_host_ed25519_key'
echo "Sent in $((SECONDS - start)) s. Comparing."
tablet_sh "cd /tmp/firmware && find . -type f | sed 's|^\./||' | sort | xargs sha256sum" | tr -d '\r' | LC_ALL=C sort -k2 > "$work/arrived"
LC_ALL=C sort -k2 "$work/firmware" | diff - "$work/arrived" || stop "the firmware on the tablet differs (< here, > tablet). Run this again"
[ "$(tablet_sh 'sha256sum /tmp/ssh_host_ed25519_key' | cut -d' ' -f1)" = "$(sha256sum "$key" | cut -d' ' -f1)" ] ||
  stop "the key on the tablet differs. Run this again"
echo "OK: $(wc -l < "$work/firmware") firmware files and the host key are in /tmp of the tablet."

size=$(tablet_sh "stat -c %s '/external_sd/$name' 2>/dev/null" | tr -d '\r') || true
[ "$size" = "$(stat -Lc %s "$zip")" ] ||
  stop "/external_sd/$name has '${size:-no}' bytes, not $(stat -Lc %s "$zip"). In TWRP: Mount > Micro SD card. Is the right card in the tablet?"
# The unzip of TWRP holds each member in memory. 1 GiB is for the rest.
need=$((largest / 1024 + 1024 * 1024))
have=$(tablet_sh "awk '/^MemAvailable:/ { print \$2 }' /proc/meminfo" | tr -d '\r') || have=
[[ $have =~ ^[0-9]+$ ]] || stop "cannot read the free memory of the tablet"
[ "$have" -ge "$need" ] ||
  stop "$name needs $((need / 1024)) MiB of free memory in TWRP, and there are $((have / 1024)) MiB. Restart TWRP and try again"
free=$(tablet_sh "df -k /external_sd | awk 'END { print \$4 }'" | tr -d '\r') || free=
[[ $free =~ ^[0-9]+$ ]] && [ "$free" -ge $((230 * 1024)) ] ||
  stop "the card needs 230 MiB free for the backup of the boot set (it has ${free:-?} KiB)"
echo "OK: the card has $name, and room for the backup of the boot set."

echo "In TWRP now: Install > Select Storage > Micro SD card > OK. Do not choose a file yet."
read -r -p "Press Enter when that is done: " _
tablet_sh 'umount /sdcard 2>/dev/null; umount /data 2>/dev/null; true'
used=$(tablet_sh "node=\$(readlink -f /dev/block/by-name/$target) && id=\$(cat /sys/class/block/\${node##*/}/dev) && awk -v id=\"\$id\" '\$3 == id { print \$5 }' /proc/self/mountinfo" | tr -d '\r') ||
  stop "cannot see if $target is mounted"
[ -z "$used" ] || stop "$target is still mounted at: $used"
echo "The tablet will have this SSH host key: $public"
echo "READY. Do not restart TWRP: that empties /tmp."
echo "Next, on the tablet: choose $name and swipe. This ERASES $target."
