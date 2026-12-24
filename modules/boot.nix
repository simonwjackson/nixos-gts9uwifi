# The root filesystem, its growth, and the hook that writes the four boot
# partitions on a switch (../docs/boot-chain.md).
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.hardware.gts9uwifi;
  images = cfg.bootImages;
  tools = lib.fileset.toSource {
    root = ../device;
    fileset = lib.fileset.unions [
      ../device/boot-set.sh
      ../device/restore.sh
    ];
  };
  hook = pkgs.writeShellScript "tabs9u-install-boot" ''
    export PATH=${
      lib.makeBinPath (
        with pkgs;
        [
          coreutils
          diffutils
          gawk
          gnugrep
          util-linux
        ]
      )
    }
    images=${images}
    tools=${tools}
    . ${../device/switch-hook.sh}
  '';
in
{
  options.hardware.gts9uwifi.boot = {
    fileSystems = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Mount `/` from the ext4 filesystem with the label TABS9U_ROOT, which the installer makes.";
    };
    growRoot = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Grow the root filesystem to the size of its partition. The installer
        writes a small one. The growth starts after SSH and holds up nothing.
        After a power cut it goes on at the next boot. At the full size it does
        nothing.
      '';
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        boot.kernelPackages = pkgs.linuxPackagesFor cfg.kernel.package;
        # The kernel is cross-built on x86_64, and NixOS takes the file name from
        # the build platform (bzImage). Every kernel for this tablet is an arm64 Image.
        system.boot.loader.kernelFile = lib.mkForce "Image";
        # The boot images carry their own small /init.
        boot.initrd.enable = false;
        # The bootloader reads the device tree from vendor_boot.
        hardware.deviceTree.enable = lib.mkDefault false;

        boot.loader.grub.enable = false;
        boot.loader.systemd-boot.enable = false;
        boot.loader.external = {
          enable = true;
          installHook = "${hook}";
        };
        # The hook uses this to find the generation that belongs to a boot set.
        system.systemBuilderCommands = "ln -s ${images} $out/tabs9u-images";

        # The first boot tells Nix which store paths the image has.
        systemd.services.tabs9u-register = {
          wantedBy = [ "sysinit.target" ];
          before = [
            "sysinit.target"
            "nix-daemon.service"
          ];
          after = [ "local-fs.target" ];
          unitConfig = {
            ConditionPathExists = "/nix-path-registration";
            DefaultDependencies = false;
          };
          serviceConfig = {
            Type = "oneshot";
            TimeoutStartSec = 300;
          };
          script = ''
            ${config.nix.package}/bin/nix-store --load-db < /nix-path-registration
            rm /nix-path-registration
          '';
        };

        # Emergency mode is a prompt on a black screen without network. Go on booting.
        systemd.enableEmergencyMode = lib.mkDefault false;
        # After a hang TWRP reads /var/log/journal: lose seconds, not five minutes.
        services.journald.settings.Journal = {
          SyncIntervalSec = lib.mkDefault "10s";
          SystemMaxUse = lib.mkDefault "1G";
        };
      }

      (lib.mkIf (cfg.kernel.source == "perpetua") {
        # Nothing here uses the secure world or the fingerprint reader, so their drivers
        # load only by name.
        boot.blacklistedKernelModules = [
          "qcomtee"
          "egis_el721"
          "snvm"
          "spcom"
          "spss_utils"
          "qcom_spss"
          "qcom_glink_spss"
          "qcom_sp_hlos_heap"
          "qcom_spss_irq"
        ];
        # /dev/watchdog is the hypervisor's (../pkgs/kernel/perpetua/patches/0012).
        # systemd would start it at each restart, and it has not reset a tablet yet.
        systemd.settings.Manager.RebootWatchdogSec = lib.mkDefault "off";
      })

      (lib.mkIf cfg.boot.fileSystems {
        fileSystems."/" = {
          device = "/dev/disk/by-label/TABS9U_ROOT";
          fsType = "ext4";
        };
      })

      (lib.mkIf cfg.boot.growRoot {
        # NixOS' own autoResize holds every other unit until the resize ends. This
        # one starts when the ways in are up, and no target waits for it.
        systemd.services.tabs9u-grow = {
          wantedBy = [ "multi-user.target" ];
          after = [
            "tabs9u-panel.service"
            "tabs9u-usb-gadget.service"
            "sshd.service"
          ];
          restartIfChanged = false;
          serviceConfig = {
            Type = "exec";
            ExecStart = "${config.systemd.package}/lib/systemd/systemd-growfs /";
            Restart = "on-failure";
            RestartSec = 60;
          };
        };
      })
    ]
  );
}
