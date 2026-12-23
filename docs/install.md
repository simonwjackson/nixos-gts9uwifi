# Install

> [!CAUTION]
> Nobody has done this on a tablet yet. The steps in TWRP, the installer and the
> complete start ran in a virtual tablet, which has no Samsung bootloader, no panel
> and no Samsung hardware. See [Not proven](#not-proven).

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
*Re-Partition* off. This erases the tablet. Then do step 1 again, still without
Wi-Fi.

## 3. Unlock the bootloader

1. Turn on *OEM unlocking* in the developer options. When it is not there, connect to
   Wi-Fi and sign in to a Samsung account, and refuse every update that Android
   offers. Samsung can hide the switch for up to seven days. Disconnect Wi-Fi again.
2. Enter Download Mode as above, but on the first page hold Volume Up **long** and
   confirm. The tablet erases itself.
3. Set Android up without Wi-Fi again. *OEM unlocking* must be on and grey now.

The port's author describes this in
[issue 3](https://github.com/agcarbajo/ubuntu-galaxy-tab-s9-ultra/issues/3), and
[Whitehat Hardware](https://ports.whitehathardware.com/tab-s9/) explains the
revisions.

## 4. TWRP and vbmeta

Android must not start between these steps, because it puts Samsung's recovery back.
If it starts, begin this step again.

1. Make a file for Odin from the `vbmeta.img` in the port's ZIP:

   ```sh
   unzip ubuntu-26.04-sm-x910-v2.1.0.zip vbmeta.img
   tar --format=ustar -cf vbmeta.tar vbmeta.img
   ```

2. In Download Mode write `TWRP-gts9u-V2.tar` in Odin's slot AP, with *Auto Reboot*
   off.
3. Hold Power and Volume Down until the screen is black. At once hold both volume
   keys, with the cable in, and you are in Download Mode again. Write `vbmeta.tar` in
   the slot AP.
4. Hold Power and Volume Down until the screen is black, then at once Power and
   Volume Up, with the cable in. TWRP starts. Keep the system read-only when it asks.

A `vbmeta` with verification off makes Android erase its data at its next start.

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

## Not proven

| What | State |
| --- | --- |
| Every step on this page with a real tablet | Not done |
| That the bootloader starts these images | They have the same format, device tree and packer as the port's, which start |
| The panel, USB, Wi-Fi, Bluetooth and sound on NixOS | The drivers are the port's. The services that start them ran only in the virtual tablet or not at all |
| A tablet with 16 GB of memory, or one that is split | Not tried |
| Going back to an older kernel on the tablet | The hook changed the kernel in both directions in the virtual tablet |
| The complete start in the virtual tablet | Passed for the example system with both kernels ([contributing](contributing.md#the-virtual-tablet)) |
