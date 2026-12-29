# Partnership tables

Provider: `res://scripts/cards/bridge/provider.gd`; IDs `bridge/rubber`, `whist/classic`. No dependencies on guard, UI, sound, money or scene nodes. Uses shared seeded 52-card deck; deterministic physical seat order North, East, South, West = 0,1,2,3. Opposite seats partner. Interleave hands left of dealer. In whist final card is exposed as trump, remains in dealer hand; our short whist is played without honors to 5. Rubber bridge has above/below accounting, honors, penalties, doubled/redoubled bonuses, slams, vulnerability, completed games and rubber bonus. No odd-trick taxes, stakes, claims, table irregularities or tournament director procedures. AI play is heuristic, not a double-dummy solver.

## Input and observation

Use `turn` for decision maker (declarer pilots dummy) and `player` for physical hand. Four opening passes produce an explicit between-deals state. Three passes after last non-pass call end the auction. Manual next starts subsequent deal, leaving the ledger readable, and respecting pause/resumption. Public view deliberately omits game seed, private hands, honor holdings until calculated, and future decks. Hidden hands are arrays of -1. Dummy appears only after opening lead. Opponents consume only this view and a separate caller-supplied tie-break seed, not the deal seed. The bounded policy reads revealed voids, dealer's public upcard, possible higher cards, suit lengths, the winning player and partner, remaining tricks relative to contract. It doesn't simulate future state or examine closed cards. Invoke the pure method from shared worker.

## Partnership agreement

An original, fully natural, non-forcing teaching system. The partner bidding chapter in the Russian bridge manual describes all AI calls and limitations:
* Opening minimum 12 HCP (4/3/2/1 for A/K/Q/J); 5-card majors, minor otherwise; balanced 15–17 1NT, 20–21 2NT. No artificial calls or forced continuations.
* 6–9 / 10–12 / 13+ raise with 3+ support (two / three / game). New four-card suit at level one from 6, at level two from 10; otherwise NT response by range. Over 1NT, invite at 8–9, game at 10+. Natural overcalls from 12 HCP and five cards; level two needs 15. 
* Accept NT invitation at 16+. Opener evaluates support using 6/10 minima and aims for game from 25 estimated combined. Competitive doubles at enemy level four or higher from 17 HCP and strength redoubles from 18. All legal human calls available including voluntary slams, doubles, redoubles and tactical passes. This is not a named standard bidding convention and not an expert strength benchmark.
* No incompatible hardcoded card order: deck ID suits = spades/hearts/clubs/diamonds; bid order = clubs/diamonds/hearts/spades/NT.

## Reproduce

`godot --headless --path . --script tests/cards/bridge/smoke.gd`: five rubbers and five whist games, per-action completeness, legal-state, class score edge cases, public dummy timing, save/load, reject forged card. `walkthrough.gd` prints the hands, complete legal trick sequence and score for seed 0 depicted in each book. No public release or physical Android performance claim. The release acceptance should also exercise the integrated Godot table on a real device and capture the card context in the running guard scene.

