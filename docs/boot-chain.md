# Boot chain

```
power on -> Samsung's bootloader (ABL), unlocked
  -> checks vbmeta: verification is off (flags 2)
  -> boot:        the kernel, with a device tree behind it
     vendor_boot: device tree, kernel command line, bootconfig
     init_boot:   a ramdisk with BusyBox and /init
     dtbo:        on purpose not a device tree table
  -> /init: finds the filesystem TABS9U_ROOT and starts
     /nix/var/nix/profiles/system
  -> NixOS, without an initrd of its own
```

The tablet has one set of boot partitions. There are no slots A and B, and
Samsung's bootloader has no `fastboot boot`, so there is no test start. TWRP lives in
`recovery` and starts whatever is in the four partitions.

## The four partitions

All images have Android's boot header version 4.

| Partition | Bytes | Contents |
| --- | ---: | --- |
| `boot` | 100663296 | `Image.gz` and the device tree behind it |
| `init_boot` | 8388608 | the ramdisk, LZ4 in the legacy format |
| `vendor_boot` | 100663296 | the device tree that ABL uses, the command line, bootconfig |
| `dtbo` | 16777216 | a file that is not a device tree table, so that ABL applies no overlay |

Besides these four, the installer writes the root (`userdata` or `linuxroot`), and
nothing here writes any other partition. `vbmeta` (131072 bytes) must have flags 2
before you install. Only the bootloader can write it, so you flash it once with Odin
([install](install.md)). The installer and the switch hook read it and stop when the
flags are different.

## The device tree must stay

ABL resets the tablet when it gets a device tree with another structure, before
Linux can write a log. One device tree has started on the hardware. Its sha256 is
`613b3bb7729d55d1c60aaeda348a098163b79aed1efbf24cdcc582ff0d58ccc4`, and the boot
images do not build with another one. Do not change that hash to make a build pass.

linux-perpetua needs a newer tree. It gets the proven one from ABL like the port's
kernel, and then replaces it by the tree inside the kernel (`ARM64_FDT_HANDOFF`).
From ABL's tree it takes the memory map, the reserved memory and the ramdisk. The
word `tabs9u.handoff` on the command line turns this on, and without it the same
kernel runs on ABL's tree ([perpetua](perpetua.md)).

## The command line is in vendor_boot

`boot.kernelParams` has **no effect** on this tablet, and neither have options that
set it, such as `boot.consoleLogLevel`. The command line is part of the boot images
([pkgs/boot-images](../pkgs/boot-images/default.nix)). It is the port's, with these
changes: the label of the root, more kernel messages and no splash screen, because
the kernel log is the only witness of a start with a black screen.

## /init

[device/init](../device/init) looks for up to 60 seconds for one ext4 filesystem with
the label `TABS9U_ROOT` on `userdata` or `linuxroot`. It follows the system profile
and starts that system, so one set of images starts every generation with the same
kernel. When something is wrong it opens a root shell on the USB cable
([recovery](recovery.md)).

It mounts the root twice. After a power cut in the middle of the growth of the
filesystem the new size is only in the journal, and the first mount replays it.

## What a switch writes

`nixos-rebuild switch` and `boot` run [device/switch-hook.sh](../device/switch-hook.sh):

1. It checks [the model](#which-model-is-this), `vbmeta`, the sizes of the partitions,
   that nothing uses them, and the hashes of the new images.
2. It compares the four partitions with the new images. When they are the same it
   writes nothing. Most switches end here, because the images only change with the
   kernel.
3. It copies the current four partitions to `/var/lib/tabs9u/tabs9u-boot-TIME/`,
   with a `restore.sh` that writes them back. It keeps three of these sets.
4. It writes each image that differs and reads it back. When that fails it writes the
   old set again.

A system starts only with the modules of its own kernel. So when the hook fails, it
prints the command that puts the system profile back. Run that command before you
restart. [recovery](recovery.md#the-hook-stopped) explains the messages.

The installer in TWRP uses the same code ([device/boot-set.sh](../device/boot-set.sh)).

## Which model is this

Only the bootloader knows. It writes the model into the bootconfig, and TWRP shows it
as `ro.boot.em.model`. Linux should show it in `/proc/bootconfig`, but on a real tablet
that file is empty, with both kernels:

```
Failed to parse bootconfig: Value is redefined at 191.
```

One key is there twice: `vendor_boot` has the first 128 bytes, and the second one is in
what the bootloader adds behind them. Linux then drops the whole bootconfig. The model
is not on the kernel command line either.

So the installer, which runs in TWRP and refuses every other model, writes the model
into `/var/lib/tabs9u/model` on the new root. The switch hook and `restore.sh` take the
bootconfig, then the command line, then that file. When the bootloader does report a
model, it wins. The device tree never counts: it is ours, and it says `gts9uwifi` on
every tablet that starts it.
