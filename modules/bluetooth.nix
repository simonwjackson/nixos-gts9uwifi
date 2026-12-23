# Bluetooth (WCN7850): a late second probe, and the address of this tablet.
sources:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.hardware.gts9uwifi;
  device = "${sources.port}/packaging/ubuntu-gts9u-device/usr";
in
{
  options.hardware.gts9uwifi.bluetooth.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = ''
      Bluetooth. The driver is built into the kernel and asks for its firmware
      before the root is mounted, so a service probes it again. Another service
      reads the tablet's own address from the partition efs, read-only.
    '';
  };

  config = lib.mkIf (cfg.enable && cfg.bluetooth.enable) {
    hardware.bluetooth.enable = lib.mkDefault true;

    # Probe the serial device again, once, when the kernel had no firmware for it
    # or made no controller.
    systemd.services.tabs9u-bluetooth-firmware = {
      wantedBy = [ "multi-user.target" ];
      after = [ "tabs9u-panel.service" ];
      before = [
        "bluetooth.service"
        "tabs9u-bluetooth-address.service"
      ];
      unitConfig.ConditionPathExists = "/lib/firmware/qca/hmtbtfw20.tlv";
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        TimeoutStartSec = 30;
        TimeoutStopSec = 5;
      };
      restartIfChanged = false;
      path = [ pkgs.util-linux ];
      script = ''
        if [ -e /sys/class/bluetooth/hci0 ] && ! dmesg | grep -q 'firmware load for qca/.* failed'; then
          exit 0
        fi
        cd /sys/bus/serial/drivers/hci_uart_qca || exit 0
        for port in /sys/bus/serial/devices/serial*/of_node/compatible; do
          grep -zqx 'qcom,wcn7850-bt' "$port" || continue
          name=''${port#/sys/bus/serial/devices/}; name=''${name%%/*}
          echo "probing $name again"
          [ ! -e "$name" ] || echo "$name" > unbind
          echo "$name" > bind || true
        done
      '';
    };

    systemd.services.tabs9u-bluetooth-address = {
      wantedBy = [ "multi-user.target" ];
      after = [ "bluetooth.service" ];
      wants = [ "bluetooth.service" ];
      unitConfig.ConditionPathExists = "/dev/disk/by-partlabel/efs";
      path = [
        pkgs.bluez
        pkgs.util-linux
        pkgs.gnused
      ];
      serviceConfig = {
        Type = "oneshot";
        TimeoutStartSec = 120;
        PrivateMounts = true;
      };
      script = "exec ${pkgs.bash}/bin/bash ${device}/libexec/ubuntu-gts9u-bluetooth-address";
    };
  };
}
