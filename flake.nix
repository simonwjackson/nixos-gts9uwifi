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
    { nixpkgs, ... }@inputs:
    let
      sources = import ./pkgs/sources.nix inputs;
      # The tablet's side: kernels and boot images (./pkgs/default.nix).
      tablet = import ./pkgs {
        pkgs = nixpkgs.legacyPackages.aarch64-linux;
        inherit sources;
      };
    in
    {
      packages.x86_64-linux = {
        kernel = tablet.port.kernel;
        kernel-perpetua = tablet.perpetua.kernel;
        boot-images = tablet.port.images;
        boot-images-perpetua = tablet.perpetua.images;
      };
    };
}
