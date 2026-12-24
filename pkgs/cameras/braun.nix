# braun, Phonewave's camera service, with the sensors and the calibration of this
# tablet (../../docs/cameras.md). The packaging comes from nixos-nx809j
# (pkgs/phonewave/braun.nix, MIT).
#
# It is cross-built on x86_64 and then linked to the C library of the tablet's system.
{ pkgs, phonewave }:
let
  inherit (pkgs) lib;
  buildPkgs = import pkgs.path { system = "x86_64-linux"; };
  cross = buildPkgs.pkgsCross.aarch64-multiplatform;
  libraries = lib.makeLibraryPath [
    pkgs.stdenv.cc.libc
    pkgs.stdenv.cc.cc.lib
  ];
  # The tests cannot run in a cross-build, so ../../tests/default.nix builds this for
  # x86_64 too.
  package =
    pkgs':
    pkgs'.rustPlatform.buildRustPackage {
      pname = "braun";
      version = "0.1.0-unstable-2026-11-14";
      src = phonewave;
      # The calibration test reads the device configs from the repository root.
      sourceRoot = "source/services/camera/braun";
      cargoLock.lockFile = "${phonewave}/services/camera/braun/Cargo.lock";
      # Three HI1337, two of them at the same address, and a webcam for each camera.
      patches = [ ./braun-same-address.patch ];

      postPatch = ''
        substituteInPlace src/profile.rs \
          --replace-fail /usr/share/braun/sensors "$out/share/braun/sensors"
        # loopback.toml is read by braun-loopback, not a sensor calibration.
        substituteInPlace src/profile.rs \
          --replace-fail 'let calibration: Calibration = toml::from_str(&text)' '
                    if path.file_name().is_some_and(|name| name == "loopback.toml") {
                        continue;
                    }
                    let calibration: Calibration = toml::from_str(&text)'
      ''
      + ''
        cp --no-preserve=mode ${./sensors}/*.toml sensors/
        # braun's own test reads every calibration of every device.
        chmod u+w ../../../devices
        mkdir -p ../../../devices/gts9uwifi/rootfs/etc
        cp -r ${./calibration} ../../../devices/gts9uwifi/rootfs/etc/braun
      '';

      postInstall = ''
        install -Dm644 -t "$out/share/braun/sensors" sensors/*.toml
        install -Dm644 packaging/braun.service "$out/lib/systemd/system/braun.service"
        install -Dm644 packaging/braun-loopback.service "$out/lib/systemd/user/braun-loopback.service"
        install -Dm644 packaging/org.braun.service "$out/share/dbus-1/system-services/org.braun.service"
        install -Dm644 packaging/org.braun.conf "$out/share/dbus-1/system.d/org.braun.conf"
        substituteInPlace "$out/lib/systemd/system/braun.service" \
          "$out/lib/systemd/user/braun-loopback.service" \
          "$out/share/dbus-1/system-services/org.braun.service" \
          --replace-fail /usr/bin/ "$out/bin/"
        for bin in braun braunctl braun-loopback; do
          test -x "$out/bin/$bin"
        done
      '';

      meta = {
        description = "Phonewave camera service and V4L2 loopback bridge";
        homepage = "https://github.com/Reixo0/phonewave";
        license = lib.licenses.mit;
        platforms = lib.platforms.linux;
        mainProgram = "braun";
      };
    };
in
(package cross).overrideAttrs (old: {
  nativeBuildInputs = old.nativeBuildInputs ++ [ buildPkgs.patchelf ];
  postFixup = (old.postFixup or "") + ''
    for program in "$out"/bin/*; do
      patchelf --set-interpreter ${pkgs.stdenv.cc.bintools.dynamicLinker} --set-rpath ${libraries} "$program"
    done
  '';
  disallowedReferences = [
    cross.stdenv.cc.libc
    cross.stdenv.cc.cc.lib
  ];
  passthru = (old.passthru or { }) // {
    tests.x86_64 = package buildPkgs;
  };
})
