# Sleep

With linux-perpetua the tablet goes into deep sleep (suspend to RAM) when something asks
for it (`hardware.gts9uwifi.sleep.enable`). With the port's kernel 7.2.9 sleep is off.

| It sleeps | It does not sleep |
| --- | --- |
| At `systemctl suspend`, or the same from a desktop's menu | After some time without use. Nothing here asks for that, but a desktop can. Turn it off there if you do not want it |
| When the cover closes, also on the charger | With a closed cover and a second monitor |
| | In the first two minutes after a start |

**The power button no longer switches the tablet off** without a desktop
(`HandlePowerKey = "ignore"`). Else the press that wakes the tablet could also switch it
off. All these settings of logind are defaults, so your own values win.

These can wake it, by what the drivers say: the power button, Volume Up, the opened cover
and an alarm of the clock.

## What a tablet showed

One SM-X910 with linux-perpetua, on 2026-12-24, in the author's own configuration:

- 20 of 20 deep sleeps in a row came back. Each took 60 seconds and ended with an alarm of
  the clock.
- `systemctl suspend` with the units below: Wi-Fi was back after 21 to 23 seconds, and the
  sensors gave readings again soon after it. The sound, the audio DSP and the storage worked.

**Nobody has tested** the closed cover, the power button and the cover as the way to wake
it, a sleep of hours, or how much battery a sleep takes. Try it once with nothing open that
you need:

```sh
echo 0 > /sys/class/rtc/rtc0/wakealarm; echo +60 > /sys/class/rtc/rtc0/wakealarm
systemctl suspend                                    # comes back after a minute
journalctl -b -u tabs9u-sleep -u systemd-suspend
cat /sys/power/suspend_stats/success
```

## What happens

1. `tabs9u-sleep` stops the sensors and takes Wi-Fi away from its driver, because Wi-Fi can
   hang the way back. The pen and the battery may no longer wake the tablet. A mark goes to
   the disk, and the kernel module `sleep_guard` loads. When one of these fails, there is no
   sleep, and everything comes back. An app that shows a camera loses its picture.
2. The tablet sleeps.
3. A script in memory writes to the storage and then removes the mark and the module. Wi-Fi
   and the sensors start again.

## After a hang

When the way into or out of a sleep takes longer than 45 seconds, `sleep_guard` restarts the
tablet. The tablet also restarts itself when the storage does not come back.

**After that, sleep is off.** The mark `/var/lib/tabs9u/sleep-started` is still there, so
`tabs9u-sleep-off` forbids sleep at each start, and a closed cover does nothing. To turn
sleep on again:

```sh
rm /var/lib/tabs9u/sleep-started /run/systemd/sleep.conf.d/tabs9u.conf
```

`journalctl -b -u tabs9u-sleep-off` says whether this happened. The end of the kernel log of
the hang is in `/var/log/tabs9u-sleep-hang.log`, when the memory kept it. Please open an
issue with it, after you have looked for private data in it.

`sleep_guard` cannot help when the tablet sleeps and nothing wakes it, or when all
processors stop. Then hold Power and Volume Down for about ten seconds. Sleep is off after
that too. Only when the battery was below 10 % before the sleep, an empty battery counts as
the reason, and sleep stays on.

To never sleep, set `hardware.gts9uwifi.sleep.enable = false`.

## The sensors

`tabs9u-hexagonrpcd` gives the audio DSP the configuration of the sensors, and then always
waits in a call to the DSP. A sleep would break that call, so the program ends before the
first sleep and does not start again until the tablet restarts. That is normal: the DSP keeps
running and keeps the configuration. On the tablet the accelerometer, gyroscope, compass and
light sensor all gave readings without the program.

It must not start again after each sleep. Each run keeps one of the DSP's five sessions for
ever, and the fifth sleep in a row then found none.

After a sleep `tabs9u-sensors-wake` waits for a reading and starts `iio-sensor-proxy` for the
desktop again. When that fails once, the sensors stay away until the next restart of the
tablet. If it hangs the whole tablet, no later sleep tries it again, and the sensors work from
each start of the tablet to its first sleep. To try again:
`rm /var/lib/tabs9u/sensors-wake-started`.

## Why not with 7.2.9

With the port on Ubuntu the storage is sometimes read-only after a deep sleep, and nobody
has tried sleep with 7.2.9 on NixOS. The same fault can happen with linux-perpetua, because
the driver of the storage is the same. It did not in the sleeps above.
