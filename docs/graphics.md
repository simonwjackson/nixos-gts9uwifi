# Graphics

The GPU is an Adreno 740. Mesa's `freedreno` draws OpenGL on it and `turnip` Vulkan.

## Why this flake has its own Mesa

With Mesa 26.2.3 the GPU wrote to bad addresses when Chromium drew through OpenGL: in
all four starts, within 1.2 seconds, with both kernels. The desktop froze once because
of that. With Mesa 26.3.2 the same test ran for 60 seconds without a fault, through
OpenGL and through Vulkan. This is one tablet, on 2026-12-23 and 12-24, and the new Mesa
ran there with linux-perpetua only. After that Chromium drew WebGL, blur and scrolling
through Vulkan for 15 minutes, at 59 to 60 fps and without a fault. The hottest place of
the chip had 49 °C.

26.3.1 changes a register of this GPU (`SP_DBG_ECO_CNTL`, Mesa !46051), and 26.3.2
corrects an overflow in the visibility stream. Which of them did it is not known.

So `hardware.gts9uwifi.graphics.newMesa` is on as long as your nixpkgs has an older
Mesa. [`pkgs/mesa.nix`](../pkgs/mesa.nix) takes the recipe of 26.3.2 from a newer
nixpkgs and builds it with the packages of your system. The finished Mesa of that
nixpkgs does not load here, because it asks for a newer C library.

The cost: about ten minutes on an aarch64 machine with four cores, at each change of
your nixpkgs. The driver list is short, and VA-API is off, because this GPU has no
driver for it.

```nix
hardware.gts9uwifi.graphics.newMesa = false; # the Mesa of your nixpkgs
```

With an old Mesa, start Chromium with `--use-angle=vulkan`. Its Vulkan was clean with
26.2.3 too.

Do not set `FD_MESA_DEBUG=sysmem`. Mesa's own reports say that it draws wrong on this
GPU, and all tests here ran without it.

## Video

Chromium decodes with the processor. 1080p60 and 4K60 in AV1, VP9 and H.264 lost at most
3 of 720 frames. HEVC does not play. The video decoder of the chip is off in the device
tree, because it starts only with firmware that Samsung signed.
