# In TWRP: copy the boot partitions, and the partitions that the factory wrote for
# this one tablet, to a new folder backup.* in the current directory, and compare
# each copy with the tablet. No stock firmware brings the factory ones back. It
# only reads the tablet.
umask 077
require_twrp
required='boot init_boot vendor_boot dtbo vbmeta persist efs'
if_present='sec_efs modemst1 modemst2 fsg fsc secdata devinfo steady ssd'
names=$(timeout 10 adb shell ls /dev/block/by-name | tr -d '\r') || names=
dir=$(mktemp -d ./backup.XXXXXXXX)
echo "$dir"
absent='' count=0
for p in $required $if_present; do
  if ! grep -qx "$p" <<<"$names"; then
    case " $required " in *" $p "*) stop "the tablet has no partition $p. The backup in $dir is not complete" ;; esac
    absent="$absent $p"
    continue
  fi
  b=/dev/block/by-name/$p
  n=$(timeout 10 adb shell blockdev --getsize64 "$b" | tr -d '\r') || n=
  [[ $n =~ ^[1-9][0-9]*$ ]] || stop "cannot read the size of $p. The backup in $dir is not complete"
  timeout 180 adb exec-out cat "$b" > "$dir/$p.img" || stop "cannot read $p. The backup in $dir is not complete"
  [ "$(stat -c%s "$dir/$p.img")" = "$n" ] || stop "$p arrived with another size. The backup in $dir is not complete"
  h=$(timeout 180 adb shell sha256sum "$b")
  printf '%s  %s.img\n' "${h%% *}" "$p" >> "$dir/SHA256SUMS"
  (cd "$dir" && tail -n 1 SHA256SUMS | sha256sum -c -) || stop "$p arrived damaged. The backup in $dir is not complete"
  count=$((count + 1))
done
(cd "$dir" && sha256sum --quiet -c SHA256SUMS) || stop "the backup in $dir is damaged"
[ -z "$absent" ] || echo "Not on this tablet:$absent"
echo "BACKUP COMPLETE: $count verified images in $dir"
echo "It is private: it has the identity of this tablet. Keep a second copy on another computer."
