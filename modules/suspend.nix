# Suspend. After a deep sleep the internal storage can come back read-only (known
# issue of the port), so it is off.
{ config, lib, ... }:
let
  cfg = config.hardware.gts9uwifi;
in
{
  options.hardware.gts9uwifi.suspend.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = ''
      Let the tablet suspend. Nobody has tried it on NixOS. With the port on
      Ubuntu the internal storage is sometimes read-only after a deep sleep,
      until a restart. The cycle at boot (panel.recoverAtBoot) does not need this.
    '';
  };

  config = lib.mkIf (cfg.enable && !cfg.suspend.enable) {
    systemd.sleep.settings.Sleep = {
      AllowSuspend = lib.mkDefault "no";
      AllowHibernation = lib.mkDefault "no";
      AllowHybridSleep = lib.mkDefault "no";
      AllowSuspendThenHibernate = lib.mkDefault "no";
    };
  };
}
