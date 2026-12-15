# Family Life · Салон XXI

The movable «21» table starts in the workshop. Approach its seating edge and interact to enter the 3D salon. The table can be relocated or rotated in the house editor. After leaving the game, the character returns to the same spot; the outdoor world remains suspended throughout the visit to the house. The table uses the current expedition's fictional wallet, not real money.

## Rules shown at the table

- «Очко», 36 cards (four suits, ranks 6 through ace), fresh shuffle for every hand.
- 6–10 score face value; jack, queen and king score 2, 3 and 4; ace scores 11. Two aces in the initial hand score 21.
- Both sides receive two cards; one of the dealer's cards is face down. Choose another card or pass. Busting above 21 loses immediately.
- After a pass, the dealer reveals the hole card and draws until reaching their fixed threshold. The dealer's choice does not inspect the player's cards or the undealt deck.
- Closest to 21 without busting wins. Winning returns double the stake (including the stake itself). A tie returns the stake. Losing, or confirming an exit before settlement, forfeits the stake.
- Шёлковый Жак: minimum $5, draws below 15. Баронесса Бублик: $20, below 16. Маэстро Зуб: $50, below 17.

The cards, chips, dealer and furnishings are rendered in a separate 3D viewport. Close the salon to release that viewport. No network service is involved.

```sh
CHECKS="twenty_one_home player_home" GODOT_BIN=/path/to/godot bash tools/check.sh
```
