# The tablet's own firmware lies in /lib/firmware on the root filesystem, where
# the installer puts it (../docs/firmware.md). It is proprietary and signed for
# this tablet, so it is never in the Nix store.
#
# The kernel looks in the firmware of the system first. linux-firmware has other
# versions of the same names (qcom/a740_sqe.fw, ath12k/WCN7850), which would win.
{
  config,
  options,
  lib,
  ...
}:
let
  cfg = config.hardware.gts9uwifi;
  # config.hardware.firmware is already the merged directory.
  packages = lib.concatLists options.hardware.firmware.definitions;
in
{
  config = lib.mkIf cfg.enable {
    hardware.enableRedistributableFirmware = lib.mkForce false;
    hardware.wirelessRegulatoryDatabase = lib.mkDefault true;
    assertions = [
      {
        assertion = !(lib.any (p: lib.getName p == "linux-firmware") packages);
        message = ''
          hardware.gts9uwifi: linux-firmware is in hardware.firmware. Its files for the
          GPU and Wi-Fi would replace the tablet's own ones (docs/firmware.md). Add only
          the files that you need, as a package of their own.
        '';
      }
    ];
  };
}
