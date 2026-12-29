# R29 — guard flashlight, repair return and night first-use coverage

R29 extends R28 (and R27) preview, not main or an Android release.

- Fix the reproduced stuck walking controller after blackout repair.
  Before: 8/10 (suspended, camera at desk); after 11/11 at 60 and 30 Hz.
  Re-run in the integrated R29 tree: 11/11.
- Three authored GLB props (handheld TAIGA flashlight, 18650 spare cell,
  3-position tray), UV-printed markings; three separate spare cells,
  an installed cell with 60 active seconds, manual replacement near
  the shelf, no carryover of old charge; hand items exclusive.
- Phone order supports up to three spare cells, $3 each; original
  shortage/claim and courier flow retained. No synthesized sound.
- The flashlight stays available while inspecting the actual shelf or
  diagnostic panel, and is pre-mounted and warmed with shadows.
- Expanded actual night, powered wet, wet-only, blackout beam, incident
  and battery render variants under the opaque loader. Resource audio
  banks are resident; first-play decoder/driver timing is not proven.
- Avoid redundant identical lamp/cornea uniform submissions without
  changing native resolution, lamp energy, fixture count or shadows.

## Verification

Godot 4.7.2 Linux host, headless / fixed simulation clocks, not Android GPU:
  - repair: 11/11 on integrated source;
  - flashlight: 27/27 (real touch and physical walk/shelf; 60 seconds);
  - stock and persistence: 13/13;
  - full courier: 170/170 (44 physical units, no overlapping AABB);
  - shortage and claim: 39/39;
  - all nine practicals and power repair: 98/98;
  - earlier optical parity and powered-night test: 128/128;
  - final weather/incident loading: 207/207 (actual storm/infestation seed 13,
    frozen and resumed portal visibility, real flashlight, all 3 cells);
  - existing supply smoke on integrated source: 161/161;
  - existing PEST payment on integrated source: 15/15.
The extra focused regression tests are included in optional full QA,
not added to every quick release. No claim of Android frame pacing or
absence of hitches. The next physical playtest should switch on the
night circuits, turn, walk indoors/outdoors and use the new flashlight.

See guard-repair-return-r29.md, guard-flashlight-r29.md,
guard-night-light-r29.md, and tools/guard_flashlight_r29/README.md.
