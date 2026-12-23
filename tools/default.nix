# The programs that a person runs on a computer, with the tablet on the USB cable
# (../docs/install.md, ../docs/recovery.md). Samsung's firmware and Odin are not
# here: the docs say where they come from.
{
  pkgs,
  # Only the tests give another one.
  adb ? pkgs.android-tools,
}:
let
  inherit (pkgs) lib;
  tool =
    name: inputs: settings:
    pkgs.writeShellApplication {
      name = "gts9uwifi-${name}";
      runtimeInputs = [
        adb
      ]
      ++ (with pkgs; [
        coreutils
        findutils
        gawk
        gnugrep
        gnused
      ])
      ++ inputs;
      runtimeEnv = settings;
      # Not every program uses every function of tablet.sh. The text that the
      # tablet's shell expands stands in single quotes.
      excludeShellChecks = [
        "SC2016"
        "SC2029"
        "SC2034"
        "SC2329"
        "SC2317"
      ];
      text = builtins.readFile ./tablet.sh + "\n" + builtins.readFile (./. + "/${name}.sh");
    };
in
{
  preflight = tool "preflight" [ ] { };
  backup = tool "backup" [ ] { };
  stage-firmware =
    tool "stage-firmware"
      (with pkgs; [
        dpkg
        gnutar
        python3
        unzip
      ])
      {
        CHECK_FIRMWARE = "${./check-firmware.py}";
        FIRMWARE_FILES = "${./firmware-files.txt}";
      };
  push-to-twrp = tool "push-to-twrp" (with pkgs; [
    diffutils
    openssh
    python3
    unzip
  ]) { CHECK_INSTALLER = "${./check-installer.py}"; };
  collect-logs = tool "collect-logs" (with pkgs; [
    gnutar
    systemd
  ]) { };
  restore =
    tool "restore"
      (with pkgs; [
        diffutils
        gnutar
        openssh
      ])
      {
        SET_SCRIPTS = "${lib.fileset.toSource {
          root = ../device;
          fileset = lib.fileset.unions [
            ../device/boot-set.sh
            ../device/restore.sh
          ];
        }}";
      };
}
