# Sleep (../docs/sleep.md). With linux-perpetua `systemctl suspend` or a closed cover puts
# the tablet into deep sleep. With the port's kernel it is off: there the internal storage
# can come back read-only.
#
#   tabs9u-sleep       ../device/sleep-before.sh, then the sleep, then sleep-after.sh. When
#                      the first one fails, systemd does not start the sleep
#   tabs9u-sleep-off   the last sleep did not come back, so there is no sleep any more
#   /var/lib/tabs9u/sleep-started   there while the tablet sleeps, and after such a hang
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.hardware.gts9uwifi;
  onPerpetua = cfg.kernel.source == "perpetua";
  ram = "/run/tabs9u-sleep";
  mark = "/var/lib/tabs9u/sleep-started";
  off = "/run/systemd/sleep.conf.d/tabs9u.conf";
  inherit (config.boot.kernelPackages) kernel;
  package = import ../pkgs/sleep-guard { inherit lib kernel; };
in
{
  options.hardware.gts9uwifi.sleep = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = onPerpetua;
      defaultText = lib.literalMD "`true` with linux-perpetua";
      description = ''
        Let the tablet sleep: at `systemctl suspend` and when its cover closes. Nothing
        here makes it sleep after some time without use. A sleep that hangs restarts the
        tablet and turns sleep off until you turn it on again (docs/sleep.md).
      '';
    };
    guard = lib.mkOption {
      type = lib.types.str;
      internal = true;
      default = "${package}/lib/modules/${kernel.modDirVersion}/extra/sleep_guard.ko";
      description = "sleep_guard for the running kernel. The virtual machine test has another one.";
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        systemd.sleep.settings.Sleep = {
          AllowSuspend = lib.mkDefault (if cfg.sleep.enable then "yes" else "no");
          AllowHibernation = lib.mkDefault "no";
          AllowHybridSleep = lib.mkDefault "no";
          AllowSuspendThenHibernate = lib.mkDefault "no";
        };
      }
      (lib.mkIf cfg.sleep.enable {
        assertions = [
          {
            assertion = onPerpetua;
            message = ''hardware.gts9uwifi: sleep.enable needs kernel.source = "perpetua" (docs/sleep.md).'';
          }
        ];

        services.logind.settings.Login = {
          HandleLidSwitch = lib.mkDefault "suspend";
          HandleLidSwitchExternalPower = lib.mkDefault "suspend";
          HandleLidSwitchDocked = lib.mkDefault "ignore";
          IdleAction = lib.mkDefault "ignore";
          # logind's own answer is to switch the tablet off, also at the press that wakes it.
          HandlePowerKey = lib.mkDefault "ignore";
          # After a wake-up the cover may close again soon. 30 s is for docks.
          HoldoffTimeoutSec = lib.mkDefault "5s";
        };
        systemd.sleep.settings.Sleep = {
          SuspendState = lib.mkDefault "mem"; # no light sleep when the deep one fails
          MemorySleepMode = lib.mkDefault "deep";
        };

        systemd.services.tabs9u-sleep = {
          description = "Prepare the tablet for sleep, and bring it back";
          before = [
            "sleep.target"
            "systemd-suspend.service"
          ];
          unitConfig = {
            DefaultDependencies = false;
            StopWhenUnneeded = true;
          };
          path = [
            pkgs.bash # the script calls sh
            pkgs.kmod
            pkgs.util-linux
          ];
          environment = {
            BUSYBOX = "${pkgs.pkgsStatic.busybox}/bin/busybox";
            AFTER = ../device/sleep-after.sh;
            GUARD = cfg.sleep.guard;
          };
          restartIfChanged = false;
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
            ExecStart = "${pkgs.bash}/bin/bash ${../device/sleep-before.sh}";
            # From memory, and also when ExecStart failed or took too long.
            ExecStopPost = "-${ram}/bin/busybox sh ${ram}/after.sh";
            TimeoutStartSec = 75;
            TimeoutStopSec = 150;
          };
        };
        systemd.services.systemd-suspend = {
          requires = [ "tabs9u-sleep.service" ];
          after = [ "tabs9u-sleep.service" ];
        };

        systemd.services.tabs9u-sleep-off = {
          description = "Leave sleep off, because the last one did not come back";
          wantedBy = [ "multi-user.target" ];
          before = [ "systemd-logind.service" ];
          after = [ "systemd-remount-fs.service" ];
          unitConfig.ConditionPathExists = mark;
          path = [ pkgs.kmod ];
          restartIfChanged = false;
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
            TimeoutStartSec = 30;
          };
          script = ''
            battery=$(cat ${mark})
            if [ "''${battery:-100}" -lt 10 ]; then
              echo "The last sleep began at $battery % and did not end: an empty battery. Sleep stays on."
              rm ${mark}
              exit 0
            fi
            # logind reads this at each request, so a desktop's menu has no sleep then.
            mkdir -p ${dirOf off}
            printf '[Sleep]\nAllowSuspend=no\n' > ${off}
            echo "<3>The last sleep did not come back, so sleep is off. To try again: rm ${mark} ${off}" >&2
            # The end of the kernel log of that sleep, when the guard restarted the tablet.
            insmod ${cfg.sleep.guard} || exit 0
            if [ -e /sys/kernel/debug/sleep_guard/last ]; then
              install -m 0600 /sys/kernel/debug/sleep_guard/last /var/log/tabs9u-sleep-hang.log
              echo "its kernel log: /var/log/tabs9u-sleep-hang.log"
            fi
            rmmod sleep_guard
          '';
        };
      })
    ]
  );
}
