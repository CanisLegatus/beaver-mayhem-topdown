# Guard-room drip coffee

`drip_filter.py` is the reproducible authoring source for
`assets/jobs/guard/keeper-drip-filter.glb`. This original low-poly asset models
a filter in metre scale, with a folded parchment shell and lining, compressed
lip, tear tabs, die-cut kraft supports, printed register marks and coarse coffee
grounds. There are no external images or asset dependencies.

Rebake from the checkout with `python3 tools/guard_sculta/drip_filter.py`.
The physical station reuses the established mug, electric kettle and existing
recorded pouring Foley. Lightweight tapered meshes visualize the incoming
water and coffee exiting the filter independently. Render warmup prepares the
materials and mesh with the actual booth and camera before opening the shift.

Gameplay: $5 per consumed packet, one heated kettle serving. The three timed
pours may land in gold or gray; at least one must be gold. A miss or timeout
spoils the coffee. The ordinary watch remains live, and a spoiled cup must
be emptied through the window. Coffee restores 34 percentage points on each
of the first two sips and sets energy to 100% on the final sip. Tea is unchanged.

`drip_serving_set.py` authors the indexed smooth enamel kettle and glazed
stoneware mug used in the close-up. The forms carry the original tabletop
coordinates; the drain and steam are transient shader/geometry effects.

Each successful circular water pass has a precise 4.000-second active-time
window. The angular motion eases to and from rest; the original quick needle
keeps its timing and the original actual water recording continues for the
length of the physical stream. The rocker bezel and its red lens conform to
the spun enamel body and illuminate during powered heating or a water pass,
then go dark during passive drainage, on idle, and on power loss.
