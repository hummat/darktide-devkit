# DLC classes

Arbites (`adamant`), Hive Scum (`broker`), Skitarii (`cryptic`) and the Sister Novitiate
(`dauntless`) are paid classes. The repos that build on this devkit treat them as follows:

| Use | Rule | Where |
| --- | --- | --- |
| Create or play an operative of a class the account does not own | Never | devkit autopilot `--create-operative` asks the game's own ownership check and fails with `archetype <a> not owned`; FullSolo creates DLC operatives only when the capture holds one (`creation.lua`, "archetype ownership not captured") |
| Spawn bots of a DLC class in a local SoloPlay game | Allowed, no ownership check | BetterBots bot templates |
| Read the decompiled source, item catalog and strings of DLC classes | Allowed | Hadron's Blessing, devkit dump mods |

No Fatshark text names DLC classes or bots of them, so the table rests on the game's own checks and
on the general clauses quoted below.

## What the game checks

The four DLC archetypes carry `requires_dlc` (`scripts/settings/archetype/archetypes/adamant_archetype.lua:41`,
`broker_archetype.lua:43`, `cryptic_archetype.lua:45`, `dauntless_archetype.lua:46` at source
1.14.1). Two checks apply to a player's own operative. The class selection asks
`DLCUtils.is_archetype_available` (`scripts/utilities/dlc_utils.lua:50-75`), which on Steam ends in
`Steam.is_subscribed(app_id)` (`scripts/managers/account/account_manager_steam.lua:71-75`), and a
client joining a game with a DLC operative has its licence checked against the backend
(`scripts/multiplayer/connection/local_states/local_dlc_verification_state.lua:20-34`).

Bots go through neither. `BotSpawning.spawn_bot_character` takes any profile by name
(`scripts/managers/bot/bot_spawning.lua:6-27`, `scripts/utilities/profile_utils.lua:606-615`). The
game ships bot profiles for every DLC class (`bot_adamant_*`, `bot_broker_*`, `bot_cryptic_*`,
`bot_dauntless_*` in `scripts/settings/bot_profiles/ingame_bot_profiles.lua:800-1491`), but the
backfill only spawns `<low|medium|high>_bot_<1-6>` (`scripts/managers/player/player_unit_spawn_manager.lua:448-504`),
which are all veterans.

## Rules

- Fatshark's [modding policy](https://forums.fatsharkgames.com/t/darktide-modding-policy/75407)
  bans mods that "devalue other players' investments (time or monetary) in the game", for example
  "unlocking of premium cosmetics and currencies in the game service", when used "in a way that
  affects other unmodded players".
- The [Darktide EULA](https://store.steampowered.com/eula/1361210_eula_0), §7, forbids to "remove,
  disable, circumvent, or modify any technological measure we implement". Taken literally, the same
  section also forbids "mods", "bots (or any other automated control)" that interact with the
  Services, and datamining; the modding policy is what permits mods in practice.
- [Nexus Mods ToS](https://help.nexusmods.com/article/18-terms-of-service) §22 requires uploads to
  comply with the game's EULA.

An operative of an unowned class gets around both ownership checks and hands out a paid class, so it
falls under the EULA's technological-measure clause and the policy's intent. Bots are a judgement
call. A bot of a DLC class gives a non-owner that class's abilities and weapons on their side, which
is the argument against it; it is also local to a SoloPlay game, earns no account progression and
affects no other player, which is what the policy is about. No rule names it and the game has no
check to get around, so BetterBots does not gate its bot templates. If Fatshark ever addresses
bots of DLC classes, that statement replaces this reasoning.
