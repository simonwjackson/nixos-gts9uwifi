# The root image and the TWRP installer ZIP of this system, in
# system.build.gts9uwifi (../docs/install.md).
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.hardware.gts9uwifi;
  build = import ../pkgs/installer.nix {
    pkgs = import pkgs.path { system = "x86_64-linux"; };
  };
  root = build.mkRoot {
    toplevel = config.system.build.toplevel;
    previous = cfg.installer.previousSystem;
  };
  zip =
    target:
    build.mkInstaller {
      inherit target root;
      images = cfg.bootImages;
      refuse = import ../pkgs/ssh-login.nix { inherit lib config; };
    };
in
{
  options.hardware.gts9uwifi.installer.previousSystem = lib.mkOption {
    type = lib.types.nullOr lib.types.package;
    default = null;
    example = lib.literalExpression "self.nixosConfigurations.tablet-port.config.system.build.toplevel";
    description = ''
      A second system for the root image. It becomes generation 1 and this system
      generation 2. It gives a system with another kernel a way back that is on
      the tablet from the start.
    '';
  };

  config = lib.mkIf cfg.enable {
    hardware.gts9uwifi.build = {
      # The ext4 image, with the label TABS9U_ROOT.
      rootImage = root;
      # The ZIP that erases userdata, for a tablet with Samsung's partitions.
      installer = zip "userdata";
      # The ZIP that erases linuxroot, for a tablet that is split already.
      installerLinuxroot = zip "linuxroot";
    };
  };
}
