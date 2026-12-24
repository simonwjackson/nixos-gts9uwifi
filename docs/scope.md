# What the module does, and what it leaves to you

`hardware.gts9uwifi.enable = true` gives a system that starts on the tablet and that
you can reach over the USB cable. It does not choose a desktop, users or a network.

## In the module

| Area | What | File in `modules/` |
| --- | --- | --- |
| Kernel | Linux 7.2.9 of the port, or linux-perpetua, cross-built on x86_64 | `default.nix` |
| Boot | the root filesystem and its growth, no initrd, the hook that writes the four boot partitions, no emergency mode | `boot.nix` |
| Panel | the suspend cycle that wakes it after a cold start | `panel.nix` |
| Guard | a step that hung is left out at the next start | `guard.nix` |
| Trial start | a start that dies early ends in TWRP ([recovery](recovery.md#a-trial-start)) | `trial.nix` |
| Graphics | Mesa 26.3.2 for the Adreno 740 ([graphics](graphics.md)) | `graphics.nix` |
| Sensors | motion and light, with Perpetua ([sensors](sensors.md)) | `sensors.nix` |
| Cameras | braun and four webcams, with Perpetua ([cameras](cameras.md)) | `cameras.nix` |
| USB cable | a network card with a fixed address and DHCP, and a serial port | `usb-gadget.nix` |
| SSH | on, with the host key that the installer brings, and without waiting for the network | `ssh.nix` |
| Wi-Fi | NetworkManager; with Perpetua a late start | `network.nix` |
| Bluetooth | a second start with firmware, and the tablet's own address from `efs`, read-only | `bluetooth.nix` |
| Sound | the late start of the audio DSP, the port's ALSA profile, PipeWire | `audio.nix` |
| Firmware | `linux-firmware` stays out, so that the tablet's own files count | `firmware.nix` |
| Sleep | with Perpetua: deep sleep on request and with a closed cover ([sleep](sleep.md)). Off with 7.2.9 | `sleep.nix` |
| Installer | the root image and the TWRP ZIP of the system | `installer.nix` |

## Options

All are under `hardware.gts9uwifi`.

| Option | Default | What |
| --- | --- | --- |
| `enable` | `false` | the whole module |
| `kernel.source` | `"port"` | `"port"` or `"perpetua"` ([perpetua](perpetua.md)) |
| `boot.fileSystems` | `true` | mount `/` from the label `TABS9U_ROOT` |
| `boot.growRoot` | `true` | grow the root to its partition, after SSH is up |
| `panel.recoverAtBoot` | `true` | the suspend cycle at boot |
| `usbGadget.enable` | `true` | the network and the serial port on the USB cable |
| `usbGadget.address` | `"10.42.91.1"` | the tablet's address there, in a network of 24 bits |
| `usbGadget.product` | `"SM-X910 NixOS"` | the name of the USB device |
| `usbGadget.hostMac`, `usbGadget.deviceMac` | `02:91:00:00:00:01`, `:02` | the MAC addresses of both ends |
| `usbGadget.serialLogin` | `false` | a login prompt with a password on the serial port |
| `bluetooth.enable` | `true` | Bluetooth |
| `audio.enable` | `true` | sound |
| `audio.dspDelay` | `"90s"` | how long after the boot the audio DSP starts |
| `audio.keepBusVotes` | `true` with 7.2.9, `false` with Perpetua | keep the memory buses at full bandwidth ([perpetua](perpetua.md#the-audio-dsp-and-the-bus-votes)). `false` is refused with 7.2.9 |
| `graphics.newMesa` | `true` when nixpkgs has a Mesa before 26.3.2 | Mesa 26.3.2 of this flake |
| `sensors.enable` | `true` with Perpetua and sound | the motion and light sensors |
| `cameras.enable` | `true` with Perpetua | the four cameras |
| `trialGuard.enable` | `true` | the trial guard and `tabs9u-param-boot`. It does nothing without its file |
| `sleep.enable` | `true` with Perpetua | sleep on request and with a closed cover, and the power button no longer switches the tablet off ([sleep](sleep.md)). `true` is refused with 7.2.9 |
| `installer.previousSystem` | `null` | a second system for the installer, as the way back |

Read-only: `kernel.package` and `bootImages`.

`config.system.build.gts9uwifi` has what you build: `installer`, `installerLinuxroot`,
`rootImage`, `images`, `bootSets` and `kernel`. `makeImages` is a function that gives the
boot images with more words on the kernel command line.

## Left to your configuration

- SSH keys. The installer does not build without one.
- Users, a desktop, Tailscale and the like.
- The kernel command line. `boot.kernelParams` has no effect, because the command line
  is in the boot images ([boot-chain](boot-chain.md#the-command-line-is-in-vendor_boot)).
- `nix.settings.max-jobs = 0` and remote builders, so that the tablet does not build.

## Not supported

| What | Why |
| --- | --- |
| Sleep with the port's kernel | With the port on Ubuntu the storage is sometimes read-only after a deep sleep |
| Cameras and sensors with the port's kernel | The programs here were made and tried with linux-perpetua only |
| Fingerprint reader | The drivers are in linux-perpetua, and `fprintd` lists the reader. A scan needs the tablet's secure processor, and nobody has started it on NixOS yet |
| Video decoder | It needs firmware that Samsung signed ([graphics](graphics.md#video)) |
| NPU | The port has programs for it that are not packaged here |
| S Pen gestures and battery over Bluetooth | They need the port's Galaxy Companion |
| Louder speakers | The port's volume is careful, because nobody has calibrated the speaker protection |
| The Wi-Fi address that Samsung gave the tablet | The port reads it from `efs`. Nothing here does that yet |
| A dual boot with Android | The installer replaces Android's boot images, and nothing switches back |
| Virtual machines (Gunyah) | Experimental in the port |
| The 5G model, and the smaller Tab S9 models | The installer and the hook refuse them |
| A binary cache | Nobody runs one. The outputs hold no firmware, so you may |
