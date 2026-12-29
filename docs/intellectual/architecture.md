# Intellectual games: integration contract
This is an experimental, unreleased expansion built above the card expansion. The
registry enumerates all 21 permanent game types; absent providers are errors.
Each instance has a stable world ID, placement, owner and independent serialized
state with revision, seed, statistics, and optional in-game stake escrow.
Providers must use only value types and reject illegal actions transactionally.
A trusted worker obtains the acting seat's observation; individual opponents
receive only their own observation, never the underlying private game state.
The existing bounded card worker is reused for generation, validation, solving,
AI and simulation; speculative tasks are not run on the render thread.
The local surface uses the supplied camera, positive Y up, positive Z toward
the player. All input is through the physical surface; commands are contextual.
Shared host can mount an instance on any Node3D anchor, pick it up, place it on
another surface and release the active resources without resetting state.
Existing world, inventory, books and guard integration are separate next steps.
No release until all module acceptance and physical, performance and regression
tests have been checked. The Linux smoke test is not a physical Android test.
