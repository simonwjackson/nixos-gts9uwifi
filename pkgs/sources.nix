# The public sources, all flake inputs (../flake.nix, ../docs/tracking.md).
# The tablet's firmware is never here: ../docs/firmware.md.
inputs: {
  # agcarbajo/ubuntu-galaxy-tab-s9-ultra v2.1.0: the hardware port. Its kernel
  # patches, drivers and configuration, its boot image packer, and the scripts
  # and audio profile that the module uses.
  port = inputs.gts9uwifi-port;
  # The same repository at the commit whose device tree has started on the
  # hardware. Samsung's bootloader resets on any other one (../docs/boot-chain.md).
  portBootableDts = inputs.gts9uwifi-port-dts;
  # Linux 7.2.9, which the port patches.
  linux = inputs.gts9uwifi-linux;
  # linux-perpetua with the fixes that wait upstream (../docs/perpetua.md).
  perpetua = inputs.gts9uwifi-perpetua;
  # Another nixpkgs, only for its recipe of Mesa (./mesa.nix).
  mesaNixpkgs = inputs.gts9uwifi-mesa-nixpkgs;
  # Phonewave with braun, the camera service (./cameras).
  phonewave = inputs.gts9uwifi-phonewave;
  # The tools that write Android boot images.
  mkbootimg = inputs.gts9uwifi-mkbootimg;
  avb = inputs.gts9uwifi-avb;
}
