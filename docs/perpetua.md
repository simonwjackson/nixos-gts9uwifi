# linux-perpetua

The tablet has two kernels, and `hardware.gts9uwifi.kernel.source` selects one:

| Value | Kernel | Source |
| --- | --- | --- |
| `"port"` (default) | Linux 7.2.9 | `pkgs/kernel`, with the patches of the Ubuntu port |
| `"perpetua"` | linux-perpetua 7.3.7 | `pkgs/kernel/perpetua`, on the integration tag of [recompithecus/perpetuum](https://github.com/recompithecus/perpetuum) that nixos-nx809j also uses |

[linux-perpetua](https://github.com/denialwm/linux-perpetua) is Denial's phone
kernel. It has no entry for this tablet, so this flake adds one.

> [!NOTE]
> linux-perpetua runs on one SM-X910 since 2026-12-23. It started at the first try, from
> a running 7.2.9 system. A **cold start is not tested**, and the panel needs special
> care there ([recovery](recovery.md#the-screen)). Install the port's kernel first, and
> change to this one when everything else works.

## How it boots

Samsung's bootloader resets on every device tree except one
([boot-chain](boot-chain.md#the-device-tree-must-stay)). So it still gets that one.
Perpetua has its own tree inside the kernel and replaces the bootloader's tree before
it uses it (`ARM64_FDT_HANDOFF`):

| Partition | Contents | Against the port's set |
| --- | --- | --- |
| `boot` | Perpetua's `Image.gz`, then the proven tree | another kernel |
| `init_boot` | `/init` with BusyBox | the same files |
| `vendor_boot` | the proven tree, command line, bootconfig | one more word: `tabs9u.handoff` |
| `dtbo` | not a device tree table | the same bytes |

The kernel takes the memory map, the reserved memory and the ramdisk from the
bootloader's tree. The command line comes from the tree inside the kernel, and a word
of `vendor_boot` stays only when `keep-bootargs` in the device tree names it.

- Without `tabs9u.handoff` the same kernel runs on the bootloader's tree.
- When the handoff fails, the kernel goes on with the bootloader's tree too
  (`patches/0006`). Perpetua itself would stop there without a message.

Two checks run with every build of the boot images. `check-handoff.sh` runs the
kernel's own handoff code on the build machine with the proven tree.
`compare-dtb.py` compares the two trees, and `differences.txt` gives a reason for each
difference. A voltage outside the port's range cannot have an exception.

## Use it

```nix
hardware.gts9uwifi.kernel.source = "perpetua";
```

On a tablet that runs, `nixos-rebuild boot` and a restart are enough. The switch hook
saves the current boot set first ([recovery](recovery.md#go-back-to-an-older-system)).

For a new installation, give the installer a second system as the way back. It becomes
generation 1:

```nix
hardware.gts9uwifi.installer.previousSystem =
  self.nixosConfigurations.tablet-port.config.system.build.toplevel;
```

## What is different for you

- The audio DSP and Wi-Fi start later. Their drivers are modules here:
  `tabs9u-wifi` loads the second one after the panel, and `tabs9u-adsp` the first one
  90 seconds after the boot. When one of them hangs the tablet, the next boot leaves
  it out ([recovery](recovery.md#a-step-that-hangs)).
- `tabs9u-panel` looks at the panel first. Perpetua restarts the display hardware
  itself, so the panel may answer already, and then there is no suspend cycle.
- There is no kernel lockdown, and modules have no signature.
- The fingerprint reader, the cameras, the NPU, Gunyah and the sensors have no driver
  here, or no service.

## When it does not start

`nix build github:simonwjackson/nixos-gts9uwifi#boot-sets-perpetua` has five sets with
the same modules. [recovery](recovery.md#write-a-boot-set-from-the-computer) says how
to write one. Read the log in TWRP first.

| What you see | Set | What it changes |
| --- | --- | --- |
| Nothing, or a reset, and no Linux text in the log | `perpetua-abl-tree` | The kernel keeps the bootloader's tree |
| Linux text that ends early | `perpetua-loud` | The kernel names each driver as it starts |
| The start stops, or the root turns read-only, at `tabs9u-panel` | `perpetua-no-cycle` | No suspend cycle. The screen can stay black, so use SSH |
| Storage errors at another time | `perpetua-slow-ufs` | The UFS crypto engine keeps its slow clock. When the fault stays, that clock is not the cause |

`perpetua-slow-ufs` is the only one with another `boot` partition: the same kernel with
`sm8550-samsung-gts9uwifi-slow-ufs.dts` in it. `perpetua-abl-tree` has the slow clock
too, because the proven tree does not have it either.

## The clock of the UFS crypto engine

The engine is in the path of every transfer, encrypted or not. Its clock starts at
19.2 MHz, and then the storage reads at most about 300 MB/s. The tree here gives it 100
or 201.5 MHz, as the port's overlay does for 7.2.9. Both kernels read 1.6 to 1.7 GB/s
with it on the tablet.

The UFS driver sets the clock with its own ones. The driver of the engine (`qcom,ice`)
takes the same clock, but only turns it on and off, so the two do not work against each
other.

## The audio DSP and the bus votes

This is about both kernels. On 7.2.9 the start of the audio DSP reset the whole tablet,
until `modules/audio.nix` kept three drivers out.

The device tree gives the DSP no bus path of its own, so it lives on the votes that the
buses have since the boot. Linux drops these (`sync_state`) as soon as every user of
every bus has a driver. Then the way from the DSP to the memory is at 0, and its first
access resets the tablet. Linux counts all bus providers together and drops nothing
before the last one is complete, so one user without a driver holds them all:

| User without a driver | Holds with 7.2.9 | Holds with linux-perpetua |
| --- | --- | --- |
| `icc_bwmon` | two buses | two buses |
| `qcrypto` | two buses | nothing: the device is off in the tree |
| `videocc_sm8550` | power domains and the main clock controller | the same |

The cost: the buses stay at full bandwidth, and the video decoder has no clock. Do not
load these drivers by hand on a running tablet with sound.

## The port's patches

60 files in `kernel/patches` of the port. "Carried" means `prepare.sh` takes the
port's file. "Own copy" means the same change is in
`pkgs/kernel/perpetua/patches`, because
Perpetua's code around it differs.

| Patch | Here | Reason |
| --- | --- | --- |
| add-samsung-sec-log-console, keep-sec-log-previous-index-current | carried | The only log after a failed boot |
| match-samsung-sm8550-eusb2-phy-init, configure-nxp-ptn3222-from-dt | carried | USB 2.0 does not enumerate without them |
| qmp-ufs-reset-serdes-before-power-down, qmp-ufs-assert-pcs-reset-before-calibration | carried | UFS after a suspend cycle, and each cold boot has one |
| match-samsung-geni-i2c-100khz-timing | carried | Keyboard cover |
| tcpm-adopt-retained-source-ufp-role, tcpm-use-retained-sink-data-role | carried | The SM5714 driver uses both |
| msm-dp-allow-unresolved-usbc-bridge, msm-dp-associate-bridge-of-node, msm-dp-defer-oob-hpd-until-resume, drm-bridge-oob-ignore-unchanged-status | carried | DisplayPort through the SM5714 |
| set-mi2s-codec-dai-format | carried | Perpetua configures one codec of a link; this board has four |
| support-samsung-goodix-16-byte-events, suppress-goodix-touch-while-spen-hovering | own copy 0001 | Merged with Perpetua's double tap |
| expose-separate-gpu-kms-resources | own copy 0002 | Same change |
| unpark-pcie0-pipe-mux | own copy 0003 | Same change |
| ipcc-mask-summary-during-suspend | own copy 0004 | Same change |
| add-gts9uwifi-dtb | own copy 0005 | With the Kconfig entries |
| build-wcn-pcie-providers-in | not needed | Perpetua's Kconfig offers the option; `kernel.config` sets it |
| wcn7850-pwrseq-cold-reset-aop | not needed | Perpetua resets WLAN and sends the strings itself (`qcom,aoss-pdc-config`) |
| qcom-geni-cancel-before-abort | not needed | Perpetua cancels first |
| qcom-q6v5-mask-completed-handover-irq | not needed | Perpetua turns the interrupt off after the first signal |
| msm-adreno-bound-fault-coredump-wait | not needed | Perpetua has the same limit of 1 second |
| msm-dpu-reassign-resources-with-encoder | not needed | Perpetua keeps the resources of a colour change |
| arm-topology-use-boost-frequency-reference | not needed | Perpetua uses `max_table_freq` |
| ipcc-reserve-gts9u-runtime-channels, qcom-early-glink-prepare, qcom-glink-early-tx-intent, qcom-pas-opt-out-auto-boot, qcom-pas-handover-grace | not needed | For DSP nodes that the port creates at run time |
| cpufreq-recompute-software-boost-limit | left out | Matters only after CPU boost is turned off again |
| arm64-report-soc-marketing-name | left out | Text in /proc/cpuinfo |
| ignore-console-null | left out | The port does not apply it. The handoff drops `console=null` |
| fastrpc-publish-after-session-init | left out | Sensors; NixOS has no sensor service for them yet |
| fastrpc-publish-first-session, fastrpc-prepared-cdsp-module, …-7.2.8 | left out | NPU |
| gunyah-* (7 files) | left out | Virtual machines |
| hi847-add-devicetree-power, hi847-libcamera-compliance | left out | Cameras |
| support-goodix-samsung-fod, synthesize-goodix-fod-press, cleanup-goodix-fod-on-suspend, retain-goodix-fod-contact-until-release | left out | Fingerprint |
| upgrade-partial-goodix-samsung-events | left out | The port's other form of 16-byte-events |
| qcomtee-* (7 files) | left out | Fingerprint |

The port's overlays (3.36 GHz CPU, 719 MHz GPU, DisplayPort sound, the UFS crypto
clock) are nodes of the built-in tree.

## Drivers

One driver per device. Perpetua's driver was the first choice.

| Device | Driver | Why |
| --- | --- | --- |
| Panel ANA38407 | port | Perpetua has none |
| SM5714 charger, gauge, Type-C; SM5440 | port | Perpetua's `sm5714_fuel_gauge` does no USB PD, so no fast charging and no USB role |
| PS5169 | port, as `ps5169-gts9u` | Perpetua's driver needs a supply and an enable line that this board does not have, and has Motorola's tuning |
| Pen W90xx | port | Perpetua's `wacom_w9021` reads another report |
| Keyboard cover | port | Perpetua's `samsung-pogo-kbd` speaks the older protocol of the Tab S7 FE |
| Touch GT9916 | Perpetua, with patch 0001 | |
| Wi-Fi, Bluetooth, power sequencer | Perpetua | |
| UFS, PCIe, USB, GPU, display, audio | Perpetua, with the patches above | |

## What ran in the virtual tablet

The boot images and a complete system started in QEMU ([contributing](contributing.md#the-virtual-tablet)),
with the kernel from before the UFS clock. QEMU has no SM8550, so this says nothing
about the tablet's hardware.

- `/init` finds the root and NixOS starts on 7.3.7, with SSH, NetworkManager and the
  firewall. The kernel log has no warning.
- `tabs9u-panel` runs the suspend cycle, and Wi-Fi's driver loads after it.
- The switch hook changed from Perpetua to 7.2.9 and back. After each switch all four
  partitions were equal to the images of that system.
- The kernel replaced the proven tree by its own, and also ran on the proven tree. It
  stops soon after that in QEMU, because the hardware is not there.
