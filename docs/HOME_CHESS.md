# Family Life · chess at home

Use the chess table in your house. It starts as already-owned movable
furniture in the office. Approach it and press **E** or **Сесть за шахматы**.
Move, rotate or store it through the home computer's normal furniture editor.
Its board and interaction move together, and the placement is saved with the
house. Crowded older saves get any table that cannot fit in owned stock,
without losing or moving their existing furniture. Go and 21 have separate
playable stations; the dominoes table is decorative.
The first-person camera takes you to a separate room with
meshed chess pieces, a wooden board, a seated beaver based on the game's own
portraits, a cigarette, and drifting 3D smoke. The house and campaign stay
paused. Going back returns you to the same tile. A new match currently starts
fresh; no chess position is written into the campaign save.

Choose white, black, or a random side, set an exact opponent Elo (1320–3190,
in steps of 10), set the search budget per move, and optionally use a chess
clock. The chosen value is sent to Stockfish 19 through UCI_Elo with strength
limiting enabled. The five opponent brackets have a different beaver portrait,
name and minimum wager ($5, $20, $50, $100 or $200). There is no material
handicap. The optional hint uses the same Stockfish engine at full strength
without making the move for the player, then restores the chosen Elo.

Use existing campaign money; there is no real money, purchase or cash-out.
The wager is debited once after the engine confirms a valid starting
position. A win pays twice the player's wager, a draw returns it, and
resignation or confirmed exit loses it. Starting failures never debit the
wallet; an engine failure during play refunds the wager. The four planned
tabletop games have independent stations: chess in the office, Go in the
living room, dominoes in the kitchen, and 21 in the workshop.
The vertical camera slider goes from the original seated view to a
straight-down overhead view, without changing board orientation or move
selection. Touch a piece and then a square indicated on the actual 3D board. Promotion
has four touch choices. The team names reflect actual piece colors. Move
legality, check and opponent move selection all come from Stockfish. The
game coordinates the match and displays its state; no alternative AI is used.
The binary has no network dependency and runs only while a match is active.

Open **Журнал** to review prior positions on the physical board, **Развернуть**
to play/view from the opposite orientation, and **Копировать PGN** to copy algebraic
notation. Reviewing never rewinds the engine, pauses a running clock or
changes the wager. The four capture tiers are based on the captured piece,
not the attacker: sound, physical impulse, contact sparks and camera kick
are lighter for a pawn and most pronounced for a queen. The journal and
replay are inspired by [Lichess](https://lichess.org/features), with local
controls and original implementation.

## Reproduce the Linux build/test

Run this from the checkout using Godot 4.7.2. The fetch checks the SHA-256
of the immutable upstream Stockfish 19 Linux x86-64 archive.

```sh
bash tools/chess/prepare-stockfish.sh linux builds/chess
GODOT_BIN="$(command -v godot)" CHECKS='chess_engine chess_record chess_home player_home jigota' bash tools/check.sh
```

The chess integration test walks through the actual home interaction with a
real engine on the other side. The headless engine test also covers
promotion, castling, en passant, and terminal positions.

For a distributed build, use the matching Stockfish source archive and
copyright notices. Stockfish is an independent program, controlled via local
UCI pipes, not linked to the game. Packaging puts the engine beside the Linux
game executable or in the APK's package-owned executable directory. The ARM
binary is built from the same upstream source and neural network with NDK r28c
and 16 KiB ELF alignment. Packaging checks do not prove Android gameplay
compatibility; invoke the engine inside an installed APK on a physical phone
before making that claim.
