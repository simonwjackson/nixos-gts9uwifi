# Firmware

The GPU, Wi-Fi, Bluetooth, the audio DSP, the speaker amplifiers and the keyboard
cover need firmware that belongs to Samsung and Qualcomm. **This flake never ships
it.** You take it from the port's installation ZIP, keep it on your computer, and
the installer copies it onto the tablet.

The system closure and the installer ZIP hold none of it, so you may push them to a
binary cache. The directory `firmware/` on your computer must never go into Git, a
cache or a public place.

## Get the files

Download `ubuntu-26.04-sm-x910-v2.1.0.zip` (1.8 GB) from the
[port's release v2.1.0](https://github.com/agcarbajo/ubuntu-galaxy-tab-s9-ultra/releases/tag/v2.1.0).
Its sha256 is
`ee898fd0c93766cb04e86837e079574c6396dca05882722f9d3f8a8d8c330f8b`. Then:

```sh
nix run github:simonwjackson/nixos-gts9uwifi#stage-firmware -- ubuntu-26.04-sm-x910-v2.1.0.zip
```

This writes `./firmware` (75 files, 44 MB) and `./firmware.sha256`. It stops when a
file is missing that the kernel asks for. The list is
[tools/firmware-files.txt](../tools/firmware-files.txt), and the check
`firmware-names` compares it with the device tree.

You can also take the files from your tablet's own Android firmware. The port's
`scripts/stage-stock-*.sh` do that. Nobody has tried their result with this flake.

## Where it goes

`push-to-twrp` sends the directory to the memory of TWRP, and the installer copies
it to `/lib/firmware` on the new root ([install](install.md)). It stays there over
every switch, because NixOS does not manage that directory.

To change a file later, copy it to `/lib/firmware` on the running tablet and
restart.

The kernel looks in the firmware of the NixOS system first, and only then in
`/lib/firmware`. The package `linux-firmware` has other versions of the same names
for the GPU and Wi-Fi, and those would win. So the module turns
`hardware.enableRedistributableFirmware` off, and it refuses a system with
`linux-firmware` in `hardware.firmware`. For a USB network adapter, for example, make
a package with only its files.

## The files of the sensors

They are not in this directory. `tabs9u-sensor-files` reads them from the Android
partitions of the tablet itself, at each start ([sensors](sensors.md)). They hold the
calibration of that tablet, so do not publish them either.

## Drivers that ask too early

The drivers for Bluetooth and the audio DSP are built into the kernel. They ask for
their firmware before the root is mounted, and go on without it. Two services start
them again later: `tabs9u-bluetooth-firmware` and `tabs9u-adsp`. A message such as
`Direct firmware load for qca/hmtbtfw20.tlv failed` early in the kernel log is
normal.
