# After a start that failed: go to TWRP and run this before you flash or start
# anything. The next Linux writes over the kernel log. It changes no file on the
# tablet, and puts everything in logs/tablet-TIME in the current directory.
#
# /proc/last_kmsg has the log of the bootloader (lines with ABL) and of the last
# Linux. The journal of NixOS has what came after `tabs9u-init: starting ...`.
# Everything streams to this computer: nothing large stays in the tablet's memory.
umask 077
require_twrp
dir=logs/tablet-$(date +%Y%m%dT%H%M%S)
mkdir -p "$dir"
for file in /proc/last_kmsg /tmp/recovery.log /proc/bootconfig /proc/cmdline /proc/mounts; do
  timeout 120 adb exec-out "cat $file 2>/dev/null" > "$dir/$(basename "$file")" || true
done
timeout 60 adb exec-out dmesg > "$dir/twrp-dmesg" || true
timeout 60 adb exec-out 'cd /sys/fs/pstore 2>/dev/null && tar -c . 2>/dev/null' > "$dir/pstore.tar" || true
timeout 30 adb exec-out 'ls -la /external_sd; cat /external_sd/unfinished' > "$dir/card" 2>&1 || true
# The journal, and /var/lib/tabs9u without its boot images. Read-only, and never otherwise.
# `ro` still replays the journal of ext4, and it must: without that the last half minute
# before a hang is missing. exec-out mixes error text into the data, so that goes away.
code=0
mount_nixos_root ro > "$dir/mount" 2>&1 || code=$?
case "$code" in
  0)
    if tablet_sh "grep -q ' $nixos_root ext4 ro[, ]' /proc/mounts"; then
      timeout 600 adb exec-out "cd $nixos_root/var && tar -c --exclude '*.img' log/journal lib/tabs9u 2>/dev/null" > "$dir/nixos.tar" || true
    else
      echo "TWRP did not mount the NixOS root read-only, so it was left alone."
    fi
    tablet_sh "umount $nixos_root" || echo "UNMOUNT $nixos_root ON THE TABLET BY HAND" >&2 ;;
  3) echo "There is no NixOS root on the tablet, so there is no journal." ;;
  *) echo "TWRP cannot mount the NixOS root, so there is no journal: $(tail -n 1 "$dir/mount")" ;;
esac
find "$dir" -type f -size 0 -delete
if [ -s "$dir/nixos.tar" ]; then
  mkdir "$dir/nixos"
  tar -x -C "$dir/nixos" -f "$dir/nixos.tar" || echo "The archive from the tablet is not complete; using what arrived."
  rm "$dir/nixos.tar"
fi
ls -la "$dir"
if [ -s "$dir/last_kmsg" ]; then
  echo "--- bootloader"
  grep -a 'ABL' "$dir/last_kmsg" | tail -n 15 || true
  echo "--- init"
  grep -aE 'tabs9u-init|Linux version' "$dir/last_kmsg" | tail -n 15 || true
  echo "--- panic and errors"
  grep -aiE 'panic|Oops|BUG:|Unable to handle|watchdog bite' "$dir/last_kmsg" | tail -n 10 || true
  echo "--- end"
  tail -n 15 "$dir/last_kmsg"
else
  echo "TWRP has no /proc/last_kmsg: Linux or the bootloader left no log."
fi
if [ -d "$dir/nixos/log/journal" ]; then
  show=(journalctl -D "$dir/nixos/log/journal" -b -o short-monotonic --no-pager)
  echo "--- NixOS: warnings and errors of the last start"
  "${show[@]}" -p warning -n 25 2>&1 || true
  echo "--- NixOS: the last lines of the last start (all: ${show[*]})"
  "${show[@]}" -n 40 2>&1 || true
fi
hung=$(find "$dir/nixos/lib/tabs9u" -name '*-started' -printf '%f ' 2>/dev/null) || true
if [ -n "$hung" ]; then
  echo "$hung: this step did not come back, and the next start leaves it out. Start again and use USB."
fi
echo "Saved in $dir. It has the names of your networks and more. Read it before you give it to somebody."
