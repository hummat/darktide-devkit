#!/usr/bin/env bash
# Unattended Darktide run: writes a plan for the autopilot mod (mods/autopilot), launches the game
# through Steam, waits for it to quit, then summarizes the new console log.
set -euo pipefail

usage() {
	cat <<'EOF'
Usage: tools/autopilot.sh [options]

  --timeout S            quit the game S seconds after the mod loads, whatever it is doing (default 1200)
  --stop-at X            main_menu: quit once the main menu has settled; mission: start the SoloPlay
                         mission from the main menu; hub: continue from the main menu like its Play
                         button, run the hub checks in the hub and quit; hub_mission: run the hub
                         checks, then start the SoloPlay mission from the hub (default mission)
  --duration S           seconds after mission settle before the end action, or the time allowed
                         to reach the opening checkpoint (default 600; not used with --stop-at hub)
  --mission-end X        quit: quit the game; complete: win the mission; run_through: teleport the
                         player along the main path, collecting nearby materials and doing open
                         objectives' interactions and zones, until the level flow ends the mission;
                         stalled objectives are pushed, a stalled mission forced (default quit)
                         opening: quit after collecting Expedition loot or clearing a Havoc main
                         objective, without forcing a win (hub terminal starts only)
                         lose: fail the mission through the game mode, as a wipe ends it
  --after-end X          once the mission or hub checks have ended, quit: quit the game; main_menu: exit
                         to the main menu, then quit; hub (after a mission only): wait until the game
                         is back in the hub (FullSolo continues from the main menu by itself), echo
                         the wallet and level there, then quit (default quit)
  --invulnerable         make the local player invulnerable once the mission has settled
  --select-archetype A[:K]
                         select the K-th operative (default 1) of archetype A (veteran, zealot,
                         psyker, ogryn, adamant, broker, cryptic, dauntless) in the order the backend lists
                         the characters, before continuing; with --stop-at main_menu, write the
                         selection and quit once it resolved
  --buy-offer X          at the main menu (in the hub with --stop-at hub or hub_mission), buy one
                         offer. credits: the first active credits-store offer the credits cover;
                         armoury: the first Brunt's armoury weapon the armoury view would let the
                         operative buy (unlocked at its level, credits cover it); marks: the first
                         active offer of Melk's requisitions the marks cover. The continue (or
                         the --stop-at main_menu quit) waits for the purchase
  --buy-kind K           with --buy-offer credits or marks, take only offers of kind K: weapon or
                         gadget (the offer's description type); Brunt's armoury sells weapons only
  --equip-bought         after --buy-offer bought, equip the first bought item in its first slot
                         through the game's profiles service; the mission start logs that slot of
                         the operative's loadout. Needs --buy-offer
  --craft OP[,OP...]     after --buy-offer bought in the hub, run Hadron's crafting operations on the
                         bought item in this order, through the game's crafting service with the
                         choices its views start with: upgrade_rarity, add_expertise (one level),
                         replace_perk (first perk), replace_blessing (first blessing), sacrifice (into
                         the weapon family's mastery; last, not with --equip-bought). Runs before
                         --equip-bought. Needs --buy-offer and --stop-at hub or hub_mission
  --buy-blessing         in the hub, after the purchase, craft and equip steps, claim the operative's
                         weapon mastery levels and buy the cheapest blessing rank of the first
                         mastery with points, through the game's mastery service as the mastery view
                         does. Needs --stop-at hub or hub_mission
  --talents              in the hub, after the purchase step and before --contracts, spend the
                         operative's talent points in the talent builder (the first node it
                         allows, in its layout order) and save them as the inventory does.
                         Needs --stop-at hub or hub_mission
  --claim-penances       in the hub, after --talents and before --contracts, claim every penance
                         reward and every penance track tier the penance view would let the player
                         claim, through the game's own claims. Needs --stop-at hub or hub_mission
  --contracts            in the hub, after the purchase step, open Melk's facility and its contracts
                         option as the player does (the game then fetches or creates the contract)
                         and log the contract's tasks. Needs --stop-at hub or hub_mission
  --contract-reroll N    with --contracts, reroll the contract's first unfulfilled task N times
                         through the game's contracts service, as the view's reroll button does
  --buy-cosmetic         in the hub, after --contracts and before the facility views, open the
                         cosmetics vendor's character cosmetics for the operative's archetype, buy
                         the cheapest affordable unowned item offer in credits through the vendor
                         view's purchase and equip it; then buy the cheapest affordable weapon skin
                         that fits the equipped melee or ranged weapon, apply it and put the
                         inventory trinket with the lowest gear id on that weapon. Needs --stop-at
                         hub or hub_mission
  --create-operative X   once the main menu has settled, create an operative of archetype X (veteran,
                         zealot, psyker, ogryn, adamant, broker, cryptic, dauntless) through the game's creator,
                         named Autopilot, prologue skipped where the game offers the skip; the game
                         then selects it and goes to the hub, or to the onboarding (cryptic always,
                         which the autopilot cannot play). Needs --stop-at main_menu (quit once it
                         left the main menu), hub or
                         hub_mission; not with --select-archetype, nor --buy-offer at the main menu
  --import-choices C[,C...]
                         answer the offline character transfer prompts in order: import or keep.
                         Use a disposable save and --stop-at main_menu. Not with --create-operative,
                         --buy-offer or --select-archetype.
  --missions N           play N missions in one launch (default 1): after each return to the hub the
                         next SoloPlay mission starts from there. N above 1 needs --stop-at
                         hub_mission, --after-end hub and --mission-end complete or run_through
  --hub-wait S           with --missions, wait S seconds (from 1) in the hub before each next mission
  --board-mission        start each hub mission from the hub's mission board instead of SoloPlay's
                         menu: open the board, select the first unlocked common mission of its page
                         and press the view's Play. Needs --stop-at hub_mission and FullSoloOffline,
                         which hosts the board's missions locally (online the board matchmakes)
  --board-circumstance   with --board-mission, prefer the first unlocked common mission with a
                         circumstance; without one on the page, log it and take the first mission
  --board-page PAGE      with --board-mission, turn the board to PAGE before the pick, as its page
                         indicator does: uprising, malice, heresy, damnation, auric, or highest (the
                         last page the operative's threat level unlocks); a locked page fails the run
  --board-category C     with --board-mission, take missions of category C instead of common ones:
                         common or maelstrom
  --havoc-mission        start each hub mission from the Havoc terminal instead of SoloPlay's menu:
                         open the terminal and press its Play once the view enables it. Needs
                         --stop-at hub_mission, an operative at level 30 and FullSoloOffline (online
                         Play activates the account's Havoc order); not with --board-mission
  --board-campaign C     with --board-mission, open the board's Special Assignments page, switch to
                         campaign C (player-journey, no-mans-land, spillway) and take its first
                         story mission the board does not lock; not with --board-category or
                         --board-circumstance
  --board-map MAP        with --board-campaign, pick the mission by map ID (e.g. km_enforcer_twins)
  --horde-mission        start each hub mission from the Psykhanium terminal instead of SoloPlay's
                         menu: open its Mortis Trials, select the highest unlocked danger and press
                         Play. Needs --stop-at hub_mission, --mission-end quit or complete and
                         FullSoloOffline; not with another hub mission start
  --horde-first-wave     with --horde-mission, quit once the first Mortis Trials wave starts.
                         Needs --mission-end quit
  --horde-waves N        with --horde-mission, play the Mortis Trial until N waves (1 to 12) are
                         completed: pick the first card of every boon choice, assist the waves and
                         hold the player in active capture zones. Needs --mission-end quit; not
                         with --horde-first-wave
  --expedition-mission   start each hub mission from the expedition terminal instead of SoloPlay's
                         menu: select an unlocked node with a mission on the highest unlocked danger
                         page and press Play; --mission-end complete ends it as an extraction. Needs
                         --stop-at hub_mission, --mission-end quit or complete and FullSoloOffline;
                         not with another hub mission start
  --expedition-loot      in an expedition (--expedition-mission or --soloplay-mode expedition), pick up
                         Tech Remnants through their interaction until --duration, then extract with
                         them; fails when none was picked up. Needs --mission-end complete
  --havoc-reward         in the hub, after --contracts and before --buy-cosmetic, open the Havoc
                         terminal (operative level 30), log the weekly reward it presents (or that
                         it offers none) and continue it. Needs --stop-at hub or hub_mission
  --exchange-offers      in the hub, while the credits vendor is open, press its Armoury Exchange
                         weapons option and log the weapon store's offer count. Needs --stop-at hub
                         or hub_mission
  --soloplay-mode MODE   SoloPlay's launcher mode: normal (default) or expedition, an expedition with
                         SoloPlay's own expedition settings. expedition needs --stop-at mission or
                         hub_mission and --mission-end quit or complete; not with --board-mission,
                         --havoc-mission, --horde-mission or --expedition-mission
  --kill-enemies         with --mission-end run_through, the player kills every enemy minion within 30
                         units each second as its own hit, alternating melee and ranged, so the kills
                         count in its stats (and contract tasks)
  --side-pickups         with --mission-end run_through, collect the side mission's grimoires, tomes or
                         relics wherever they lie, once the side objective is active
  --set KEY=VALUE        extra plan key for other mods (repeatable; read with plan_value)
  --mods a,b,c           user mods in mods/mod_load_order.txt for this run; the file is restored after
                         (default: the installed order)
  --pre-launch CMD       run bash -c CMD right before launching; nonzero aborts the launch
  --on-start CMD         run bash -c CMD once Darktide.exe runs, with its pid in AUTOPILOT_GAME_PID;
                         nonzero kills the game
  --evidence-dir DIR     where a hung shutdown's hang-tasks.txt and new crash dumps go (default: a
                         new mktemp directory, made only when there is something to write)
  --manual               a session someone plays: no plan file (a stale one is removed), the load
                         order need not list autopilot, no timeout; waits until the game exits.
                         Takes only --mods, --pre-launch, --on-start and --evidence-dir.

Mission and difficulty come from the current SoloPlay settings. The load order must list
autopilot (except with --manual). The last output line is AUTOPILOT_LOG=<console log>. Exit status 0
when the game quit on its own for a reason other than the timeout or a reason starting with
"failed:"; with --manual, when the console log's last line is [Log end] and it holds no <<Crash>>.

A game still running 60 s after the Lua quit ("Lua signals application exit", or the autopilot's
quitting line) hangs in native shutdown: its threads go to hang-tasks.txt, and at 90 s it is
killed. A game still running after an engine crash (<<Crash>> and then [Log end] in its log) is
killed at once. Crash dumps written since the launch are copied there too.
EOF
}

GAME_DIR="${DARKTIDE_DIR:-$HOME/.local/share/Steam/steamapps/common/Warhammer 40,000 DARKTIDE}"
LOG_DIR="${DARKTIDE_LOG_DIR:-$HOME/.local/share/Steam/steamapps/compatdata/1361210/pfx/drive_c/users/steamuser/AppData/Roaming/Fatshark/Darktide/console_logs}"
CRASH_DIR="$(dirname "$LOG_DIR")/crash_dumps"
PLAN_FILE="$GAME_DIR/binaries/devkit_autopilot.txt"
LOAD_ORDER_FILE="$GAME_DIR/mods/mod_load_order.txt"
MOD_LINK="$GAME_DIR/mods/autopilot"
MOD_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/mods/autopilot"
# Archetype names, as the game's archetype_settings.lua lists them.
ARCHETYPES="veteran|zealot|psyker|ogryn|adamant|broker|cryptic|dauntless"

timeout=1200
stop_at=mission
duration=600
mission_end=quit
after_end=quit
invulnerable=false
select_archetype=""
buy_offer=""
buy_kind=""
equip_bought=false
craft=""
buy_blessing=false
talents=false
claim_penances=false
contracts=false
buy_cosmetic=false
board_mission=false
havoc_mission=false
board_circumstance=false
soloplay_mode=normal
board_page=""
board_category=""
board_campaign=""
board_map=""
horde_mission=false
horde_first_wave=false
horde_waves=""
expedition_mission=false
expedition_loot=false
havoc_reward=false
exchange_offers=false
kill_enemies=false
side_pickups=false
contract_reroll=""
create_operative=""
import_choices=""
missions=1
hub_wait=""
extra_keys=()
mods=""
pre_launch=""
on_start=""
manual=false
evidence_dir=""
plan_options=()

die() {
	echo "$1" >&2
	exit 2
}

while [[ $# -gt 0 ]]; do
	case "$1" in
	--timeout | --stop-at | --duration | --mission-end | --after-end | --invulnerable | --select-archetype | \
		--buy-offer | --buy-kind | --equip-bought | --craft | --buy-blessing | --talents | --claim-penances | --contracts | \
		--contract-reroll | --buy-cosmetic | --create-operative | --missions | --hub-wait | --board-mission | --havoc-mission | \
		--board-circumstance | --soloplay-mode | --board-page | --board-category | --kill-enemies | --side-pickups | \
		--board-campaign | --board-map | --horde-mission | --horde-first-wave | --horde-waves | --expedition-mission | \
		--expedition-loot | --havoc-reward | --exchange-offers | --import-choices | --set) plan_options+=("$1") ;;&
	--timeout) timeout="$2"; shift 2 ;;
	--stop-at) stop_at="$2"; shift 2 ;;
	--duration) duration="$2"; shift 2 ;;
	--mission-end) mission_end="$2"; shift 2 ;;
	--after-end) after_end="$2"; shift 2 ;;
	--invulnerable) invulnerable=true; shift ;;
	--select-archetype) select_archetype="$2"; shift 2 ;;
	--buy-offer) buy_offer="$2"; shift 2 ;;
	--buy-kind) buy_kind="$2"; shift 2 ;;
	--equip-bought) equip_bought=true; shift ;;
	--craft) craft="$2"; shift 2 ;;
	--buy-blessing) buy_blessing=true; shift ;;
	--talents) talents=true; shift ;;
	--claim-penances) claim_penances=true; shift ;;
	--contracts) contracts=true; shift ;;
	--contract-reroll) contract_reroll="$2"; shift 2 ;;
	--buy-cosmetic) buy_cosmetic=true; shift ;;
	--create-operative) create_operative="$2"; shift 2 ;;
	--import-choices)
		[[ "${2:-}" =~ ^(import|keep)(,(import|keep))*$ ]] ||
			die "--import-choices takes a comma-separated list of import or keep"
		import_choices="$2"
		shift 2
		;;
	--missions) missions="$2"; shift 2 ;;
	--hub-wait) hub_wait="$2"; shift 2 ;;
	--board-mission) board_mission=true; shift ;;
	--havoc-mission) havoc_mission=true; shift ;;
	--board-circumstance) board_circumstance=true; shift ;;
	--soloplay-mode) soloplay_mode="$2"; shift 2 ;;
	--board-page) board_page="$2"; shift 2 ;;
	--board-category) board_category="$2"; shift 2 ;;
	--board-campaign) board_campaign="$2"; shift 2 ;;
	--board-map)
		[[ "${2:-}" =~ ^[a-z0-9_]+$ ]] ||
			die "--board-map takes a map ID with lowercase letters, digits and underscores"
		board_map="$2"
		shift 2
		;;
	--horde-mission) horde_mission=true; shift ;;
	--horde-first-wave) horde_first_wave=true; shift ;;
	--horde-waves) horde_waves="$2"; shift 2 ;;
	--expedition-mission) expedition_mission=true; shift ;;
	--expedition-loot) expedition_loot=true; shift ;;
	--havoc-reward) havoc_reward=true; shift ;;
	--exchange-offers) exchange_offers=true; shift ;;
	--kill-enemies) kill_enemies=true; shift ;;
	--side-pickups) side_pickups=true; shift ;;
	--set) extra_keys+=("$2"); shift 2 ;;
	--mods) mods="$2"; shift 2 ;;
	--pre-launch) pre_launch="$2"; shift 2 ;;
	--on-start) on_start="$2"; shift 2 ;;
	--evidence-dir) evidence_dir="$2"; shift 2 ;;
	--manual) manual=true; shift ;;
	-h | --help) usage; exit 0 ;;
	*) echo "unknown argument: $1" >&2; usage >&2; exit 2 ;;
	esac
done

if [[ "$manual" == true && ${#plan_options[@]} -gt 0 ]]; then
	die "--manual writes no plan; drop ${plan_options[*]}"
fi

[[ "$timeout" =~ ^[0-9]+$ ]] || die "--timeout takes whole seconds"
[[ "$duration" =~ ^[0-9]+$ ]] || die "--duration takes whole seconds"
[[ "$stop_at" == main_menu || "$stop_at" == mission || "$stop_at" == hub || "$stop_at" == hub_mission ]] ||
	die "--stop-at takes main_menu, mission, hub or hub_mission"
if [[ -n "$import_choices" ]]; then
	[[ "$stop_at" == main_menu ]] || die "--import-choices needs --stop-at main_menu"
	[[ -z "$create_operative" ]] || die "--import-choices excludes --create-operative"
	[[ -z "$buy_offer" ]] || die "--import-choices excludes --buy-offer"
	[[ -z "$select_archetype" ]] || die "--import-choices excludes --select-archetype"
fi
[[ "$mission_end" =~ ^(quit|complete|lose|run_through|opening)$ ]] ||
	die "--mission-end takes quit, complete, lose, run_through or opening"
[[ "$after_end" == quit || "$after_end" == main_menu || "$after_end" == hub ]] ||
	die "--after-end takes quit, main_menu or hub"
[[ "$after_end" != hub || "$stop_at" == mission || "$stop_at" == hub_mission ]] ||
	die "--after-end hub follows a mission; it needs --stop-at mission or hub_mission"
[[ -z "$select_archetype" || "$select_archetype" =~ ^($ARCHETYPES)(:[1-9][0-9]*)?$ ]] ||
	die "--select-archetype takes ARCHETYPE or ARCHETYPE:K (${ARCHETYPES//|/, }; K from 1)"
[[ "$missions" =~ ^[1-9][0-9]*$ ]] || die "--missions takes a number from 1"
[[ -z "$hub_wait" || "$hub_wait" =~ ^[1-9][0-9]*$ ]] || die "--hub-wait takes whole seconds from 1"
[[ "$missions" == 1 || "$mission_end" != lose ]] ||
	die "--missions above 1 needs --mission-end complete or run_through; a lost mission ends the run"
[[ "$missions" == 1 ||
	("$stop_at" == hub_mission && "$after_end" == hub && ("$mission_end" == complete || "$mission_end" == run_through)) ]] ||
	die "--missions above 1 needs --stop-at hub_mission, --after-end hub and --mission-end complete or run_through"
[[ -z "$buy_offer" || "$buy_offer" == credits || "$buy_offer" == armoury || "$buy_offer" == marks ]] ||
	die "--buy-offer takes credits, armoury or marks"
[[ -z "$buy_kind" || "$buy_kind" == weapon || "$buy_kind" == gadget ]] || die "--buy-kind takes weapon or gadget"
[[ -z "$buy_kind" || -n "$buy_offer" ]] || die "--buy-kind needs --buy-offer"
[[ "$buy_kind" != gadget || "$buy_offer" != armoury ]] || die "--buy-kind gadget needs --buy-offer credits or marks"
[[ "$equip_bought" == false || -n "$buy_offer" ]] || die "--equip-bought needs --buy-offer"
if [[ -n "$craft" ]]; then
	craft_op='(upgrade_rarity|add_expertise|replace_perk|replace_blessing|sacrifice)'
	[[ "$craft" =~ ^$craft_op(,$craft_op)*$ ]] ||
		die "--craft takes a comma-separated list of upgrade_rarity, add_expertise, replace_perk, replace_blessing, sacrifice"
	[[ -n "$buy_offer" ]] || die "--craft needs --buy-offer"
	# Hadron is a hub facility; the crafting runs in the hub's purchase step.
	[[ "$stop_at" == hub || "$stop_at" == hub_mission ]] || die "--craft needs --stop-at hub or hub_mission"
	# A sacrifice destroys the item.
	[[ ",$craft," != *,sacrifice,?* ]] || die "--craft sacrifice must be the last operation"
	[[ ",$craft," != *,sacrifice,* || "$equip_bought" == false ]] ||
		die "--craft sacrifice destroys the item --equip-bought equips"
fi
# The mastery view is a hub view; the blessing purchase runs in the hub.
[[ "$buy_blessing" == false || "$stop_at" == hub || "$stop_at" == hub_mission ]] ||
	die "--buy-blessing needs --stop-at hub or hub_mission"
# The talent builder opens from the inventory; the talents step runs in the hub.
[[ "$talents" == false || "$stop_at" == hub || "$stop_at" == hub_mission ]] ||
	die "--talents needs --stop-at hub or hub_mission"
# The penance claims run in the hub after the talents.
[[ "$claim_penances" == false || "$stop_at" == hub || "$stop_at" == hub_mission ]] ||
	die "--claim-penances needs --stop-at hub or hub_mission"
# Melk is a hub facility; the contracts run in the hub after the purchase step.
[[ "$contracts" == false || "$stop_at" == hub || "$stop_at" == hub_mission ]] ||
	die "--contracts needs --stop-at hub or hub_mission"
[[ -z "$contract_reroll" || "$contract_reroll" =~ ^[1-9][0-9]*$ ]] || die "--contract-reroll takes a number from 1"
[[ -z "$contract_reroll" || "$contracts" == true ]] || die "--contract-reroll needs --contracts"
# The cosmetics vendor is a hub facility; the purchase runs in the hub after the contracts.
[[ "$buy_cosmetic" == false || "$stop_at" == hub || "$stop_at" == hub_mission ]] ||
	die "--buy-cosmetic needs --stop-at hub or hub_mission"
# The Havoc terminal and the credits vendor are hub facilities; both steps run in the hub checks.
[[ "$havoc_reward" == false || "$stop_at" == hub || "$stop_at" == hub_mission ]] ||
	die "--havoc-reward needs --stop-at hub or hub_mission"
[[ "$exchange_offers" == false || "$stop_at" == hub || "$stop_at" == hub_mission ]] ||
	die "--exchange-offers needs --stop-at hub or hub_mission"
# The board and the hub terminals replace SoloPlay's start of the hub's mission; one of them starts it.
starts=()
[[ "$havoc_mission" == false ]] || starts+=(--havoc-mission)
[[ "$board_mission" == false ]] || starts+=(--board-mission)
[[ "$horde_mission" == false ]] || starts+=(--horde-mission)
[[ "$expedition_mission" == false ]] || starts+=(--expedition-mission)
[[ ${#starts[@]} == 0 || "$stop_at" == hub_mission ]] || die "${starts[0]} needs --stop-at hub_mission"
[[ ${#starts[@]} -lt 2 ]] || die "${starts[0]} and ${starts[1]} exclude each other"
if [[ "$mission_end" == opening ]]; then
	[[ "$havoc_mission" == true || "$expedition_mission" == true ]] ||
		die "--mission-end opening needs --havoc-mission or --expedition-mission"
	[[ "$after_end" == quit ]] || die "--mission-end opening needs --after-end quit"
fi
[[ "$horde_first_wave" == false || "$horde_mission" == true ]] || die "--horde-first-wave needs --horde-mission"
[[ "$horde_first_wave" == false || "$mission_end" == quit ]] || die "--horde-first-wave needs --mission-end quit"
# A Mortis Trial plays one island of 12 waves.
[[ -z "$horde_waves" || "$horde_waves" =~ ^([1-9]|1[0-2])$ ]] || die "--horde-waves takes a number from 1 to 12"
[[ -z "$horde_waves" || "$horde_mission" == true ]] || die "--horde-waves needs --horde-mission"
[[ -z "$horde_waves" || "$mission_end" == quit ]] || die "--horde-waves needs --mission-end quit"
[[ -z "$horde_waves" || "$horde_first_wave" == false ]] || die "--horde-waves and --horde-first-wave exclude each other"
# A Mortis Trial ends with its waves and an expedition builds its levels as it goes: no main path to run through.
[[ "$horde_mission" == false || "$mission_end" != run_through ]] ||
	die "--horde-mission needs --mission-end quit or complete"
[[ "$expedition_mission" == false || "$mission_end" != run_through ]] ||
	die "--expedition-mission needs --mission-end quit or complete"
[[ -z "$board_campaign" || "$board_campaign" =~ ^(player-journey|no-mans-land|spillway)$ ]] ||
	die "--board-campaign takes player-journey, no-mans-land or spillway"
[[ -z "$board_campaign" || "$board_mission" == true ]] || die "--board-campaign needs --board-mission"
[[ -z "$board_campaign" || (-z "$board_category" && "$board_circumstance" == false) ]] ||
	die "--board-campaign picks a story mission; drop --board-category and --board-circumstance"
[[ -z "$board_map" || -n "$board_campaign" ]] || die "--board-map needs --board-campaign"
[[ "$board_circumstance" == false || "$board_mission" == true ]] || die "--board-circumstance needs --board-mission"
[[ -z "$board_page" || "$board_page" =~ ^(uprising|malice|heresy|damnation|auric|highest)$ ]] ||
	die "--board-page takes uprising, malice, heresy, damnation, auric or highest"
[[ -z "$board_page" || "$board_mission" == true ]] || die "--board-page needs --board-mission"
[[ -z "$board_category" || "$board_category" == common || "$board_category" == maelstrom ]] ||
	die "--board-category takes common or maelstrom"
[[ -z "$board_category" || "$board_mission" == true ]] || die "--board-category needs --board-mission"
# The kills and side pickups run beside the run-through's path.
[[ "$kill_enemies" == false || "$mission_end" == run_through ]] || die "--kill-enemies needs --mission-end run_through"
[[ "$side_pickups" == false || "$mission_end" == run_through ]] || die "--side-pickups needs --mission-end run_through"
[[ "$soloplay_mode" == normal || "$soloplay_mode" == expedition ]] || die "--soloplay-mode takes normal or expedition"
if [[ "$soloplay_mode" == expedition ]]; then
	# SoloPlay's launcher starts the expedition; it has no single main path to run through.
	[[ ${#starts[@]} == 0 ]] || die "--soloplay-mode expedition starts through SoloPlay; drop ${starts[0]}"
	[[ "$stop_at" == mission || "$stop_at" == hub_mission ]] ||
		die "--soloplay-mode expedition needs --stop-at mission or hub_mission"
	[[ "$mission_end" != run_through ]] || die "--soloplay-mode expedition needs --mission-end quit or complete"
fi
if [[ "$expedition_loot" == true ]]; then
	[[ "$expedition_mission" == true || "$soloplay_mode" == expedition ]] ||
		die "--expedition-loot needs --expedition-mission or --soloplay-mode expedition"
	[[ "$mission_end" == complete ]] || die "--expedition-loot needs --mission-end complete"
fi
if [[ -n "$create_operative" ]]; then
	[[ "$create_operative" =~ ^($ARCHETYPES)$ ]] ||
		die "--create-operative takes ${ARCHETYPES//|/, }"
	# After the creation the game selects the new operative and leaves the main menu by itself, so
	# nothing else can act at the main menu and no SoloPlay mission can start there.
	[[ "$stop_at" != mission ]] || die "--create-operative needs --stop-at main_menu, hub or hub_mission"
	[[ -z "$select_archetype" ]] || die "--create-operative selects the new operative; drop --select-archetype"
	[[ -z "$buy_offer" || "$stop_at" != main_menu ]] ||
		die "--create-operative leaves the main menu before --buy-offer could buy there; use --stop-at hub"
fi
for entry in "${extra_keys[@]}"; do
	# The mod reads one key=value per line with keys of letters, digits and underscores.
	[[ "$entry" == *=* && "${entry%%=*}" =~ ^[A-Za-z0-9_]+$ && "$entry" != *$'\n'* ]] \
		|| die "--set takes KEY=VALUE with a key of letters, digits and _ and no newline: '$entry'"
done

game_running() {
	pgrep -f 'Darktide\.exe' >/dev/null
}

# Newest game process. Under Proton only the game itself has a Windows command line that runs
# <drive>:\...\Darktide.exe. Neither comm nor a loose argv match works: Wine renames the game's main
# thread to "main" seconds after start, steam.exe names the exe by its Linux path
# (.../binaries/Darktide.exe), and Steam's reaper, outside the game's cgroup, carries the launch
# options in argv.
game_pid() {
	pgrep -nf '^[A-Za-z]:\\.*\\Darktide\.exe( |$)'
}

newest_log() {
	find "$LOG_DIR" -maxdepth 1 -type f -name 'console-*.log' -printf '%T@ %p\n' 2>/dev/null \
		| sort -rn | awk 'NR == 1 { sub(/^[^ ]+ /, ""); print }'
}

user_mods() {
	awk '!/^[[:space:]]*(--|$)/ { print $1 }' "$1"
}

# True when the console log's last non-empty line is "[Log end]", the engine's final line. A
# "[Log end]" elsewhere (inside a dumped Lua promise) does not count. CRs are stripped in case the
# Windows process writes CRLF.
log_ended() {
	[[ "$(tr -d '\r' <"$1" | awk 'NF { last = $0 } END { print last }')" == "[Log end]" ]]
}

ensure_evidence_dir() {
	[[ -n "$evidence_dir" ]] || evidence_dir="$(mktemp -d "${TMPDIR:-/tmp}/darktide-hang.XXXXXX")"
	mkdir -p "$evidence_dir"
}

# Per thread of the hung game: tid, comm, state (stat field 3, read after the last ")" since comm
# may hold spaces or parentheses), wchan, and the syscall it waits in. Plain /proc reads, no ptrace
# attach; a file that cannot be read (syscall needs ptrace rights) records the error instead.
# Sets hang_file.
capture_hang() {
	local pid="$1" task stat state
	ensure_evidence_dir
	hang_file="$evidence_dir/hang-tasks.txt"
	{
		printf 'pid %s\ntid\tcomm\tstate\twchan\tsyscall\n' "$pid"
		for task in /proc/"$pid"/task/*; do
			stat="$(cat "$task/stat" 2>&1)"
			state="${stat##*) }"
			printf '%s\t%s\t%s\t%s\t%s\n' "${task##*/}" "$(cat "$task/comm" 2>&1)" "${state%% *}" \
				"$(cat "$task/wchan" 2>&1)" "$(cat "$task/syscall" 2>&1 | tr '\n' ' ')"
		done
	} >"$hang_file" 2>&1
}

# Crash dumps the game wrote since the launch (crash_dumps/ next to console_logs/).
copy_crash_dumps() {
	local dump copied=0
	while IFS= read -r -d '' dump; do
		ensure_evidence_dir
		cp -p "$dump" "$evidence_dir/"
		copied=$((copied + 1))
	done < <(find "$CRASH_DIR" -maxdepth 1 -type f -newermt "@$launch_epoch" -print0 2>/dev/null)
	((copied == 0)) || echo "Copied $copied crash dump(s) from $CRASH_DIR to $evidence_dir"
}

if game_running; then
	echo "Darktide is already running; quit it first." >&2
	exit 1
fi

[[ -f "$LOAD_ORDER_FILE" ]] || { echo "$LOAD_ORDER_FILE not found" >&2; exit 1; }
# dtkit-patch registers DML's boot bundle patch in the bundle database, which names it in ASCII. A game
# update replaces the database, and the game then starts without mods at its title screen.
if ! grep -qF '9ba626afa44a3aa3.patch_999' "$GAME_DIR/bundle/bundle_database.data" 2>/dev/null; then
	echo "$GAME_DIR/bundle/bundle_database.data does not load mods (a game update replaces it);" \
		"patch it: '$GAME_DIR/tools/dtkit-patch' --patch '$GAME_DIR/bundle'" >&2
	exit 1
fi
if [[ "$manual" == false ]]; then
	if [[ -n "$mods" ]]; then
		[[ ",$mods," == *,autopilot,* ]] || die "--mods must list autopilot"
	elif ! awk '!/^[[:space:]]*(--|$)/ && $1 == "autopilot" { found = 1 } END { exit !found }' "$LOAD_ORDER_FILE"; then
		echo "$LOAD_ORDER_FILE does not list autopilot; add it or pass --mods" >&2
		exit 1
	fi

	if [[ ! -e "$MOD_LINK" && ! -L "$MOD_LINK" ]]; then
		ln -s "$MOD_DIR" "$MOD_LINK"
		echo "Linked $MOD_LINK -> $MOD_DIR"
	elif [[ ! -L "$MOD_LINK" || "$(readlink -f "$MOD_LINK")" != "$(readlink -f "$MOD_DIR")" ]]; then
		echo "$MOD_LINK exists and is not a link to $MOD_DIR; remove it first" >&2
		exit 1
	fi
fi

load_order_backup=""
log=""
cleanup() {
	rm -f "$PLAN_FILE"
	if [[ -n "$load_order_backup" ]]; then
		cp "$load_order_backup" "$LOAD_ORDER_FILE"
		rm -f "$load_order_backup"
	fi
	if [[ -n "$log" ]]; then
		echo "AUTOPILOT_LOG=$log"
	fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

if [[ -n "$mods" ]]; then
	load_order_backup="$(mktemp)"
	cp "$LOAD_ORDER_FILE" "$load_order_backup"
	# Comments and blank lines stay; the user-mod lines become the --mods list.
	{
		awk '/^[[:space:]]*(--|$)/' "$load_order_backup"
		tr ',' '\n' <<<"$mods"
	} >"$LOAD_ORDER_FILE"
fi
echo "Mod load order: dmf, $(user_mods "$LOAD_ORDER_FILE" | paste -sd, - | sed 's/,/, /g')"

# Without a plan file the autopilot mod stays idle, so a manual session also removes a stale one.
if [[ "$manual" == true ]]; then
	rm -f "$PLAN_FILE"
else
	{
		printf 'timeout_s=%s\nstop_at=%s\nduration_s=%s\nmission_end=%s\nafter_end=%s\ninvulnerable=%s\n' \
			"$timeout" "$stop_at" "$duration" "$mission_end" "$after_end" "$invulnerable"
		[[ -z "$select_archetype" ]] || printf 'select_archetype=%s\n' "$select_archetype"
		[[ -z "$buy_offer" ]] || printf 'buy_offer=%s\n' "$buy_offer"
		[[ -z "$buy_kind" ]] || printf 'buy_kind=%s\n' "$buy_kind"
		printf 'equip_bought=%s\n' "$equip_bought"
		[[ -z "$craft" ]] || printf 'craft=%s\n' "$craft"
		printf 'buy_blessing=%s\n' "$buy_blessing"
		printf 'talents=%s\n' "$talents"
		printf 'claim_penances=%s\n' "$claim_penances"
		printf 'contracts=%s\n' "$contracts"
		[[ -z "$contract_reroll" ]] || printf 'contract_reroll=%s\n' "$contract_reroll"
		printf 'buy_cosmetic=%s\n' "$buy_cosmetic"
		[[ -z "$create_operative" ]] || printf 'create_operative=%s\n' "$create_operative"
		[[ -z "$import_choices" ]] || printf 'import_choices=%s\n' "$import_choices"
		printf 'missions=%s\n' "$missions"
		[[ -z "$hub_wait" ]] || printf 'hub_wait_s=%s\n' "$hub_wait"
		printf 'board_mission=%s\n' "$board_mission"
		printf 'havoc_mission=%s\n' "$havoc_mission"
		printf 'board_circumstance=%s\n' "$board_circumstance"
		printf 'soloplay_mode=%s\n' "$soloplay_mode"
		[[ -z "$board_page" ]] || printf 'board_page=%s\n' "$board_page"
		[[ -z "$board_category" ]] || printf 'board_category=%s\n' "$board_category"
		[[ -z "$board_campaign" ]] || printf 'board_campaign=%s\n' "$board_campaign"
		[[ -z "$board_map" ]] || printf 'board_map=%s\n' "$board_map"
		printf 'horde_mission=%s\n' "$horde_mission"
		printf 'horde_first_wave=%s\n' "$horde_first_wave"
		[[ -z "$horde_waves" ]] || printf 'horde_waves=%s\n' "$horde_waves"
		printf 'expedition_mission=%s\n' "$expedition_mission"
		[[ "$expedition_loot" == false ]] || printf 'expedition_loot=true\n'
		printf 'havoc_reward=%s\n' "$havoc_reward"
		printf 'exchange_offers=%s\n' "$exchange_offers"
		printf 'kill_enemies=%s\n' "$kill_enemies"
		printf 'side_pickups=%s\n' "$side_pickups"
		for entry in "${extra_keys[@]}"; do
			printf '%s\n' "$entry"
		done
	} >"$PLAN_FILE"
fi

if [[ -n "$pre_launch" ]] && ! bash -c "$pre_launch"; then
	echo "--pre-launch command failed; not launching." >&2
	exit 1
fi

previous_log="$(newest_log)"
if [[ "$manual" == true ]]; then
	echo "Launching Darktide (manual session, no plan; play, then quit the game)"
else
	echo "Launching Darktide (plan: timeout=${timeout}s stop_at=$stop_at duration=${duration}s" \
		"mission_end=$mission_end after_end=$after_end invulnerable=$invulnerable missions=$missions${select_archetype:+ select_archetype=$select_archetype}${buy_offer:+ buy_offer=$buy_offer}${buy_kind:+ buy_kind=$buy_kind} equip_bought=$equip_bought${extra_keys[*]:+ ${extra_keys[*]}})"
fi
steam -applaunch 1361210 >/dev/null 2>&1 &
launch_t=$SECONDS
launch_epoch="$(date +%s)"

if [[ -n "$on_start" ]]; then
	pid=""
	until pid="$(game_pid)"; do
		if ((SECONDS - launch_t >= 300)); then
			echo "No Darktide.exe process within 300 s; did the game start?" >&2
			exit 1
		fi
		sleep 1
	done
	if ! AUTOPILOT_GAME_PID="$pid" bash -c "$on_start"; then
		echo "--on-start command failed; killing the game." >&2
		pkill -KILL -f 'Darktide\.exe' || true
		exit 1
	fi
fi

until [[ "$(newest_log)" != "$previous_log" ]]; do
	if ((SECONDS - launch_t >= 300)); then
		echo "No new console log within 300 s; did the game start?" >&2
		# A game that started but hangs before its first log line would otherwise keep running, and a
		# caller waiting for it to exit would wait forever: capture its threads and kill it.
		if pid="$(game_pid)"; then
			capture_hang "$pid"
			echo "Darktide.exe runs without a console log; captured $hang_file and killed it" >&2
			pkill -KILL -f 'Darktide\.exe' || true
		fi
		exit 1
	fi
	sleep 5
done
log="$(newest_log)"
echo "Console log: $log"

# The mod quits the game at its own timeout; allow 300 s on top for boot and shutdown. A game
# still running 60 s after the quit hangs in native shutdown: its threads are captured, and at 90 s
# it is killed; the exit status still follows the quit reason. An engine crash writes its <<Crash>>
# block, the dump's path and then [Log end]; a game still running after that waits at the crash
# reporter and is killed at once. A manual session has no timeout, but gets the same watches.
killed=false
quit_seen_t=""
hang_file=""
hang_killed=false
until ! game_running; do
	if grep -q '<<Crash>>' "$log" && log_ended "$log"; then
		echo "game crashed and still runs at its crash reporter; killed it"
		pkill -f 'Darktide\.exe' || true
		break
	fi
	if [[ -z "$quit_seen_t" ]] &&
		grep -qE '\[MOD\]\[autopilot\]\[ECHO\] autopilot: quitting \(|\[Application\] Lua signals application exit' "$log"; then
		quit_seen_t=$SECONDS
	fi
	if [[ -n "$quit_seen_t" && -z "$hang_file" ]] && ((SECONDS - quit_seen_t >= 60)) && pid="$(game_pid)"; then
		capture_hang "$pid"
	fi
	if [[ -n "$quit_seen_t" ]] && ((SECONDS - quit_seen_t >= 90)); then
		echo "game still running 90 s after quitting; captured ${hang_file:-nothing (no game pid)} and killed it (native shutdown hang)"
		pkill -f 'Darktide\.exe' || true
		hang_killed=true
		break
	fi
	if [[ "$manual" == false ]] && ((SECONDS - launch_t >= timeout + 300)); then
		echo "Game still running after $((timeout + 300)) s; killing it." >&2
		pkill -f 'Darktide\.exe' || true
		killed=true
		break
	fi
	sleep 10
done
if [[ -n "$hang_file" && "$hang_killed" == false ]]; then
	echo "game was still running 60 s after quitting (threads in $hang_file), then exited by itself"
fi
copy_crash_dumps

echo
echo "=== Autopilot lines ==="
awk '/autopilot: / { sub(/^.*\]\[ECHO\] /, substr($0, 1, 12) " "); print }' "$log"
echo
echo "=== Cold-boot checks (rehook active | [ERROR] | lua error | CRASH | <<Crash>>) ==="
grep -E 'rehook active|\[ERROR\]|lua error|CRASH|<<Crash>>' "$log" || echo "(none)"
log_ended "$log" && echo "[Log end] present" || echo "[Log end] MISSING"

if [[ "$manual" == true ]]; then
	# A crash also ends the log with [Log end].
	log_ended "$log" && ! grep -q '<<Crash>>' "$log" || exit 1
	exit 0
fi

# Greedy to the last ")", so reasons that contain parentheses print whole.
reason="$(sed -n 's/^.*\[MOD\]\[autopilot\]\[ECHO\] autopilot: quitting (\(.*\)).*$/\1/p' "$log" | tail -n 1)"
echo
echo "Quit reason: ${reason:-none}"
if [[ "$killed" == true || -z "$reason" || "$reason" == timeout || "$reason" == failed:* ]]; then
	exit 1
fi
