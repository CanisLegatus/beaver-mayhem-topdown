# v0.5.1 — Log despawn hotfix

Camera-edge despawn mixed embedder/stretch coordinates from get_viewport_transform() with logical bounds from get_viewport_rect(). The projectile now uses get_canvas_transform(), preserving camera clipping in the matching coordinate system.

Android ARM64 debug/test APK (versionCode 8) and Linux x86_64 exports completed. No tests, check.sh, independent headless import, gameplay runs or physical-device checks were run, per the explicit user instruction. Export logs and SHA-256 are in evidence/v051. This is a code diagnosis and successful build, not a claim of device-verified shooting.

Release: https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/tag/v0.5.1
