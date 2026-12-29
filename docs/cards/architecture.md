# Beaver Mayhem — card platform / work-in-progress contract

Base: v0.39.0 (6e02075d05f1713f969f7498390fffe46ffb54f1). Dedicated preview branches only; no main advancement or release until approval. Six Astra 6.2 Medium ownership areas:

| Owner | Provider | Rules/tests/books |
|---|---|---|
| classic | `scripts/cards/classic/provider.gd` | Klondike, FreeCell, Spider, Yukon |
| extra | `scripts/cards/extra/provider.gd` | Pyramid, TriPeaks, Scorpion, Forty Thieves, Canfield, Golf |
| bridge | `scripts/cards/bridge/provider.gd` | Whist, Contract Bridge |
| preferans | `scripts/cards/preferans/provider.gd` | Sochi |
| poker_durak | `scripts/cards/poker_durak/provider.gd` | Holdem, five-card draw, throw-in and transfer Durak |
| library | `scripts/cards/library/` | Catalog, reader, editorial validation, 18 covers, encyclopedia |
| root | `scripts/cards/shared/` | Deck/registry/session/value validation/async/renderer, actual location hosts, economy and QA |

## Shared protocol

Providers are pure RefCounted scripts, static functions `games`, `new_game`, `legal_actions`, `apply_action`, `view`, `validate`, optional `suggest`, `auto_complete`, `ai_action`. No gameplay Node or global singleton in rules. `new_game(id,variant,seed,options)` returns `{game,variant,seed,turn,status,...}`, statuses playing/won/lost/finished. `legal_actions(state,seat)` returns descriptive dictionaries (`type`, `id`, `label`, `from`, `to`, `card`, `count`, optional amount range); `apply_action(state,action)` returns `{ok,state,error}` and must validate every proposed action. Failed moves preserve state. `view(state,seat)` makes a public observation with `zones` (`id,label,cards,face_down`, `layout`, optional `seat,display_cards,covers`), actions only visible to requesting seat, status, message, score. Hidden IDs are represented only by -1, never original values or seed, and no secret state is passed to the opponent worker. `turn` is decision maker (e.g. bridge declarer controls dummy). Books and UI consume view/card IDs, not underlying hidden state.

Physical IDs 0–51 are suits ♠♥♣♦, A,2…K within suit. 104 adds a second physical deck +52, 36 excludes 2–5, 32 excludes 2–6. Spider's physical identity remains unique while display ID maps duplicate suit copies. Shared deck uses explicit integer RNG/Fisher–Yates and daily seed uses SHA256 of ID/variant/date UTC. Options.mode `random`, `solvable` (certificate only), `daily`, `replay` (`original_mode` preserves exact original layout); a timeout is not proof of no solution. No claim that random deal is solvable without proof.

Session owns untrusted state boundary, revision, capped history, elapsed visible play time, resumable Variant snapshot, single-record statistics. No history undo in opposed games. Shared deck and rules worker have no scene references. `async_jobs.gd` broker is long-lived (SceneTree root), one bounded active job at a time; when modal closes no blocking join, discard stale answer by session revision; normal play does not stop world clock. The guard legacy FreeCell physical table and FoolFish/Juchka remain intact until integration passes regression. No currency outside the game.

Book JSON: `{id,title,subtitle,author,chapters:[{id,title,pages:[{text,examples:[{title,zones:[{id,label,cards:[int],face_down:[int]}],caption}]}]}],sources:[{title,url}]}`. Real card illustrations via same `CardFace` component. 18 books, not summaries. Sources checked independently; no copying source prose.

Initial core fixture on Godot 4.8 headless: 17 providers discovered, 139/139 common assertions (deck identity, seeded daily, real provider start/view, legal and invalid action behavior, native Variant round-trip, undo, card renderer flip, worker completion). This is not yet a full-game or Android verification. Before publication, integrate actual guard entry, persistent table sessions, all books and full QA on repository engine, record mobile limitations.
