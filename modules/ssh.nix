# SSH, the way in when the screen stays black. Your configuration brings the keys;
# the installer ZIP does not build without one (../pkgs/ssh-login.nix).
{ config, lib, ... }:
let
  cfg = config.hardware.gts9uwifi;
in
{
  config = lib.mkIf cfg.enable {
    services.openssh.enable = lib.mkDefault true;
    # Only the key that the installer brings. The first boot would else make a
    # 4096-bit RSA key before sshd may start.
    services.openssh.hostKeys = lib.mkDefault [
      {
        type = "ed25519";
        path = "/etc/ssh/ssh_host_ed25519_key";
      }
    ];
    # NetworkManager may take ten minutes to start, and network.target waits for
    # it. sshd listens on every address, so it needs neither.
    systemd.services.sshd =
      lib.mkIf (config.services.openssh.enable && !config.services.openssh.startWhenNeeded)
        {
          after = lib.mkForce [ "sshd-keygen.service" ];
        };
  };
}
