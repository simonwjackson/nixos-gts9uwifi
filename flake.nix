{
  description = "NixOS on the Samsung Galaxy Tab S9 Ultra Wi-Fi (SM-X910, gts9uwifi, SM8550)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # agcarbajo's Ubuntu port, release v2.1.0: kernel patches, drivers and
    # configuration, the boot image packer, scripts and the audio profile.
    gts9uwifi-port = {
      url = "github:agcarbajo/ubuntu-galaxy-tab-s9-ultra/dde87e426428f1b840d46f3729ca765de0e92445";
      flake = false;
    };
    # The port at the commit whose device tree has started on the hardware. Do
    # not move it: Samsung's bootloader resets on other trees (docs/boot-chain.md).
    gts9uwifi-port-dts = {
      url = "github:agcarbajo/ubuntu-galaxy-tab-s9-ultra/5046f92f507d80b13d2e25c53a5d743861ba5a97";
      flake = false;
    };
    # Linux 7.2.9, the version that the port patches.
    gts9uwifi-linux = {
      url = "github:gregkh/linux/5fce161649b4d779d1b76d9fcd52dc77779774b8";
      flake = false;
    };
    # linux-perpetua through recompithecus/perpetuum, its integration fork, at
    # the tag that nixos-nx809j also pins (docs/perpetua.md).
    gts9uwifi-perpetua = {
      url = "github:recompithecus/perpetuum/integration/2026-12-19-86aaf6d01cf0";
      flake = false;
    };
    # Only for the recipe of Mesa 26.3.2 (pkgs/mesa.nix). A system that takes Mesa
    # from its own nixpkgs never fetches it.
    gts9uwifi-mesa-nixpkgs = {
      url = "github:NixOS/nixpkgs/a349d4b3ce421fa2a68b233bf13609665ebf0884";
      flake = false;
    };
    # braun, a camera service, at the commit that nixos-nx809j also uses. Reixo0's
    # fork has the bridge to webcams (docs/cameras.md).
    gts9uwifi-phonewave = {
      url = "github:Reixo0/phonewave/2d774032405b97f9294e21b15882702bd32362cc";
      flake = false;
    };
    # The tools that write Android boot images and their AVB footers.
    gts9uwifi-mkbootimg = {
      url = "github:LineageOS/android_system_tools_mkbootimg/lineage-22.2";
      flake = false;
    };
    gts9uwifi-avb = {
      url = "github:LineageOS/android_external_avb/lineage-22.2";
      flake = false;
    };
  };

  outputs =
    { self, nixpkgs, ... }@inputs:
    let
      inherit (nixpkgs) lib;
      sources = import ./pkgs/sources.nix inputs;
      # Everything builds and runs on x86_64-linux, except the programs of the
      # tablet's own system (aarch64-linux).
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      tablet = import ./pkgs {
        pkgs = nixpkgs.legacyPackages.aarch64-linux;
        inherit sources;
      };
      tools = import ./tools { inherit pkgs; };
      # The recovery that installs NixOS, for the tests: its programs read the ZIP.
      twrpImage = pkgs.fetchurl {
        url = "https://github.com/rainbowdashh/android_device_samsung_gts9u/releases/download/V2/TWRP-gts9u-V2.img";
        hash = "sha256-xx8jCoVC1SWkYTG88Dam3Hlp8ijav2HksjgCSbKqq0A=";
      };
      testZip = pkgs.writeShellApplication {
        name = "gts9uwifi-test-zip";
        runtimeInputs = with pkgs; [
          cpio
          python3
          qemu-user
        ];
        text = ''exec python3 ${./tests/twrp-memory.py} ${twrpImage} "$@"'';
      };
      tests = import ./tests { inherit pkgs sources; };
      example = self.nixosConfigurations.example;
      checkImages =
        name: images:
        pkgs.runCommand "check-boot-images-${name}" { } ''
          say() { echo "$*" >&2; }
          . ${./device/boot-set.sh}
          check_set ${images}
          touch "$out"
        '';
      onPerpetua = example.extendModules {
        modules = [ { hardware.gts9uwifi.kernel.source = "perpetua"; } ];
      };
    in
    {
      nixosModules.default = import ./modules sources;
      nixosModules.gts9uwifi = self.nixosModules.default;

      packages.x86_64-linux = {
        kernel = tablet.port.kernel;
        kernel-perpetua = tablet.perpetua.kernel;
        boot-images = tablet.port.images;
        boot-images-perpetua = tablet.perpetua.images;
        boot-sets = tablet.port.bootSets;
        boot-sets-perpetua = tablet.perpetua.bootSets;
        # For tests/vm.
        dummy-hcd = import ./tests/vm/dummy-hcd.nix {
          inherit lib;
          inherit (tablet.port) kernel;
        };
        # Reads a finished installer ZIP as TWRP does (docs/install.md).
        test-zip = testZip;
      }
      // tools;

      # The module and nothing personal, not even an SSH key. So its installer ZIP
      # does not build (docs/contributing.md says how to build one of it).
      nixosConfigurations.example = lib.nixosSystem {
        modules = [
          self.nixosModules.default
          ./examples/configuration.nix
        ];
      };

      # Three kinds (docs/contributing.md). .github/workflows/check.yml builds the
      # first one.
      checks.x86_64-linux = {
        # Minutes, no kernel.
        inherit (tests)
          installer
          installer-build
          hook
          bundle
          param-boot
          braun
          scripts
          tools
          ;
        ssh-login = import ./tests/ssh-login.nix { inherit pkgs example; };
        example-evaluates = import ./tests/evaluates.nix {
          inherit pkgs;
          systems = {
            inherit example onPerpetua;
            optionsOff = onPerpetua.extendModules { modules = [ ./tests/options-off.nix ]; };
          };
        };

        # Virtual machines, so they need KVM.
        usb-gadget = import ./tests/usb-gadget.nix { inherit pkgs; };
        sleep = import ./tests/sleep.nix { inherit pkgs; };
        twrp-memory = import ./tests/twrp-memory.nix {
          inherit pkgs testZip;
          inherit (tests) zips;
        };

        # A finished kernel, which takes half an hour or more each.
        boot-images = checkImages "port" tablet.port.images;
        boot-images-perpetua = checkImages "perpetua" tablet.perpetua.images;
        kernel-needs = import ./tests/kernel-needs.nix {
          inherit pkgs;
          name = "port";
          system = example.config;
        };
        kernel-needs-perpetua = import ./tests/kernel-needs.nix {
          inherit pkgs;
          name = "perpetua";
          system = onPerpetua.config;
        };
        firmware-names =
          pkgs.runCommand "check-firmware-names"
            {
              nativeBuildInputs = [
                pkgs.dtc
                pkgs.python3
              ];
            }
            ''
              dtc -q -I dtb -O dts ${tablet.port.kernel}/dtbs/qcom/sm8550-samsung-gts9uwifi.dtb > dts
              python3 ${./tests/firmware-names.py} ${./tools/firmware-files.txt} dts > $out
            '';
      };

      formatter.x86_64-linux = pkgs.nixfmt;
    };
}
