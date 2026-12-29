# Twisty puzzles: model and acceptance

Provider IDs: rubik (2x2…7x7), ghost_cube (classic), square1 (classic), hypercube4 (3x3x3x3). Provider uses pure variant values. No engine state, Object, RID or Node in saved data. Physical 3D surface uses real geometry, local +Y up, +Z human and projected picking from a supplied Camera3D. A selected layer move is validated by its exact ID, with typed parameters checked against that ID.

The four puzzle systems save exact integer coordinates and orientation. For 3D/4D signed basis vectors encode orientation, determinant +1. A fixed coordinate slice and a plane of the remaining axes define each permutation. All N^3-(N-2)^3 external Rubik pieces; all 80 exterior 4D cubies and 216 oriented sticker instances. 4D wall lab displays eight 3D cells and can toggle mathematical 4D perspective using a long press on the background; drag in projection rotates XW, outside in the regular view rotates the entire object. Physical picking on projected individual elements is approximate where projected volumes overlap; exploded cell view resolves those occlusions. Mid-slices can be requested by provider actions or in projection. Ghost Cube is an original asymmetric cut construction, not a claim of exact replication of Cowan's factory mechanisms; external rotated planes and true intersected convex cubies, orthogonal internal cuts, no fake colour skin. Orthogonal layer turns preserve cut slabs, so aligned quarter-turns are always legal.

Square-1 tracks twelve discrete units in each ring, 2 units per corner and 1 per edge. A central 180-degree slice swaps/reverses halves only when all four cut seams fall between distinct physical sectors. Layer turns may leave a seam blocked; that is legal, slice is then rejected. Middle flip saved separately. Shape flag checks alternating widths; parity flag reports corner/edge permutation mismatch in cubic shape. Exact target uses the starting arrangement of both rings and the middle. Square-1 differs from commercial models that label lower ring from the opposite view: our signed angles use one common top-down coordinate orientation, documented in player book.

State persists scramble, elapsed_ms, move count, full move history and reverse witness. The hint is a valid reversible route back from the actual play history, not an optimal solver from an unrelated photograph. Host passes elapsed milliseconds with actions. Statistics must be compared by size, variant and seed; automated-assisted solutions are not competitive records. No global scene dependency. All puzzle books include launchable cases and sources; covers and diagrams generated as mathematical SVG illustrations, not purported screenshots.

Audio: reuses existing recorded switch clips, no synthesis, CC0 documentation in assets/audio/jobs/guard/RECORDINGS.md.

Acceptance from Godot project root:

    godot --headless --path . --script tests/intellectual/twisty/run.gd
    godot --headless --path . --script tests/intellectual/twisty/surface_test.gd
    godot --headless --path . --script tests/intellectual/twisty/books_test.gd

Capture requires actual display; set INTELLECTUAL_SCREENSHOTS to an existing directory and run tests/intellectual/twisty/capture.gd without --headless. Real photographs must not be substituted by SVG diagrams. Android frame rate not measured in fixture.

## Visual and performance refinement

Cube and Square-1 now use dark beveled plastic bodies with physical extruded corner-rounded colored inlays, integrated into one mesh/material surface per piece. A shared 64×64 subtle mipmapped roughness map supplies PBR micro-variation; no textures or materials are allocated per sticker. Ghost's original convex cut shapes now use softened face edges and a restrained mineral-grey finish. All Ghost vertices remain in their exact physical cut slabs. The 4D display has an aluminum chassis, eight numbered cell bays, an optical head, lens, condition lights, and a mathematical projected lattice, using the same 216 oriented sticker instances. No additional rules or alternate game states. Projection is uniformly scaled for readable framing, and the hologram does not cast solid shadows. Table-mounted objects touch the real surface via transformed mesh bounds; hand-held instances keep their inspection position.

Host may call `surface.set_session_metrics(elapsed_seconds, moves, best)` every .25s. `best` may be a numeric time or a dictionary with best_seconds. The physical timer displays elapsed and move count together with recent notation and best time. Tap or swipe its mesh to page through the full action history in groups of three; this does not emit a puzzle action. When the rule state changes, the display returns to the newest group.

Optimization keeps the exact historical scramble generator and saved data contract: cache the invariant lattice move list for each scramble; validate each cuboid on its integer grid with packed occupancy, signed-axis mask and determinant parity instead of per-piece string keys; decode and verify one action ID instead of constructing all action dictionaries for each apply. Same 108 seeds and up to 864 actions compared as complete state dictionaries against the old provider. The acceptance test tests the reference SHA-256 digest under Godot 4.8 and also prints the median/P95 for 30 complete Work.create / Work.apply samples on 7×7 (5 excluded warmups). Two local same-run comparisons P50 create roughly 36–38ms → 23–24ms; apply roughly 27–29ms → 22–27ms. No phone measurements; cloud CPU timing is noisy and not a mobile FPS claim.

    godot --headless --path . --script tests/intellectual/twisty/polish_contract.gd

Capture still uses the real Godot viewport; the final frame set includes separate physical timer, all eight marked cells and the projected lattice with the device below it. Software GL used llvmpipe, not physical Android.
