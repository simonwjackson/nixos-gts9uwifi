# tools/test-zip in a virtual machine, on the small installer ZIP of the fault
# tests. The program first proves that its memory limit works: a ZIP with one large
# member must fail. Then the good ZIP must pass, and a ZIP with a damaged root must
# not. Every finished ZIP needs the same test by hand (../docs/install.md).
{
  pkgs,
  testZip,
  zips,
}:
pkgs.testers.runNixOSTest {
  name = "gts9uwifi-twrp-memory";
  nodes.machine = { lib, ... }: {
    # The program uses the user's own systemd, as on a normal computer.
    users.users.alice = {
      isNormalUser = true;
      linger = true;
    };
    environment.systemPackages = [ testZip ];
    # The test driver makes every lack of memory a panic, also one in a cgroup.
    boot.kernel.sysctl."vm.panic_on_oom" = lib.mkForce 0;
    virtualisation.memorySize = 3072;
    virtualisation.diskSize = 4096;
  };
  testScript = ''
    machine.wait_for_unit("user@1000.service")

    def test_zip(name):
        return (
            "sudo -u alice env XDG_RUNTIME_DIR=/run/user/1000 "
            f"gts9uwifi-test-zip ${zips}/{name}.zip 2>&1"
        )

    with subtest("the limit works, and a good ZIP passes"):
        output = machine.succeed(test_zip("userdata"))
        print(output)
        assert "PASS control: a root in one member of 1.5 GiB is refused by the limit" in output
        assert "pieces of the root and the boot images" in output

    with subtest("a ZIP with a damaged root does not pass"):
        output = machine.fail(test_zip("corrupt-root"))
        assert "the pieces are not the root that the installer wants" in output, output
  '';
}
