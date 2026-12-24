# Licences

The Nix code, the scripts and the docs are MIT (`../LICENSE`), except these
files:

| Path | Licence | Origin |
| --- | --- | --- |
| `pkgs/kernel/perpetua/patches/*.patch` | GPL-2.0-only (`GPL-2.0-only.txt`) | patches to Linux. 0001 to 0005 and 0007 to 0010 are changes of [agcarbajo's port](https://github.com/agcarbajo/ubuntu-galaxy-tab-s9-ultra), adapted to linux-perpetua. 0006, 0011 and 0012 change linux-perpetua itself. 0011 follows an idea of [Reixo0's nx809j-mainline](https://github.com/Reixo0/nx809j-mainline) (patches/0250) |
| `pkgs/sleep-guard/sleep_guard.c` | GPL-2.0-only | a kernel module, made for this tablet |
| `pkgs/kernel/perpetua/kernel.config`, `pkgs/kernel/perpetua/device` | GPL-2.0-only | a device entry for the tree of [linux-perpetua](https://github.com/denialwm/linux-perpetua) |
| `pkgs/kernel/perpetua/sm8550-samsung-gts9uwifi.dts` | BSD-3-Clause (`BSD-3-Clause.txt`) | the port's device tree (`kernel/dts` at 5046f92f507d), adapted to linux-perpetua |

`pkgs/boot-images/check-bundle.py` is a Python version of the port's
`scripts/validate-bundle.sh`, which is MIT, copyright the Ubuntu gts9uwifi port
contributors.

`pkgs/cameras/braun.nix` and `pkgs/cameras/wireplumber.conf` come from
[nixos-nx809j](https://github.com/simonwjackson/nixos-nx809j), MIT.
`pkgs/cameras/braun-same-address.patch` changes braun, which is MIT, copyright the
Phonewave contributors, and the patch is MIT too. The udev rules in
`modules/sensors.nix` and the gain and focus values in `pkgs/cameras` are the port's.

The builds read more from the flake inputs and copy nothing of it here:

| Input | Licence |
| --- | --- |
| `gts9uwifi-port`, `gts9uwifi-port-dts` | kernel patches and drivers GPL-2.0-only, device trees BSD-3-Clause, the rest MIT |
| `gts9uwifi-linux`, `gts9uwifi-perpetua` | GPL-2.0-only |
| `gts9uwifi-phonewave` | braun is MIT |
| `gts9uwifi-mesa-nixpkgs` | MIT. Mesa itself is mostly MIT |
| `gts9uwifi-mkbootimg` | Apache-2.0 |
| `gts9uwifi-avb` | MIT |

They also fetch `hexagonrpc`, `libssc` and `iio-sensor-proxy` (GPL-3.0) and
`v4l2loopback` (GPL-2.0), and build them with the port's patches.

The port's device support comes from its author's
[postmarketOS port](https://github.com/agcarbajo/postmarketos-galaxy-tab-s9-ultra).

The firmware of the tablet belongs to Samsung and Qualcomm. It is never in this
repository, in a build output or in the installer ZIP ([firmware](../docs/firmware.md)).
