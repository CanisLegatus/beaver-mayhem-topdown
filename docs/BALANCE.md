# v0.2 balance

All combat parameters live in `scripts/balance.gd`.

| Entity | HP | Speed | Damage | Cooldown | Windup |
|---|---:|---:|---:|---:|---:|
| Beaver | 75 | 230 | log 28 | 0.22 s | immediate |
| Lumberjack | 44 | 158 | axe 38 / melee 90 | 0.90 s | 0.38 s |
| Engineer | 84 | 125 | blueprint 34 | 1.15 s | 0.34 s |
| Musk | 190 | 100 | rocket 62 | 2.25 s | 0.60 s |

Projectile speeds: log 720, axe 480, blueprint 590 units/s. Rocket lateral speed 55; ignition at 0.12 s, guidance at 0.22 s, lock at 1.10 s. Accelerates at 650 units/s² toward 490; turns at no more than 6 rad/s during guidance. Lifetime five seconds. Rockets pass scenery but collide with the player.

Coins grant $8 only on pickup. Full heal costs $15. Damage upgrade starts at $25 and adds 25% of base damage per level; rate starts at $30 and adds 20% of base firing frequency per level. Upgrade prices multiply by next level, capped at four levels. Fire interval is `0.22 / (1 + level * 0.2)`. Purchases reject insufficient funds, full health/max levels and duplicate same-frame input. Death resets everything.

Actual melee, faster projectiles, real upgraded damage and real reduced weapon cooldown are tested. An extremely precise input bot can win without injury; this is an integration/reachability check, not proof of human difficulty or touchscreen balance. Human phone playtesting remains necessary.
