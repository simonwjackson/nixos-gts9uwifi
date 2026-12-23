# Licences

The Nix code, the scripts and the docs are MIT (`../LICENSE`), except these
files:

| Path | Licence | Origin |
| --- | --- | --- |
| `pkgs/kernel/perpetua/patches/*.patch` | GPL-2.0-only (`GPL-2.0-only.txt`) | patches to Linux. 0001 to 0005 are changes of [agcarbajo's port](https://github.com/agcarbajo/ubuntu-galaxy-tab-s9-ultra), adapted to linux-perpetua. 0006 changes linux-perpetua itself |
| `pkgs/kernel/perpetua/kernel.config`, `pkgs/kernel/perpetua/device` | GPL-2.0-only | a device entry for the tree of [linux-perpetua](https://github.com/denialwm/linux-perpetua) |
| `pkgs/kernel/perpetua/sm8550-samsung-gts9uwifi.dts` | BSD-3-Clause (`BSD-3-Clause.txt`) | the port's device tree (`kernel/dts` at 5046f92f507d), adapted to linux-perpetua |

`pkgs/boot-images/check-bundle.py` is a Python version of the port's
`scripts/validate-bundle.sh`, which is MIT, copyright the Ubuntu gts9uwifi port
contributors.

The builds read more from the flake inputs and copy nothing of it here:

| Input | Licence |
| --- | --- |
| `gts9uwifi-port`, `gts9uwifi-port-dts` | kernel patches and drivers GPL-2.0-only, device trees BSD-3-Clause, the rest MIT |
| `gts9uwifi-linux`, `gts9uwifi-perpetua` | GPL-2.0-only |
| `gts9uwifi-mkbootimg` | Apache-2.0 |
| `gts9uwifi-avb` | MIT |

The port's device support comes from its author's
[postmarketOS port](https://github.com/agcarbajo/postmarketos-galaxy-tab-s9-ultra).

The firmware of the tablet belongs to Samsung and Qualcomm. It is never in this
repository, in a build output or in the installer ZIP ([firmware](../docs/firmware.md)).
