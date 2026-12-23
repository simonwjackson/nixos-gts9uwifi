# The example system evaluates with both kernels, and with the options the other way,
# down to the installer ZIP.
# Building this check builds nothing but a text file.
{ pkgs, systems }:
let
  inherit (pkgs) lib;
  drvOf = package: builtins.unsafeDiscardStringContext package.drvPath;
in
pkgs.writeText "example-evaluates" (
  lib.concatStrings (
    lib.mapAttrsToList (name: system: ''
      ${name} system ${drvOf system.config.system.build.toplevel}
      ${name} installer ${drvOf system.config.system.build.gts9uwifi.installer}
      ${name} installer for linuxroot ${drvOf system.config.system.build.gts9uwifi.installerLinuxroot}
    '') systems
  )
)
