# The panel after a cold boot. It stays black until the display hardware has gone
# through one platform suspend cycle (../docs/recovery.md#the-screen).
sources:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.hardware.gts9uwifi;
  onPerpetua = cfg.kernel.source == "perpetua";
  inherit (cfg.build) guarded;
  cycle = "${sources.port}/packaging/ubuntu-gts9u-device/usr/libexec/ubuntu-gts9u-panel-coldboot-recover";
in
{
  options.hardware.gts9uwifi.panel.recoverAtBoot = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = ''
      Run one platform suspend cycle at boot, which wakes the panel after a cold
      start. Without it the screen stays black until the first suspend. The cycle
      also suspends the internal storage. When it does not come back, the next
      boot leaves it out.
    '';
  };

  config = lib.mkIf (cfg.enable && cfg.panel.recoverAtBoot) {
    # The cycle suspends every driver, so it comes before the USB gadget. It can
    # fail or take its time without holding tty1 for more than 65 seconds.
    systemd.services.tabs9u-panel = {
      wantedBy = [ "multi-user.target" ];
      before = [
        "getty@tty1.service"
        "tabs9u-usb-gadget.service"
      ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        TimeoutStartSec = 60;
        TimeoutStopSec = 5;
        # Never SIGTERM. The port's script handles it by switching the test mode
        # off, and then goes on to a real suspend that nothing ends.
        KillSignal = "SIGKILL";
      };
      restartIfChanged = false;
      path = [ pkgs.util-linux ];
      # After a cold boot the port's kernel finds the panel's controller dead (ID
      # 00 00 00). Perpetua switches the display hardware off and on itself on
      # SM8550 (mdss_probe), so the panel can be alive already. Then skip the
      # cycle: it is the one step of this boot that can lose the root filesystem.
      script =
        lib.optionalString onPerpetua ''
          if dmesg | grep 'ana38407 panel id' | tail -n1 | grep -q '80 00 04'; then
            echo "the panel answers with its ID; no suspend cycle"
            # The DisplayPort driver waits for the end of a first suspend. This test
            # level gives it one: it only freezes the processes for a moment.
            delay=/sys/module/suspend/parameters/pm_test_delay
            old=$(cat $delay)
            echo 0 > $delay
            echo freezer > /sys/power/pm_test
            echo mem > /sys/power/state || echo "DisplayPort stays off until a suspend cycle"
            echo none > /sys/power/pm_test
            echo "$old" > $delay
            exit 0
          fi
        ''
        + ''
          grep -qw platform /sys/power/pm_test
          # Drivers that still load would stop the cycle.
          udevadm settle --timeout=15 || true
          exec ${guarded} panel ${pkgs.bash}/bin/bash ${cycle}
        '';
    };

    # The cycle by hand, for a panel that answers but stays dark. At a signal
    # (Ctrl-C, a lost SSH connection) the port's script would go on to a real
    # suspend. A signal that is ignored here stays ignored there.
    environment.systemPackages = [
      (pkgs.writeShellScriptBin "tabs9u-panel-cycle" ''
        trap "" HUP INT TERM
        exec ${pkgs.bash}/bin/bash ${cycle}
      '')
    ];
  };
}
