# The trial guard: a new system that starts and then dies or hangs must not need hands
# (../docs/recovery.md#a-trial-start). While /var/lib/tabs9u/trial exists, the flag of
# the bootloader asks for the recovery, so the next restart ends in TWRP. After five
# healthy minutes the flag and the file go away.
#
# Nothing makes that file by itself. A kernel that dies before systemd is not covered.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.hardware.gts9uwifi;
  flag = pkgs.writeShellScriptBin "tabs9u-param-boot" ''
    export PATH=${
      lib.makeBinPath (
        with pkgs;
        [
          coreutils
          util-linux
        ]
      )
    }
    ${builtins.readFile ../device/param-boot.sh}
  '';
  trial = "/var/lib/tabs9u/trial";
in
{
  options.hardware.gts9uwifi.trialGuard.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = ''
      The trial guard and the command `tabs9u-param-boot`. After
      `touch /var/lib/tabs9u/trial` the next start is on trial: when the tablet
      restarts within five minutes, it starts TWRP, where `adb` answers. Without that
      file the guard does nothing. It writes one byte of Samsung's partition `param`.
    '';
  };

  config = lib.mkIf (cfg.enable && cfg.trialGuard.enable) {
    environment.systemPackages = [ flag ];
    systemd.services.tabs9u-trial = {
      description = "Ask for the recovery until this trial start has proven itself";
      wantedBy = [ "sysinit.target" ];
      after = [
        "systemd-remount-fs.service"
        "systemd-udev-trigger.service"
      ];
      unitConfig = {
        DefaultDependencies = false;
        ConditionPathExists = trial;
      };
      serviceConfig = {
        Type = "oneshot";
        TimeoutStartSec = 30;
      };
      # udev makes /dev/disk/by-partlabel, some moments after the trigger.
      script = ''
        for _ in $(seq 100); do [ ! -e /dev/disk/by-partlabel/param ] || break; sleep 0.1; done
        ${lib.getExe flag} recovery
      '';
    };
    systemd.timers.tabs9u-trial-passed = {
      wantedBy = [ "timers.target" ];
      timerConfig.OnBootSec = "5min";
    };
    systemd.services.tabs9u-trial-passed = {
      description = "End the trial start";
      unitConfig.ConditionPathExists = trial;
      serviceConfig = {
        Type = "oneshot";
        TimeoutStartSec = 60;
      };
      restartIfChanged = false;
      script = ''
        # Reachable, and the root can be written. Else the flag stays.
        systemctl is-active --quiet sshd.service
        echo ok > ${trial}.write && sync && rm ${trial}.write
        ${lib.getExe flag} normal
        rm -f ${trial}
        echo "the trial start passed"
      '';
    };
  };
}
