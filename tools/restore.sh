# Write a boot set to the tablet: boot, init_boot, vendor_boot and dtbo.
#
#   gts9uwifi-restore DIRECTORY [--ssh ADDRESS]
#
# DIRECTORY has the four images and SHA256SUMS: a backup.* of gts9uwifi-backup, a
# boot set of `nix build .#boot-sets`, or a saved set from the card. The tablet is
# in TWRP with the microSD card mounted, or runs NixOS at ADDRESS.
#
# On the tablet the restore.sh of the set does the work. It checks the model, the
# hashes, vbmeta and the sizes, and reads each write back. This does not reboot.
# The set must belong to the system in the root filesystem.
if [ $# = 1 ]; then
  address=
elif [ $# = 3 ] && [ "$2" = --ssh ]; then
  address=$3
else
  stop "use: gts9uwifi-restore DIRECTORY [--ssh ADDRESS]"
fi
source=$(readlink -f "$1") || stop "$1 does not exist"
[ -f "$source/SHA256SUMS" ] || stop "$1 is not a boot set: it has no SHA256SUMS"
name=$(basename "$source")
[[ $name =~ ^[A-Za-z0-9._-]+$ ]] || stop "the name $name has characters that the shell of the tablet reads"

# A complete set, also from a backup, which has no scripts and more partitions.
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
set=$work/$name
mkdir "$set"
for file in boot.img init_boot.img vendor_boot.img dtbo.img; do
  grep -E "^[0-9a-f]{64}  $file\$" "$source/SHA256SUMS" >> "$set/SHA256SUMS" || stop "$1/SHA256SUMS has no $file"
  ln -s "$source/$file" "$set/$file"
done
(cd "$set" && sha256sum --quiet -c SHA256SUMS) || stop "$1 is damaged"
cp --no-preserve=mode "$SET_SCRIPTS"/{boot-set.sh,restore.sh} "$set/"
(cd "$set" && sha256sum boot-set.sh restore.sh >> SHA256SUMS)

# Result of `nix build .#boot-sets`: the modules of the kernel are beside the sets.
release='' modules=$source/../../modules
if [ -f "$source.release" ]; then
  release=$(cat "$source.release")
  [ -d "$modules/$release" ] || stop "there are no modules of $release in $modules"
fi

if [ -n "$address" ]; then
  tablet() { ssh "root@$address" "$1"; }
  send() { tar -c -h -C "$1" . | tablet "mkdir -p $2 && tar -x --no-same-owner -C $2"; }
  root='' target=/var/lib/tabs9u/fallback/$name
  tablet 'grep -Fxzq samsung,gts9uwifi /proc/device-tree/compatible' || stop "$address is not the tablet"
else
  require_twrp
  tablet() { tablet_sh "$1"; }
  # adb puts a folder inside the target when the target exists, and copies links
  # as links.
  send() {
    rm -rf "$work/send" && cp -rL --reflink=auto "$1" "$work/send" &&
      tablet_sh "mkdir -p ${2%/*}; rm -rf $2" && timeout 900 adb push "$work/send" "$2" > /dev/null
  }
  root=$nixos_root target=/external_sd/fallback/$name
  # Never to /tmp: that is the memory of the tablet, and a set has 216 MiB.
  tablet_sh 'grep -q " /external_sd " /proc/mounts' || stop "the card is not mounted. In TWRP: Mount > Micro SD card"
fi

if tablet "cd $target 2>/dev/null && sha256sum -c SHA256SUMS > /dev/null 2>&1 && cat SHA256SUMS" | tr -d '\r' | cmp -s - "$set/SHA256SUMS"; then
  echo "The tablet has the set $name already."
else
  tablet "rm -rf $target"
  send "$set" "$target" || stop "sending stopped. Nothing was flashed"
  tablet "cd $target && sha256sum -c SHA256SUMS" > /dev/null || stop "the set arrived damaged. Nothing was flashed"
  echo "Sent $name."
fi

if [ -n "$release" ]; then
  # NixOS looks for the modules of a release that it does not have in /lib/modules.
  if [ -n "$root" ]; then
    mount_nixos_root rw || stop "cannot mount the NixOS root. Nothing was flashed"
    trap 'rm -rf "$work"; tablet "sync; umount $root" || echo "UNMOUNT $root ON THE TABLET BY HAND" >&2' EXIT
  fi
  tablet "rm -rf $root/lib/modules/$release"
  send "$modules/$release" "$root/lib/modules/$release" || stop "sending the modules stopped. Nothing was flashed"
  tablet "cd $root/lib/modules/$release && find . -type f | sed 's|^\./||' | sort | xargs sha256sum" | tr -d '\r' |
    LC_ALL=C sort -k2 | cmp - <(LC_ALL=C sort -k2 "$modules/$release.sha256") || stop "the modules arrived damaged. Nothing was flashed"
  echo "Sent the modules of $release."
  if [ -n "$root" ]; then
    trap 'rm -rf "$work"' EXIT
    tablet "sync; umount $root" || stop "cannot unmount $root on the tablet. Nothing was flashed"
  fi
fi

tablet "bash $target/restore.sh" || stop "restore.sh stopped; read its last line. DO NOT REBOOT when it says MIXED"
echo "WRITTEN: $name. Reboot by hand."
