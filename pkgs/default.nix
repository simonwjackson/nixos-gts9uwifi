# The two kernels and their boot images. `pkgs` is the package set of the
# tablet's system (aarch64-linux).
#
# The kernels are cross-built on x86_64-linux with LLVM, which is about eight
# times faster than a small aarch64 machine.
{ pkgs, sources }:
let
  buildPkgs = import pkgs.path { system = "x86_64-linux"; };
  port = import ./kernel {
    inherit sources;
    pkgs = buildPkgs;
  };
  perpetua = import ./kernel/perpetua {
    inherit sources;
    pkgs = buildPkgs;
  };
in
{
  # For each value of hardware.gts9uwifi.kernel.source:
  #   kernel       Image, Image.gz, dtbs/, config, System.map, lib/modules
  #   images       the four boot images and their SHA256SUMS
  #   makeImages   the same with more words on the kernel command line
  port = rec {
    kernel = port;
    makeImages =
      words:
      import ./boot-images {
        inherit pkgs sources kernel;
        extraCmdline = words;
      };
    images = makeImages "";
  };
  perpetua = rec {
    kernel = perpetua;
    makeImages =
      words:
      import ./boot-images {
        pkgs = buildPkgs;
        inherit sources kernel;
        inherit (pkgs.pkgsStatic) busybox;
        # Samsung's bootloader starts only with the port's device tree.
        ablKernel = port;
        extraCmdline = words;
        extraCheck = "${perpetua.checkTree} ${port}/dtbs/qcom/sm8550-samsung-gts9uwifi.dtb\n";
      };
    # The word lets Perpetua replace that tree by its own (../docs/perpetua.md).
    images = makeImages " tabs9u.handoff";
  };
}
