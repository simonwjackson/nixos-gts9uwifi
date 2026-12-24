# When something is wrong

Three rules help most: do not restart when a message says `MIXED`, read the logs
before you start anything again, and never install a Samsung update.

## The keys

| To get | Hold |
| --- | --- |
| A black screen, from anywhere | Power and Volume Down, for about ten seconds |
| TWRP | From the black screen at once Power and Volume Up, with the cable in |
| Download Mode | From the black screen at once both volume keys, with the cable in, then Volume Up shortly |

## The screen

The panel stays black after a cold start until the display hardware has gone through
one suspend cycle. The service `tabs9u-panel` runs that cycle at each boot, with a
test mode of Linux that comes back by itself. So a black screen for a minute is
normal, and only the USB cable tells you more:

| On the computer | State | Do |
| --- | --- | --- |
| A network card `SM-X910 NixOS` | NixOS runs | `ssh root@10.42.91.1`. When the login takes the key and then waits, give it three minutes |
| A serial port `tabs9u rescue shell` | `/init` found a fault | Open `/dev/ttyACM0` with 115200 baud, for example with `picocom` |
| Nothing | Linux stopped earlier, or the port is in host mode | Plug the cable in again, wait a minute, then [read the logs](#logs) |

If SSH works and the screen stays black, look at `journalctl -b -u tabs9u-panel`.
`tabs9u-panel-cycle` runs the cycle once more by hand.

The rescue shell gives root without a password, which TWRP does too. All storage is
read-only there until you type `blockdev --setrw`. `dmesg | grep tabs9u-init` has the
reason why it stopped.

## A step that hangs

The panel cycle, the start of the audio DSP and, with linux-perpetua, the start of
Wi-Fi, the cameras and the sensors can hang the tablet. Before each one the system
writes a file `/var/lib/tabs9u/NAME-started` and removes it when the step comes back. If
the file is still there at the next start, that step is left out and the rest of the
system starts. To try it again, remove the file and restart. A restart that you ask for
in the middle of a step does not count as a hang.

A sleep that hangs works in a similar way: the tablet restarts, and sleep is off after it
until you [turn it on again](sleep.md#after-a-hang).

## A trial start

A new kernel or system can start and then hang. Then somebody must hold the keys. The
trial guard makes the next restart end in TWRP instead, where `adb` answers over the
cable. Before you restart into a system that has never run:

```sh
touch /var/lib/tabs9u/trial
reboot
```

Early in that start the system asks Samsung's bootloader for the recovery. Five minutes
later it takes that back, when SSH runs and the root can be written, and removes the
file. If not, it asks again every five minutes. So a crash, a reset or a restart by hand in the first five minutes ends in TWRP.
There you go back to the old system ([below](#go-back-to-an-older-system)).

It does not help when the kernel dies before the first services, or when the tablet
hangs and nothing restarts it. Then you need the keys.

The guard uses byte 0 of the partition `param`: `02` starts TWRP at each start, also
after a power-off, until the byte is `00` again. On one tablet this worked many times
without hands. `tabs9u-param-boot` does it by hand and writes nothing but that byte:

```sh
tabs9u-param-boot recovery && reboot   # TWRP
tabs9u-param-boot normal               # and back
tabs9u-param-boot show
```

From TWRP, write the byte back before you restart into NixOS:

```sh
dd if=/dev/zero of=/dev/block/by-name/param bs=1 count=1 conv=notrunc && sync
```

TWRP has a second flag of its own, `boot-recovery` in the partition `misc`, and clears it
some time after it has started. If you restart before that, the tablet comes back to
TWRP. Wait until this prints 0:

```sh
dd if=/dev/block/by-name/misc bs=32 count=1 2>/dev/null | tr -d '\0' | wc -c
```

## Logs

Each Linux start writes over the last kernel log. So go straight to TWRP:

```sh
nix run github:simonwjackson/nixos-gts9uwifi#collect-logs
```

It saves the log of the bootloader and of the last Linux (`/proc/last_kmsg`), and the
journal of NixOS, in `logs/`. It changes nothing on the tablet.

| What the log ends with | Meaning |
| --- | --- |
| Only lines of the bootloader | Linux did not start, or stopped before its first drivers |
| `tabs9u-init: ...` | `/init` ran. The text says what it did last |
| `tabs9u-init: starting /nix/store/...` | NixOS started. Look at the journal |

## Go back to an older system

On the running tablet, take the number of a generation from
`nix-env -p /nix/var/nix/profiles/system --list-generations`:

```sh
nix-env -p /nix/var/nix/profiles/system --switch-generation N
/nix/var/nix/profiles/system/bin/switch-to-configuration boot
reboot
```

When the tablet does not start, two things must change together in TWRP, because a
system has modules for one kernel only:

1. The boot partitions. In a terminal of TWRP or with `adb shell`, run
   `bash DIRECTORY/restore.sh` for a saved set. The installer saves one on the card as
   `/external_sd/tabs9u-boot-TIME`. The hook saves them on the root, in
   `/var/lib/tabs9u`.
2. The profile. Mount the root and point `nix/var/nix/profiles/system` to the link of
   the generation whose `tabs9u-images/SHA256SUMS` has the same hashes.

If only the system changed and not the kernel, step 2 is enough.

## Write a boot set from the computer

```sh
nix run github:simonwjackson/nixos-gts9uwifi#restore -- DIRECTORY
```

The directory is a backup, a saved set or one of the sets below. The tablet is in
TWRP with the card mounted, or it runs NixOS and you add `--ssh ADDRESS`. The script
of the set checks the model, `vbmeta` and every hash, and reads back what it wrote. On
a running system it takes the model from `/var/lib/tabs9u/model`.

`nix build github:simonwjackson/nixos-gts9uwifi#boot-sets` gives sets that start the
system on the root and answer one question each. For linux-perpetua it is
`boot-sets-perpetua` ([perpetua](perpetua.md#when-it-does-not-start)).

| Set | Question |
| --- | --- |
| `boot-sets/port` | Are the images of the flake good? These are the normal ones |
| `boot-sets/port-loud` | Which service stops the start? Everything goes to the kernel log |
| `boot-sets/port-no-cycle` | Is it the panel cycle? The screen stays black, the rest must work |

## The hook stopped

A switch that cannot write the boot partitions ends with `STOPPED.` and one of these:

| Message | Do |
| --- | --- |
| `The boot set was not changed.` or `previous set restored` | Run the `nix-env ... --switch-generation N` command that it prints, before you restart |
| `MIXED BOOT SET. DO NOT REBOOT.` | Run the `restore.sh` command that it prints, then the `nix-env` command |

When the reason is *the bootloader does not report the model*, add the file with the
model from TWRP ([install](install.md#when-the-switch-says-that-it-does-not-know-the-model)).
`restore.sh` on the running system has the same check, and a set that was saved before
the file was known refuses there. In TWRP it works.

A write that did not end leaves the file `unfinished` beside the saved sets. Every
later run says `MIXED` until a complete set is written. Do not delete the file.

## Back to Android

Write Samsung's firmware with Odin in Download Mode, as in
[install](install.md#2-only-with-one-ui-8-go-back-to-one-ui-7). The partition table
has not changed, so leave *Re-Partition* off. The firmware must have the bootloader
revision of your tablet. The tripped Knox stays, and so does what the installation
erased.
