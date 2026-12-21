# Offline dialogue · integration

- Corpus: 800 authored replies, 80 elicited topics plus four starting topics,
  six new books, two legacy reader sources, twelve optional book questions,
  and one source on actual metro payment. Pinned authored snapshot:
  1152f2ec12579fc747630074649cec9d291b521a012352cde51b208b8ba84509.
- This is added alongside trade, investigation, jobs and transit. The E/touch
  actions to enter, pay, and run a counter continue working. Use the extra
  conversation button for ordinary people; near a real room service, the
  secondary target also has a keyboard G action so E keeps its priority.
- The ten authored people are matched to fixed Gen12 Metropolis V2 places
  and never identified by sprite, owner faction, generated resident, random
  crowd slot, or their display name. Other layouts still have general dialogue
  and books; they do not get fake copies of these ten people. Street meetings
  are materialized only for actual loaded pages; no extra per-frame tick.
  Station crowd decoration cannot become a named talk target.
- Knowledge/read completion and bounded reply history are an additive block
  in the original save schema. Old saves have no learned knowledge; unknown
  newer blocks are not silently discarded. No native save replacement,
  no stock game-boot change, and no extra world used by dialogue. Stock
  fixed-map restore continues to stage/validate the new world before replacing
  the live world, preserving rollback on a corrupt atlas.
- Canonical placements and town routes are detailed in
  [named-dialogue-placement.md](named-dialogue-placement.md). No ground document
  clue, LOT caption, separate authoring runtime, or gameplay generation.
- Game remains fully offline. Dialogue QA uses pinned Godot 4.7.2 and a
  re-openable old/new native slot, and a content-only export. The QA workflow
  creates no APK or public release and uses no signing secrets.
