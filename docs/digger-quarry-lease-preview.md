# Копатель 2000 · наряд на 100 м³

From the normal game: Полигон → Перейти на рабочую смену → Копатель 2000.
The title-screen preview uses a clearly marked $88 training wallet and charges
the full lease; opening that menu from a live campaign's pause charges the
ordinary campaign wallet and applies sales to it. Standard campaign saves apply.
There is no world-location/campaign contract yet and no way to cash out a training wallet.

1. Walk and look around freely. The tabulator on the right wall is separate
   from the Linux-like local terminal. No time, sky progression, weather,
   hunger, courier or raid advances before the player physically aims at the
   tabulator and confirms the $36 lease.
2. The 12-minute clock starts on the successful payment. Shovel and radar are
   in the hut. Scan is directional and gives coarse range and depth, not a
   coordinate. Gold-bearing rock is seeded once under the original density
   field before the player enters, in 5–8 variable clusters; it doesn't reroll
   on positioning, scanning or digging.
3. Walk out to the K008-5-inspired excavator, approach the side of the cab,
   sit, start the diesel. The left stick runs tracks and steering; the right
   swipe looks, the bucket strikes where the physical tool lip can reach.
   Stroke and movement stop without fuel. Refilling: carry a real can from
   the stash to the inlet; a can adds 5 L when they fit in the 12 L tank.
4. Work is capped at 100 m³ for the lease. Density collision keeps the exact
   established 0.4 m grid, including a 0.032 m³ quantization at the last
   surface-net sample, so the surrounding land retains its original walkable
   depth rather than shrinking to a geometrical cube. Accounting stops at
   exactly 100.0. Collect only actual ore detached from a live voxel and bring
   it to the modeled bin to get paid. No payout on opening the radar or at
   expiry for unsubmitted ore.
5. The physical phone reuses the guard courier's ledger, payment, timing,
   driver/van/door/bag, animation, shortages and complaint. Usual delivery
   takes 90–180 s, express 15 s. Diesel and dog food are the only items on
   the quarry catalogue. Review and accept the observed contents at the door.
6. Existing GuardNight clock/raid plan, guard scientific atmosphere and weather,
   satiety/cooldown and Zhuchka actor/chase are shared. Some thieves physically
   remove a stored diesel can if they get away. Well-fed Zhuchka dispatches
   herself; hunger changes how much she can help. Engineering-sourced sound
   is licensed recorded diesel layered by work state, not a generated effect.
7. Receipt displays gross sales, lease, shopping and net incl. any assessed
   undebited complaint debt. Leaving a shift before completion doesn't refund
   the rent. There is no separate quarry suspend/resume save.

Example regression commands (same menu entry, no scene shortcuts):
```sh
godot --headless --path . --script res://tests/digger_quarry_economy.gd
godot --headless --path . --fixed-fps 30 --script res://tests/digger_quarry_entry.gd -- digger_seed=24681
```
Headless fixed simulation ticks and software-rendered native captures are not
a physical Android run or an Android FPS promise.
