# Intellectual expansion acceptance (unreleased)
The user requested all 21 games, physical 3D interaction, books, Android/PC,
persistent individual objects, and a separate release decision. This branch is
a development preview. It is not a claim that the final visual or device
acceptance is complete.

## Verified baseline
- Godot 4.7.2 full-project Actions run 52619930853: 8/10 jobs green, including all
  six rule groups, the shared fixture (369/369, all 21), all 21 physical books
  (470 source pages / 525 printed pages / 76 actionable exercises), and inherited
  guard/card regressions. Real guard-specific tests caught case re-acquisition
  after returning the held object; fixture and physical book/camera route are
  revised and must pass again. Actual intermediate screenshots exist from this
  run. Do not equate fixture tests with in-game or device acceptance.
- Linux native Host proof: a real YaneuraOu process responded to a human move
  and the provider validated the resulting second move; authority remains the
  rules provider. The Android package/native verification is a separate task.
- All major game surfaces have graphical captures in Godot via llvmpipe;
  mechanical and logic optimization A/B captures showed zero or quantified
  negligible pixel changes. These are software-rendered desktop observations.
- Root fast value guard matches the existing safety contract on 2058 edge and
  fuzz cases. Max sparse tape: full canonical 420080 bytes, projected view
  1840 bytes; complete state still persists. Simulation remains bounded and
  asynchronous; device frame times and memory are still to be measured.

## Remaining acceptance
Final integrated guard and kitchen interaction, Android engine packaging and
ARM64 ABI checks, user-reviewed screen framing/materials/physical camera and
all current geometry, repeated rule/regression tests, actual Android profiling
on Poco X7 Pro/Redmi A5 when devices are available. The final 3D capture and
quality review must use the exact accepted commit. No main merge or release.
