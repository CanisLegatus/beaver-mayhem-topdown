# v0.9.3 — Final integrated ARM64 release

This release includes all completed workspace changes since v0.9.2: priority fleet/pursuit traffic and bounded contacts; static detours; incremental world/navigation construction and background budgets; the compact/refined HUD, faction artwork and support vehicle pictograms; animated battle roles and actual reinforcement routes on the live map. Prior combat, persistent soldier/fleet identities, save format 4, immortality and million-cash test options remain included.

Android version 0.9.3 / versionCode 17, package `org.canislegatus.beavermayhem`. Existing signing identity is preserved. Source atlases/prompts/concepts and historical test evidence are preserved in Git; source/reference artwork and test/report files are excluded from the APK.

## Validation authority

The user explicitly requested final packaging **without additional tests** because the implementation had already been checked. No gameplay, input, performance or device suite is run during this packaging task. Godot resource import/script compilation required for export and APK signature, metadata, archive, alignment and uploaded/downloaded-byte checks are packaging checks only.

Existing implementation evidence is retained under `docs/evidence/traffic-streaming/`, `compact-hud/`, `hud-refinement/` and `map-signals/`, with their corresponding reports. These are prior implementation results, not newly rerun release tests. No physical Android installation, touchscreen or performance claim is made.

Export completed successfully from clean source commit `4a1e239`. Signed ARM64 APK: **57,135,756 bytes**. SHA-256: `61eca88bf014fb1f73e11ae6d939b08b3d8ec56ff3b6e1534b1732be2ba66982`. Signature matches prior releases; version/package/ARM64, ZIP integrity and 16 KB alignment checks pass. The archive includes compiled HUD, map signals, vehicle contact/navigation code and the new faction artwork, while excluding source/evidence/test files. See `docs/evidence/v093/artifact.json` and signing/metadata records.

Authenticated-download/publication verification is recorded separately in `docs/evidence/v093/publication.json`. Prior releases are preserved.
