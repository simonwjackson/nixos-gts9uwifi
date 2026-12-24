# hardware.gts9uwifi: NixOS on the Samsung Galaxy Tab S9 Ultra Wi-Fi (SM-X910).
#
# The flake applies this file to its sources (../pkgs/sources.nix), which gives
# the NixOS module `nixosModules.default`. Each part is its own file. This one
# holds the options that they share. ../docs/scope.md lists all options.
#
# On the tablet everything is called tabs9u: the units, /var/lib/tabs9u, the
# filesystem label. An installed tablet and its saved boot sets depend on those
# names (../docs/contributing.md).
sources:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.hardware.gts9uwifi;
  parts = (import ../pkgs { inherit pkgs sources; }).${cfg.kernel.source};
in
{
  imports = [
    ./boot.nix
    ./guard.nix
    ./trial.nix
    (import ./panel.nix sources)
    ./usb-gadget.nix
    ./ssh.nix
    ./firmware.nix
    ./network.nix
    (import ./bluetooth.nix sources)
    (import ./audio.nix sources)
    (import ./graphics.nix sources)
    (import ./sensors.nix sources)
    (import ./cameras.nix sources)
    ./suspend.nix
    ./installer.nix
  ];

  options.hardware.gts9uwifi = {
    enable = lib.mkEnableOption "support for the Samsung Galaxy Tab S9 Ultra Wi-Fi (SM-X910)";

    kernel = {
      source = lib.mkOption {
        type = lib.types.enum [
          "port"
          "perpetua"
        ];
        default = "port";
        description = ''
          The kernel. "port" is Linux 7.2.9 with the patches, drivers and
          configuration of agcarbajo's Ubuntu port, which runs on this tablet.
          "perpetua" is linux-perpetua 7.3.7 with this tablet added
          (docs/perpetua.md). Both boot through the same four partitions, so a
          switch and a reboot changes from one to the other.
        '';
      };
      package = lib.mkOption {
        type = lib.types.package;
        readOnly = true;
        default = parts.kernel;
        defaultText = lib.literalMD "the kernel that `kernel.source` names";
        description = "The kernel of this system.";
      };
    };

    build = lib.mkOption {
      type = lib.types.lazyAttrsOf lib.types.raw;
      internal = true;
      description = "What the parts of this module build. system.build.gts9uwifi shows it.";
    };

    bootImages = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      default = parts.images;
      defaultText = lib.literalMD "made from `kernel.package`";
      description = ''
        The images for the partitions boot, init_boot, vendor_boot and dtbo, with
        their SHA256SUMS. The kernel command line is in them, so
        `boot.kernelParams` has no effect on this tablet (docs/boot-chain.md).
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = pkgs.stdenv.hostPlatform.system == "aarch64-linux";
        message = "hardware.gts9uwifi: the system must be aarch64-linux (nixpkgs.hostPlatform).";
      }
    ];
    hardware.graphics.enable = lib.mkDefault true;
    hardware.gts9uwifi.build = {
      inherit (parts)
        kernel
        images
        makeImages
        bootSets
        ;
    };
    system.build.gts9uwifi = cfg.build;
  };
}
