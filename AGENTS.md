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
- Never create, select or play an operative of a DLC class the account does not own; bots of DLC
  classes are fine (`docs/dlc-classes.md`).
- Shared CI lives here (`.github/actions/`, `.github/workflows/darktide-check.yml` for BetterBots,
  FullSolo and this repo, `.github/workflows/darktide-engine-drift.yml` for all four repos); the
  callers use `@main`, so a change here reaches them on their next run. Patch procedure and
  per-repo pins: `docs/game-updates.md`.
- Check: `make check` (format, then lint: luajit parse, luacheck, ruff and shellcheck; LuaLS,
  pyright, busted on LuaJIT and pytest, then `make engine-check` against `../Darktide-Source-Code`).
  `make check-ci` checks formatting without applying it; `uv sync --group dev` installs the Python
  tools.
