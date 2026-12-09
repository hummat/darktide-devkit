# loc_dump

A [Darktide Mod Framework](https://www.nexusmods.com/warhammer40kdarktide/mods/8) (DMF) mod that writes the English text behind the loc keys [hadrons-blessing](https://github.com/hummat/hadrons-blessing) uses. The [decompiled source](https://github.com/Aussiemon/Darktide-Source-Code) holds only `loc_*` keys; the strings live in the game's string resources, which only the running game can read through `Localize`.

Once per game session, after the character-select screen (`StateMainMenu`) is entered and both the localization manager and the item catalog are ready, the mod writes `mods/loc_dump/loc-dump.json` in the Darktide install and prints in chat:

```
loc_dump: wrote N items, P perks, M talents to ./../mods/loc_dump/loc-dump.json
```

`N` and `M` count entries whose display name the game could localize. The chat command `/loc_dump` writes the file again at any later point.

## Install

Requires [Darktide Mod Loader](https://www.nexusmods.com/warhammer40kdarktide/mods/19) and DMF. The game language must be English; the importer rejects other languages.

1. Link this directory into the game's `mods` directory (Steam on Linux shown; adjust the game path):

   ```sh
   DARKTIDE="$HOME/.local/share/Steam/steamapps/common/Warhammer 40,000 DARKTIDE"
   ln -s "$HOME/git/darktide-devkit/mods/loc_dump" "$DARKTIDE/mods/loc_dump"
   ```

   On Windows, copy the directory to `<Darktide>\mods\loc_dump` instead.

2. Add a line `loc_dump` to `<Darktide>/mods/mod_load_order.txt`. Any position works; DMF always loads first.

## Run

1. Launch Darktide and continue past the title screen to character select.
2. Wait for the chat line above.
3. The output is `<Darktide>/mods/loc_dump/loc-dump.json`; with the symlink it is also `mods/loc_dump/loc-dump.json` in this repo, which `.gitignore` excludes.
4. In hadrons-blessing: `npm run build && npm run loc:apply -- ../darktide-devkit/mods/loc_dump/loc-dump.json` (add `--dry-run` to only print the counts), then `npm run index:build`.

Remove the `loc_dump` line from `mod_load_order.txt` when done.

## Output

```json
{
  "format": 1,
  "language": "en",
  "game_version": "...",
  "content_revision": "...",
  "engine_revision": "...",
  "catalog_version": "139617",
  "archetypes": {
    "cryptic": {"archetype_name_key":"loc_class_cryptic_name","archetype_name":"...","archetype_title_key":"loc_class_cryptic_title","archetype_title":"..."}
  },
  "items": {
    "content/items/weapons/player/ranged/arc_rifle_p1_m1": {"display_name_key":"loc_arc_rifle_p1_m1","display_name":"...","description_key":"loc_arc_rifle_p1_m1_desc","description":"...","weapon_template":"arc_rifle_p1_m1","weapon_family_key":"loc_weapon_family_arc_rifle_p1_m1","weapon_family":"...","weapon_pattern_key":"loc_weapon_pattern_arc_rifle_p1_m1","weapon_pattern":"...","weapon_mark_key":"loc_weapon_mark_arc_rifle_p1_m1","weapon_mark":"..."},
    "content/items/traits/bespoke_arc_rifle_p1/ammo_refill_from_reserve_on_crit": {"display_name_key":"loc_trait_bespoke_ammo_refill_from_reserve_on_crit","display_name":"...","description_key":"...","description":"...","trait":"weapon_trait_bespoke_arc_rifle_p1_ammo_from_reserve_on_crit"}
  },
  "talents": {
    "cryptic_discharge": {"display_name_key":"loc_talent_cryptic_discharge","display_name":"...","description_key":"loc_talent_cryptic_discharge_desc","description":"..."}
  },
  "ui": {
    "loc_glossary_talent_keystone": {"text":"..."}
  }
}
```

- `items`: every catalog item with a non-empty `display_name`, plus every perk and curio-trait item (`item_type` `PERK`). Those have no `display_name`; the game shows only their `description`, filled with the rolled values, so the dump writes the raw description template (for example `{stat:%s} Damage (...)`) with its `trait`.
- `talents`: every talent in `ArchetypeTalents`, all archetypes, keyed by talent name.
- `ui`: the talent tree terms, keyed by loc key: the type title a node tooltip shows for each node type (`TalentBuilderViewSettings.settings_by_node_type[type].display_name`) and the tab names of the talent and stimm views.
- A text field is `null` when the game has no string for the key. Strings with `{param}` placeholders or `$macro$` tokens are written raw, without parameters.
- The version fields are `null` when the game does not set them.

## Gaps

What the current dump (game 1.14.0-b839638, content 143456) does not name, or names awkwardly:

- `gadget_mission_reward_gear_instead_of_weapon_increase`: its display name is `++REDACTED++` dev text. HB keeps its old `ui_name` ("Curio Drop Chance"), which did not come from the game. Every other perk and curio trait is named from its description template.
- `weapon_trait_ranged_increase_crit_chance`: named, but its template reads `Increase Ranged Critical Strike Chance by {crit_chance:%s}`, so the name is `Increase Ranged Critical Strike Chance by`.
- Weapons `high_bot_autogun_killshot`, `high_bot_lasgun_killshot`, `needlepistol_p1_m3`, `ogryn_powermaul_p1_m2`, `ogryn_powermaul_p1_m3`: no catalog item. The `bot_*` weapons have items without English pattern/mark/family strings. `transonic_knife_p1_m1` and `transonic_sword_p1_m1` carry dev placeholder text (`P1` `M1` `*Transonic Knife`), and `combatsword_p4_m2` has its template code as pattern and mark (`P4` `M2` `Combat Sword`); HB leaves all three unnamed.
- Sister Novitiate: the game names the talent `dauntless_ability_prayer` and both dummy ability pools (`dauntless_dummy_combat_ability_pool`, `dauntless_dummy_grenade_ability_pool`) `Shield of Aversion`, so HB leaves all three unnamed.
