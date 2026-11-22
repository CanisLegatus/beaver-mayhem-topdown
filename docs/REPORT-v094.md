# Beaver Mayhem v0.9.4

The ARM64 release uses versionCode 18 and package `org.canislegatus.beavermayhem`. The signing certificate matches v0.9.3.

## Gameplay

- A 12-minute world day starts at 09:00. Shops serve from 09:00 to 21:00 when staffed. Sellers leave home ahead of the shift. A local resident takes over after a three-day vacancy, using their existing identity. The map distinguishes shops and vendors.
- Border garrisons need an active military engagement to attack one another across the line. A hostile player can fight a guard near the border in both directions. The response is limited to 160 units beyond the guard's home province and a 340-unit engagement range. A soldier crossing the line of a shot at the player absorbs the shot without taking damage or starting another battle.
- Healthy fleet vehicles cruise at 350–380 units per second on a clear road. Braking and static detours still govern turns and parking. A road test measured 365 units per second for the Beaver infantry carrier.
- Defense tries to dispatch at 30 seconds. With no available transport it retries every 10 seconds while the alarm remains active, until the first successful dispatch. Unloaded or walking survivors count on arrival, retain their records, and complete the trip. Local battle records close when an organized assault takes over or the province changes hands.
- The field HUD and live map show capture blockers, current phases, and labelled counters and deadlines. HQ holding, escort, sabotage, movement and combat continue while the live map or command panels are open.

## Verification

Passed focused checks for the audit changes, service/trade, traffic and vehicle detours, wounded passengers and save migrations, battle caps, map signals, HUD and touch input, investigation edge cases and live streaming. The strategic input playthrough captured its target at tick 12,905. The rendered HUD integration passed under Linux Compatibility. Older tactical and pursuit suites retain comparison failures already reproduced on v0.9.3, including the lethal vehicle-contact expectation and pursuit motion assertions. The full long-duration war-state suite reached the test timeout after its 100-seed, transport, ticket and migration checks.

A 20.03-second Linux Compatibility profile with Mesa llvmpipe recorded 420 frames, a 44.92 ms median wall frame and 64.34 ms p95 wall frame. The state validator returned no errors at the end of the run. Software-rendered desktop timings do not measure Android FPS, touch behavior or thermals. No physical Android installation or playtest was performed.

APK integrity, signature and certificate, package metadata, offline permission profile, ARM64 ABI and 16 KB alignment were verified. The APK is 57,148,044 bytes.

SHA-256 `ee4d907cc856a9a8f403f7a30e8df4da995f7edea49bb31c863c953c4d3f6f0a`.
