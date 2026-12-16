# Police siren level and playback

Only the existing positional police siren is changed. The nearest eligible
native response vehicle still needs a traveling police task and living cargo
records; the lookup, 660-unit radius, voice count, buses, engine/alarm/steps and
15 dB cabin attenuation are unchanged. Added 9 dB close to the car, tapering
the bonus toward 4 dB near the capture radius. The explicit current-voice gain
ceiling (+0.5 dB) leaves >10 dB peak headroom on the existing source sample.
A 0.31 s eased attack opens from silence; a 0.27 s release precedes a vehicle
handoff. Muting or leaving the outdoor mix stops immediately.

## Measurement

Native dispatch regression: seed 42, Gen8, same real parked-car projectile,
same three original officers, physical trip and dismount; Godot in real time
(no `--fixed-fps`). The 15 original scene checks passed before and after.
The position envelope was 269.00–550.93 units in both runs. The isolated
tap sends to the same Ambience bus and captures Godot's spatially mixed
stereo PCM without changing production buses.

| Quantity | Before | After |
|---|---:|---:|
| Near bucket RMS (125–280; actual 269–280 u) | -45.81 dBFS | -36.94 dBFS |
| Near bucket peak | -37.79 dBFS | -29.16 dBFS |
| Far bucket RMS (455–615; actual 455–551 u) | -58.84 dBFS | -54.31 dBFS |
| Far bucket peak | -48.64 dBFS | -43.80 dBFS |
| Master peak amplitude | 0.33988 | 0.33969 |
| Clipped samples in siren buckets | 0 | 0 |

Near sample sizes were 28,672 stereo frames each, far 40,960 and 36,864,
respectively. Mixer buffering dropped 512 frames prior to/between captures
in each run; absolute levels depend on listener relative position, not a
holdout sample of Android speakers. The near comparison is the same spatial
trajectory and window, not normalized. Deterministic policy checks verify
the original alarm, horn, steps, bus gains, physical emitter, single voice,
rolloff, shift, fade, cabin, and mode/mute shutdown.

```sh
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . --script tests/civic_audio_drive.gd -- --siren-profile
godot --headless --path . --script tests/police_siren_policy.gd
```

The optional profile outputs spatial WAVs under the test's isolated user
directory. Keep the hardware volume fixed. The dynamic gameplay remains
the authority on when police cars respond; this is not a dispatch fix.
