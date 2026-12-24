# darktide-devkit

Tools for [Warhammer 40,000: Darktide](https://store.steampowered.com/app/1361210/) mod authors. The [decompiled source](https://github.com/Aussiemon/Darktide-Source-Code) shows the game's Lua, but not what only the running game knows (English names, your equipped build, the item catalog the backend serves), and it can't tell you whether your mod survived the last patch. The devkit covers both. Four [Darktide Mod Framework](https://www.nexusmods.com/warhammer40kdarktide/mods/8) (DMF) mods and a cache reader dump that data as raw JSON. A fifth mod and its runner play the game unattended, so you can test your mod in a real mission without sitting through it. A check and reusable GitHub Actions CI catch the module paths and hooks a game update broke. [BetterBots](https://github.com/hummat/BetterBots), [FullSolo](https://github.com/hummat/FullSolo) and [Hadron's Blessing](https://github.com/hummat/hadrons-blessing) use it.

## Tools

| Tool | What you get | Written to |
| --- | --- | --- |
| `mods/loc_dump` | English names and descriptions behind the loc keys of catalog items, talents and classes, at character select; `/loc_dump` reruns it. | `<Darktide>/mods/loc_dump/loc-dump.json` |
| `mods/build_dump` | The current operative's equipped build: class selections, talents, weapons with perks and blessings, curios. Command `/build_dump`. | `<Darktide>/binaries/build_dump_<class>_<melee>_<ranged>_<timestamp>.json` |
| `mods/curio_dump` | Unique curio items from the cached item catalog, with localized names. Commands `/curio_dump`, `/curio_diag`. | `<Darktide>/binaries/curio_dump_output.json`, `curio_dump_diag.txt` |
| `mods/weapon_dump` | Unique weapon template ids and display names from the cached item catalog. Commands `/weapon_dump`, `/weapon_diag`. | `<Darktide>/binaries/weapon_dump_output.json`, `weapon_dump_diag.txt` |
| `tools/item_catalog.py` | The backend item catalog from Darktide's `http_cache.db`, without the game running. | JSON at `--out`, or stdout |
| `mods/autopilot` with `tools/autopilot.sh` | One unattended game start: past the title screen, into a [SoloPlay](https://www.nexusmods.com/warhammer40kdarktide/mods/176) mission, to its end and out again. Linux with Steam only. | A summary on stdout, `autopilot:` lines in the console log |
| `lua/log_report.lua` | A file to ship in your own mod: a chat command of yours copies the mod's errors and the last crash to the clipboard for a bug report. | The player's clipboard |
| `tools/engine_check.py` | Every `scripts/...` module your Lua requires and every class member it hooks, checked against the decompiled source. | Errors on stdout, exit status 1 |

Each mod's README documents its output fields.

## Install a dump mod

You need [Darktide Mod Loader](https://www.nexusmods.com/warhammer40kdarktide/mods/19) and DMF; `build_dump`, `curio_dump` and `weapon_dump` also need the [MasterItems Community Patch](https://www.nexusmods.com/warhammer40kdarktide/mods/409). Copy the mod's directory into the game's `mods` directory under its own name, for example `mods\loc_dump` to `<Darktide>\mods\loc_dump` on Windows. On Linux a link keeps it current; run this from the devkit checkout and adjust the game path:

```sh
DARKTIDE="$HOME/.local/share/Steam/steamapps/common/Warhammer 40,000 DARKTIDE"
ln -s "$PWD/mods/loc_dump" "$DARKTIDE/mods/loc_dump"
```

Then add the mod's name on its own line to `<Darktide>/mods/mod_load_order.txt`. The dump mods only read game state, but remove the line again when you're done, since there is no reason to load them during play.

## Export the item catalog

Start Darktide once after a patch so it caches the new catalog, then run (`py` instead of `python3` on Windows):

```sh
python3 tools/item_catalog.py export --out item-catalog.json
```

It reads `%APPDATA%\Fatshark\Darktide\http_cache.db` on Windows and the same file in Steam's Proton prefix on Linux (`~/.local/share/Steam/steamapps/compatdata/1361210/pfx/drive_c/users/steamuser/AppData/Roaming/Fatshark/Darktide/http_cache.db`); `--db PATH` points at another one. The output is `{"catalog_version", "source_url", "items"}`, taken from the newest cached `resources` row whose url contains `/items/versions/`, and the command fails when there is no such row.

## Test your mod unattended

`tools/autopilot.sh` runs on Linux with Steam's `steam` command on the PATH. The game needs DML patched in with [dtkit-patch](https://github.com/ManShanko/dtkit-patch), DMF and SoloPlay. The runner links the autopilot mod into the game on first use, and `--mods` sets the load order for one run and restores it afterwards:

```sh
tools/autopilot.sh --mods autopilot,SoloPlay,MyMod --duration 120 --mission-end complete
tools/autopilot.sh --mods autopilot,SoloPlay,MyMod --stop-at main_menu --timeout 300
```

It prints the autopilot's log lines and any cold-boot errors, and exits 1 when the run failed or hit its timeout. `DARKTIDE_DIR` and `DARKTIDE_LOG_DIR` override the game and log directories for a Steam library elsewhere. Your mod can follow the run through `get_mod("autopilot")`: `is_active()`, `plan_value(key)` for keys you pass with `--set KEY=VALUE`, and `mission_elapsed_s()`. The options that buy, craft, claim or create anything refuse to run unless [FullSolo](https://github.com/hummat/FullSolo)'s offline adapter has cut the game off from the live account. Every option, and what the runner does when the game hangs or crashes, is in [docs/autopilot.md](docs/autopilot.md).

## Let players send you their log

Darktide's console logs run to hundreds of kilobytes, and the game writes the newest lines minutes late. Copy `lua/log_report.lua` into your mod, and a chat command can hand the player a short report to paste:

```lua
local mod = get_mod("MyMod")
local LogReport = mod:io_dofile("MyMod/scripts/mods/MyMod/log_report")
local report = LogReport.new({
	name = "MyMod",
	tags = { "[MyMod]" },
	versions = { "MyMod 1.0", "Darktide " .. tostring(APPLICATION_SETTINGS.game_version) },
	state_path = "./../mods/MyMod/last_log",
})
report:watch(mod)

mod:command("mymod_log", "Copy a log report", function()
	local _, message = report:share()
	mod:echo("%s", message)
end)
```

The report holds the mod's lines that name a problem (error, warning, failed, denied and the like) and every crash or Lua error, from this session and the one before it. Ids and the Windows user name are removed. On Windows, `share` also opens the log folder, in case you need the whole file.

## Check your hooks after a game update

```sh
git clone https://github.com/Aussiemon/Darktide-Source-Code.git ../Darktide-Source-Code
python3 tools/engine_check.py --source ../Darktide-Source-Code --repo /path/to/your/mod
```

It reads the Lua files your repo tracks in git, collects each `scripts/...` module path and each `mod:hook`, `mod:hook_safe` and `mod:hook_origin` target, and reports every one the source lacks. Your own `scripts/mods/...` paths are left out. It finds a hooked member only where the class itself assigns it, so a hook on an inherited member is reported too, and it skips hooks on a local, such as the instance a `hook_require` callback gets. The source has one commit per game version, so `git -C ../Darktide-Source-Code pull` moves it to the latest patch. To run this and your own checks in GitHub Actions against a pinned game version, with an issue opened when a newer version breaks them, see [Your own repo](docs/game-updates.md#your-own-repo).

## Development

`make check` formats the Lua and Python files, lints them ([LuaJIT](https://luajit.org/) parse of the mods, [luacheck](https://github.com/lunarmodules/luacheck), ruff, shellcheck on `tools/autopilot.sh`), runs lua-language-server and pyright, runs the `tests/autopilot_*_spec.lua` specs with busted on LuaJIT and the Python tests with pytest, and ends with `make engine-check` against `../Darktide-Source-Code` (`DARKTIDE_SOURCE=` overrides it). `make check-ci` checks the formatting instead of applying it, and `uv sync --group dev` installs ruff, pyright and pytest. What to do after a game patch is in [docs/game-updates.md](docs/game-updates.md), and which uses of DLC classes the tools allow in [docs/dlc-classes.md](docs/dlc-classes.md).

## License

MIT
