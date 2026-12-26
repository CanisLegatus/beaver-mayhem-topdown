# Guard shift supplies · preview

This preview is relative to release v0.25.0. It does not include V7 world-map changes, publish an APK, or edit the approved Zhuchka model. The radio prop is present; simultaneous raid behavior is in a separate preview commit.

## Gameplay, money and retention

| Item | Maximum held | Starter stock | Unit price |
| --- | ---: | ---: | ---: |
| Water | 5,000 ml in one jug | 5,000 ml | $6 for a full replacement jug |
| Tea | 10 | 4 | $1 |
| Drip coffee | 5 | 1 | $4 |
| «Собачка» | 5 cans | 1 | $5 |
| Fictional salt rounds | 20 | 6 | $2 |

Numbers are campaign currency, not purchases with real money. A jug can be replaced only when empty. Refill transfers up to 750 ml in 250 ml portions, with gameplay transfer after the water reaches the existing kettle. Each cup consumes one stored package and a serving. Ordered or spoiled coffee is not charged twice. Stocks and the existing kettle's water carry to successive shifts. Invalid saved values are bounded and old campaigns receive the starter stores once.

Telephone freight is $4, or $12 including express. The scheduled arrivals are seeded 90–180 seconds or exactly 15 seconds, with a five-second physical approach. A confirmed invoice debits once; pending orders reserve capacity. A courier waits 32 seconds outside or up to 45 seconds with the bag open, leaving after 10 absent seconds. The shift clock keeps moving while ordering, inspecting or making the claim; explicit ordinary pause and suspension remain intentional pause points.

Shortages are seeded, not rerolled by returning to the table. Accepting credits whatever was physically delivered. A complete correct claim credits the ordered balance and reduces the next invoice by 20%; an incomplete but otherwise correct submission needs completion. One false claimed amount costs $15 and the courier leaves, applying the debit first and collecting outstanding balance from a later valid order or normal shift payout. No double settlement or refund for a missed delivery. Shift wage formula is unchanged before explicit claim penalties.

Zhuchka begins at 70% with a 0.045 point/active-second drain, 11 point ordinary chase and 36 point meal. At 90% she reacts herself; 50–90% obeys with hunger-dependent cooldown; 20–50% reacts slowly with a deterministic 50/50 failure per encounter; below 20% she won't chase. Cards stay available. One visual round is spent on each accepted hit or miss. A miss starts a fast escape in place for every thief profile; there is a 0.94 game-second reload and at most 2.52 seconds before the actor leaves. The same saved timer governs another shot. All behavior is fictional game timing.

## Presentation

The interactive Godot camera moves to the handset, cabinet, stock tin, drawer, jug, back door and bag. Handset and jug move without a hand per the final request. The jug's translucent water level corresponds to ml. Checkout and discrepancy forms use text only to request input; the bag and contents are physical, individually modeled objects. Motion and sounds are audible event-driven node playback, with CC0/CC BY recordings and attribution in `assets/audio/CREDITS.md` and the art manifest. No generated audio, synthesized layer, or stand-in physical object is shipped for the actions.

The courtyard, courier, bag and stock props are modeled in the existing stylized game art. This is a reviewable visual preview, not a claim of AAA quality or physical Android performance. The source GLBs are authoritative; generated Godot import outputs, debug movies and caches are not committed.

## Tests

- `tests/guard_supply.gd`: real test-menu touch, timing, wallet, correct/wrong/incomplete claims, replenishment, real reload and second shot before escape.
- `tests/guard_drip_coffee.gd`: actual campaign entrance, paid live pending order saved to disk and reloaded without re-rolling, spoiled coffee, restored wallet/cups and next shift.
- Existing guard room entrance, repair/attention, Durak, raid schedule, physical sack ownership/pickup continue to work under the recorded checks.
- Visual stills and a silent motion demonstration are real 1280×575 Godot Compatibility capture, not Blender concept frames. The native test environment uses a dummy audio device; underlying real recordings decode and are wired to the SFX bus, but physical audio/output and Android remain unverified.
