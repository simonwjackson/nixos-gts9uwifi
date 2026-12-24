# The four cameras (../docs/cameras.md). Phonewave's braun owns the camera hardware,
# and braun-loopback gives its cameras to every app as webcams.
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
  # /dev/video40 and up, in the order of ../pkgs/cameras/loopback.toml.
  names = [
    "Front camera"
    "Back camera"
    "Front ultrawide camera"
    "Back ultrawide camera"
  ];
  each = value: lib.concatMapStringsSep "," (_: toString value) names;
  # Text without machine code comes from the x86_64 builder.
  buildPkgs = import pkgs.path { system = "x86_64-linux"; };
  braun = import ../pkgs/cameras/braun.nix {
    inherit pkgs;
    inherit (sources) phonewave;
  };
  loopbackModule = import ../pkgs/cameras/v4l2loopback.nix {
    inherit lib;
    inherit (config.boot.kernelPackages) kernel;
    pkgs = buildPkgs;
  };
in
{
  options.hardware.gts9uwifi.cameras.enable = lib.mkOption {
    type = lib.types.bool;
    default = onPerpetua;
    defaultText = lib.literalMD "`true` with linux-perpetua";
    description = ''
      The four cameras, through the service braun and as four webcams. Apps in the
      session of a user see the webcams. Only braun may open the raw devices.
    '';
  };

  config = lib.mkMerge [
    # Also without cameras. The power domains of the camera hardware are in camcc: a user
    # of them that loads long before camcc gives up and does not try again.
    (lib.mkIf (cfg.enable && onPerpetua) {
      boot.blacklistedKernelModules = [
        "camcc_sm8550"
        "i2c_qcom_cci"
        "qcom_camss"
      ];
    })
    (lib.mkIf (cfg.enable && cfg.cameras.enable) {
      assertions = [
        {
          assertion = onPerpetua;
          message = ''hardware.gts9uwifi: cameras.enable needs kernel.source = "perpetua" (docs/cameras.md).'';
        }
      ];

      # The three together, when the ways in are up, and guarded: a driver that takes
      # the tablet down stays out at the next start. The drivers of the sensors and the
      # focus motor load by themselves then.
      systemd.timers.tabs9u-cameras = {
        wantedBy = [ "timers.target" ];
        timerConfig.OnBootSec = "40s";
      };
      systemd.services.tabs9u-cameras = {
        description = "Load the camera drivers";
        after = [ "tabs9u-panel.service" ];
        path = [ pkgs.kmod ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          TimeoutStartSec = 60;
          KillMode = "mixed";
          TimeoutStopSec = 15;
        };
        restartIfChanged = false;
        script = ''
          exec ${cfg.build.guarded} cameras ${pkgs.bash}/bin/bash -c \
            "modprobe -a camcc_sm8550 i2c_qcom_cci qcom_camss && sleep 10"
        '';
      };

      environment.systemPackages = [ braun ]; # braunctl
      environment.etc = {
        "braun/loopback.toml".source = ../pkgs/cameras/loopback.toml;
      }
      // lib.mapAttrs' (
        name: _: lib.nameValuePair "braun/${name}" { source = ../pkgs/cameras/calibration + "/${name}"; }
      ) (builtins.readDir ../pkgs/cameras/calibration);

      # Upstream's braun.sysusers. The system bus starts the daemon at the first call.
      users.groups.braun = { };
      users.users.braun = {
        isSystemUser = true;
        group = "braun";
        extraGroups = [ "video" ];
      };
      services.dbus.packages = [ braun ];
      systemd.packages = [ braun ];

      boot.extraModulePackages = [ loopbackModule ];
      boot.kernelModules = [ "v4l2loopback" ];
      # exclusive_caps: an app sees a camera, not an output. Chromium needs that.
      # max_buffers: not more than 4. The module gives every reader this number, and
      # PipeWire 1.6.8 asks for 4 and crashes when it gets more (spa_v4l2_use_buffers
      # writes past its list), which stops the sound too. The port has 4 as well.
      boot.extraModprobeConfig = ''
        options v4l2loopback devices=${toString (lib.length names)} video_nr=40,41,42,43 exclusive_caps=${each 1} max_buffers=4 card_label="${lib.concatStringsSep "," names}"
      '';
      # One writer per webcam. It opens a camera only while an app reads.
      systemd.user.services.braun-loopback = {
        wantedBy = [ "default.target" ];
        unitConfig.ConditionUser = "!@system";
        # A webcam offers pictures only after braun-loopback has set the format, and
        # PipeWire looks once. So this unit is ready when all have one, or after 5 s.
        serviceConfig.ExecStartPost = "-${buildPkgs.writeScript "tabs9u-webcams-ready" ''
          #!${pkgs.runtimeShell}
          for _ in {1..50}; do
            ready=0
            for state in /sys/class/video4linux/video4[0-3]/state; do
              [ "$(< "$state")" != capture ] || ready=$((ready + 1))
            done
            [ "$ready" -lt ${toString (lib.length names)} ] || exit 0
            ${pkgs.coreutils}/bin/sleep 0.1
          done
        ''}";
      };
      systemd.user.services.wireplumber = {
        after = [ "braun-loopback.service" ];
        wants = [ "braun-loopback.service" ];
      };

      # The camera hardware has some 60 device nodes that give an app nothing: raw
      # sensor data at best. Only braun may open them. The number is between systemd's
      # 70-uaccess and 73-seat-late, which gives the nodes to the user.
      services.udev.packages = [
        (buildPkgs.writeTextDir "lib/udev/rules.d/72-tabs9u-cameras.rules" ''
          ACTION=="remove", GOTO="tabs9u_cameras_end"
          SUBSYSTEM=="video4linux", KERNEL=="v4l-subdev*", GROUP="braun", MODE="0660", TAG-="uaccess"
          SUBSYSTEM=="video4linux", KERNEL=="video*", ATTR{name}=="msm_vfe*", GROUP="braun", MODE="0660", TAG-="uaccess"
          SUBSYSTEM=="media", DRIVERS=="qcom-camss", GROUP="braun", MODE="0660", TAG-="uaccess"
          LABEL="tabs9u_cameras_end"
        '')
      ];
      services.pipewire.wireplumber.configPackages = [
        (buildPkgs.writeTextDir "share/wireplumber/wireplumber.conf.d/50-tabs9u-camera.conf" (
          builtins.readFile ../pkgs/cameras/wireplumber.conf
        ))
      ];
    })
  ];
}
