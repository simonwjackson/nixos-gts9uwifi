# The two kernels, their boot images and boot sets. `pkgs` is the package set of
# the tablet's system (aarch64-linux).
#
# The kernels are cross-built on x86_64-linux with LLVM, which is about eight
# times faster than a small aarch64 machine.
{ pkgs, sources }:
let
  buildPkgs = import pkgs.path { system = "x86_64-linux"; };
  kernels = {
    port = import ./kernel {
      inherit sources;
      pkgs = buildPkgs;
    };
    perpetua = import ./kernel/perpetua {
      inherit sources;
      pkgs = buildPkgs;
    };
  };
in
# For each value of hardware.gts9uwifi.kernel.source:
#   kernel       Image, Image.gz, dtbs/, config, System.map, lib/modules
#   makeImages   the four boot images with more words on the kernel command line
#   images       the ones for daily use
#   bootSets     folders with images, restore.sh and modules (./boot-sets.nix)
{
  port = rec {
    kernel = kernels.port;
    makeImages =
      words:
      import ./boot-images {
        inherit pkgs sources kernel;
        extraCmdline = words;
      };
    images = makeImages "";
    bootSets = import ./boot-sets.nix {
      pkgs = buildPkgs;
      name = "tabs9u-port-sets";
      inherit kernel;
      main = "port";
      sets = {
        port = images;
        # Everything goes to the kernel log, and a panic stays for two minutes.
        port-loud = makeImages " ignore_loglevel panic=120 systemd.log_level=info systemd.journald.forward_to_kmsg=1";
        # No suspend cycle at boot: the panel stays dark, the rest must work.
        port-no-cycle = makeImages " systemd.mask=tabs9u-panel.service";
      };
    };
  };
  perpetua = rec {
    kernel = kernels.perpetua;
    makeImages = packImages false;
    # slowUfs: with the tree that leaves the UFS crypto engine at its slow clock.
    packImages =
      slowUfs: words:
      import ./boot-images {
        pkgs = buildPkgs;
        inherit sources;
        kernel = if slowUfs then kernel.slowUfs else kernel;
        inherit (pkgs.pkgsStatic) busybox;
        # Samsung's bootloader starts only with the port's device tree.
        ablKernel = kernels.port;
        extraCmdline = words;
        extraCheck = "${
          if slowUfs then kernel.checkSlowUfsTree else kernel.checkTree
        } ${kernels.port}/dtbs/qcom/sm8550-samsung-gts9uwifi.dtb\n";
      };
    # The word lets Perpetua replace that tree by its own (../docs/perpetua.md).
    images = makeImages " tabs9u.handoff";
    bootSets = import ./boot-sets.nix {
      pkgs = buildPkgs;
      name = "tabs9u-perpetua-sets";
      inherit kernel;
      main = "perpetua";
      sets = {
        perpetua = images;
        # The kernel keeps the bootloader's tree, the one of the port.
        perpetua-abl-tree = makeImages "";
        # Names each driver as it starts, for /proc/last_kmsg in TWRP.
        perpetua-loud = makeImages " tabs9u.handoff loglevel=8 ignore_loglevel initcall_debug";
        # No suspend cycle at boot: the panel can stay dark, the rest must work.
        perpetua-no-cycle = makeImages " tabs9u.handoff systemd.mask=tabs9u-panel.service";
        # Storage at 300 MB/s or less, to tell a fault of the faster clock from another.
        perpetua-slow-ufs = packImages true " tabs9u.handoff";
      };
    };
  };
}
