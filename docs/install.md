# Install

> [!CAUTION]
> One person has done this, on one SM-X910 with 12 GB of memory, on 2026-12-23: back
> to One UI 7, the unlock, TWRP, the installer and the first start. The system was the
> author's own, with the kernels and the installer scripts of this repository. A system
> made from this repository alone has only run in the virtual tablet. See
> [Not proven](#not-proven).

Read the whole page first. These three facts cannot be undone:

- Step 2 or 3 and step 8 **erase everything** on the tablet.
- Unlocking the bootloader trips Samsung Knox **for ever**. Samsung Pay, Secure
  Folder and apps that check Knox will not work again, also with Android.
- Bootloader revision 6 and higher has no unlock. A Samsung update that brings
  revision 6 burns a fuse, and then this tablet can **never** run another system.
  Refuse every update, and never lock the bootloader again.

## What you need

| What | Where from |
| --- | --- |
| A Galaxy Tab S9 Ultra **Wi-Fi**, SM-X910, bootloader revision 1 to 5 | The 5G model SM-X916 does not work |
| TWRP V2 for this tablet, as `.tar` | [rainbowdashh/android_device_samsung_gts9u](https://github.com/rainbowdashh/android_device_samsung_gts9u/releases/tag/V2) |
| `vbmeta.img` with verification off, and the firmware | the ZIP of the [port's release v2.1.0](https://github.com/agcarbajo/ubuntu-galaxy-tab-s9-ultra/releases/tag/v2.1.0) |
| Odin, which writes files in Samsung's Download Mode | Samsung does not publish it. People use Odin on Windows, `odin4` on Linux, or Heimdall for single partitions. This flake has none of them, so check where yours comes from |
| Samsung's own firmware for your model and region, with the same bootloader revision | SamFrew, SamFW and SamMobile have copies. You need it as the way back, and for step 2 with One UI 8 |
| A microSD card with one exFAT partition | It needs room for the installer ZIP and 230 MB. The installer takes nothing else: no sideload, no USB stick |
| A USB-C data cable, and an x86_64 computer with Nix | The computer also needs an aarch64 builder for the small parts of the system |

The tools below run as `nix run github:simonwjackson/nixos-gts9uwifi#NAME`. Unplug
all other phones and tablets while you use them.

## 1. Look at the tablet

Set Android up without Wi-Fi and without a screen lock. A screen lock also locks
Download Mode. Turn off the automatic download in *Settings > Software update*. Tap
the build number in *About tablet > Software information* seven times, and turn on
*USB debugging* in the developer options. Then connect the tablet:

```sh
nix run github:simonwjackson/nixos-gts9uwifi#preflight
```

| Last line | Do |
| --- | --- |
| `READY TO UNLOCK` | go to step 3 |
| `DOWNGRADE FIRST` | One UI 8 has no switch for the unlock. Do step 2 |
| `ALREADY UNLOCKED` | go to step 4 |
| `STOP` | read the line above it. Bootloader revision 6 or higher is the end |

Compare it with the number that the hardware itself shows. Switch the tablet off,
hold both volume keys, plug the cable in, and press Volume Up shortly. In the small
text of Download Mode, `RP SWREV: B5` is revision 5.

## 2. Only with One UI 8: go back to One UI 7

Install Samsung firmware with One UI 7 and **the same bootloader revision** with
Odin. For revision 5 in the United States that is `X910XXS5CYG1`. Use the files BL,
AP and CSC. (`HOME_CSC` keeps your data, which does not work across this step.) Leave
*Re-Partition* off. This erases the tablet.

On Linux `odin4` does the same. On one tablet it took less than five minutes. Start it
with the tablet in Download Mode, and do not touch the cable until it ends:

```sh
odin4 -b BL_X910XXS5CYG1*.tar.md5 -a AP_X910XXS5CYG1*.tar.md5 -s CSC_OXM*.tar.md5
```

Then do step 1 again, still without Wi-Fi.

## 3. Unlock the bootloader

1. Turn on *OEM unlocking* in the developer options. When it is not there,
   [let the tablet ask Samsung](#when-oem-unlocking-is-not-there) first.
2. Enter Download Mode as above, but on the first page hold Volume Up **long** and
   confirm. The tablet erases itself.
3. Set Android up without Wi-Fi again, with *USB debugging* on. *OEM unlocking* must be
   on and grey now.
4. The erase also put the state of Knox Guard back to `Prenormal`, and then the tablet
   takes no other recovery. So let it ask Samsung once more, as below, before step 4.

### When OEM unlocking is not there

Samsung hides the switch while the state of Knox Guard is `Prenormal`. The state
changes only when the tablet has been online. That is the dangerous moment: **one
update to revision 6 locks this tablet for ever.** So turn both update programs off
before you connect it:

```sh
adb shell pm disable-user --user 0 com.wssyncmldm
adb shell pm disable-user --user 0 com.sec.android.soagent
adb shell pm list packages -d     # must list both. If not, stay offline
adb shell getprop knox.kg.state   # Prenormal
```

Connect to Wi-Fi, repeat the last command until it says `Checking`, and disconnect
Wi-Fi again. Refuse every update that Android offers.

This is what **one tablet** did: the state changed 20 to 27 seconds after it came
online, without a Samsung account. Other people had to sign in to a Samsung account, or
to wait for up to seven days.

The port's author describes this in
[issue 3](https://github.com/agcarbajo/ubuntu-galaxy-tab-s9-ultra/issues/3), and
[Whitehat Hardware](https://ports.whitehathardware.com/tab-s9/) explains the
revisions.

## 4. TWRP and vbmeta

Android must not start before TWRP has, because it puts Samsung's recovery back. So
both files go in one run, and you catch the restart after it. If Android starts, begin
this step again.

1. Put `recovery.img` from the TWRP download and `vbmeta.img` from the port's ZIP into
   one file:

   ```sh
   tar -xf TWRP-gts9u-V2.tar recovery.img
   unzip ubuntu-26.04-sm-x910-v2.1.0.zip vbmeta.img
   tar --format=ustar -cf twrp-vbmeta.tar recovery.img vbmeta.img
   ```

2. Enter Download Mode with a short Volume Up, and write the file:

   | Program | Do |
   | --- | --- |
   | `odin4` on Linux | Put one finger on Power and one on Volume Up. Then run `odin4 -a twrp-vbmeta.tar`. `odin4` 1.2.1 restarts the tablet when it ends, **also without `--reboot`** |
   | Odin on Windows | Choose the file in the slot AP and turn *Auto Reboot* off. When it ends, hold Power and Volume Down until the screen is black |

3. When the screen is black, hold Power and Volume Up at once, with the cable in. Hold
   them through the notice about the bootloader until TWRP starts. Keep the system
   read-only when it asks.

The way with `odin4` worked on a real tablet. Two runs of it, one for each file, did
not: Android started in between and TWRP was gone. Nobody has tried the way with
Windows here.

A `vbmeta` with verification off makes Android erase its data at its next start.

Two things about this TWRP look like faults and are none:

- It turns its screen off after a short time, also while it works. A short press of
  Power wakes it.
- It reports the model SM-X710 on every tablet of this family. The tools and the
  installer here read the model from the bootloader (`ro.boot.em.model`), and that is
  SM-X910.

## 5. Back up

```sh
nix run github:simonwjackson/nixos-gts9uwifi#backup
```

It copies the boot partitions, and the partitions that the factory wrote for your
tablet alone, for example `efs` with its network addresses. No Samsung firmware
brings those back. Keep a second copy on another computer.

## 6. Configure and build

```nix
{
  inputs.nixos-gts9uwifi.url = "github:simonwjackson/nixos-gts9uwifi";
  # With this nixpkgs the kernels are the tested ones (docs/tracking.md).
  inputs.nixpkgs.follows = "nixos-gts9uwifi/nixpkgs";

  outputs = { nixpkgs, nixos-gts9uwifi, ... }: {
    nixosConfigurations.tablet = nixpkgs.lib.nixosSystem {
      modules = [
        nixos-gts9uwifi.nixosModules.default
        ./configuration.nix # start from examples/configuration.nix
      ];
    };
  };
}
```

Put your public SSH key into the configuration. Then build the installer ZIP and
test it:

```sh
nix build .#nixosConfigurations.tablet.config.system.build.gts9uwifi.installer -o installer.zip
nix run github:simonwjackson/nixos-gts9uwifi#test-zip -- installer.zip
```

The last line of the test must start with `PASS`. TWRP's `unzip` holds a whole member
of a ZIP in memory, so the test reads the ZIP with that program under a limit of
1 GiB. It needs a computer with systemd.

This ZIP erases `userdata`, which is Android's data. A tablet that somebody has split
for the port has a partition `linuxroot` too. For that one build
`installerLinuxroot`, which erases `linuxroot` and leaves Android's data alone, but
still replaces the four boot partitions.

## 7. Send the files

`installer.zip` is a link into the Nix store. Copy the file behind it to the top of
the microSD card, and get the firmware ([firmware](firmware.md)):

```sh
cp -L installer.zip gts9uwifi.zip
cp gts9uwifi.zip /run/media/you/CARD/
nix run github:simonwjackson/nixos-gts9uwifi#stage-firmware -- ubuntu-26.04-sm-x910-v2.1.0.zip
```

Put the card into the tablet. In TWRP choose *Mount* and tick *Micro SD card*. Then:

```sh
nix run github:simonwjackson/nixos-gts9uwifi#push-to-twrp -- gts9uwifi.zip firmware
```

`push-to-twrp` puts the firmware and an SSH host key into the memory of TWRP, and
checks the ZIP on the card, the free memory and the target. It makes the key
`ssh_host_ed25519_key` when you do not give one. The tablet keeps that key, so you
can tell it from another computer. The last lines are `READY` and what to do next.

## 8. Install

In TWRP choose *Install*, the file on the card, and swipe. **This erases the target
without another question.** Before the first write it checks the model, the card, the
target, `vbmeta`, the boot partitions, the key, the firmware and every hash in the
ZIP. The screen can stand still for several minutes while it writes and reads back.

`Installed. The new boot set is complete.` means that you may restart. After an
error it says `STOPPED while ...` and two facts:

| Boot set | Do |
| --- | --- |
| `The boot set was not changed.` or `previous set restored` | see the next table |
| `The tablet has the new boot set.` or `The new boot set is complete.` | see the next table |
| `MIXED BOOT SET. DO NOT REBOOT.` | Stay in TWRP. Install the same ZIP again, or run the command that it prints |

| Target | Do |
| --- | --- |
| `... was not erased.` | The old system is still there. Correct the reason and install again |
| `... is already erased` | Stay in TWRP, correct the reason and install the same ZIP again |

A restart is safe only when the target was not erased and the boot set is not mixed.

Keep the directory `tabs9u-boot-TIME` on the card. It has the boot partitions from
before the installation.

## 9. The first start

The screen shows the notice about the unlocked bootloader, then Samsung's logo, and
then it is **black for a while**. Watch the USB cable: after about a minute the
computer has a new network card with the name `SM-X910 NixOS`.

```sh
ssh root@10.42.91.1
```

When your computer gets no address by itself, give it `10.42.91.2/24`. Then look at
the system:

```sh
systemctl --failed
systemctl status tabs9u-panel tabs9u-grow tabs9u-adsp
nmcli --ask device wifi connect "NAME"
```

`tabs9u-grow` enlarges the root to the whole partition, which takes some minutes.
Sound starts 90 seconds after the boot. If nothing answers after five minutes, go to
[recovery](recovery.md).

## Updates

The tablet should not build its own system, because a kernel is too much for it.
Build on a computer:

```sh
nixos-rebuild boot --flake .#tablet --target-host root@tablet
```

and restart when it is done. The tablet has no boot menu. A switch writes the four
boot partitions only when the kernel changed ([boot-chain](boot-chain.md#what-a-switch-writes)).

### When the switch says that it does not know the model

Before it writes, the switch checks that this is an SM-X910. The running system cannot
ask the bootloader for that, so the installer leaves the answer in
`/var/lib/tabs9u/model`. An installer from before 2026-12-24 did not, and then every
switch to another kernel stops with *the bootloader does not report the model*.

Add the file from TWRP, which can ask. Restart into TWRP, connect the cable, run
`adb shell` on the computer, and type there:

```sh
getprop ro.boot.em.model        # must say SM-X910. If not, stop here
umount /sdcard; umount /data    # an error here is no problem
mkdir -p /tmp/root
mount -t ext4 /dev/block/by-name/userdata /tmp/root    # linuxroot on a split tablet
mkdir -p /tmp/root/var/lib/tabs9u
getprop ro.boot.em.model > /tmp/root/var/lib/tabs9u/model
cat /tmp/root/var/lib/tabs9u/model
umount /tmp/root
```

Then start NixOS, update this flake and switch again. Do not write the file on a tablet
whose model you have not checked in this way: the check is there because boot images
for the SM-X910 can stop another model.

## Not proven

| What | State |
| --- | --- |
| An installation made from this repository alone, on a tablet | Not done. The tablet has the author's system, with the same kernels, boot images and installer scripts |
| That these steps work on a second tablet | Not known. What Knox Guard and the unlock do can differ |
| Odin on Windows | Not tried |
| Display, touch, pen and keyboard cover | The drivers find them. Nobody has written down yet that they work |
| Bluetooth | The controller is there. No device was paired |
| A cold start of linux-perpetua | Not tested. It started from the running 7.2.9 system |
| A tablet with 16 GB of memory, or one that is split | Not tried |
| A switch to another kernel with the file `/var/lib/tabs9u/model` | Passed in the tests with a tablet of plain files, not on the tablet |
| The complete start in the virtual tablet | Passed for the example system with both kernels ([contributing](contributing.md#the-virtual-tablet)) |
