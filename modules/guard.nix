# The guard for steps that can hang or reset the tablet: the suspend cycle of the
# panel, the start of the audio DSP and, on Perpetua, of Wi-Fi, the cameras and the
# sensors.
#
# guarded NAME COMMAND...: the file NAME-started is on the disk before COMMAND
# starts and goes when it returns, so after a hang the next boot does without it
# and the ways in stay open. Not more than once per boot: a switch starts failed
# units again.
#
# A unit that uses it needs KillMode = "mixed" and TimeoutStopSec = 15, so that a planned
# restart in the middle lets COMMAND end. The exceptions are the panel cycle (./panel.nix)
# and the sensors after a sleep (./sensors.nix).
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
      # A planned restart in the middle is no hang: this shell notes the TERM, waits for
      # the command and goes on. For that systemd must send TERM only to this shell and
      # give the command 15 s. A command that had to be killed (137) hung.
      trap : TERM
      journalctl --sync || true
      sync
      code=0
      "$@" || code=$?
      [ "$code" = 137 ] || rm "$started"
      exit "$code"
    '';
  };
}
