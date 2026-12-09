# weapon_dump

Minimal [DMF](https://www.nexusmods.com/warhammer40kdarktide/mods/8) utility mod that dumps unique weapon template IDs and display names from cached MasterItems.

## Prerequisites

- [Darktide Mod Framework](https://www.nexusmods.com/warhammer40kdarktide/mods/8)
- [MasterItems Community Patch](https://www.nexusmods.com/warhammer40kdarktide/mods/409)

## Installation

1. Link `mods/weapon_dump/` from this repo into Darktide's `mods/` directory (see the top-level README).
2. Add `weapon_dump` to `mod_load_order.txt` after `dmf`.
3. Launch the game, enter the Mourningstar, and type `/weapon_dump` in chat.

## Output

The mod writes `binaries/weapon_dump_output.json` under the game's `binaries/` working directory. `/weapon_diag` writes a raw sample to `binaries/weapon_dump_diag.txt`.
