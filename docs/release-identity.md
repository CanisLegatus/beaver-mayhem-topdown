# Release identity

For each approved release, update **application/config/version** and
**beaver_release/title** in `project.godot`. Pick a short edition title that
describes the changes; check that it fits the actual main-menu label.
Do not rename the Godot application or its Android package to change the edition:
the existing names preserve save and installation identity.

Bump `version/code` in the **Android Metropolis V4** preset,
but leave its `version/name` empty. Godot inherits the visible Android version
from the project even on a manual export. The other Android presets and in-game
menus read the same project version.

The release job reads these settings from its archived commit and generates
`RELEASE.json`. It checks the real main menu, the packed Godot settings and
the signed APK's manifest, then includes the metadata in the artifact checksum.
The publish job uses that verified artifact for its tag and GitHub release title;
it refuses to republish an existing tag or publish a stale main commit.
