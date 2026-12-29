# R28: guard phone, contextual HUD, and courier IK

Baseline: `3e5e2677333cb00770680fd656ffe4f5abcc3202` (R27 preview).
No viewport, shadow, texture, timing, input rule, animation trajectory,
collider, cue, wallet, or delivery policy changes.

- The phone still checks modal state, service status, live wallet, camera
  and rear visibility. Format order/complaint rows, capacities and quote
  only when their scalar inputs change. The projection cache is one
  bounded array; the P.E.S.T. timer above it stays live.
- The radial HUD resolves just the selected label and alternative; fixed
  strings are constants. Physical portal lookups, input permissions, all
  visibility rules, the stand fallback, check-in and checkout remain
  authoritative. No optimization to aiming/physical target selection.
- The authored 18-bone rig precomputes invariant bind origins, bone
  rotations, limb lengths and limb rest vectors. IK still solves at the
  same rate, with the same math and bone setters. Returning the hinge
  midpoint directly and retaining one endpoint scratch vector avoids
  allocating one array per limb solve. The small caches are per rig and
  contain fixed topology; no new cache accumulates during the shift.

## Reproduction and limits

Godot 4.7.2, Linux headless, test fixtures execute the production classes.
The experimental scripts are opt-in, not added to release CI or the
shipping player's loop. Operation timings are not whole-frame wall times
and do not establish device FPS, peak device RAM, or GPU/VRAM usage.

```sh
godot --headless --path . --script tests/guard_supply_courier_profile_r28.gd
godot --headless --path . --script tests/guard_hud_profile_r23.gd
godot --headless --path . --fixed-fps 60 --script tests/guard_courier_runtime.gd -- brief full
godot --headless --path . --fixed-fps 60 --script tests/guard_courier_runtime.gd -- brief claim
```

With identical state changes, the test compares 90 UI snapshots (button
visibility/disabled/text and row values), 1,080 settled layout samples,
and 1,200 courier animation samples across walking, van exit, greeting and
knock. Pose, step, grip and reach signature `274912272`; complete phone
signature `4025902038` before and after. No FPS scaling or screen clipping
is used by these changes.

## Before/after repeated in baseline→candidate→candidate→baseline order

| Synchronous operation | Baseline P50 / P95 (µs) | Candidate P50 / P95 (µs) |
| --- | ---: | ---: |
| Settled phone/claim | 41–43 / 75–125 | 12–13 / 16–24 |
| Changing phone/claim values | 66–67 / 171–493 | 59–78 / 139–240 |
| Courier IK and bone writes | 33–35 / 49–199 | 20–21 / 24–68 |

The phone savings are on a settled display, not a consistent win on active
edits. Shared-host tails vary: courier P99 across baseline runs 98–1584 µs,
candidate 50–242 µs. Do not equate any of these samples with a frame or
attribute occasional extreme host spikes to this patch. All four runs
retained both exact signatures and passed 91/91 checks.

Public menu → title scene → actual phone touch → order → animated van and
courier → bag handoff → exit: 36/36 with all 41 items. The independent
shortage and claim path passed 37/37. Public touch HUD/physical walking
71/71, including check-in, radial controls and native viewport layout.

The separate radial-HUD A/B/B/A retained equal complete control snapshots
for seven contexts, with no transient visibility toggles and 7/7 checks in
all four runs. For moving/repositioning contexts, `head.refresh()` P50
was 53–54 → 30–42 µs for desk free look, 55 → 35–44 µs for fixed battle
view, 62–64 → 51–61 µs walking indoors, and 44–48 → 26–38 µs outside.
Stationary desk and pre-check-in figures were mixed. This includes the
real target picker and buttons, not just string formatting. Real rear
door/lean/touch route passed 13/13 with no camera clipping.

All three original source files were byte-for-byte compared with the
stated remote R27 revision. These measurements do not replace the
combined R28 guard integration test or a Poco/Redmi trace.

Further functional regressions: supply/wallet 161/161, warm lifecycle
256/256, and shared five-actor P.E.S.T. animation/timing 23/23, with
unchanged original roles and presentation cues.
