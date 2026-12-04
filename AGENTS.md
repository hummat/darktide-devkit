# darktide-devkit

Shared Darktide game-data dump tools for BetterBots (`../BetterBots`) and Hadron's Blessing
(`../hadrons-blessing`). `README.md` lists each tool, its output and its consumer.

- Scope: DMF dump mods in `mods/` and offline readers in `tools/`. Tools specific to one
  consumer stay in that consumer (FullSolo keeps `FullSoloProbe`).
- Mods only observe. They read game state and write files; they never hook, patch or change game
  behavior.
- Outputs are raw JSON close to the game's own data. No canonical ids, no consumer-specific
  shaping. Dump outputs are not committed here (`.gitignore`).
- Consumers own their derived data: they import the raw output and commit the result in their own
  repo.
- `tools/` is Python 3 standard library only.
- Check: `make check` (luajit parse, luacheck from `../BetterBots/bin/luacheck`, Python tests).
