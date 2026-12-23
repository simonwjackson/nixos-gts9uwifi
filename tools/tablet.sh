# The start of each tool (default.nix puts it there): the tablet over adb.
stop() {
  echo "STOP: $*" >&2
  exit 1
}

# One command line for the shell of TWRP. adb gives its exit code back.
tablet_sh() { timeout "${ADB_LIMIT:-900}" adb shell "$1"; }
tablet_prop() { timeout 10 adb shell getprop "$1" | tr -d '\r'; }

require_twrp() {
  local state
  state=$(timeout 15 adb get-state 2>&1 | tr -d '\r') || true
  case "$state" in
    recovery) ;;
    device) stop "the tablet runs Android or a system, not TWRP" ;;
    *) stop "no single tablet in TWRP over adb (adb says: ${state:-nothing}). Check the cable and unplug other devices" ;;
  esac
  [[ $(tablet_prop ro.twrp.version) =~ ^[0-9] ]] || stop "this recovery is not TWRP"
  # Not ro.product.model: this TWRP reports SM-X710 there on every tablet.
  [ "$(tablet_prop ro.boot.em.model)" = SM-X910 ] || stop "this tablet is '$(tablet_prop ro.boot.em.model)', not SM-X910"
}

# In TWRP: mount the NixOS root (known by its label) at $nixos_root. $1 = ro or rw.
# Returns 3 when there is none (Android's or another system), and 4 when there is
# one that TWRP cannot mount. TWRP mounts userdata itself, read-write and at two
# paths, and Linux refuses ro beside rw, so those mounts go first.
nixos_root=/tmp/nixos-root
mount_nixos_root() {
  tablet_sh "mkdir -p $nixos_root; umount $nixos_root 2>/dev/null; for name in userdata linuxroot; do
    node=\$(readlink -f /dev/block/by-name/\$name) && [ -e \"\$node\" ] || continue
    [ \"\$(dd if=\$node bs=1 skip=1144 count=11 2>/dev/null)\" = TABS9U_ROOT ] || continue
    id=\$(cat /sys/class/block/\${node##*/}/dev)
    for path in \$(awk -v id=\"\$id\" '\$3 == id { print \$5 }' /proc/self/mountinfo); do umount \"\$path\"; done
    mount -t ext4 -o $1 \$node $nixos_root || exit 4
    exit 0; done; exit 3"
}
