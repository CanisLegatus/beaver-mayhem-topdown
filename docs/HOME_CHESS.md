# Family Life · chess at home

Use the chess table in your house. It appears in an open part of the living
room, without replacing purchased furniture. Approach it and press **E** or
**Сесть за шахматы**. The first-person camera takes you to a separate room with
meshed chess pieces, a wooden board, a seated beaver based on the game's own
portraits, a cigarette, and drifting 3D smoke. The house and campaign stay
paused. Going back returns you to the same tile. A new match currently starts
fresh; no chess position is written into the campaign save.

Choose white, black, or a random side; one of five Stockfish skill levels;
the search budget per move; and an optional chess clock before starting.
Each skill level has a different beaver portrait and name, previewed at the
table before the first move.
The vertical camera slider goes from the original seated view to a
straight-down overhead view, without changing board orientation or move
selection. Touch a piece and then a square indicated on the actual 3D board. Promotion
has four touch choices. The team names reflect actual piece colors. Move
legality, check and opponent move selection all come from Stockfish. The
game coordinates the match and displays its state; no alternative AI is used.
The binary has no network dependency and runs only while a match is active.

## Reproduce the Linux build/test

Run this from the checkout using Godot 4.7.2. The fetch checks the SHA-256
of the immutable upstream Stockfish 19 Linux x86-64 archive.

```sh
bash tools/chess/prepare-stockfish.sh linux builds/chess
GODOT_BIN="$(command -v godot)" CHECKS='chess_engine chess_home player_home jigota' bash tools/check.sh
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
