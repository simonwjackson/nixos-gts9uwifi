# The guard for steps that can hang or reset the tablet: the suspend cycle of the
# panel, the start of the audio DSP and, on Perpetua, of Wi-Fi, the cameras and the
# sensors.
#
# guarded NAME COMMAND...: the file NAME-started is on the disk before COMMAND
# starts and goes when it returns, so after a hang the next boot does without it
# and the ways in stay open. Not more than once per boot: a switch starts failed
# units again.
{
  config,
  lib,
  pkgs,
  ...
}:
{
  config = lib.mkIf config.hardware.gts9uwifi.enable {
    hardware.gts9uwifi.build.guarded = pkgs.writeShellScript "tabs9u-guarded" ''
      started=/var/lib/tabs9u/$1-started
      if [ -e "/run/tabs9u-$1" ]; then echo "already done in this boot"; exit 0; fi
      touch "/run/tabs9u-$1"; shift
      if [ -e "$started" ]; then
        echo "<3>The last start did not come back, so this boot skips it. To try again: rm $started, then reboot." >&2
        exit 1
      fi
      mkdir -p /var/lib/tabs9u
      touch "$started"
      journalctl --sync || true
      sync
      code=0
      "$@" || code=$?
      rm "$started"
      exit "$code"
    '';
  };
}
