# World cars: handling and feedback

The shared ordinary front-steer controller uses signed rear-axle arc integration. Body center is an offset from the axle; the outside wheels therefore sweep out a wider path, including in reverse. Steering can move at rest without rotating the car. Parking lock is 42° on the equivalent front wheel; the nominal outside-front turning circle on the 5.7 m pickup is 13.0 m with the arcade front-steer approximation. Low-speed input builds lock in about 0.16 s and countersteers promptly; both steering lock and onset are restrained at speed. Above parking speed, curvature smoothly approaches a deliberately larger arcade lateral acceleration budget (not an SI grip claim); the old R7 HUD maximum was tied to buses (replaced by the R9 model profiles below). Terminal speed and sprite size are not a promise of an SI-consistent simulated city. Acceleration, response times and high-speed compliance are arcade choices, not a simulator of a particular pickup.

Geometry reference: [MathWorks bicycle model and frame diagrams](https://www.mathworks.com/help/robotics/ug/mobile-robot-kinematics-equations.html); [Cybertruck wheelbase and dimensions](https://www.tesla.com/ownersmanual/cybertruck/en_us/GUID-12A976DD-EB60-431B-AFF1-5A37E95006DB.html). Wheelbase is about 0.637 of length for this sprite. The pickup uses the same front-steer approximation as other rides, not the actual four-wheel-steering mechanism. [Speed-dependent steering feasibility](https://arxiv.org/abs/1804.08290). No additional per-car physics bodies; native static obstacle sweeps remain in force.

On touch, the steering finger can roll from arrow to arrow under a separate held throttle. Sliding outside the steering area straightens the wheels and dropping back in resumes steering. Brake must stop forward motion before reverse and held brake waits another 0.55 s to engage reverse. Hold gas and brake together on touch (brake changes caption to «ЗАНОС»), or Space alone on keyboard, while steering to intentionally trade forward momentum for rear slip. Releasing brake restores grip progressively; no extra touch control or stationary rotation.

A vehicle-to-vehicle contact uses the oriented body silhouettes, their relative closing speed, and normalized hull masses. Opposite normal impulses preserve tangential speed; separation is constrained by static obstacles. Continuous overlap must not retrigger sounds or damage each frame. Relative mass and restitution are audiovisual/gameplay parameters, not measured crash parameters. Ordinary traffic remains nonblocking when not involved in this special contact.

Tests: road_dynamics_metrics.gd (30/60), road_contact_metrics.gd, driving_axle_preview.gd, metropolis_personal_car.gd, civilian_ride_field.gd. handling_native_proof.gd records a real turn, brake and reverse via touch HUD on the baked metropolis in a running renderer; set DRIVE_FRAMES to an existing empty directory (960x540, fixed-fps 30, output 15 native frames/s). No Android hardware claims.

## Classics-inspired R7 tune (clean room, no GTA code, configs, or assets)
References were used for observed response and mental model, not to port their implementation:
- [GTA2 car-stat thread](https://www.speedrun.com/gta2/forums/0e3iu): tester reports controlled test-map and coordinate measurements, most cars braking in 1–2 tiles / about one second (sample speeds 5.8–12.1 tiles/s, pedestrian 1.9). These are independent community observations, not audited frame measurements. We preserve our existing scale and bus-matched cap; the ratio is not imported.
- [Project Cerbera’s GTA2 handling experiments](https://projectcerbera.com/gta/2/tutorials/handling): front/rear wheel positions alter turn radius and speed; acceleration decreases at higher speeds. GTA1/London [glossary](https://gtacars.net/gta1/glossary) corroborates distinct steering, brake and slide concepts with explicit uncertainties. We did not open or use the downloadable handling tables.
- [Pat Kerr’s original GTA physics prototype, 2026](https://patkerr.co.uk/2d-vehicles/) (direct page unavailable; [author text excerpt](https://vuink.com/post/cngxree-d-dpb-d-dhx/2d-vehicles) accessed). The original author confirms the 1996 prototype lineage. No prototype code was used or inspected; no direct playable test or exact equivalence claim.

Our normalized 60 Hz benchmarks on the existing pickup: parking diameter 13.02→13.02 visual metres; 90° turn at fixed 600 game units/s (99 indicated km/h) 2.62→1.60 s; first 100 ms steering response 2.37→4.51°; high-speed outer diameter 93.48→58.16 visual metres; 0→60 2.90→2.03 s; brake from 49.65 indicated km/h 9.94→4.68 visual metres; stopping from maximum 4.00→1.57 s and 13.41→4.21 body lengths. At 500 units/s, .65 s right then .65 s left yields +41° then +5.8°; 0.75 s power-slide produces 79.6° yaw with residual lateral speed returning below 1 unit/s one second after release. These are our Godot measurements, not measurements of GTA. High-speed rotation remains speed-dependent and bounded; axle geometry, hull sweep, static collisions, camera, contact impulse, and top speed remain intact. Intentional steering scrub slows long bends without a hidden top speed cap. Mobile gameplay feel still needs the player's judgment on hardware.


## R9 terminal speed by powertrain

The player no longer shares a bus-derived cap. Each visual model automatically
selects its own accelerating thrust and linear/quadratic rolling/air resistance
when boarded or restored. On flat ground with full throttle the model approaches
the positive root of thrust = resistance; the same forces slow a collision
overspeed instead of snapping the speed back to an arbitrary limit. Partial
throttle settles more slowly at a lower equilibrium. Values are arcade tuning,
not manufacturer specifications or transplanted GTA data.

The actual integrated pickup settles at an indicated 165.5 km/h rather than
the old common 137.7 km/h ceiling. Nine profiles cover about 150.6–189.3 km/h.
The R7 steering response, braking and camera normalize against the unchanged
reference speed; the view's preload horizon follows the current powertrain.
