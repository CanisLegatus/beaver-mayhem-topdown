# v0.1 delivery report

Built an offline portrait Godot shooter with free movement and independent aim; physical swept-collision logs; animated lumberjacks, white-hardhat engineers and satirical rocket executives; fixed axe/paper flight and four-phase dodgeable rockets. A connected three-yard sawmill contains 17 finite enemies, cover, coins, an exit, pause, defeat, victory and immediate restart. Music and effects can be muted independently.

## Art and animations

Original built-in imagegen atlases, retained in `assets/source/`, are processed by `tools/build_assets.py`. 33 runtime PNGs include 24 actual character poses, four portraits, four props and a floor tile. Gameplay uses idle breathing, alternating walk frames, weapon/body rotation for aim, distinct windup and release frames, recoil, hit flash and collapsed death frames. Fourteen synthesized WAVs provide 13 sound effects and a music loop. Prompts and asset provenance are in ASSETS.md and `assets/source/prompts.json`.

## Delivery

Repository: https://github.com/CanisLegatus/beaver-mayhem-topdown (private).
Release: https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/tag/v0.1.0
APK: `builds/beaver-mayhem-v0.1-arm64.apk` (signed debug, Android ARM64).
Gameplay: `builds/gameplay.mp4` (automated playthrough).

APK SHA-256: `d6cabd59dc8089720bca4b81ccf240406c7c8439f87d9f68552d22402a463efb`

## Controls

Android: left drag moves, right drag aims and continuously fires; both fingers work simultaneously. PC: WASD, mouse, left button, Escape; R retries after defeat/victory. Kill every enemy, physically collect desired coins and enter the north EXIT.

## Verified and remaining limits

37/37 CLI checks pass. An input-driven bot clears all enemies and reaches the exit. Actual Linux graphical execution was inspected and captured; menu layout and environment issues were fixed. Final APK export, independent signature verification, native ABI and lack of requested permissions were checked. See TESTING.md and evidence logs.

No connected phone or Android emulator: installation and physical touchscreen, mobile audio/lifecycle and real-device performance are unverified. Stable 60 FPS on Poco X7 Pro is not claimed. This is a compact first prototype with short animation cycles, one music loop, no persistent progress and English UI. Difficulty has automated coverage but still needs human playtesting. Rocket explosions are visual/direct-hit damage rather than a separate blast-radius damage system. Dynamic destructible cover and advanced tactical AI are not implemented.

## v0.2

Prioritize real-phone feedback, touch ergonomics, profiling and human difficulty tuning. Then improve directional animation, navigation around moving crowds, optional weapon variants, destructible props and sound variety. Add the debt/upgrade/math economy only after the combat loop is validated by players.
