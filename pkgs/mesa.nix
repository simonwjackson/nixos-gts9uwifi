# Mesa 26.3.2 with the drivers of the Adreno 740 (freedreno for OpenGL, turnip for
# Vulkan) and the software ones (llvmpipe, lavapipe). ../docs/graphics.md says why.
#
# The recipe comes from a newer nixpkgs, and everything that it builds with from the
# system's own. Every program that draws loads this driver beside its own C library,
# so a finished Mesa of the newer nixpkgs does not load: it asks for GLIBC_2.43.
{ pkgs, mesaNixpkgs }:
let
  inherit (pkgs) lib;
  recipe = "${mesaNixpkgs}/pkgs/development/libraries/mesa";
  # What the recipe asks for and the system's nixpkgs does not have.
  required = lib.attrNames (
    lib.filterAttrs (_: optional: !optional) (lib.functionArgs (import recipe))
  );
  missing = lib.filter (name: !(pkgs ? ${name})) required;
  newPackage =
    name:
    pkgs.callPackage "${mesaNixpkgs}/pkgs/by-name/${lib.substring 0 2 name}/${name}/package.nix" { };
in
(pkgs.callPackage recipe (
  lib.genAttrs missing newPackage
  // {
    galliumDrivers = [
      "freedreno"
      "llvmpipe"
    ];
    vulkanDrivers = [
      "freedreno"
      "swrast"
    ];
  }
)).overrideAttrs
  (old: {
    # The recipe turns every feature on. VA-API has no driver in this short list.
    mesonFlags = old.mesonFlags ++ [ (lib.mesonEnable "gallium-va" false) ];
  })
