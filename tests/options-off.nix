# Every part of the module that has a switch, switched the other way.
{
  hardware.gts9uwifi = {
    boot.fileSystems = false;
    boot.growRoot = false;
    panel.recoverAtBoot = false;
    usbGadget.enable = false;
    bluetooth.enable = false;
    audio.enable = false;
    sensors.enable = false;
    cameras.enable = false;
    trialGuard.enable = false;
    graphics.newMesa = false;
    suspend.enable = true;
  };
  fileSystems."/" = {
    device = "/dev/disk/by-label/other";
    fsType = "ext4";
  };
}
