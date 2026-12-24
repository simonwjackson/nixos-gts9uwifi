# Sound: the late start of the audio DSP, the port's ALSA profile, PipeWire.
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
  ucm = pkgs.runCommand "tabs9u-ucm" { } ''
    cp -r ${pkgs.alsa-ucm-conf}/share/alsa/ucm2 "$out"
    chmod -R u+w "$out"
    cp -r ${sources.port}/packaging/ubuntu-gts9u-device/usr/share/alsa/ucm2/. "$out/"
  '';
in
{
  options.hardware.gts9uwifi.audio = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Sound: start the audio DSP, give WirePlumber the port's ALSA profile, and
        turn PipeWire on. The volume of the speakers is the port's careful one.
        Do not raise the gain: nobody has calibrated the speaker protection.
      '';
    };
    dspDelay = lib.mkOption {
      type = lib.types.str;
      default = "90s";
      description = ''
        How long after the boot the audio DSP starts. A start during the suspend
        cycle of the panel leaves the microphones silent, so it comes well after
        that. When the start hangs the tablet, the next boot leaves it out.
      '';
    };
    keepBusVotes = lib.mkOption {
      type = lib.types.bool;
      default = !onPerpetua;
      defaultText = lib.literalMD "`true` with the port's kernel";
      description = ''
        Leave the driver `icc_bwmon` out, so that the memory buses stay at the full
        bandwidth of the boot. The audio DSP needs that with the port's kernel. With
        linux-perpetua it has its own bus path, and the buses can slow down
        (docs/perpetua.md).
      '';
    };
  };

  config = lib.mkMerge [
    # Also without sound: this driver would start the DSP during the panel cycle.
    (lib.mkIf (cfg.enable && onPerpetua) { boot.blacklistedKernelModules = [ "qcom_q6v5_pas" ]; })
    (lib.mkIf (cfg.enable && cfg.audio.enable) {
      assertions = [
        {
          assertion = cfg.audio.keepBusVotes || onPerpetua;
          message = ''
            hardware.gts9uwifi: audio.keepBusVotes = false resets the tablet when the
            audio DSP starts with the port's kernel. Only linux-perpetua can do without.
          '';
        }
      ];
      # With the port's kernel the DSP needs the bus votes of the bootloader: the device
      # tree gives it no interconnect path of its own. With these three bound,
      # sync_state drops the LPASS path to memory to 0, and the start of the DSP resets
      # the whole tablet (measured on an SM-X910 with 7.2.9, 2026-12-23). The Ubuntu
      # port does not have them. Cost: the buses stay at full bandwidth.
      #
      # On Perpetua the DSP has a path, and icc_bwmon loads. videocc_sm8550 stays out:
      # it also holds the power domains, nobody has tried it, and the video decoder that
      # it feeds is off in the device tree (../docs/perpetua.md).
      #
      # Without sound the votes may go. Then nothing starts the DSP: on 7.2.9 the
      # driver tries once, before the root is mounted, and finds no firmware, and
      # on Perpetua it does not load. Do not start it by hand in such a system.
      boot.blacklistedKernelModules = [
        "qcrypto"
        "videocc_sm8550"
      ]
      ++ lib.optional cfg.audio.keepBusVotes "icc_bwmon";
      # A timer, so that no boot target waits for it.
      systemd.timers.tabs9u-adsp = {
        wantedBy = [ "timers.target" ];
        timerConfig.OnBootSec = cfg.audio.dspDelay;
      };
      systemd.services.tabs9u-adsp = {
        after = [ "tabs9u-panel.service" ];
        unitConfig.ConditionPathExists = "/lib/firmware/qcom/sm8550/adsp.mdt";
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          TimeoutStartSec = 60;
          KillMode = "mixed";
          TimeoutStopSec = 15;
        };
        restartIfChanged = false;
        path = lib.optional onPerpetua pkgs.kmod;
        script =
          if onPerpetua then
            # The driver is a module and starts the DSP itself when it loads.
            ''
              exec ${guarded} adsp ${pkgs.bash}/bin/bash -c \
                "modprobe qcom_q6v5_pas && sleep 10 && grep -x running /sys/class/remoteproc/remoteproc*/state"
            ''
          else
            # The driver is built in. It asked for its firmware before the root was
            # mounted and went on without it.
            ''
              for dsp in /sys/class/remoteproc/remoteproc*; do
                [ "$(cat "$dsp/name")" = adsp ] || continue
                [ "$(cat "$dsp/state")" != running ] || exit 0
                # A DSP that crashes does so in the first seconds.
                exec ${guarded} adsp ${pkgs.bash}/bin/bash -c "echo start > $dsp/state && sleep 10 && cat $dsp/state"
              done
              echo "there is no adsp" >&2
              exit 1
            '';
      };

      # A speaker amplifier that sleeps loses its clock setting, and the driver does
      # not see that, so it stays silent. The port keeps the four awake too
      # (90-gts9u-cs35l45-no-hibernate.rules). "bind" is for a driver that is a
      # module: the device has none yet at "add".
      services.udev.extraRules = ''
        ACTION=="add|bind", SUBSYSTEM=="i2c", DRIVERS=="cs35l45", ATTR{power/control}="on"
      '';

      services.pipewire = {
        enable = lib.mkDefault true;
        alsa.enable = lib.mkDefault true;
        pulse.enable = lib.mkDefault true;
      };
      systemd.user.services.wireplumber.environment.ALSA_CONFIG_UCM2 = "${ucm}";
    })
  ];
}
