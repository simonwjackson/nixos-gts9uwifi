# A minimal NixOS for the Galaxy Tab S9 Ultra Wi-Fi: the device module, a user and
# your SSH key. Copy it into your own flake and change what is yours.
{ pkgs, ... }:
let
  # Put your public key here (cat ~/.ssh/id_ed25519.pub). The installer ZIP does
  # not build without one, because SSH over the USB cable is the only way in as
  # long as the screen is black.
  sshKeys = [ ];
in
{
  nixpkgs.hostPlatform = "aarch64-linux";

  hardware.gts9uwifi = {
    enable = true;
    # linux-perpetua instead of the port's Linux 7.2.9 (docs/perpetua.md).
    # kernel.source = "perpetua";
  };

  networking.hostName = "gts9uwifi";

  # Over the USB cable: ssh root@10.42.91.1
  users.users.root.openssh.authorizedKeys.keys = sshKeys;
  users.users.nixos = {
    isNormalUser = true;
    extraGroups = [
      "wheel"
      "video"
      "networkmanager"
    ];
    openssh.authorizedKeys.keys = sshKeys;
    # For the login prompt on the screen. Change it.
    initialPassword = "nixos";
  };
  services.openssh.settings.PasswordAuthentication = false;

  # The tablet should not build its own system: build on a computer and copy it
  # (docs/install.md, "Updates").
  nix.settings.max-jobs = 0;

  environment.systemPackages = [ pkgs.vim ];

  system.stateVersion = "26.11";
}
