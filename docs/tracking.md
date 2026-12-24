# The pinned sources and how they move

Everything here is pinned, and a person moves each pin by hand. No job does it,
because a new kernel needs a test on a tablet.

| Input | Follows | What it gives |
| --- | --- | --- |
| `gts9uwifi-port` | agcarbajo/ubuntu-galaxy-tab-s9-ultra, release v2.1.0 | kernel patches, drivers and configuration, the boot image packer, scripts and the ALSA profile |
| `gts9uwifi-port-dts` | the same repository at 5046f92f507d | the device tree that has started on the hardware. **It does not move** ([boot-chain](boot-chain.md#the-device-tree-must-stay)) |
| `gts9uwifi-linux` | gregkh/linux, tag v7.2.9 | the kernel that the port patches |
| `gts9uwifi-perpetua` | recompithecus/perpetuum, an `integration/*` tag | denialwm/linux-perpetua `perpetua/v7.3` with the fixes that wait upstream |
| `gts9uwifi-mkbootimg`, `gts9uwifi-avb` | LineageOS, branch lineage-22.2 | the tools that write Android boot images |
| `nixpkgs` | `nixos-unstable` | the compilers of both kernels, and the example system |

`pkgs/sources.nix` gives them the names that the rest of the flake uses.

## The outputs that were tested

These four outputs run on a real SM-X910 since 2026-12-23. The flake gives the same
derivations as the repository in which they were developed:

| Package | Output | Virtual tablet |
| --- | --- | --- |
| `kernel` | `/nix/store/8vhi682h9ydqvh6pbvzdjv6l9yxdjry9-linux-gts9uwifi-7.2.9` | passed |
| `kernel-perpetua` | `/nix/store/rgqw231mfdd68pvk4q0c5nj708r83icm-linux-perpetua-gts9uwifi-7.3.7` | not run. The build before it, without the UFS clock, passed |
| `boot-images` | `/nix/store/lqxx1bh6p1qy3mnxwmd6fndqpvrnlkig-tabs9u-android-v4` | passed |
| `boot-images-perpetua` | `/nix/store/bs0xyqah6y88hxsfvidpy91f0rky771j-tabs9u-android-v4` | not run, as above |

A second build of the same derivation does not give the same bytes. The kernel makes
a new key for its module signatures each time, and the ramdisk holds the time of the
build. Both follow the port. Keep an image and its modules of one build together.

These things change an output without a reason that a user sees, so they wait for the
next real change of the kernel or the images:

- The Perpetua kernel names a build machine in `/proc/version`
  (`KBUILD_BUILD_HOST` in `pkgs/kernel/perpetua/default.nix`).
- Three comments in `kernel.config` and in the device tree of Perpetua name files that
  have other names here. `lib/tabs9u/board.nix` is `modules/audio.nix`.
- The ramdisk could have fixed times. Then the boot images would be the same after
  every build from the same kernel.

Another `nixpkgs` has other compilers, so it builds both kernels again. With
`inputs.nixpkgs.follows = "nixos-gts9uwifi/nixpkgs"` you keep the tested ones.

## Moving the port

1. Read the release notes of the port and the differences in `kernel/`,
   `configs/vendor_boot/` and `scripts/build-android-v4-bundle.sh`.
2. Move `gts9uwifi-port`, and `gts9uwifi-linux` with `version` in
   `pkgs/kernel/default.nix` when the port has a new Linux version. Leave
   `gts9uwifi-port-dts` alone.
3. `nix build .#boot-images`. It fails when the device tree is another one, when the
   command line lost a word, and when the kernel lost an option that NixOS needs.
4. Build the checks that need a kernel ([contributing](contributing.md#checks)), and
   compare `tools/firmware-files.txt` with what the new drivers ask for.
5. Start it in the virtual tablet, and then on a tablet with the saved boot set at
   hand.

The port's script prepares the kernel tree. `pkgs/kernel/default.nix` cuts it off
before the build, adds the options for NixOS and checks them.

## Moving linux-perpetua

Take the integration tag that nixos-nx809j uses, because that one runs on a phone
every day. `pkgs/kernel/perpetua/prepare.sh` applies the port's patches and ours
without fuzz where they are ours, so a change upstream stops the build.
[perpetua](perpetua.md#the-ports-patches) has the reason for each patch.
