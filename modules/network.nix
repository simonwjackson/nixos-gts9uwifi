# Wi-Fi (WCN7850, ath12k) through NetworkManager.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.hardware.gts9uwifi;
  onPerpetua = cfg.kernel.source == "perpetua";
in
{
  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      { networking.networkmanager.enable = lib.mkDefault true; }

      (lib.mkIf (!onPerpetua) { boot.kernelModules = [ "ath12k" ]; })

      # On Perpetua the Wi-Fi firmware can hang the resume of the panel cycle. Its
      # driver is a module there, so it can wait. A blacklisted module loads only
      # by name.
      (lib.mkIf onPerpetua {
        boot.blacklistedKernelModules = [ "ath12k_wifi7" ];
        systemd.services.tabs9u-wifi = {
          description = "Start Wi-Fi after the panel";
          wantedBy = [ "multi-user.target" ];
          after = [ "tabs9u-panel.service" ];
          path = [ pkgs.kmod ];
          # No target waits for it.
          serviceConfig = {
            Type = "exec";
            RemainAfterExit = true;
            KillMode = "mixed";
            TimeoutStopSec = 15;
          };
          restartIfChanged = false;
          # A firmware that crashes does so in the first seconds.
          script = ''
            exec ${cfg.build.guarded} wifi ${pkgs.bash}/bin/bash -c "modprobe ath12k_wifi7 && sleep 10"
          '';
        };
      })
    ]
  );
}
