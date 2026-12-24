# Motion and light sensors

The accelerometer, gyroscope, compass and light sensor belong to the audio DSP, so the
kernel has no driver for them. With linux-perpetua the module starts the port's
programs for them (`hardware.gts9uwifi.sensors.enable`).

| Step | Unit | What it does |
| --- | --- | --- |
| 1 | `tabs9u-sensor-files` | Copies Samsung's sensor configuration (`vendor` in `super`), the registry with the calibration (`persist`) and the DSP's sensor libraries (`dsp`) to `/run/tabs9u-sensor-files` |
| 2 | `tabs9u-adsp` | Starts the DSP, 90 seconds after the boot |
| 3 | `tabs9u-sensors` | Starts `tabs9u-hexagonrpcd`, waits for a reading of the accelerometer, and then starts `iio-sensor-proxy` for the desktop |

Step 1 reads the tablet's own Android partitions, read-only, at each start. The
installer leaves them in place. The files are Samsung's and hold the calibration of your
tablet, so they are never in this repository, in a build or on the root filesystem.

To check it:

```sh
systemctl status tabs9u-sensor-files tabs9u-hexagonrpcd tabs9u-sensors iio-sensor-proxy
ssccli --sensor accelerometer --timeout 3   # flat on a table: Z is about 9.8
monitor-sensor --all                        # what the desktop reads
```

## What a tablet showed

One tablet, flat on a table, in the dark: the accelerometer gave 9.94 m/s² on Z, the
compass answered, and the light sensor gave 0 lux. Nobody has compared the light sensor
with a bright room yet.

## Limits

- These units never restart the DSP, because it is shared with the sound.
  `tabs9u-hexagonrpcd` runs once per start, and ends at the first
  [sleep](sleep.md#the-sensors). Do not start it again by hand: each run keeps one of the
  DSP's five sessions until the tablet restarts.
- When step 3 hangs the tablet, the next start has sound but no sensors
  ([recovery](recovery.md#a-step-that-hangs)).
- The DSP takes the registry only when it is complete and belongs to the configuration.
  `tabs9u-sensor-files` checks that and stops with a reason.
- On a tablet whose Android never ran after a reset, the registry may be missing.

The programs are `hexagonrpc` 0.4.0, `libssc` and `iio-sensor-proxy` with the port's
patches, built on x86_64 with the libraries of the tablet's system.
