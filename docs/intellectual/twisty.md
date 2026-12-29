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
