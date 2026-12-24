# sleep_guard for a kernel of this flake (../kernel-module.nix): it restarts the tablet
# when the way into or out of a sleep hangs (../../docs/sleep.md).
{ lib, kernel }:
import ../kernel-module.nix {
  inherit lib kernel;
  name = "sleep_guard";
  version = "1";
  folder = "guard";
  prepare = lib.removeSuffix "\n" ''
    cp ${./sleep_guard.c} guard/sleep_guard.c
    echo 'obj-m := sleep_guard.o' > guard/Kbuild
  '';
}
