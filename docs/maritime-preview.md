# Maritime preview: North-12

Local metric east/north navigation on a finite chart extending 20 km east/west and 20 km offshore from the main berth. This is
fictional bathymetry, not navigational information or a reconstruction of a
real harbor. It is an isolated preview, not a released map/game update.

- The field `bathymetry.gd` is the single source for the sonar transect, chart,
  streamed actual seabed mesh, draft clearance/grounding, temperature, bottom
  substrate and game species habitat. Shelf / bank / canyon / compressed
  continental slope / deep basin are contiguous. Depth below mean sea level
  is positive; terrain above sea level is negative. Voyage frame origin is
  `berth`; campaign terrain positions translate separately.
- A 17×17 surface at 6 m sample spacing streams nine seabed tiles near the
  vessel. The briefing chart is sampled coarser; sonar uses exact field
  samples. The ship is authored as a lofted 11-section hull and fitted
  workboat superstructure, with modeled gantry, winch, pots, helm, rigging,
  grated/boarded surfaces and real passable interior. Walker collision is
  encoded in boat-local coordinates, so the walkable deck moves with the
  ship rather than moving its collider out from under the player.
- The water and ship use the same four dispersive wave components. The shader
  displays wind roughness, sun lobe, whitecaps and movement-dependent wake.
  The scientific atmosphere renderer remains authoritative for sky and light;
  guarded weather forecast controls waves, rain, haze and lighting.
- Test controls: left touch drag / WASD to walk, right touch drag or RMB drag
  to look; contextual action or E. Enter through center aft door into
  wheelhouse, look at the wheel and take helm, set throttle and steering.
  Throttle is Z/X on desktop and buttons on touch. M opens chart; real
  controls for radar, sonar, GPS are on the wheelhouse panel. Throttle zero
  decelerates ship so player can step away and work the deck. Near berth,
  neutral throttle and slow movement allow return.
- Crab pot setting records actual coordinates and depth. Recovery requires
  a 28s soak, nearby boat on low speed, then a completed 4s winch cycle.
  The physical tubs provide keep/release sorting. Baited line fishing reads
  depth, temperature and bottom habitat. There are intentional game time
  compression and one starter trawler, not real commercial procedure.
- `set_voyage(data)` before `begin(owner,host,job)` accepts fuel, capacity,
  hull, vessel ID, port ID, berth, weather seed, prices per stable species
  key `crab|cod|haddock`, and optional remaining pots/sea clock. On return
  `voyage_returned(result)` emits cargo ledger once; its earnings value is
  indicative and no cash is independently credited. Host processes cargo and
  `closed` separately. No global save is touched by the test launch.
- Audio uses authentic public domain/CC BY/CC BY-SA recorded harbor, surf,
  bird, marine engine and winch (see exact ledger). Weather clips reuse
  previously verified public-domain recording edits. No generated audio.

Run in the existing Godot checkout after staging assets and importing:
`godot --headless --path . -s tests/maritime_navigation.gd`.
The actual standalone scene entry is `res://tests/voyage_preview.tscn`.
Native view remains physical resolution via the existing resolution watcher.
Android performance and playability still require testing on the device.

## Main-harbor integration QA

The actual northern atlas berth is global 2D (103200, −1360), unchanged;
the 3D ship uses local metre axes with +north = −Z. When the main port
handoff is active, instancing uses actual shared `pier.glb`,
`harbor-yard.glb` (when available; authored workboats and dock facilities)
and `terminal-exterior.glb`, on a contiguous authored quay. The 3D terminal
is positioned from the campaign entry's real terminal-to-berth vector.
Its display mesh is scaled for the atlas footprint; this is not a
survey-navigation reconstruction. The isolated test job still renders
its own small pier when opened separately. Never silently relocate a
boat to a different port: outer atlas sites are far beyond the 20 km
local navigation bounds and are not dockable in this preview.

`tests/maritime_market_bridge.gd` runs the real ship and shared production
port economy: legal line fishing times to actual catch; real mooring
result carries voyage ID, fuel, hull and species masses; the ledger accepts
the landing once, fills hold without auto-paying, rejects duplicates, and
only an explicit market sale adds the live quote times delivered mass.
This fixture starts on the grounds and then near shore; genuine helm and
movement are tested independently by maritime_navigation.

## R5 sea audio QA
Three actual engine recording loops with distinct periods, smoothly weighted
idle, cruise and load; continuous envelope when starting/stopping, separate
recorded creaking cabin/hull bed, weather, delayed thunder and distance
occlusion of shore noises. Actual contextual actions produce real mechanism
Foley, real water contacts, and deck steps (MARITIME_AUDIO logic gate).
The recordings' licenses, original URLs/hashes and edit ranges are in the
maritime recording ledger, to be included verbatim in export.


## R6 extended offshore domain
- Actual EN bounds east ±20,000m, north 20,000m, inland edge −900m.
  Natural shoreline and analytic draft prevent entering land. Campaign
  coordinates are EN transformed from the actual atlas berth
  (103200,−1360); seven sample shoreline points were tested against
  the actual NorthCoast interpolator. Main-coast development unchanged.
- Near shelf/bank/canyon profile remains; the outer continental slope
  smoothly extends into deep basin, with long-scale offshore relief.
  Depth profile example along E=0 is 27m at N400m, 345m at N7km, 1124m
  at N14km and 1635m at N20km. This is fictional terrain; no claim to a
  real marine survey. The same field and exact slopes serve sonar, charts,
  hull draft/grounding, habitats and indexed 3D tiles.
- 9 streamed near-vessel mesh tiles, 17×17 shared vertices each (2601
  total), independent local origins and normals sampled on the same
  analytic field. Cache never grows with distance. Open sea uses the
  existing bounded 81×81 water mesh and floating center, no 40km mesh.
  Overview 101×53; local chart 85×43, textures and contour caches only
  refresh when a different local sheet is required, not every frame.
  Chart switch is a display scale; no guidance arrow or runtime autopilot.
- Old game fuel rate prevented a real 20km voyage. Game calibration:
  idle 2.7L/hr, nonlinear increasing throttle fuel_rate;
  50% throttle ~14L/hr at ordinary cruise, full power ~67.5L/hr.
  Existing speed dynamics unchanged. Based on nonlinear power/fuel
  principles from FAO
  https://www.fao.org/4/x0487e/x0487e03.htm and
  https://www.fao.org/4/i2461e/i2461e.pdf (game estimate, not measured
  actual motor consumption or recreational navigation advice).
- Real accelerated headless TEST clock, physics 0.1s timesteps, test-only
  manual rudder pilot (no game speed changes): N19,998m; 60L start,
  41.69L after outward passage, 23.51L upon return, 100% hull both ways.
  Whole traversed route 40,028.82m, elapsed 9,431.7s simulated. Boat
  ordinary reverse gear clears chart boundary before turning for home.
  Near berth, existing manual docking condition still applies.
  MARITIME_OFFSHORE 26/26 including seven independent shoreline checks.
  Android FPS, thermal behavior and long manual play are unverified.
