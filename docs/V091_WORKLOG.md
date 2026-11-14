# v0.9.1 — playtest fixes

User request: resolve the eight playtest findings, add predictive throws with short/long variation, expose immortality and $1,000,000 in the menu, run only necessary checks, publish a signed ARM64 APK to GitHub.

Implemented: separate locomotion command from physical velocity and bounded impulse; per-physics strategic dash/charge/windup; class motion budgets; live map/command simulation; exact-coordinate soldier streaming with motor snapshots; shallow canonical roster transfers; visible reserves instead of disappearing bodies; actual boarding with a waiting fleet asset and safe unload exits; residential interior home slots and indoor service/work destinations; route-aware emergency pedestrian yielding including combatants and the keeper; predictive ballistic interception and finite short/long throws; test menu and optional save fields under format 4.

Validation is deliberately focused: `tests/v091_regressions.gd` and the four existing `living_traffic.gd` scenarios, plus GDScript compilation and Android artifact checks. No full check.sh, benchmark, endurance run or device suite is requested/run for this patch. Current regression run passes; recheck the isolated release source before export. Physical Android validation is unavailable.

Parallel workspace HUD work (`field_hud.gd`, `assets/ui`, and related source/evidence) belongs to a separate change. Preserve it without overwriting. Pending a user answer, the release source uses the existing HUD plus the new test menu, keeping its code and artifact consistent.

Next: finish targeted validation on the isolated release source, export v0.9.1/code 15 with the existing signing identity, verify ARM64/signature/hash, publish and verify download. Do not claim release completion until the uploaded APK has been verified.

Final isolated validation: 31 regression assertions and all four traffic scenarios pass; main/test-options screenshots inspected. APK rebuilt after layout correction and explicit physical-participant math veto. Export source: c9e3e63; code 15, ARM64 only, matching certificate, ZIP/16 KB alignment/signature verified. SHA-256 is recorded in SHA256SUMS-v0.9.1.txt and artifact.json. Dummy-audio capture retains the historical shutdown resource diagnostic; no phone test or benchmark was run. Next: publish draft assets, verify uploaded/downloaded bytes and record publication.

Published: https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/tag/v0.9.1 . All three assets are uploaded. Authenticated APK/checksum download matches local bytes and GitHub digest; 14 previous releases remain. Receipt: docs/evidence/v091/publication.json. Requested implementation, signed ARM64 export and publication are complete; physical phone verification remains unavailable. Parallel HUD work remains untouched and excluded.
