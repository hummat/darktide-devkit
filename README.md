# darktide-devkit

Tools that read data out of Warhammer 40,000: Darktide for
[BetterBots](https://github.com/hummat/BetterBots) and
[Hadron's Blessing](https://github.com/hummat/hadrons-blessing): four Darktide Mod Framework
(DMF) dump mods and a reader for the item catalog the game caches on disk. Each tool writes raw
JSON; the consuming repo turns it into the data it commits. A fifth mod, `autopilot`, and its
runner `tools/autopilot.sh` play the game unattended for BetterBots and FullSolo test runs.

## Tools

| Tool | Dumps | Writes | Consumer |
| --- | --- | --- | --- |
| `mods/loc_dump` | English names and descriptions behind the loc keys of catalog items, talents and classes. Runs once per session at character select; `/loc_dump` reruns it. | `<Darktide>/mods/loc_dump/loc-dump.json` | Hadron's Blessing: `npm run loc:apply -- <loc-dump.json>` sets entity `ui_name` and `loc_key` |
| `mods/build_dump` | The current operative's equipped build: class selections, talents, weapons with perks and blessings, curios. Command `/build_dump`. | `<Darktide>/binaries/build_dump_<class>_<melee>_<ranged>_<timestamp>.json` | Hadron's Blessing: `npm run canonicalize -- <file>`; BetterBots: source for bot profile talents and loadouts |
| `mods/curio_dump` | Unique curio items from the cached item catalog with localized names. Commands `/curio_dump`, `/curio_diag`. | `<Darktide>/binaries/curio_dump_output.json`, `curio_dump_diag.txt` | Hadron's Blessing: curio label coverage; BetterBots: curio item ids in bot profiles |
| `mods/weapon_dump` | Unique weapon template ids and display names from the cached item catalog. Commands `/weapon_dump`, `/weapon_diag`. | `<Darktide>/binaries/weapon_dump_output.json`, `weapon_dump_diag.txt` | Hadron's Blessing: weapon name mapping |
| `tools/item_catalog.py` | The backend item catalog from Darktide's `http_cache.db` (no game running needed). | JSON at `--out`, or stdout | Hadron's Blessing: `npm run item-traits:build`; BetterBots: `make profile-authoring-reference` |
| `mods/autopilot` | Nothing. Reads a plan file at load, then continues past the title screen, starts the SoloPlay mission, ends it and quits. Inert without a plan. | `autopilot: ...` lines in the console log | BetterBots, FullSolo: through `tools/autopilot.sh` |
| `tools/autopilot.sh` | Runs Darktide once with an autopilot plan (see [Run the game unattended](#run-the-game-unattended)). | Summary on stdout, last line `AUTOPILOT_LOG=<console log>` | BetterBots `scripts/autopilot.sh`, FullSolo |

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
again when done; the dump mods only read game state, but there is no reason to load them during
play.

## Export the item catalog

Start Darktide once after a patch so it downloads the new catalog, then:

```sh
python3 tools/item_catalog.py export --out item-catalog.json
```

`--db PATH` points at another `http_cache.db`; the default is the Steam Proton prefix
`~/.local/share/Steam/steamapps/compatdata/1361210/pfx/drive_c/users/steamuser/AppData/Roaming/Fatshark/Darktide/http_cache.db`.
The output is `{"catalog_version", "source_url", "items"}`, taken from the newest cached
`resources` row whose url contains `/items/versions/`. The command fails when no such row exists.

## Run the game unattended

`tools/autopilot.sh` writes `binaries/devkit_autopilot.txt` into the game directory, launches
Darktide through Steam (`steam -applaunch 1361210`), waits for it to quit and prints the
`autopilot:` lines and cold-boot errors from the new console log. The mod deletes the plan as
soon as it reads it, so the next manual launch plays normally. The runner refuses to start while
Darktide runs, links `mods/autopilot` into the game on first use, and needs `autopilot` in the load
order (installed, or through `--mods`). Mission and difficulty come from the SoloPlay settings.
Every mission start logs the local player's companion once, from the player unit's companion
spawner: `mission companion should_have=<true|false> spawned=<n>`, as soon as a companion has
spawned or after 10 s without one (no line when the player unit has no companion spawner).

```sh
tools/autopilot.sh --stop-at main_menu --timeout 300
tools/autopilot.sh --duration 120 --mission-end complete --after-end main_menu
tools/autopilot.sh --mods autopilot,SoloPlay --set scenarios=a,b
```

| Option | Plan key | Default | Effect |
| --- | --- | --- | --- |
| `--timeout S` | `timeout_s` | 1200 | Quit S seconds after the mod loads, whatever the game is doing. The runner kills the game 300 s later. |
| `--stop-at main_menu\|mission\|hub\|hub_mission` | `stop_at` | `mission` | `main_menu` quits once the main menu has settled and never starts a mission. `hub` (experimental) continues from the main menu like its Play button (`continuing to the hub`), so the game itself finds the session: online that is the normal hub, offline whatever the loaded mods provide (FullSoloOffline's local hub). Once the player stands in the hub it runs the hub checks: it waits up to 30 s for the mission board's journey data (`hub journey data missing` if it never comes), logs `hub facility <view> unlocked` or `hub facility <view> blocked (<reason key>)` for the credits vendor, crafting, contracts and cosmetics vendor, logs the wallet and the operative's level (and buys with `--buy-offer`), opens the credits vendor as its hub interaction does (`hub view credits_vendor_background_view opened`, or `failed (<reason>)`) and closes it after 5 s, then opens every other unlocked facility view in turn the same way for 3 s each (`hub view <view> opened` or `failed (<reason>)`), then opens the inventory as its hotkey and the system menu do (`hub view inventory_background_view opened`, or `failed (<reason>)`) and closes it after 5 s, the time its gear and masteries fetch gets. It then quits with `hub checks done`, or applies `--after-end main_menu`. Blocked facilities and other facility views that do not open are only reported; missing journey data, a failed purchase, or a credits vendor or inventory view that does not open let the remaining checks run and then quit with the first failure: `failed: hub journey data missing`, `failed: purchase failed (<reason>)` or `failed: hub view <view> (<reason>)`. A game state off the loading-to-gameplay path, such as `StateError`, ends the run. `hub_mission` runs the same hub checks, then instead of quitting starts the current SoloPlay mission from the hub (`starting the SoloPlay mission from the hub`; `failed: SoloPlay cannot start a mission from this hub` when SoloPlay refuses) and runs it as `mission` does, with `--duration`, `--mission-end` and `--after-end`. |
| `--duration S` | `duration_s` | 600 | Seconds in the mission, counted from 20 s after the player spawns, before the mission end action. Not used with `--stop-at hub`. |
| `--mission-end quit\|complete\|run_through` | `mission_end` | `quit` | `complete` wins the mission through the game mode instead of quitting. `run_through` makes every player, bots included (also respawned ones), invulnerable and unkillable and teleports the player along the main path at 2 units/s, as the game's Testify run-through does, so the level flow ends the mission. When it starts it collects every plasteel and diamantine pickup of the level for the player, as picking them up does, and logs `collected materials plasteel=<pickups> diamantine=<pickups>`. For every disabled player or bot a live disabling enemy is killed, and states that end only through a rescue (netted, knocked down, ledge hanging, hogtied) get the game's forced rescue; while the player is disabled the run holds and the bots are teleported to the player once. Objectives stalled for 30 s are finished by the autopilot, and only if the mission still has not ended 180 s after the path end is it completed by force (logged as `forced`). The end is logged as `mission ended by the level flow (<outcome>)`, followed by `mission materials plasteel=<pickups> diamantine=<pickups>` from the mission's own count; a lost mission quits with `failed: mission lost`, with `--after-end main_menu` or `hub` only after returning to the main menu or hub. |
| `--after-end quit\|main_menu\|hub` | `after_end` | `quit` | `main_menu` exits to the main menu after the end-of-round screen (or the hub checks), then quits once the main menu has settled; if the game leaves the main menu again before it settles (FullSolo continuing to its hub), it logs `reached the main menu (left again before it settled)` and quits at once. `hub` (only after a mission; the runner needs `--stop-at mission` or `hub_mission`) waits until the game is back in the hub: a game still in the finished mission after the end-of-round screen is exited to the main menu as with `main_menu`, but once the main menu shows (`reached the main menu; waiting for the hub`) the game itself must go on to the hub, as FullSolo does by pressing Play. Once the player stands in the hub (as with `--stop-at hub`) it logs `hub reached`, `mission <k> of <n> ended (<outcome>)` (the game mode's outcome, `outcome unknown` when its end conditions were not seen), the wallet and `operative level=` lines, then starts the next of `--missions` or quits with `returned to the hub`; a main menu that stays open 60 s fails with `failed: main menu open for 60 s, hub not reached`. A lost mission fails at the main menu or hub instead. |
| `--missions N` | `missions` | 1 | Missions played in one launch. Above 1 it needs `--stop-at hub_mission`, `--after-end hub` and `--mission-end complete` or `run_through` (the runner refuses anything else, the mod quits with `failed: missions above 1 need ...`). After each return to the hub that is not the last, the next SoloPlay mission starts from the hub as the first did (`starting the SoloPlay mission from the hub`), with the same `--duration` and `--mission-end`; the hub checks run on the first hub visit only. A lost mission ends the run in the hub with `failed: mission lost`. `--timeout` still counts from the mod load for the whole run, so give it room for every mission. |
| `--invulnerable` | `invulnerable` | `false` | Makes the local player invulnerable once the mission has settled. |
| `--select-operative N` | `select_operative` | unset | Selects the Nth operative of the main menu list (from 1) once the menu settles, so the continue saves that selection. With `--stop-at main_menu` the mod saves the selection itself and quits once the save has resolved. Every settled main menu logs `main menu operative <n> of <count>`, then `wallet credits=<n> marks=<n> plasteel=<n> diamantine=<n>` (`?` for a missing currency, `wallet unavailable (<reason>)` when the read fails or takes over 10 s) and `operative level=<n> gear=<n>`. |
| `--buy-offer credits\|armoury\|marks` | `buy_offer` | unset | At the main menu (with `--stop-at hub` or `hub_mission`, in the hub), after the state echo and any operative selection, buys one offer through the store's own purchase. `credits` buys the first active offer of the personal credits store that the credits balance covers, and logs `bought offer <n> of <count> price=<amount> credits; items=<k>`. `armoury` fetches the operative's Brunt's armoury (`credits_store_bespoke_weapons_<archetype>`, the store the armoury view shows) and buys the first offer in the view's order (highest weapon unlock level first) whose weapon is on the archetype's unlock list at or below the operative's level, is active and the credits cover; it logs `bought armoury offer <n> of <count> price=<amount> credits weapon=<weapon>; items=<k>`, or fails with `no affordable active unlocked armoury offer of <count>`. `marks` buys the first active offer of Melk's requisitions (the personal catalogue of `marks_store_<archetype>`, the store his marks vendor tab shows) that the marks balance covers, and logs `bought offer <n> of <count> price=<amount> marks; items=<k>`. Failures log `purchase failed (<reason>)`, for `marks` `buy marks failed (<reason>)` (`buy marks failed (no affordable offer)` when no offer is affordable). A bought offer is followed by a second wallet echo and `operative level=<n> gear=<n>`. The continue waits for the purchase; with `--stop-at main_menu` the run quits after it, with a `failed:` reason when it failed. |
| `--buy-kind weapon\|gadget` | `buy_kind` | unset | Needs `--buy-offer` (the mod quits with `failed: buy_kind needs buy_offer`); `gadget` needs `--buy-offer credits` or `marks`, because Brunt's armoury sells weapons only (`failed: buy_kind=gadget needs buy_offer credits or marks`); the runner refuses both. The credits or marks purchase then takes only offers whose `description.type` is that kind, so `gadget` buys a curio; without a match it fails with `no affordable active <kind> offer of <count>`. Unset takes any offer. |
| `--equip-bought` | `equip_bought` | `false` | Needs `--buy-offer` (the runner refuses it alone, the mod quits with `failed: equip_bought needs buy_offer`). Once the purchase and its wallet echo are done, equips the first bought item in its first slot through the game's own equip (the profiles service's `equip_items_in_slots` with the item's gear id, as the inventory does; in the hub the changed profile is then synced) and logs `equipped <master id> in <slot>`, or `equip failed (<reason>)`, which fails the run like a failed purchase (hub checks, `--stop-at main_menu`). A curio slot below the operative level that opens it in the inventory (`slot_attachment_<n>` at the progression unlock `gadget_slot_<n>`, 8, 16 and 24) fails with `equip failed (<slot> locked below level <n> (operative level <level>))` before any request. The continue waits for it. When a mission starts it logs `mission loadout <slot>=<master id>` from the local player's profile, with ` mismatch` appended when that slot does not hold the equipped item. |
| `--craft OP[,OP...]` | `craft` | unset | Hadron's crafting on the bought item, in the hub's purchase step after the purchase and its wallet echo and before `--equip-bought`, so the mission spawns the crafted item. Needs `--buy-offer` and `--stop-at hub` or `hub_mission`; `sacrifice` must come last and not with `--equip-bought` (the runner refuses these, the mod quits with `failed: craft needs buy_offer`, `failed: craft needs stop_at=hub or hub_mission`, `failed: craft sacrifice must be the last operation`, `failed: craft sacrifice destroys the item equip_bought equips` or `failed: invalid craft '<value>'`). The item is the bought gear as the crafting inventory lists it. Each operation calls the game's crafting service as its view does, with the choices the view starts with and the recipe's own checks and costs: `upgrade_rarity` upgrades the weapon or gadget rarity; `add_expertise` adds one expertise level within the family mastery's cap; `replace_perk` replaces the first perk with the first allowed perk of the highest rank the family mastery unlocked (from the item's crafting metadata; a gadget has no family and gets the top rank, as in the perk view); `replace_blessing` replaces the first blessing with the first allowed unlocked (`seen`) blessing of the family's sticker book, by rank from 1 and then by name; `sacrifice` feeds the item into its family's mastery track (the view's later mastery level claim is left out). An operation the views do not offer for the item fails before any request: `add_expertise`, `replace_blessing` and `sacrifice` on a gadget with `not offered for GADGET`, and `replace_perk` on an item without perks with `recipe refuses: <reason>`. Each logs `craft <op>[ <choice>]: <item> -> <item>` with the item as `master=<id> rarity=<n> level=<item level> perks=<id>:<rarity>,... blessings=<id>:<rarity>,... expertise=<n>` (`none` for no perks or blessings, expertise only where the item has one); the choice is `level=<n>`, `perk 1=<id> rank=<n>`, `blessing 1=<id> rank=<n>` or `track=<family>`, and `sacrifice` logs `mastery_xp=<before>-><after> amount=<n>` after the arrow. The first failure logs `craft <op> failed (<reason>)`, skips the remaining operations and the equip, and fails the run after the hub checks with `failed: craft <op> failed (<reason>)`. |
| `--buy-blessing` | `buy_blessing` | `false` | Buys one blessing rank with weapon mastery points, in the hub's purchase step after the purchase, crafting and equip; needs `--stop-at hub` or `hub_mission` (the runner refuses it otherwise, the mod quits with `failed: buy_blessing needs stop_at=hub or hub_mission`). First claims the operative's pending mastery levels through the game's mastery service as the inventory does when it opens, then reads the masteries again. The mastery is the first by pattern id that the masteries overview lets the player open with available points and a rank to buy; in it the blessing rank the mastery view would let the player buy that costs the fewest points (the first in the view's order on equal cost): per blessing the next valid rank after the highest unlocked one, within the available points and the rank the spent points unlocked. The purchase is the view's own, the mastery service's `purchase_traits`. Logs `blessing bought pattern=<pattern> trait=<blessing> rank=<n> points=<before>-><after>` from the mastery as it reads afterwards, or `buy blessing failed (<reason>)` (`no mastery with available points`, `no blessing rank within the available points, first pattern=<pattern> points=<n>`, `purchase of <blessing> rank <n> refused`, `<blessing> rank <n> not unlocked after the purchase`, or the backend's error), which fails the run after the hub checks with `failed: buy blessing failed (<reason>)`. |
| `--talents` | `talents` | `false` | Spends the operative's talent points, in the hub after the purchase step (purchase, crafting, equip, blessing) and before `--contracts`; needs `--stop-at hub` or `hub_mission` (the runner refuses it otherwise, the mod quits with `failed: talents needs stop_at=hub or hub_mission`). Runs the talent builder's own node rules on the operative's class tree, starting from the active profile preset's talents or the profile's, as the builder does: the points are the profile's talent points, and each press takes the first node in the layout's order that the builder allows (not a start node, below its cap, points left, its exclusive group free, no incompatible talent, a parent taken), leaving out a node whose ability would replace a taken one. Presses go on until no point is left or no node is allowed. The selection is saved as the inventory saves it when it closes (the talents service's `set_talents_v2`, with the active preset updated too), then the profile has to show the saved nodes within 10 s. Logs `talents before points=<spent>/<points> nodes=<n>` and `talents saved points=<spent>/<points> nodes=<n> added=<k>`, or `talents failed (<reason>)` (`no points left, spent <n> of <points>`, `no node allowed with <n> points left`, `view refused <talent>`, `view refused the selection`, `save failed (<error>)` or `profile shows nodes=<n> after 10 s, saved nodes=<n> points=<n>`), which fails the run after the hub checks with `failed: talents failed (<reason>)`. A mission started afterwards logs `mission talents points=<spent>/<points> nodes=<n>` from the local player's profile, with ` mismatch` appended when its class tree nodes differ from the saved ones. |
| `--contracts` | `contracts` | `false` | Melk's contracts, in the hub after the purchase step (purchase, crafting, equip) and before the facility views; needs `--stop-at hub` or `hub_mission` (the runner refuses it otherwise, the mod quits with `failed: contracts needs stop_at=hub or hub_mission`). Opens Melk's facility view as its hub interaction does and presses its contracts option as the player does. On the first visit the view completes the narrative event the hub waits for before it asks for a contract, and the contracts tab asks the backend for the current contract, creating it if missing. Logs `contract tasks=<n> fulfilled=<k>/<n>`, then one `contract task <i>: type=<task type> count=<target> value=<progress> reward=<amount> <currency>` per task (` fulfilled` appended for fulfilled ones), and closes the view; the facility is not opened again among the other facility views. A blocked facility or a tab without a contract after 10 s logs `contract failed (contracts_background_view blocked)` or `contract failed (no contract after 10 s)` and fails the run after the hub checks with that reason. |
| `--contract-reroll N` | `contract_reroll` | unset | Needs `--contracts` (the runner refuses it alone, the mod quits with `failed: contract_reroll needs contracts`). After the contract is logged, rerolls the contract's first unfulfilled task N times, one after the other, as the view's reroll button does: the reroll cost's wallet must cover the cost (otherwise the view only shows its insufficient-funds popup), then the game's contracts service rerolls the task with the wallet's last transaction id. Logs `contract reroll <i>: ok` per reroll and then the refreshed contract as above, or `contract reroll <i>: failed (<reason>)` (`<currency> <balance> below the cost <cost>`, `no unfulfilled task`, or the backend's error), which ends the rerolls and fails the run after the hub checks with `failed: contract reroll <i> failed (<reason>)`. |
| `--create-operative ARCHETYPE` | `create_operative` | unset | Once the main menu has settled (after its state echo, before anything else; also when the game opens the creator by itself because the account has no operative), creates one operative of `veteran`, `zealot`, `psyker`, `ogryn`, `adamant`, `broker` or `cryptic` through the game's own creator: it opens the class selection like the create button, picks the archetype, lets the appearance view randomize appearance, personality and backstory as it does on entry, names the operative (and an adamant's companion) `Autopilot` and finishes with the final popup's skip-prologue choice, so the game uploads the operative, selects it, skips the onboarding story and leaves the main menu for the hub. Logs `creating operative archetype=<a>`, `created operative archetype=<a>` once the upload returned the profile, or `operative creation failed (<reason>)` when the upload is rejected or a step (class selection opening, appearance view ready, upload result, leaving the main menu) takes over 60 s, and then fails the run. After the creation, `--stop-at main_menu` quits (`operative created`) once the game left the main menu, so the selection and the skipped prologue are saved; `hub` and `hub_mission` log `continuing to the hub` and go on as after the Play button, so the hub's wallet and `operative level=` echo show the new operative (and `--after-end main_menu` its `main menu operative <n> of <count>`). The runner refuses it with `--stop-at mission`, with `--select-operative`, and with `--buy-offer` under `--stop-at main_menu` (with `hub`, the purchase runs in the hub for the new operative). |
| `--set KEY=VALUE` | any | | Extra keys for other mods, read with `get_mod("autopilot").plan_value(KEY)`. |

`--mods a,b,c` replaces the user-mod lines of `mods/mod_load_order.txt` for one run and restores
the file byte for byte afterwards. `--pre-launch CMD` runs `bash -c CMD` right before the launch
and aborts on failure. `--on-start CMD` runs once a `Darktide.exe` process exists, with its pid in
`AUTOPILOT_GAME_PID`, and kills the game if CMD fails. The runner exits 0 when the game quit on its
own for a reason other than the timeout; quit reasons starting with `failed:` (SoloPlay missing, the
hub run leaving its path or failing a hub check, a missing operative, a rejected selection save, a
failed purchase, crafting operation, equip, blessing purchase, contract or contract reroll, or a
failed operative creation) make it exit 1. `DARKTIDE_DIR` and `DARKTIDE_LOG_DIR` override the game
and console-log directories.

The game sometimes hangs in native shutdown after the Lua quit: the window closes, but
`Darktide.exe` stays, blocked with no CPU use. The runner watches for that after the quit (the
autopilot's `quitting (` line or the engine's `[Application] Lua signals application exit.`). A
game still running 60 s later has its threads written to `hang-tasks.txt`, one tab-separated line
per thread of the game pid: tid, `comm`, state (field 3 of `stat`), `wchan` and
`/proc/<pid>/task/<tid>/syscall`. These are plain `/proc` reads without sudo or a ptrace attach;
`syscall` usually needs ptrace rights, so the line then holds the read error. At 90 s the game is
killed (`game still running 90 s after quitting; captured <dir>/hang-tasks.txt and killed it (native
shutdown hang)`); the exit status still follows the quit reason. After every run, crash dumps the
game wrote to its `crash_dumps/` directory since the launch are copied next to it. Both go to
`--evidence-dir DIR`, or to a new `mktemp` directory created only when there is something to write.

An engine crash writes a `<<Crash>>` block, the crash dump's path and `[Log end]` to the console log,
and the game can then sit at its crash reporter without exiting. When the log holds a `<<Crash>>`
block and ends with `[Log end]`, the runner kills the game at once (`game crashed and still runs at
its crash reporter; killed it`) and copies the dump as above. The summary's checks list the
`<<Crash>>` line.

`--manual` launches a session someone plays: the runner writes no plan (and removes a stale one, so
the autopilot mod stays idle), the load order need not list autopilot, and the game is never killed
for the timeout; a quit that hangs is captured and killed as above. `--mods`, `--pre-launch`,
`--on-start` and `--evidence-dir` work as above; every option that only feeds the plan is rejected.
The runner waits until the game exits, prints the same summary and `AUTOPILOT_LOG=` line, and exits
0 when the console log's last non-empty line is `[Log end]` and the log holds no `<<Crash>>` block,
else 1. A `[Log end]` elsewhere in the log (inside a dumped Lua promise) does not count, in either
mode's `[Log end] present` line.

Other mods can read the run state through `get_mod("autopilot")`: `is_active()`,
`plan_value(key)` and `mission_elapsed_s()` (seconds since the mission settled, nil outside a
mission).

## Development

`make check` byte-compiles every mod and test Lua file with `luajit -bl`, runs luacheck from a
sibling BetterBots checkout (`../BetterBots/bin/luacheck`), parses `tools/autopilot.sh` with
`bash -n`, and runs `tests/autopilot.lua` and the Python tests.
