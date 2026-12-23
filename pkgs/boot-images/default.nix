# The four Android boot images of the tablet, header version 4, packed with the
# port's own script (../../docs/boot-chain.md). They do not name a system: /init
# starts the system profile of the root. So all systems with one kernel share them.
{
  pkgs,
  sources,
  kernel,
  # The kernel build that has the DTB for ABL, and more words for ABL's command line.
  ablKernel ? kernel,
  extraCmdline ? "",
  # The one program in the images that runs on the tablet. pkgs only packs.
  busybox ? pkgs.pkgsStatic.busybox,
  # More checks, as shell code. $out has the four images.
  extraCheck ? "",
  # The only DTB that has started on the hardware: ABL resets on others. The
  # port checks it in the part of its kernel script that ../kernel leaves out.
  dtbSha256 ? "613b3bb7729d55d1c60aaeda348a098163b79aed1efbf24cdcc582ff0d58ccc4",
}:
pkgs.runCommand "tabs9u-android-v4"
  {
    nativeBuildInputs = with pkgs; [
      python3
      openssl
      cpio
      lz4
    ];
  }
  (
    ''
      export UBUNTU_WORKDIR=$PWD/work ANDROID_TOOLS=$PWD/tools
      export KERNEL_OUT_DIR=$PWD/kernel BUNDLE_OUT_DIR=$out INITRAMFS=$PWD/init.lz4
      mkdir tools kernel scripts ramdisk ramdisk/{bin,proc,sys,dev,root}
      for applet in blkid blockdev switch_root mount grep basename; do test -x ${busybox}/bin/$applet; done
      ln -s ${sources.mkbootimg}/{mkbootimg.py,gki} tools/
      ln -s ${sources.avb}/avbtool.py tools/
      ln -s ${kernel}/{Image.gz,config} ${ablKernel}/dtbs/qcom/*.dtb kernel/
      cp ${busybox}/bin/busybox ramdisk/bin/
      install -m755 ${../../device/init} ramdisk/init
      (cd ramdisk; find . | sort | cpio --reproducible -o -H newc) | lz4 -l -12 - "$INITRAMFS"
      cp -r ${sources.port}/configs .; chmod -R u+w configs
      # The port hides the boot: only errors reach the kernel consoles. This panel
      # is dark until userspace repairs it, so the log that TWRP shows after a reset
      # must be complete. The serial console goes too: nobody can reach that port,
      # and each write to it stops the boot (134 ms per open and close, measured in
      # the port's ubuntu-gts9u-console-hold.service).
      sed -i -e 's/root=LABEL=UBTS9U_UFS/root=LABEL=TABS9U_ROOT rw bootconfig lsm=landlock,lockdown,yama,loadpin,safesetid,apparmor,bpf${extraCmdline}/' \
        -e 's/ console=ttyMSM0,115200n8 earlycon loglevel=3 / loglevel=7 printk.devkmsg=on /' \
        -e 's/ quiet splash systemd.show_status=false vt.global_cursor_default=0/ systemd.show_status=true/' configs/vendor_boot/cmdline.txt
      # Stop before the upstream vbmeta generator. Never ship a fifth image.
      sed '/^python3 .* make_vbmeta_image/,$d' ${sources.port}/scripts/build-android-v4-bundle.sh > scripts/bundle
      bash scripts/bundle
      # sed returns 0 when nothing matches. The checks read the packed command line.
      python3 ${./check-bundle.py} "$out" kernel/sm8550-samsung-gts9uwifi.dtb ${dtbSha256} \
        configs/vendor_boot/cmdline.txt configs/vendor_boot/bootconfig.txt
      cd "$out"
      sha256sum *.img > SHA256SUMS
    ''
    + extraCheck
  )
