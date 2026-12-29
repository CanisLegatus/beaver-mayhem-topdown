# R28: faster vehicle, wider view

User requested considerably more speed-dependent distance. The camera target
is based on absolute speed (current unlocked fleet tops out around 189 km/h),
not the fraction of a car's individual engine limit. No vehicle physics,
steering, native rendering resolution, camera preset or pedestrian zoom changes.

Target settled width relative to the stationary camera, computed from the
actual GDScript curve and the existing dashboard conversion:

| Speed km/h | Width factor |
|---:|---:|
| 0 | 1.00 |
| 20 | 1.02 |
| 50 | 1.13 |
| 80 | 1.30 |
| 100 | 1.44 |
| 130 | 1.69 |
| 165.5 | 1.97 |
| 189 | 2.04 |

The old maximum factor was 1/0.76 = 1.32. The new max factor is 1/0.49
= 2.04. Existing exponential smoothing, camera-ready gate, lookahead and
camera-only streaming envelope remain unchanged. The wider view necessarily
may need additional streamed geometry; when the car stops/exits it releases
camera-only chunks.

## Verification

Godot 4.7.2, actual V7 public player car.

* tests/vehicle_camera.gd: 15/15. Actual car boarding, ordered speed targets,
  full-speed visible rect ready (20 pages), 30/60Hz same progression,
  brake/reverse/exit normal zoom, releases camera-only chunks.
* tests/vehicle_camera_live.gd: 15/15 with touch gas/brake/steer on the
  actual roadway. 572/572 frames had all visible pages loaded; five crossed
  cells, peak loaded/wanted 15, after exit 9. Minimum live scale .590,
  maximum single-frame scale delta .00649. Internal logical view 1200x540,
  no graphics setting changed. Peak speed 795.62 world units/s. The
  old and new tests' allowed bounds were adjusted for larger actual field
  of view (up to 32 pages in this landscape test); observed peak is lower.
  No physical Android performance or GPU/VRAM claim.
