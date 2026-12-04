# Baseline during video playback

Measured 2026-12-03 over network ADB (unprivileged shell) on the reference BTV B11 running
LineageOS 22.2 with the B11 device tree, while Jellyfin for Android TV 0.20.1 played a video over
Ethernet with sound on HDMI. One 30-second CPU sample and one 5-second process sample; a single
run, not an average of several.

| Metric | Value |
|---|---|
| Video decoder | `OMX.amlogic.avc.decoder.awesome2` (hardware H.264), 1 instance |
| Audio decoder | `c2.android.aac.decoder` (software AAC) |
| Audio output | PCM 16-bit, 48 kHz, 2 channels, HDMI, not in standby |
| Display mode | 1280x720 at 59.94 Hz |
| CPU busy, all 4 cores, 30 s | 24% (about one core's worth) |
| CPU frequency, 30 s | mostly 1.0 to 1.4 GHz, time-weighted mean about 1.19 GHz (range 0.1 to 1.908 GHz, `interactive` governor) |
| SoC temperature | 48.6 to 49.9 C, no thermal throttling active |
| Load average (1/5/15 min) | 3.78 / 3.19 / 2.45 |
| RAM | 1,985,644 kB total, about 412,000 kB available |
| Swap (zram, 256 MB) | about 150 MB in use |
| `/data` | 11 GB, 714 MB used |

Per-process CPU over 5 seconds (percent of one core):

| Process | CPU |
|---|---|
| `org.jellyfin.androidtv` | 38.0 |
| `media.swcodec` (AAC decode) | 16.8 |
| `surfaceflinger` | 12.0 |
| `android.hardware.audio.service` | 7.6 |
| `media.codec` (OMX service) | 7.2 |
| `audioserver` | 5.0 |
| graphics composer | 2.6 |
| `[vdec-core]` (kernel video decoder) | 2.6 |

## With a root ADB shell

After enabling **Rooted debugging** in Developer options (`adb root`), the Amlogic counters became
readable. Same video, still playing, sampled a few minutes later:

| Metric | Value |
|---|---|
| Source video | 1918x802, H.264, progressive, 24 fps |
| Kernel decoder | `ammvdec_h264` |
| Frames decoded so far | 6,894 |
| Dropped frames / decode errors / hardware errors | 0 / 0 / 0 (and `amvideo drop_frame_count` stayed 0 over 20 s) |
| Stream bitrate (Ethernet receive, 20 s) | about 2.7 Mbit/s |
| Ethernet link | 100 Mb full duplex |
| GPU (Mali) | 285 MHz, 0% utilisation |
| SoC temperature | 48.3 C |
| HDMI output | `720p60hz`, 4:4:4 8-bit |

The 720p output is the display's limit, not the ROM's: the connected screen advertises nothing
above 720p60 / 1360x768 (`/sys/class/amhdmitx/amhdmitx0/disp_cap`). 1080p and 4K output are untested.

Twitch was paused in the background (170 MB resident) during the first sample.

## 4K run

Measured 2026-12-04 over a root ADB shell with the box on a Samsung 4K TV, while Jellyfin for
Android TV played a 4K file over Ethernet. One 30-second sample.

| Metric | Value |
|---|---|
| Source video | 3840x2160, HEVC, 24 fps |
| Decoders | `OMX.amlogic.hevc.decoder.awesome2` (hardware), kernel `amvdec_h265`; audio `c2.android.aac.decoder` (software) |
| HDMI output | `2160p60hz`, 4:2:0 8-bit, SDR; UI rendered at 1920x1080 |
| Frames decoded in the sample | 724 (24.1 fps) |
| Dropped frames / decode errors / hardware errors | 0 / 0 / 0 |
| Stream bitrate (Ethernet receive) | about 5.8 Mbit/s |
| CPU busy, all 4 cores | 25% |
| CPU frequency | mostly 1.0 to 1.6 GHz, time-weighted mean about 1.27 GHz |
| GPU (Mali) | 285 MHz, 0% utilisation |
| SoC temperature | 44.6 to 44.9 C |
| RAM available | about 800 MB of 1,985,644 kB; about 34 MB of zram swap in use |
| Load average (1/5/15 min) | 3.01 / 2.97 / 2.19 |

Per-process CPU over 5 seconds (percent of one core): `org.jellyfin.androidtv` 40.4,
`media.swcodec` 17.2, `surfaceflinger` 12.8, `media.codec` 7.8, `android.hardware.audio.service` 7.8,
`audioserver` 5.0, `[vdec-core]` 3.4, graphics composer 3.0.

The TV advertises modes up to 2160p60 and 1080p120. Cached background processes were limited to 2
at the time (`max_cached_processes=2`), which is why more memory is free than in the 720p run. The
file is a light 4K encode; high-bitrate 4K, HDR and Dolby Vision were not tested. The lower
temperature is not evidence that 4K runs cooler: uptime and room conditions differed.
