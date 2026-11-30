# Lvl

`/lvl <identifier>` whispers the matching dungeon, battleground or raid back to you: its final boss and the recommended level for it, or the minimum entry level for battlegrounds.

- Abbreviations (`sfk`, `brd`, `sm gy`) and full names (`blackrock depths`) both work; capitalization and punctuation are ignored.
- Partial identifiers list every match: `/lvl black` answers with Blackfathom Deeps, Blackrock Depths, both Blackrock Spires, Blackwing Lair and Blackmaw Hold.
- The recommended level is the final boss's level minus four, capped at the level-60 player cap for bosses at 65+. Battlegrounds have no final boss, so they answer with their minimum entry level.
- `dm` resolves to the Deadmines (`vc` works too); Dire Maul wings are `dme`, `dmw`, `dmn`. `strat` lists both Stratholme gates.

Data mirrors the Forever client (build 1.60.1.71139): dungeon final bosses and their levels follow the client-derived rosters published by mmonster; battleground minimum entry levels follow the level-10/20/30/51 queue brackets. Boss levels nobody has seen yet (raids open December 9, 2026, and a few unopened dungeons) answer as "level unconfirmed" or "final boss unconfirmed" - update `LvlInstances` in Lvl.lua as Blizzard data lands.
