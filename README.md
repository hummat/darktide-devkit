# darktide-devkit

Tools that read data out of Warhammer 40,000: Darktide for
[BetterBots](https://github.com/hummat/BetterBots) and
[Hadron's Blessing](https://github.com/hummat/hadrons-blessing): four Darktide Mod Framework
(DMF) dump mods and a reader for the item catalog the game caches on disk. Each tool writes raw
JSON; the consuming repo turns it into the data it commits.

## Tools

| Tool | Dumps | Writes | Consumer |
| --- | --- | --- | --- |
| `mods/loc_dump` | English names and descriptions behind the loc keys of catalog items, talents and classes. Runs once per session at character select; `/loc_dump` reruns it. | `<Darktide>/mods/loc_dump/loc-dump.json` | Hadron's Blessing: `npm run loc:apply -- <loc-dump.json>` sets entity `ui_name` and `loc_key` |
| `mods/build_dump` | The current operative's equipped build: class selections, talents, weapons with perks and blessings, curios. Command `/build_dump`. | `<Darktide>/binaries/build_dump_<class>_<melee>_<ranged>_<timestamp>.json` | Hadron's Blessing: `npm run canonicalize -- <file>`; BetterBots: source for bot profile talents and loadouts |
| `mods/curio_dump` | Unique curio items from the cached item catalog with localized names. Commands `/curio_dump`, `/curio_diag`. | `<Darktide>/binaries/curio_dump_output.json`, `curio_dump_diag.txt` | Hadron's Blessing: curio label coverage; BetterBots: curio item ids in bot profiles |
| `mods/weapon_dump` | Unique weapon template ids and display names from the cached item catalog. Commands `/weapon_dump`, `/weapon_diag`. | `<Darktide>/binaries/weapon_dump_output.json`, `weapon_dump_diag.txt` | Hadron's Blessing: weapon name mapping |
| `tools/item_catalog.py` | The backend item catalog from Darktide's `http_cache.db` (no game running needed). | JSON at `--out`, or stdout | Hadron's Blessing: `npm run item-traits:build`; BetterBots: `make profile-authoring-reference` |

Each mod's README documents its output fields. `build_dump`, `curio_dump` and `weapon_dump` also
need the MasterItems Community Patch.

## Install a mod

Requires Darktide Mod Loader and DMF. Link the mod directory into the game's `mods` directory
under its own name (Steam on Linux shown; adjust the game path):

```sh
DARKTIDE="$HOME/.local/share/Steam/steamapps/common/Warhammer 40,000 DARKTIDE"
ln -s "$HOME/git/darktide-devkit/mods/loc_dump" "$DARKTIDE/mods/loc_dump"
```

Then add the mod name on its own line to `<Darktide>/mods/mod_load_order.txt`, for example
`loc_dump`. On Windows, copy the directory to `<Darktide>\mods\<name>` instead. Remove the line
again when done; the mods only read game state, but there is no reason to load them during play.

## Export the item catalog

Start Darktide once after a patch so it downloads the new catalog, then:

```sh
python3 tools/item_catalog.py export --out item-catalog.json
```

`--db PATH` points at another `http_cache.db`; the default is the Steam Proton prefix
`~/.local/share/Steam/steamapps/compatdata/1361210/pfx/drive_c/users/steamuser/AppData/Roaming/Fatshark/Darktide/http_cache.db`.
The output is `{"catalog_version", "source_url", "items"}`, taken from the newest cached
`resources` row whose url contains `/items/versions/`. The command fails when no such row exists.

## Development

`make check` byte-compiles every mod file with `luajit -bl`, runs luacheck from a sibling
BetterBots checkout (`../BetterBots/bin/luacheck`), and runs the Python tests.
