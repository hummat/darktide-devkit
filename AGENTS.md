# darktide-devkit

Shared Darktide dev tools for BetterBots (`../BetterBots`), Hadron's Blessing
(`../hadrons-blessing`) and FullSolo (`../FullSolo`), and for any other Darktide mod author.
`README.md` lists each tool and its output; `docs/autopilot.md` is the runner's full reference.

- Scope: DMF dump mods and the `autopilot` mod in `mods/`, offline readers and the autopilot runner
  in `tools/`, and Lua files other mods ship a copy of in `lua/`. Tools specific to one consumer stay
  in that consumer (FullSolo keeps `FullSoloProbe`).
- After a change to `lua/log_report.lua`, copy it to
  `../FullSolo/mods/FullSoloControl/scripts/mods/FullSoloControl/` and
  `../BetterBots/scripts/mods/BetterBots/`; players get the copies.
- Mods only observe. They read game state and write files; they never hook, patch or change game
  behavior. The exception is `autopilot`: with a plan file from `tools/autopilot.sh` it drives the
  menus, ends missions and quits the game. Without a plan file it does nothing.
- Outputs are raw JSON close to the game's own data. No canonical ids, no consumer-specific
  shaping. Dump outputs are not committed here (`.gitignore`).
- Consumers own their derived data: they import the raw output and commit the result in their own
  repo.
- Tools stay usable outside the three sibling repos: paths are defaults with an override, no tool
  needs a sibling checkout, and a feature only one consumer can use says so where it is documented.
- `tools/` is Python 3 standard library only, apart from the bash runner `tools/autopilot.sh`.
- Never create, select or play an operative of a DLC class the account does not own; bots of DLC
  classes are fine (`docs/dlc-classes.md`).
- Shared CI lives here (`.github/actions/`, `.github/workflows/darktide-check.yml` for BetterBots,
  FullSolo and this repo, `.github/workflows/darktide-engine-drift.yml` for all four repos); the
  callers use `@main`, so a change here reaches them on their next run. Patch procedure and
  per-repo pins: `docs/game-updates.md`.
- Aim for source and test files under 1,000 lines. Split a file that approaches 2,000 lines,
  unless every split would be brittle, painful or arbitrary. Between the two, split only where a
  clean seam exists, such as a feature, a data table or a group of specs with their own fixtures.
  LuaJIT caps a function at 200 locals and 60 upvalues, and a file's top level counts as one
  function; a large module can hit these limits first.
- Check: `make check` (format, then lint: luajit parse, luacheck, ruff and shellcheck; LuaLS,
  pyright, busted on LuaJIT and pytest, then `make engine-check` against `../Darktide-Source-Code`).
  `make check-ci` checks formatting without applying it; `uv sync --group dev` installs the Python
  tools.

## Writing for readers

Decide what each text must convey before writing it, and keep only that. The README does two jobs:
say what the devkit gives a Darktide mod author who knows none of the sibling repos, then get each
tool running. Release notes and issue comments state the change or finding in a few plain
sentences. Details a reader may want (every autopilot option, the CI contract, the patch procedure)
go into supporting docs under `docs/`, linked once; no reader should need them.
