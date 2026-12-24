<p align="center">
  <img src=".github/logo.svg" alt="" width="110">
</p>

<h1 align="center">nixos-gts9uwifi</h1>

<p align="center">NixOS on the Samsung Galaxy Tab S9 Ultra Wi-Fi.</p>

<p align="center">
  <a href="https://github.com/simonwjackson/nixos-gts9uwifi/actions/workflows/check.yml"><img src="https://img.shields.io/github/actions/workflow/status/simonwjackson/nixos-gts9uwifi/check.yml?branch=main&label=check" alt="check"></a>
  <img src="https://img.shields.io/badge/NixOS-unstable-5277c3?logo=nixos&logoColor=white" alt="NixOS unstable">
  <img src="https://img.shields.io/badge/device-SM--X910-d7262d" alt="device SM-X910">
  <img src="https://img.shields.io/badge/SoC-SM8550-444" alt="SoC SM8550">
  <img src="https://img.shields.io/badge/kernel-7.2.9%20or%20linux--perpetua-444" alt="kernel 7.2.9 or linux-perpetua">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-444" alt="MIT"></a>
</p>

---

A NixOS module, two kernels, a boot chain and a TWRP installer for the SM-X910
(gts9uwifi). The hardware support comes from
[agcarbajo's Ubuntu port](https://github.com/agcarbajo/ubuntu-galaxy-tab-s9-ultra).
NixOS replaces Android in the partitions that Samsung made, and the partition table
does not change.

> [!CAUTION]
> **One tablet runs this so far.** Both kernels run on one SM-X910 since 2026-12-23, and
> the cameras and sensors since 2026-12-24, in the author's own configuration. A system made from this repository alone has only
> run in a virtual tablet, which has none of Samsung's hardware.

> [!WARNING]
> - The installation erases all data of Android.
> - Unlocking the bootloader trips Samsung Knox for ever. Samsung Pay, Secure
>   Folder and some banking apps will never work again on that tablet, also after
>   you go back to Android.
> - A tablet with bootloader revision 6 or higher can never be unlocked. One
>   Samsung update can bring you there, so refuse every update until you are done.
>
> Read [docs/install.md](docs/install.md) before you change anything.

## Use

```nix
inputs.nixos-gts9uwifi.url = "github:simonwjackson/nixos-gts9uwifi";
```

```nix
imports = [ nixos-gts9uwifi.nixosModules.default ];
hardware.gts9uwifi.enable = true;
users.users.root.openssh.authorizedKeys.keys = [ "ssh-ed25519 ..." ];
```

Start from [examples/configuration.nix](examples/configuration.nix). The installer
does not build for a system that nobody can log in to over SSH.

## Hardware

This is one tablet with 12 GB of memory.

| State | Hardware |
| --- | --- |
| ✅ Works, with both kernels | Internal storage (reads 1.6 to 1.7 GB/s), Adreno 740 GPU (OpenGL 4.6), Wi-Fi, speakers, microphones |
| ✅ Works, linux-perpetua only | Chromium on the GPU, with [the Mesa of this flake](docs/graphics.md): 15 minutes of WebGL, blur and scrolling at 59 to 60 fps without a fault. Video up to 4K60 in AV1, VP9 and H.264, decoded by the processor (at most 3 of 720 frames lost; HEVC does not play). All four [cameras](docs/cameras.md) in Chromium and through PipeWire, [accelerometer and compass](docs/sensors.md) |
| ✅ Works, linux-perpetua only | [Suspend](docs/sleep.md): deep sleep on request. 20 of 20 in a row, each 60 seconds and ended by an alarm of the clock. A closed cover asks for it too. **Not tested:** the cover, the power button as the way to wake it, hours of sleep, and how much battery a sleep takes. With 7.2.9 it is off, because the storage can come back read-only |
| ✅ Works, looked at with 7.2.9 only | Charging over USB |
| 👀 Detected, waiting for a confirmation by hand | Display, touch, S Pen, keyboard cover EF-DX920. The light sensor answers: 0 lux in a dark room |
| 👀 Detected, not used yet | Bluetooth: the controller is there, no device was paired. Fingerprint reader: `fprintd` lists it with software that is not here yet, and nobody has scanned a finger |
| 🧪 Works with the port on Ubuntu, not tried here | Buttons, microSD, fast charging, USB devices, USB-C DisplayPort |
| ⚠️ Fixed, not confirmed | linux-perpetua: the touchscreen sometimes missed readings for a moment. A fix is in, but a test without a finger could not show the fault on the old kernel either ([perpetua](docs/perpetua.md#the-touchscreen)) |
| ❔ Not tested | A cold start of linux-perpetua after a power-off. It started from a running system and after restarts |
| ❌ | Video decoder of the chip, scans of a finger, NPU, virtual machines |
| ❌ | S Pen gestures over Bluetooth, a dual boot with Android, the 5G model SM-X916 |

The state 🧪 is about the port's own kernel, Linux 7.2.9, which this flake builds with
a few more options. The other kernel is linux-perpetua ([perpetua](docs/perpetua.md)).

## Docs

| | |
| --- | --- |
| [install](docs/install.md) | Check the tablet, unlock it, back it up, build, install, update |
| [recovery](docs/recovery.md) | A black screen, a start that fails, the way back |
| [boot-chain](docs/boot-chain.md) | Samsung's bootloader, the four partitions, the switch hook |
| [firmware](docs/firmware.md) | Where the tablet's firmware comes from and where it goes |
| [perpetua](docs/perpetua.md) | The second kernel |
| [graphics](docs/graphics.md) | Why this flake brings its own Mesa, and video |
| [cameras](docs/cameras.md) | The four cameras, as webcams for every app |
| [sensors](docs/sensors.md) | Motion and light |
| [sleep](docs/sleep.md) | Suspend, what wakes the tablet, and what to do after a hang |
| [scope](docs/scope.md) | What the module sets, all options, what it leaves to you |
| [tracking](docs/tracking.md) | The pinned sources and how they move |
| [contributing](docs/contributing.md) | What goes here, what goes upstream, the tests |

## Notes

- You build on x86_64, with an aarch64 builder for the small parts of the system.
  A kernel takes 30 to 50 minutes on 12 threads. There is no binary cache. Mesa takes
  about ten minutes on the aarch64 builder, and you can
  [leave it out](docs/graphics.md).
- Samsung's firmware is never in this repository, in a build or in the installer.
- The work that makes this possible is agcarbajo's
  [Ubuntu port](https://github.com/agcarbajo/ubuntu-galaxy-tab-s9-ultra) and the
  [postmarketOS port](https://github.com/agcarbajo/postmarketos-galaxy-tab-s9-ultra)
  before it, Denial's [linux-perpetua](https://github.com/denialwm/linux-perpetua),
  [braun](https://github.com/Reixo0/phonewave) of the Phonewave project,
  and rainbowdashh's
  [TWRP for this tablet](https://github.com/rainbowdashh/android_device_samsung_gts9u).
- Our files are MIT. The kernel patches are GPL-2.0 and the device tree is BSD-3
  ([LICENSES](LICENSES/README.md)).
