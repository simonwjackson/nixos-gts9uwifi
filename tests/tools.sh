# The programs of tools/ on a tablet of files (adb/adb), with small stand-ins for
# the firmware, the key and the images. default.nix gives them that adb.
# SET_SCRIPTS has boot-set.sh and restore.sh, REMOTE is systemd-journal-remote.
set -euo pipefail
work=$(mktemp -d)
cd "$work"
export HOME=$work TABLET=$work/tablet
count=0
# check DESCRIPTION EXPECTED_CODE EXPECTED_TEXT COMMAND...
check() {
  local text=$1 code=$2 want=$3 rc=0
  shift 3
  "$@" > "$work/out" 2>&1 < /dev/null || rc=$?
  if [ "$rc" != "$code" ] || ! grep -qF -- "$want" "$work/out"; then
    echo "FAILED: $text (code $rc)"
    cat "$work/out"
    exit 1
  fi
  count=$((count + 1))
  echo "ok $text"
}
not() { if "$@"; then echo "FAILED: not $*"; exit 1; fi; }

# --- preflight
android() { # MODEL BUILD ONE_UI [BOOTLOADER [LOCKED STATE]]
  printf '%s\n' "ro.product.model=$1" "ro.build.version.incremental=$2" "ro.build.version.oneui=$3" \
    "ro.bootloader=${4:-$2}" "ro.boot.flash.locked=${5-1}" "ro.boot.verifiedbootstate=${6:-green}" > props
}
preflight() { ANDROID_PROPS=$work/props gts9uwifi-preflight; }
last_line() { [ "$(tail -n 1 out)" = "$1" ] || { cat out; exit 1; }; }
android SM-X910 X910XXS5DYJ2 80000
check 'preflight: One UI 8 on revision 5' 0 'Revision=5' preflight; last_line 'DOWNGRADE FIRST'
android SM-X910 X910XXS5CYG1 70000
check 'preflight: One UI 7 on revision 5' 0 '11264 MiB' preflight; last_line 'READY TO UNLOCK'
android SM-X910 X910XXU1BWK6 60000
check 'preflight: One UI 6 on revision 1' 0 'Revision=1' preflight; last_line 'READY TO UNLOCK'
android SM-X910 X910XXS5CYG1 70000 X910XXS5CYG1 0 orange
check 'preflight: unlocked already' 0 'flash_locked=0' preflight; last_line 'ALREADY UNLOCKED'
android SM-X910 X910XXU6FZK2 80000
check 'preflight: revision 6 can never be unlocked' 1 'Bootloader revision 6' preflight; last_line STOP
android SM-X910 X910XXUAFZK2 80000
check 'preflight: revision A can never be unlocked' 1 'Bootloader revision A' preflight; last_line STOP
android SM-X916B X916BXXU1BWK6 60000
check 'preflight: another model' 1 'not the SM-X910' preflight; last_line STOP
android SM-X910 X910XXS5CYG1 70000 X910XXU6FZK2
check 'preflight: old system on a new bootloader' 1 'Bootloader revision 6' preflight; last_line STOP
android SM-X910 X910XXS5CYG1 70000 X910XXS5DYJ2
check 'preflight: the system and the bootloader differ' 1 'different versions' preflight; last_line STOP
android SM-X910 unknown 70000
check 'preflight: a bootloader version of another form' 1 'does not have the form' preflight; last_line STOP
android SM-X910 X910XXS5CYG1 seven
check 'preflight: a One UI version of another form' 1 'One UI version does not have the form' preflight; last_line STOP
: > props
check 'preflight: no tablet' 1 'Need one tablet' preflight; last_line STOP

# --- push-to-twrp
mkdir -p firmware/qcom/sm8550
for n in 1 2 3 4 5; do head -c "3000$n" /dev/urandom > "firmware/qcom/sm8550/adsp.b0$n"; done
echo zap > firmware/qcom/a740_zap.mdt
(cd firmware && find . -type f -printf '%P\n' | LC_ALL=C sort | xargs sha256sum) > firmware.sha256
ssh-keygen -q -t ed25519 -N '' -f key
# make_zip FILE [CHANGE]: a small installer, right or wrong in one way
make_zip() {
  python3 - "$1" "${2:-}" <<'P'
import sys, zipfile
name, change = sys.argv[1:]
pieces = {"root.000": b"a" * 5000, "root.001": b"b" * 5000, "root.002": b"c" * 100}
total = sum(map(len, pieces.values()))
if change == "one-member": pieces = {"root.ext4": b"a" * total}
if change == "gap": del pieces["root.001"]
if change == "short": pieces["root.002"] = b"c" * 99
target = {"other-target": "super", "linuxroot": "linuxroot"}.get(change, "userdata")
with zipfile.ZipFile(name, "w", zipfile.ZIP_DEFLATED) as z:
    z.writestr("META-INF/com/google/android/update-binary", f"#!/sbin/sh\ntarget={target}\nroot_bytes={total}\n")
    for member in ("boot.img", "init_boot.img", "vendor_boot.img", "dtbo.img", "SHA256SUMS", "boot-set.sh", "restore.sh"):
        if change != "no-restore" or member != "restore.sh": z.writestr(member, member)
    for member, data in pieces.items(): z.writestr(member, data)
    if change == "large":
        with z.open("root.003", "w", force_zip64=True) as f:
            for _ in range(2049): f.write(bytes(1 << 20))
P
}
make_zip installer.zip
new_tablet() {
  rm -rf "$TABLET"
  mkdir -p "$TABLET"/{tmp,external_sd,proc/self,sys/class/block/sda34,dev/block/by-name,nixos/lib,data,sdcard}
  cp installer.zip "$TABLET/external_sd/"
  printf 'tmpfs %s/tmp tmpfs rw 0 0\n/dev/block/mmcblk1p1 %s/external_sd exfat rw 0 0\n' "$TABLET" "$TABLET" > "$TABLET/proc/mounts"
  printf '1 0 259:18 / %s/data rw - f2fs x rw\n2 0 259:18 /media %s/sdcard rw - f2fs x rw\n' "$TABLET" "$TABLET" > "$TABLET/proc/self/mountinfo"
  echo 259:18 > "$TABLET/sys/class/block/sda34/dev"
  printf 'MemTotal: 11534336 kB\nMemAvailable: %s kB\n' "${FREE:-9437184}" > "$TABLET/proc/meminfo"
  { head -c 1144 /dev/zero; printf TABS9U_ROOT; head -c 100 /dev/zero; } > "$TABLET/dev/block/sda34"
  ln -s "$TABLET/dev/block/sda34" "$TABLET/dev/block/by-name/userdata"
}
push() { echo | gts9uwifi-push-to-twrp installer.zip firmware "$@"; }
new_tablet
check 'push: sends the key and the firmware' 0 'READY.' push key
cmp key "$TABLET/tmp/ssh_host_ed25519_key"
diff -r firmware "$TABLET/tmp/firmware"
[ "$(stat -c %a "$TABLET/tmp/ssh_host_ed25519_key")" = 600 ]
[ ! -s "$TABLET/proc/self/mountinfo" ]
grep -q "$(cut -d' ' -f1,2 key.pub)" out
check 'push: a second run gives the same result, not a folder in a folder' 0 'READY.' push key
diff -r firmware "$TABLET/tmp/firmware"
new_tablet
check 'push: makes a host key when there is none' 0 'Made a new SSH host key' push
[ "$(stat -c %a ssh_host_ed25519_key)" = 600 ]
cmp ssh_host_ed25519_key "$TABLET/tmp/ssh_host_ed25519_key"
cp ssh_host_ed25519_key first-key
new_tablet
check 'push: keeps that key the next time' 0 'READY.' push
cmp first-key "$TABLET/tmp/ssh_host_ed25519_key"
for fault in 'absent|no single tablet in TWRP' 'android|not TWRP' 'other-recovery|not TWRP' 'other-model|not SM-X910' \
  'push-fails|could not send' 'damaged|the firmware on the tablet differs' 'lost|the firmware on the tablet differs' \
  'wrong-key|the key on the tablet differs' 'busy|userdata is still mounted'; do
  new_tablet
  FAULT=${fault%%|*} check "push stops: ${fault%%|*}" 1 "${fault#*|}" push key
  not grep -q READY out
done
new_tablet; echo short > "$TABLET/external_sd/installer.zip"
check 'push stops: another ZIP on the card' 1 'bytes, not' push key
new_tablet; rm "$TABLET/external_sd/installer.zip"
check 'push stops: no ZIP on the card' 1 "has 'no' bytes" push key
FREE=1000000 new_tablet
check 'push stops: too little free memory in TWRP' 1 'MiB of free memory in TWRP' push key
new_tablet; rm "$TABLET/adb.log" 2>/dev/null || true
echo nonsense > no-key
check 'push stops: not a key' 1 'is not a private SSH key' push no-key
ssh-keygen -q -t rsa -b 2048 -N '' -f rsa-key
check 'push stops: another type of key' 1 'is not an ed25519 key' push rsa-key
echo x >> firmware/qcom/a740_zap.mdt
check 'push stops: firmware that changed' 1 'is not what firmware.sha256 says' push key
echo zap > firmware/qcom/a740_zap.mdt
mv installer.zip good.zip
for change in 'one-member|it has no root.000' 'gap|have a gap' 'short|its installer expects' \
  'large|TWRP holds each member in memory' 'other-target|it names no target' 'no-restore|it has no restore.sh'; do
  make_zip installer.zip "${change%%|*}"
  check "push refuses a ZIP: ${change%%|*}" 1 "${change#*|}" push key
done
[ ! -e "$TABLET/adb.log" ] # every stop since then came before the tablet was touched
make_zip installer.zip linuxroot
new_tablet
check 'push: looks at the target of the ZIP' 1 'cannot see if linuxroot is mounted' push key
mv good.zip installer.zip

# --- restore
make_set() { # DIRECTORY NAME
  mkdir -p "$1"
  for f in boot init_boot vendor_boot dtbo; do echo "$2 $f" > "$1/$f.img"; done
  (cd "$1" && sha256sum -- *.img > SHA256SUMS)
}
make_set sets/boot-sets/loud loud
make_set sets/boot-sets/warm warm
echo 7.2.9-warm > sets/boot-sets/warm.release
mkdir -p sets/modules/7.2.9-warm/kernel
echo module > sets/modules/7.2.9-warm/kernel/a.ko
(cd sets/modules/7.2.9-warm && sha256sum kernel/a.ko) > sets/modules/7.2.9-warm.sha256
restore() { gts9uwifi-restore "$@"; }
card=$TABLET/external_sd/fallback
new_tablet
check 'restore: runs the script of the set on the card' 0 'WRITTEN: loud' restore sets/boot-sets/loud
cmp sets/boot-sets/loud/boot.img "$card/loud/boot.img"
cmp "$SET_SCRIPTS/restore.sh" "$card/loud/restore.sh"
[ "$(cat "$TABLET/restored")" = "$card/loud" ]
[ ! -e "$TABLET/tmp/fallback" ]
check 'restore: does not send a set twice' 0 'has the set loud already' restore sets/boot-sets/loud/
new_tablet
check 'restore: sends the modules of the kernel too' 0 'Sent the modules of 7.2.9-warm' restore sets/boot-sets/warm
cmp sets/modules/7.2.9-warm/kernel/a.ko "$TABLET/nixos/lib/modules/7.2.9-warm/kernel/a.ko"
new_tablet
FAULT=damaged check 'restore: does not flash a damaged set' 1 'Nothing was flashed' restore sets/boot-sets/loud
[ ! -e "$TABLET/restored" ]
new_tablet
FAULT=no-mount check 'restore: does not flash a kernel without its modules' 1 'Nothing was flashed' restore sets/boot-sets/warm
[ ! -e "$TABLET/restored" ]
new_tablet
FAULT=mixed check 'restore: reports a failure of the script' 1 'DO NOT REBOOT when it says MIXED' restore sets/boot-sets/loud
new_tablet
sed -i '/external_sd/d' "$TABLET/proc/mounts"
check 'restore: does not put a set into memory' 1 'the card is not mounted' restore sets/boot-sets/loud
[ ! -e "$TABLET/restored" ]
new_tablet
echo x >> sets/boot-sets/loud/dtbo.img
check 'restore stops: a damaged set' 1 'is damaged' restore sets/boot-sets/loud
check 'restore stops: not a set' 1 'has no SHA256SUMS' restore firmware
[ ! -e "$TABLET/adb.log" ]

# --- backup
backup() { gts9uwifi-backup; }
partitions() { for p in boot init_boot vendor_boot dtbo vbmeta persist efs; do echo "a $p" > "$TABLET/dev/block/by-name/$p"; done; }
new_tablet; partitions
check 'backup: copies the partitions that must be there' 0 'BACKUP COMPLETE: 7 verified images' backup
cmp backup.*/vbmeta.img "$TABLET/dev/block/by-name/vbmeta"
[ "$(stat -c %a backup.*/efs.img)" = 600 ]
mv backup.* first-backup
check 'restore: takes a backup, without its other partitions' 0 'WRITTEN: first-backup' restore first-backup
cmp first-backup/boot.img "$card/first-backup/boot.img"
[ ! -e "$card/first-backup/efs.img" ]
echo a > "$TABLET/dev/block/by-name/modemst1"
check 'backup: copies a factory partition that is there' 0 'BACKUP COMPLETE: 8 verified images' backup
grep -q 'Not on this tablet: sec_efs modemst2' out
rm -r backup.*
for fault in 'damaged|another size' 'changed|arrived damaged' 'other-model|not SM-X910' 'android|not TWRP'; do
  new_tablet; partitions
  FAULT=${fault%%|*} check "backup stops: ${fault%%|*}" 1 "${fault#*|}" backup
done
new_tablet; partitions; rm "$TABLET/dev/block/by-name/efs"
check 'backup stops: no efs' 1 'the tablet has no partition efs' backup

# --- collect-logs
collect() { gts9uwifi-collect-logs; }
new_tablet
printf '[ ABL ] BootMode = 0\nLinux version 7.2.9\ntabs9u-init: mounting /dev/sda34\nKernel panic - not syncing\n' > "$TABLET/proc/last_kmsg"
check 'logs: saves and shows the log of a failed start' 0 'Kernel panic' collect
cmp logs/tablet-*/last_kmsg "$TABLET/proc/last_kmsg"
machine=11111111111111111111111111111111 # journalctl reads only folders with such a name
nixos_logs() { # what a NixOS root has after a hang; TWRP has it mounted read-write (new_tablet)
  local n
  mkdir -p "$TABLET/nixos/var/log/journal/$machine" "$TABLET/nixos/var/lib/tabs9u/tabs9u-boot-1"
  for n in 1 2 3; do
    printf '__REALTIME_TIMESTAMP=%s\n__MONOTONIC_TIMESTAMP=%s\n_BOOT_ID=%s\n_MACHINE_ID=%s\nPRIORITY=%s\nSYSLOG_IDENTIFIER=test\nMESSAGE=journal line %s\n\n' \
      "$((1798000000000000 + n))" "$((n * 1000000))" "$machine" "$machine" "$((n + 2))" "$n"
  done | "$REMOTE" --output="$TABLET/nixos/var/log/journal/$machine/system.journal" - > /dev/null 2>&1
  touch "$TABLET/nixos/var/lib/tabs9u/panel-started"
  echo big > "$TABLET/nixos/var/lib/tabs9u/tabs9u-boot-1/boot.img"
  echo sums > "$TABLET/nixos/var/lib/tabs9u/tabs9u-boot-1/SHA256SUMS"
  rm -rf logs
}
new_tablet; nixos_logs
check 'logs: saves the journal and shows its last lines' 0 'journal line 3' collect
grep -q 'panel-started : this step did not come back' out
cmp logs/tablet-*/nixos/log/journal/$machine/system.journal "$TABLET/nixos/var/log/journal/$machine/system.journal"
[ -f logs/tablet-*/nixos/lib/tabs9u/tabs9u-boot-1/SHA256SUMS ]
[ -z "$(find logs -name '*.img' -o -name '*.tar')" ] # no boot images, no left-over archive
[ "$(cat "$TABLET/mount.log")" = "-t ext4 -o ro $TABLET/dev/block/sda34 $TABLET/tmp/nixos-root" ] # one mount, read-only
not grep -q nixos-root "$TABLET/proc/mounts" # and unmounted again
new_tablet; nixos_logs; rm -r "$TABLET/nixos/var/lib/tabs9u"
check 'logs: saves the journal without /var/lib/tabs9u' 0 'journal line 3' collect
new_tablet; nixos_logs
{ head -c 1144 /dev/zero; printf UBTS9U_UFS; head -c 100 /dev/zero; } > "$TABLET/dev/block/sda34"
check 'logs: goes on with the root of another system' 0 'There is no NixOS root' collect
[ ! -e "$TABLET/mount.log" ]
new_tablet; nixos_logs; rm "$TABLET/dev/block/by-name/userdata"
check 'logs: goes on without userdata' 0 'There is no NixOS root' collect
new_tablet; nixos_logs
FAULT=no-mount check 'logs: goes on when TWRP cannot mount it' 0 'TWRP cannot mount the NixOS root' collect
new_tablet; nixos_logs
FAULT=busy check 'logs: goes on when TWRP does not let go of it' 0 'would change RO state' collect
not grep -v -- '-o ro ' "$TABLET/mount.log"
new_tablet; nixos_logs
FAULT=becomes-rw check 'logs: reads nothing when the mount is not read-only' 0 'so it was left alone' collect
[ ! -d logs/tablet-*/nixos ]
not grep -q nixos-root "$TABLET/proc/mounts"
new_tablet
check 'logs: says so when there is no log' 0 'has no /proc/last_kmsg' collect

# --- stage-firmware
stage() { (cd staged && gts9uwifi-stage-firmware "$1"); }
mkdir staged
# A hardware package like the port's: each name of the list, .mdt files with one
# segment, and a link, which must become a file.
port_zip() { # FILE [FAULT]
  rm -rf port && mkdir -p port/deb/usr/lib/firmware port/deb/DEBIAN port/UPDATE/debs
  sed -n '/^#/d; s/ | .*//p' "$FIRMWARE_FILES" | while read -r name; do
    mkdir -p "$(dirname "port/deb/usr/lib/firmware/$name")"
    case "$name" in
      *.mdt)
        python3 - "port/deb/usr/lib/firmware/$name" <<'P'
import struct, sys
head = b"\x7fELF\x01" + bytes(23) + struct.pack("<I", 52) + bytes(10) + struct.pack("<2H", 32, 2)
segments = [struct.pack("<8I", 0, 0, 0, 0, size, 0, 0, 0) for size in (9, 0)]
open(sys.argv[1], "wb").write(head.ljust(52, b"\0") + b"".join(segments))
P
        printf 123456789 > "port/deb/usr/lib/firmware/${name%.mdt}.b00" ;;
      *) echo "$name" > "port/deb/usr/lib/firmware/$name" ;;
    esac
  done
  ln -s hmtnv20.b21 port/deb/usr/lib/firmware/qca/link
  case "${2:-}" in
    lost) rm port/deb/usr/lib/firmware/qcom/a740_sqe.fw ;;
    segment) printf 1234 > port/deb/usr/lib/firmware/qcom/sm8550/adsp.b00 ;;
  esac
  printf 'Package: ubuntu-gts9u-hardware\nVersion: 2.1.0-2\nArchitecture: arm64\nMaintainer: x\nDescription: x\n' > port/deb/DEBIAN/control
  dpkg-deb --root-owner-group -b port/deb port/UPDATE/debs/ubuntu-gts9u-hardware_2.1.0-2_arm64.deb > /dev/null
  (cd port && python3 -m zipfile -c "$work/$1" UPDATE)
}
port_zip port.zip
check 'firmware: takes it out of the ZIP of the port' 0 'STAGED:' stage ../port.zip
(cd staged/firmware && sha256sum --quiet -c ../firmware.sha256)
[ -f staged/firmware/qca/link ] && [ ! -L staged/firmware/qca/link ]
cp staged/firmware.sha256 before
port_zip lost.zip lost
check 'firmware stops: a file is missing' 1 'qcom/a740_sqe.fw is missing' stage ../lost.zip
port_zip segment.zip segment
check 'firmware stops: a segment has another size' 1 'adsp.b00 is missing or has another size than 9' stage ../segment.zip
cmp before staged/firmware.sha256
(cd staged/firmware && sha256sum --quiet -c ../firmware.sha256)
check 'firmware stops: another ZIP' 1 'is not the installation ZIP of the port' stage ../installer.zip
rm staged/firmware.sha256
check 'firmware stops: a directory that it did not make' 1 'this program did not make it' stage ../port.zip
[ -d staged/firmware ]
[ "$(ls -A staged)" = firmware ] # no working files stay
echo "tools: $count checks passed"
