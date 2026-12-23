# The way in over the USB cable: the tablet is a network card with a fixed address
# and a DHCP server, and a serial port. It needs nothing but the kernel, so it
# works while the screen is black and Wi-Fi is not set up.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.hardware.gts9uwifi;
  gadget = cfg.usbGadget;
  mac = lib.types.strMatching "[0-9a-f]{2}(:[0-9a-f]{2}){5}";
  configure = pkgs.writeShellApplication {
    name = "tabs9u-usb-gadget";
    runtimeInputs = [ pkgs.coreutils ];
    # One word per controller is wanted there.
    excludeShellChecks = [ "SC2086" ];
    text = builtins.readFile ../device/usb-gadget.sh;
  };
in
{
  options.hardware.gts9uwifi.usbGadget = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        The USB network (interface usb0, address `usbGadget.address`) and the
        serial port on the USB-C port. The firewall opens the ports of
        services.openssh on it, and DHCP. The computer gets an address but no
        route and no DNS server, so its internet connection stays.
      '';
    };
    address = lib.mkOption {
      type = lib.types.strMatching "([0-9]{1,3}[.]){3}[0-9]{1,3}";
      default = "10.42.91.1";
      description = ''
        The address of the tablet on the cable. The network has 24 bits, and DHCP
        gives the computer an address from .10 on. The tablet has it at once, so
        an address that you set by hand on the computer works before DHCP answers.
      '';
    };
    product = lib.mkOption {
      type = lib.types.str;
      default = "SM-X910 NixOS";
      description = "The name of the USB device, as the computer shows it. The tools of this flake look for the default.";
    };
    hostMac = lib.mkOption {
      type = mac;
      default = "02:91:00:00:00:01";
      description = "The MAC address of the computer's end, in lower case. It is fixed, so the computer keeps one name for the interface.";
    };
    deviceMac = lib.mkOption {
      type = mac;
      default = "02:91:00:00:00:02";
      description = "The MAC address of the tablet's end, in lower case. Give two tablets on one computer different pairs.";
    };
    serialLogin = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        A login prompt on the serial port (/dev/ttyACM0 on the computer). It asks
        for a password, so a system with SSH keys only does not need it. The
        rescue shell of the boot image uses this port too, whatever this says.
      '';
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      (lib.mkIf gadget.enable {
        boot.kernelModules = [
          "libcomposite"
          "usb_f_ncm"
          "usb_f_acm"
        ];

        systemd.services.tabs9u-usb-gadget = {
          description = "USB network and serial port to a computer";
          wantedBy = [ "multi-user.target" ];
          after = [ "sys-kernel-config.mount" ];
          requires = [ "sys-kernel-config.mount" ];
          unitConfig.StartLimitIntervalSec = 0;
          # A restart cuts the SSH connection that does the switch.
          restartIfChanged = false;
          environment = {
            PRODUCT = gadget.product;
            HOST_MAC = gadget.hostMac;
            DEVICE_MAC = gadget.deviceMac;
          };
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
            ExecStart = lib.getExe configure;
            TimeoutStartSec = 90;
            # The controller is absent while the port is a USB host.
            Restart = "on-failure";
            RestartSec = 5;
            # networkd gives the port this address and DHCP, but only after udev
            # has seen every device. SSH works without both.
            ExecStartPost = [
              "-${pkgs.iproute2}/bin/ip address replace ${gadget.address}/24 dev usb0"
              "-${pkgs.iproute2}/bin/ip link set usb0 up"
            ];
          };
          # Writing to a gadget that is not bound is an error.
          preStop = ''
            udc=/sys/kernel/config/usb_gadget/tabs9u/UDC
            if [ -e "$udc" ] && [ -n "$(cat "$udc")" ]; then echo "" > "$udc"; fi
          '';
        };

        systemd.network = {
          enable = true;
          wait-online.enable = lib.mkDefault false;
          networks."10-tabs9u-usb" = {
            matchConfig.Name = "usb0";
            address = [ "${gadget.address}/24" ];
            networkConfig = {
              DHCPServer = true;
              # Without this networkd takes the address away each time the
              # computer's end goes down.
              ConfigureWithoutCarrier = true;
              IPv6AcceptRA = false;
            };
            dhcpServerConfig = {
              PoolOffset = 10;
              PoolSize = 20;
              EmitDNS = false;
              EmitRouter = false;
            };
            linkConfig.RequiredForOnline = false;
          };
        };
        networking.networkmanager.unmanaged = [ "usb0" ];
        networking.firewall.interfaces.usb0 = {
          allowedUDPPorts = [ 67 ];
          allowedTCPPorts = lib.mkIf config.services.openssh.enable config.services.openssh.ports;
        };
      })

      (lib.mkIf (gadget.enable && gadget.serialLogin) {
        # The prompt starts when the port appears. An instance in wantedBy would
        # start before it is there and never again.
        services.udev.extraRules = ''
          SUBSYSTEM=="tty", KERNEL=="ttyGS0", TAG+="systemd", ENV{SYSTEMD_WANTS}+="serial-getty@ttyGS0.service"
        '';
        # No TTY reset. Until a computer opens the port, a write to it blocks, and
        # systemd holds the lock of /dev/console while it resets a terminal. That
        # stops every later unit with a terminal, and at the shutdown systemd
        # itself. agetty sets up the line anyway.
        #
        # NixOS gives this file the name of the drop-in of the template, which it
        # then hides, so it repeats the program of the template.
        systemd.services."serial-getty@ttyGS0" = {
          overrideStrategy = "asDropin";
          restartIfChanged = false;
          serviceConfig = {
            TTYReset = false;
            ExecStart = config.systemd.services."serial-getty@".serviceConfig.ExecStart;
          };
        };
      })

      (lib.mkIf (!gadget.enable) {
        warnings = [
          ''
            hardware.gts9uwifi.usbGadget.enable is false. When the screen stays black and
            Wi-Fi is not set up yet, nobody can reach the tablet.
          ''
        ];
      })
    ]
  );
}
