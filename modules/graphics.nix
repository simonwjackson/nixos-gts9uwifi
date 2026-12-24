# The GPU, an Adreno 740 (../docs/graphics.md).
sources:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.hardware.gts9uwifi;
in
{
  options.hardware.gts9uwifi.graphics.newMesa = lib.mkOption {
    type = lib.types.bool;
    default = lib.versionOlder pkgs.mesa.version "26.3.2";
    defaultText = lib.literalMD "`true` when nixpkgs has a Mesa before 26.3.2";
    description = ''
      Use Mesa 26.3.2 from this flake, with the drivers of this GPU only. With
      26.2.3 the GPU faults when Chromium draws through OpenGL, and the desktop can
      freeze. The build needs an aarch64 machine and takes about ten minutes on four
      cores. `false` takes the Mesa of your nixpkgs.
    '';
  };

  config = lib.mkIf (cfg.enable && cfg.graphics.newMesa) {
    # Before the default of NixOS and after your own choice.
    hardware.graphics.package = lib.mkOverride 900 (
      import ../pkgs/mesa.nix {
        inherit pkgs;
        inherit (sources) mesaNixpkgs;
      }
    );
  };
}
