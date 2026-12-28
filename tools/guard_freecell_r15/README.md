# Guard FreeCell: shuffled solvable bank (R15)

This authoring tool is original project code, not a third-party engine. The offline C++ search examines independently and uniformly shuffled 52-card permutations, filters distinct opening profiles, and keeps only decks for which it has produced a legal winning move certificate. It never deals backward from a finished game. The Android game does not run this search. It reads a compressed-in-source bank (384 layouts and their compact move paths, 164,288 bytes), applies a deterministic rotation and suit/column permutations that preserve the level's rules, and replays the winning certificate before exposing each new arrangement.

## Rebuild

From the repository root, run `bash tools/guard_freecell_r15/build_bank.sh`. Seeded `std::mt19937_64` and `std::shuffle` with GCC/libstdc++ 14.2.0 generated the checked-in bank. The C++ standard does not mandate one bit-identical implementation of `std::shuffle` across library versions; another compiler/library may select different valid layouts. Verify any regenerated bank with `godot --headless --path . --script tests/guard_freecell_shuffle_r15.gd` and the real-entry `tests/guard_checkout_runtime_r9.gd`.

The solver records single-card moves only. A real player's group moves can be more efficient. Reported certificate lengths are not optimal-solver lower bounds or guarantees of a particular player's difficulty. Search failures are discarded, not advertised as unsolvable boards. All expert opening states were separately confirmed by the production GDScript move rules to have **no allowed non-cell move**, including multi-card moves. An expert really has to use temporary cells at least to start; this is a property of the board rather than a path witnessed by one solver.

| Level | Bank | Rule | Certified single-card moves | Moves into free cells | Forced cell first |
| --- | ---: | --- | ---: | ---: | ---: |
| Ordinary | 128 | 4 cells, alternating color | 74–100 (mean 92.95) | 7–22 | — |
| Hard | 128 | 3 cells, alternating color | 90–184 (mean 129.44) | 8–37 | — |
| Expert | 128 | 4 cells, same suit | 125–190 (mean 134.90) | 23–52 | 128/128 |

`freecell.gd` preserves old serial-zero/day-job generation and pre-R15 active boards. New guard shifts mark the new bank with `deal_kind=shuffle_r15`. `same_guard_deal` reconstructs the exact original ordering from the stored shift variant, level and deal number without altering the night clock, payroll, or serial. It also supports the historical generator for an active old save.

A hard move cutoff is intentionally not enforced: players can choose a poor route and reach a dead end; the guard shift must remain playable. A same-deck retry is safe because only a won deal may pay or permit a different deal. If a limited-moves reward is chosen later, use a soft bonus based on actual player moves (an independently calibrated threshold), not a forbidden move at an arbitrary certificate count.
