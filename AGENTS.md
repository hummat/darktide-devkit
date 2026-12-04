# darktide-devkit

Shared Darktide dev tools for BetterBots (`../BetterBots`), Hadron's Blessing
(`../hadrons-blessing`) and FullSolo (`../FullSolo`). `README.md` lists each tool, its output and
its consumer.

- Scope: DMF dump mods and the `autopilot` mod in `mods/`, offline readers and the autopilot runner
  in `tools/`. Tools specific to one consumer stay in that consumer (FullSolo keeps
  `FullSoloProbe`).
- Mods only observe. They read game state and write files; they never hook, patch or change game
  behavior. The exception is `autopilot`: with a plan file from `tools/autopilot.sh` it drives the
  menus, ends missions and quits the game. Without a plan file it does nothing.
- Outputs are raw JSON close to the game's own data. No canonical ids, no consumer-specific
  shaping. Dump outputs are not committed here (`.gitignore`).
- Consumers own their derived data: they import the raw output and commit the result in their own
  repo.
- `tools/` is Python 3 standard library only, apart from the bash runner `tools/autopilot.sh`.
- Check: `make check` (luajit parse, luacheck from `../BetterBots/bin/luacheck`, `bash -n` on the
  runner, the Lua and Python tests).
