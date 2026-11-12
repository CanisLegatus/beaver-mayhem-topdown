Fix log projectiles disappearing immediately after firing on stretched viewports.

The camera-edge despawn compared coordinates from get_viewport_transform() (including the viewport embedder/stretch transform) with get_viewport_rect() (logical viewport coordinates). This could classify a newly spawned log as offscreen before it was drawn. Clipping now uses get_canvas_transform(), keeping camera zoom/smoothing while comparing coordinates in the same logical viewport space. Logs still stop at the camera edge.

Android ARM64: version 0.5.1, versionCode 8, existing application ID and debug/test signing identity. Linux x86_64 build included. Prior releases are preserved.

At the user's explicit request, no tests, tools/check.sh, gameplay runs or device measurements were performed for this hotfix. Successful exports and artifact hashes establish build completion, not verified gameplay behavior on a phone. Android APK remains a test/debug-signed build.
