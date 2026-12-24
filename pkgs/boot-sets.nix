# Boot sets as finished folders, with the modules of their kernel. In TWRP or on
# the running tablet `bash boot-sets/NAME/restore.sh` writes one. From a computer:
# nix run .#restore -- RESULT/boot-sets/NAME (../docs/recovery.md).
#
# All sets of one kernel start the same system, the one of the root filesystem.
# Each set differs from the main one in vendor_boot (the kernel command line) or
# in boot, and answers one question after a start that failed.
{
  pkgs,
  name,
  kernel,
  # Name of a set = its images. `main` names the one for daily use.
  main,
  sets,
}:
let
  release = kernel.modDirVersion;
in
pkgs.runCommand name { } (
  ''
    mkdir -p $out/boot-sets $out/modules
    cp -r ${kernel}/lib/modules/${release} $out/modules/
    (cd $out/modules/${release}; find . -type f -printf '%P\0' | LC_ALL=C sort -z | xargs -0 sha256sum) \
      > $out/modules/${release}.sha256
  ''
  + pkgs.lib.concatStrings (
    pkgs.lib.mapAttrsToList (name: images: ''
      set=$out/boot-sets/${name}
      mkdir $set
      # Two packs of the same ramdisk differ in its file times, so take one.
      cp ${sets.${main}}/{init_boot,dtbo}.img ${images}/{boot,vendor_boot}.img $set/
      cp ${../device/boot-set.sh} $set/boot-set.sh
      cp ${../device/restore.sh} $set/restore.sh
      (cd $set; sha256sum boot.img init_boot.img vendor_boot.img dtbo.img boot-set.sh restore.sh > SHA256SUMS)
      echo ${release} > $set.release
      cmp $set/boot.img ${sets.${main}}/boot.img || cmp $set/vendor_boot.img ${sets.${main}}/vendor_boot.img
    '') sets
  )
  + ''
    say() { echo "$*" >&2; }
    . ${../device/boot-set.sh}
    for set in $out/boot-sets/*/; do check_set "$set"; done
  ''
)
