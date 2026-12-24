# Cameras

All four cameras give pictures with linux-perpetua: two at the back, two at the front.
The module turns them on with that kernel (`hardware.gts9uwifi.cameras.enable`).

| Part | What it does |
| --- | --- |
| `tabs9u-cameras` | Loads the camera drivers 40 seconds after the start. When that hangs the tablet, the next start leaves them out ([recovery](recovery.md#a-step-that-hangs)) |
| [`braun`](https://github.com/Reixo0/phonewave/tree/main/services/camera/braun) | Phonewave's camera service. It owns the hardware: exposure, white balance, focus, photos. It starts at the first call |
| `braun-loopback` | Gives each camera to every other app as a webcam |

An app sees four webcams, `/dev/video40` to `43`: *Front camera*, *Back camera*, *Front
ultrawide camera*, *Back ultrawide camera*. They worked in Chromium, through PipeWire and
as plain V4L2 devices. `braunctl cameras` lists what braun has.

## Limits

- One camera runs at a time. The app that opens one last gets it, and the other app sees
  black.
- There is no colour tuning: a simple white balance, no colour matrix, no lens shading.
  The port has none either.
- The webcams are small, 640x480 to 960x720, because the processor does the work.
- Only `braun` may open the raw devices (`msm_vfe*`, `v4l-subdev*`, `media*`).
- A webcam has 4 buffers. PipeWire 1.6.8 crashes, with the sound, when the module gives
  it more than it asked for, and an app that asks PipeWire for less than 4 can still do
  that. The fault is in PipeWire (`spa_v4l2_use_buffers`).

## What is special about this tablet

Three of the sensors are HI1337, and two of them have the address 0x21 on different
buses. `braun-same-address.patch` gives them different names. The files in
`pkgs/cameras/calibration` say which camera is which.

Both front cameras use the clock MCLK4, and one device can hold its pin. In the port the
main front camera holds it and starts first, because its driver is built in. Here the
drivers are modules, so the clock controller holds the pin (`&camcc` in the device
tree). Linux then logs `pin GPIO_104 already requested` for each power domain of that
controller. It is harmless.

The kernel is cross-built without a tree for modules. `v4l2loopback.nix` runs the
kernel's own recipe up to the build and compiles only the module, in a few minutes.

The port uses libcamera with `v4l2-relayd` instead. Only one program can own the
hardware, so that is not here.
