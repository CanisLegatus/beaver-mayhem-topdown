# Metro station art in the fixed atlas

Five Sculta kits share the normal game track layout. For each atlas station,
the current visit's territorial operator selects the art (not the paint on the
nearest train). The snapshot holds for that visit; after a district is
captured, re-entry uses the new operator's kit. Neutral frontier stations
use worn municipal architecture.

- assets/metro/station_art/<family>/platform.glb: shared GLB.
- <pa_key>_landmark.glb: small per-stop accent; exact PA key from the transit
  atlas. Each of the 33 fixed stops has its own. Outcasts share ossuary, vigil
  and reliquary reliefs on captured stations. <pa_key>.glb optionally
  overrides the shared kit.
- Both platforms use the same material-batched geometry. Primary model origin
  is at (0,-6.4,15.77), far origin at (0,-6.4,52.77) with Y rotation π.
  Local +Y is up, +Z points into that platform. Keep the centre 5.08 m clear
  for the shaft, keep wall assets behind local depth 0.96 m and stay clear
  of raised track-crossing ramps. No tracks, spawns or path overlays in GLBs.
- wings.glb: optional both-end extension for each platform. Local outer bays
  abs(x) from 14.82 m to 27.55 m, local Z from −0.02 to +10.12, top 3.98 m.
  Transfer mouth on both ends abs(x) = 20 ±1.62 m must stay open in local Z
  −1.60 to +2.35 m below height 3.32 m. Do not cover the live sign above it,
  the platform warning lane, the raised interior bridge or the express shaft.
- entrance.glb: optional world-space style at (0,0,0). Beaver has dry stairs at
  the old x ±1.40 descent, creek to one side. It follows native feet from 0 to
  −6.4 m between z 4 and z 16. The ticket window, turnstile, portal and lights
  are kept. Only creek_water_calm* materials flow; foam stays PBR. The existing
  positional ambience plays the project's creek loop in place of the escalator.
- Track and interchange wayfinding stay live. Native stop names are kept in
  front of authored plaques. Fallback only: overlapping native steelwork,
  posts and benches are hidden when Sculta loaded, including their former
  logical collision boxes. Authored wall artwork gets a rear clearance strip
  without changing the ramp, shaft openings, ticket gates, trains or tracks.
- Models are visual only: no scripts, lights, cameras or collision objects.
  Only current-stop GLBs are resident. Instances and named halls are reused
  during walks; stops recycle artwork behind the existing tunnel curtain.
  Model shadows stay off; lights already budgeted for the platform are reused.

The normal street HUD, fixed atlas and real game route are exercised by
tests/metropolis_sculta_station_art.gd (Godot 4.7.2, WORLD30_ISOLATED_QA=1,
arguments --world-30x-metropolis --seed=60 after --). For a real framebuffer
run with a graphical Godot and capture=/absolute/path; optional art=beaver,
redneck, spacex, neutral or outcast limits the pass.
