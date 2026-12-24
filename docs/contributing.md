# Contributing

- **Hardware support belongs upstream.** A driver or a fix for this tablet helps more
  people in [agcarbajo's port](https://github.com/agcarbajo/ubuntu-galaxy-tab-s9-ultra),
  and a kernel fix in [linux-perpetua](https://github.com/denialwm/linux-perpetua) or
  Linux. Then move the pin here ([tracking](tracking.md)).
- **What NixOS needs belongs here**: the module, the packages, the installer, the
  switch hook, the tools and the docs.
- **No personal setup.** Add an option for a choice that an owner makes, and nothing
  for one person's desktop, users or network.
- **Never commit firmware or keys**, and no logs or backups of a tablet. `.gitignore`
  has their names, but look at `git status` yourself.
- Keep a file under 800 lines, and say where each ported file comes from.

## The name tabs9u

The flake, its option and its tools are called gts9uwifi, which is Samsung's name for
the hardware. On the tablet everything is called `tabs9u`: the filesystem label
`TABS9U_ROOT`, `/var/lib/tabs9u`, the saved sets `tabs9u-boot-TIME`, the link
`tabs9u-images` in a system, and the services. An installed tablet, its saved sets and
the boot images depend on those names, so do not change one.

## Checks

```sh
nix flake check --no-build          # evaluates everything
nix build .#checks.x86_64-linux.NAME
nix fmt
```

`nix flake check` without `--no-build` builds both kernels.

| Check | What | Needs |
| --- | --- | --- |
| `installer` | the installer and `restore.sh` on a tablet of plain files, with the shells and commands that TWRP has: 103 cases, with write errors, damage and signals at each step | minutes |
| `hook` | the switch hook in the same way, with the empty bootconfig of a real tablet: 30 cases | minutes |
| `installer-build` | mistakes that must not give a ZIP | |
| `param-boot` | `param-boot.sh` changes one byte of `param`, and only between 00 and 02 | |
| `braun` | braun's own tests, with the sensors and the calibration of this tablet | a Rust build |
| `bundle` | `check-bundle.py` refuses 16 kinds of damaged boot images | |
| `scripts` | rules for the scripts that write to partitions | |
| `tools` | the tools for the computer, with an `adb` whose tablet is made of files: 69 cases | |
| `ssh-login` | the installer sees each system that nobody can log in to: 12 cases | |
| `example-evaluates` | the example with both kernels, down to the ZIP | |
| `usb-gadget` | the USB network, DHCP, the firewall and the serial login, with a virtual cable | KVM |
| `sleep` | a sleep, one that is refused, and one that hangs: the restart, and sleep is off after it | KVM |
| `twrp-memory` | `test-zip` passes a good ZIP and refuses two bad ones | KVM |
| `boot-images`, `boot-images-perpetua` | sizes and hashes of the finished images | a kernel |
| `kernel-needs`, `kernel-needs-perpetua` | the kernel has the modules and the firewall matches that the example asks for | a kernel |
| `firmware-names` | the list of firmware files has every name in the device tree | a kernel |

GitHub runs the evaluation and the checks above `usb-gadget`, without `braun`. It cannot build a
kernel in a sensible time.

A change to a script that writes to partitions needs a case in `tests/installer.sh`,
`tests/hook.sh` or `tests/tools.sh` that fails without it.

## A ZIP of the example

The example has no SSH key, so its ZIP does not build. With your own key:

```sh
nix build --impure -o example.zip --expr '
  let flake = builtins.getFlake (toString ./.); in
  (flake.nixosConfigurations.example.extendModules { modules = [ {
    users.users.root.openssh.authorizedKeys.keyFiles = [ (/. + builtins.getEnv "HOME" + "/.ssh/id_ed25519.pub") ];
  } ]; }).config.system.build.gts9uwifi.installer'
nix run .#test-zip -- example.zip
```

## The virtual tablet

`tests/vm` starts the finished boot images in QEMU, on a disk with 4096-byte sectors,
Samsung's partition names and the tablet's path in sysfs. So `/init`, the root, NixOS,
the USB gadget and the switch hook run as on the tablet. There is no Samsung
bootloader, panel, Wi-Fi, Bluetooth or DSP, and `tabs9u-adsp` fails there because of
that. An aarch64 computer runs it best. It has no KVM for these kernels, so a start
takes about two minutes, and udev can need ten more to see every device.

You need `qemu`, `dtc`, `python3`, `zstd` and `e2fsprogs`, and these files:

| File | From |
| --- | --- |
| `ROOT.img` | `system.build.gts9uwifi.rootImage`, or the ZIP through `twrp-install.sh` |
| `IMAGES` | `nix build .#boot-images` |
| `dummy_hcd.ko` | `nix build .#dummy-hcd`, or for Perpetua the kernel's own module |
| `cdc-acm.ko.zst`, `System.map` | the kernel of the images |

```sh
python3 tests/vm/prepare.py disk IMAGES vm --gib 32 --root ROOT.img --key ssh_host_ed25519_key
python3 tests/vm/prepare.py boot IMAGES vm \
  --module dummy_hcd.ko --module cdc-acm.ko.zst --system-map System.map
cd vm && SMP=4 MEM=4G ../tests/vm/run.sh rdinit=/vm-init
ssh -p 2291 root@127.0.0.1
```

`prepare.py boot vm/ufs.img vm` takes the images from the disk instead, for a start
after a switch. The hook asks for the model of the tablet, which QEMU does not have.
Give it one with a bind mount over `/sys/firmware/devicetree/base/compatible`.

`tests/vm/twrp-install.sh` runs the installer ZIP with the programs of TWRP on such a
disk. `python3 tests/twrp-memory.py --unpack TWRP-gts9u-V2.img twrp` unpacks them.

On 2026-12-23 the ZIP of the example went through all of it: the installer under a
memory limit of 2 GiB, the first start on 7.2.9 with SSH and the USB network, a switch
to linux-perpetua, back, and to it again, and a start on that.
