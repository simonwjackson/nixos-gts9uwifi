# Can the bootloader of this tablet be unlocked? It runs with Android on the
# tablet, USB debugging on, and no other device on the computer. It only reads.
#
# The last line is READY TO UNLOCK, DOWNGRADE FIRST, ALREADY UNLOCKED or STOP.
refuse() {
  echo "$1" >&2
  echo STOP
  exit 1
}
prop() {
  local value
  value=$(timeout 8 adb shell getprop "$1") || return 1
  printf '%s' "${value//$'\r'/}"
}
model=$(prop ro.product.model) || refuse 'Need one tablet that allows USB debugging.'
build=$(prop ro.build.version.incremental) || refuse 'Cannot read the build.'
bootloader=$(prop ro.bootloader) || refuse 'Cannot read the bootloader version.'
ui=$(prop ro.build.version.oneui) || refuse 'Cannot read the One UI version.'
locked=$(prop ro.boot.flash.locked) || refuse 'Cannot read the lock.'
state=$(prop ro.boot.verifiedbootstate) || refuse 'Cannot read the state of verified boot.'

# X910XXS5DYJ2: the fifth character from the end is the bootloader revision.
revision=unknown
if [[ $bootloader =~ ^X910XX[US][0-9A-Z][A-Z0-9]{4}$ ]]; then revision=${bootloader: -5:1}; fi
echo "Model=$model Build=$build Bootloader=$bootloader Revision=$revision OneUI=$ui flash_locked=${locked:-unknown} verified_boot=${state:-unknown}"
# There is a model with 12 GB and one with 16 GB. TWRP needs memory for the ZIP.
memory=$(timeout 8 adb shell cat /proc/meminfo | awk '/^MemTotal:/ { print $2 }') || memory=
if [[ $memory =~ ^[0-9]+$ ]]; then echo "Memory: $((memory / 1024)) MiB"; else echo 'Memory: unknown'; fi

[ "$model" = SM-X910 ] || refuse 'This is not the SM-X910. The installer would refuse it.'
[[ $revision == [1-9A-Z] ]] || refuse 'The bootloader version does not have the form that this program knows.'
[[ $revision == [1-5] ]] || refuse "Bootloader revision $revision: Samsung removed the unlock from revision 6 on, for ever."
[ "$build" = "$bootloader" ] || refuse 'The system and the bootloader have different versions.'
if [ "$locked" = 0 ] || [ "$state" = orange ]; then
  echo 'ALREADY UNLOCKED'
  exit 0
fi
[[ $ui =~ ^[0-9]{5,6}$ ]] || refuse 'The One UI version does not have the form that this program knows.'
if [ "$ui" -ge 80000 ]; then
  echo "One UI 8 has no switch for the unlock. Install firmware with One UI 7 or older and bootloader revision $revision first. That erases the tablet."
  echo 'DOWNGRADE FIRST'
else
  echo 'READY TO UNLOCK'
fi
