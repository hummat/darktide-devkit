-- Unattended run driven by a plan file. tools/autopilot.sh writes the plan into the game's
-- working directory and launches the game. Without that file this mod does nothing. The plan is
-- deleted as soon as it is read, so a later manual launch never repeats the run.
local mod = get_mod("autopilot")

-- Constants live in a few tables by feature: the main chunk stays well below Lua's limit of 200
-- local variables.
local PLAN_PATH = "./devkit_autopilot.txt"
-- Main menu and operative creation.
local MENU = {
	RETRY_S = 10, -- between menu actions that did not move the game on
	MAIN_MENU_SETTLE_S = 5, -- the selected character loads after main_menu_view opens
	-- create_operative: the name the creator gets; within every archetype's name_input.max_length (18)
	-- and adamant's companion_name_input.max_length (15) (settings/archetype/archetypes/*_archetype.lua).
	OPERATIVE_NAME = "Autopilot",
	CREATE_STEP_S = 60, -- for each step of the operative creation to answer
}
-- The mission and mission_end=run_through.
local MISSION = {
	SETTLE_S = 20, -- bots spawn and the level streams in after the player unit
	RUN_THROUGH_SPEED = 2, -- main-path distance per second, Testify's default (combat_test_cases.lua:117)
	HAVOC_OPENING_SPEED = 6, -- cover long approaches within the smoke test's deadline
	-- The run-through keeps the player's own height while the path point lies within this band of his
	-- feet (below, above), so the ground and gravity carry him; outside it, a step up or another floor,
	-- he goes onto the point RUN_THROUGH_LIFT up, as Testify does every frame
	-- (player_manager_testify.lua:152-192), which made the player jitter.
	RUN_THROUGH_STEP_BELOW = 0.3,
	RUN_THROUGH_STEP_ABOVE = 1.5,
	RUN_THROUGH_LIFT = 0.5,
	OBJECTIVE_STALL_S = 30, -- a main objective still active this long into the run-through gets pushed
	RUN_THROUGH_END_GRACE_S = 180, -- after the path end, before the forced completion
	BOT_BLOCKED_DISTANCE_SQ = 2, -- Testify compares the squared distance (player_manager_testify.lua:113-118)
	BOT_BLOCKED_S = 15, -- Testify's run_through_mission value (combat_test_cases.lua:187)
	COMPANION_WAIT_S = 10, -- for the local player's companion to spawn after the mission start
	OBJECTIVE_SYSTEM_PATH = "scripts/extension_systems/mission_objective/mission_objective_system",
	GAMEPLAY_STATE_RUN_PATH = "scripts/game_states/game/gameplay_sub_states/gameplay_state_run",
}
local NON_MISSION_GAME_MODES = { hub = true, prologue_hub = true, shooting_range = true }
-- stop_at=hub|hub_mission.
local HUB = {
	PATH_STATES = { StateLoading = true, StateGameplay = true },
	-- stop_at values that go to the hub and run the hub checks there.
	STOPS = { hub = true, hub_mission = true },
	-- Hub facilities and their PlayerProgressionUnlocks keys (view_interaction.lua:13-18).
	FACILITIES = {
		"credits_vendor_background_view",
		"crafting_view",
		"contracts_background_view",
		"cosmetics_vendor_background_view",
	},
	FACILITY_UNLOCKS = {
		credits_vendor_background_view = "credits_vendor",
		crafting_view = "crafting",
		contracts_background_view = "contracts",
		cosmetics_vendor_background_view = "cosmetics_vendor",
	},
	VENDOR_VIEW = "credits_vendor_background_view",
	JOURNEY_WAIT_S = 30, -- for the journey data once the player stands in the hub
	VIEW_WAIT_S = 10, -- for a facility view to become active
	VIEW_SHOWN_S = 5, -- the credits vendor view stays open this long
	FACILITY_SHOWN_S = 3, -- every other unlocked facility view stays open this long
	-- The inventory, opened after the facilities as its hotkey (hotkey_inventory,
	-- game_mode_settings_hub.lua:56; UIManager._update_view_hotkeys ui_manager.lua:579-583) and the
	-- system menu (system_view_content_list.lua:256-259) open it: open_view without a context, so it
	-- shows the local player. Its init fetches the gear and masteries
	-- (inventory_background_view.lua:74-99,3297-3345); it stays open this long for that.
	INVENTORY_VIEW = "inventory_background_view",
	INVENTORY_SHOWN_S = 5,
	-- after_end=hub: the main menu may stay open this long on the way back before the run fails; the
	-- game itself (FullSolo's Play press) has to go on to the hub from there.
	RETURN_MENU_S = 60,
}
local PLAN_KEYS = {
	"timeout_s",
	"stop_at",
	"duration_s",
	"mission_end",
	"after_end",
	"invulnerable",
	"select_archetype",
	"buy_offer",
	"buy_kind",
	"equip_bought",
	"craft",
	"buy_blessing",
	"talents",
	"claim_penances",
	"contracts",
	"contract_reroll",
	"create_operative",
	"missions",
	"buy_cosmetic",
	"board_mission",
	"havoc_mission",
	"board_circumstance",
	"soloplay_mode",
	"board_page",
	"board_category",
	"board_campaign",
	"kill_enemies",
	"side_pickups",
	"horde_mission",
	"expedition_mission",
	"havoc_reward",
	"exchange_offers",
	"board_map",
	"horde_first_wave",
	"import_choices",
}
-- Plan keys whose steps change the account: purchases, blessings, talents, penance claims, contract
-- fetches (contracts.lua:6-9 creates a missing contract), new operatives and the Havoc terminal's
-- weekly reward (havoc_background_view.lua:276-284 claims an ended week's reward through
-- havoc_service.lua:303-318); craft, equip_bought, buy_kind and contract_reroll need one of them.
-- They run only while FullSoloOffline serves the
-- backend: its descriptor sets FULLSOLO_OFFLINE once no request can reach the live account, so an
-- unattended run changes none of these on an online account. The check runs at every update; a load
-- order in which it runs before FullSoloOffline's descriptor can only make it refuse.
local ACCOUNT_KEYS = {
	"buy_offer",
	"buy_blessing",
	"talents",
	"claim_penances",
	"contracts",
	"create_operative",
	"buy_cosmetic",
	"havoc_reward",
	"import_choices",
}
-- Keys that take a whole number from 1; contract_reroll has no default and stays unset.
local PLAN_COUNTS = { contract_reroll = true, missions = true }
-- Archetype names (archetype_settings.lua:3-22; archetypes.lua:6-22 names each archetype after its
-- settings file); a backend character's archetype is one of them (profiles_service.lua:47-51).
local ARCHETYPE_NAMES = {
	veteran = true,
	zealot = true,
	psyker = true,
	ogryn = true,
	adamant = true,
	broker = true,
	cryptic = true,
	dauntless = true,
}
local PLAN_DEFAULTS = {
	missions = 1,
	timeout_s = 1200,
	stop_at = "mission",
	duration_s = 600,
	mission_end = "quit",
	after_end = "quit",
	invulnerable = false,
	equip_bought = false,
	buy_blessing = false,
	talents = false,
	claim_penances = false,
	contracts = false,
	buy_cosmetic = false,
	board_mission = false,
	havoc_mission = false,
	board_circumstance = false,
	soloplay_mode = "normal",
	kill_enemies = false,
	side_pickups = false,
	horde_mission = false,
	expedition_mission = false,
	havoc_reward = false,
	exchange_offers = false,
}
local PLAN_CHOICES = {
	stop_at = { main_menu = true, mission = true, hub = true, hub_mission = true },
	mission_end = { quit = true, complete = true, run_through = true, opening = true },
	after_end = { quit = true, main_menu = true, hub = true },
	buy_offer = { credits = true, armoury = true, marks = true }, -- no default: unset buys nothing
	-- No default: unset takes any offer. An offer's description.type names what it sells
	-- (offer.lua:39; store_view.lua:1059 tells weapon item offers by it).
	buy_kind = { weapon = true, gadget = true },
	-- No default: unset creates nothing.
	create_operative = ARCHETYPE_NAMES,
	-- The SoloPlay launcher's mode (SoloPlay.lua:343-348); the hub and main menu starts pass it to
	-- start_game (:422-455), as its view's start buttons do (pages.lua:9-14,95-99).
	soloplay_mode = { normal = true, expedition = true },
	-- No default: unset keeps the page the board opens on. The board's pages are the danger levels
	-- by name (danger_settings.lua:11,28,45,62,79; mission_board_view_logic.lua:726-756); highest
	-- is the last page the operative's threat level unlocks (get_last_unlocked_page :244-258).
	board_page = { uprising = true, malice = true, heresy = true, damnation = true, auric = true, highest = true },
	-- No default: unset takes common missions. Every page lists common, event, maelstrom and story
	-- missions (mission_board_view_logic.lua:741-746).
	board_category = { common = true, maelstrom = true },
	-- No default: unset starts a board mission. The Special Assignments page's campaigns
	-- (campaign_settings.lua:5-14), the ids its panel buttons switch between
	-- (view_element_campaign_mission_list.lua:1183-1256).
	board_campaign = { ["player-journey"] = true, ["no-mans-land"] = true, spillway = true },
}
-- Wallet currencies in the echo (wallet_settings.lua:5-70; credits and marks in purchase_item).
local WALLET_TYPES = { "credits", "marks", "plasteel", "diamantine" }
-- craft: Hadron's operations, one per action its crafting UI offers: the modify view's recipes
-- (crafting_mechanicus_settings.lua:495-500: upgrade_item, upgrade_expertise, replace_perk,
-- replace_trait) and the barter view's sacrifice (crafting_mechanicus_barter_items_view.lua:1512-1529).
-- The plan lists them comma-separated, run in that order.
local CRAFT = {
	OP_NAMES = {
		upgrade_rarity = true,
		add_expertise = true,
		replace_perk = true,
		replace_blessing = true,
		sacrifice = true,
	},
	-- The modify view's recipe of each operation; it offers a recipe for the item only when the
	-- recipe's validation_function allows the item (view_element_crafting_recipe.lua:164-177).
	OP_RECIPES = {
		upgrade_rarity = "upgrade_item",
		add_expertise = "upgrade_expertise",
		replace_perk = "replace_perk",
		replace_blessing = "replace_trait",
	},
	-- The item types the barter view lists for a sacrifice (crafting_mechanicus_barter_items_view.lua:41-46).
	SACRIFICE_ITEM_TYPES = { WEAPON_MELEE = true, WEAPON_RANGED = true },
	-- The items the modify view lists (crafting_mechanicus_modify_view.lua:36-51).
	SLOTS = { "slot_primary", "slot_secondary", "slot_attachment_1", "slot_attachment_2", "slot_attachment_3" },
	ITEM_TYPES = { "WEAPON_MELEE", "WEAPON_RANGED", "GADGET" },
	RECIPES_PATH = "scripts/settings/item/crafting_mechanicus_settings",
}
local PROGRESSION_UNLOCKS_PATH = "scripts/settings/player/player_progression_unlocks"
-- contracts: Melk's facility view, the tab view its first intro option opens
-- (contracts_background_view_definitions.lua:15-32), and how long each of them gets to answer.
local CONTRACTS = { VIEW = "contracts_background_view", TAB_VIEW = "contracts_view", WAIT_S = 10 }
-- talents: the talent builder view, its layout parser and the profile presets it starts from, and
-- how long the operative's profile gets to show the saved talents.
local TALENTS = {
	BUILDER_VIEW_PATH = "scripts/ui/views/talent_builder_view/talent_builder_view",
	LAYOUT_PARSER_PATH = "scripts/ui/views/talent_builder_view/utilities/talent_layout_parser",
	PROFILE_UTILS_PATH = "scripts/utilities/profile_utils",
	SYNC_WAIT_S = 10,
}
-- Both stay nil without a plan file; no step runs then, so the steps read them as tables.
---@type table<string, string>
local _raw_plan
---@type table<string, any>
local _plan
local _clock = 0
local _last_menu_action_t
local _main_menu_since_t
local _mission_start_t
local _mission_ended
local _completion_requested
local _invulnerable_applied
local _in_game_score
local _finished
local _state_title_exited
-- Main menu operative: reported once per settled main menu; the selection runs once per run.
local _operative_reported
local _operative_selected
-- select_archetype: { state = "pending"|"selected"|"failed", reason }
local _selection
local _selection_write -- stop_at=main_menu: nil, "pending", "ok", "failed"
-- Wallet and gear read at each settled main menu: { started_t, wallets, wallet_error, gear, logged }
local _state_report
-- buy_offer: { state = "pending"|"bought"|"failed", text, items, item, reason, logged }
local _purchase
-- equip_bought: { state = "pending"|"equipped"|"failed", slot, gear_id, master_id, reason, logged }
local _equip
-- craft: { index, item, op = { state = "pending"|"done"|"failed", args, before, after, item, reason },
-- failure, finished }; index is the plan's current operation, item the bought item as it is now.
local _craft
-- buy_blessing: { state = "pending"|"bought"|"failed", text, reason, failure, logged }
local _blessing
-- contracts: { step = "open"|"fetch"|"reroll"|"close"|"done", t, data, rerolls, reroll, failure };
-- data is the contract as the view or the last reroll returned it, reroll the running reroll
-- { state = "pending"|"ok"|"failed", data, reason }.
local _contract
-- talents: { step = "save"|"sync"|"done", t, layout, tiers, max_points, added, saved, failure }; tiers
-- are the class tree's nodes by widget name with their tier, as the talent builder keeps them.
local _talents
-- buy_cosmetic: { run, done, failure, log_weapons }, set in its block below
local _cosmetic
-- mission_end=run_through
local MainPathQueries
local PlayerMovement
local Attack
local DamageProfileTemplates
local PlayerUnitStatus
local _objectives = {} -- { objective, system, started_t, pushed_t, finish_sent }, oldest first
local _bots_stuck = {}
local _protected_units = {} -- player and bot units made invulnerable and unkillable
local _disables = {} -- per disabled player or bot unit: { state, forced, bots_sent }
local _mission_lost -- a lost run_through with after_end=main_menu|hub fails at the main menu or hub
local _companion_reported -- the mission's companion line was echoed, or the player has no companion spawner
local _mission_outcome -- the game mode's outcome once its end conditions were met
local _missions_ended = 0 -- missions that ended this run (missions=N plays N from the hub)
local _plan_refusal -- a plan the mod cannot run; the first update quits with it
local _account_key -- the first plan key in ACCOUNT_KEYS the plan sets
-- after_end=main_menu: the main menu was open during the return (it may close again by itself).
local _main_menu_arrived
-- after_end=hub: the main menu was seen on the way back, so the autopilot leaves no more.
local _hub_return_menu_seen
local _hub_return_reached -- after_end=hub: back in the hub; the state echo runs, then the quit
local _run_through_t
local _path_distance
local _path_total
local _path_end_t
local _flow_end_logged
-- stop_at=hub|hub_mission: nil, "launching", "in_hub", "leaving"; hub_mission clears it once the
-- SoloPlay mission is started from the hub.
local _hub_phase
local _hub_reached_t
-- stop_at=hub checks once the hub is reached: "journey", "wallet", "talents", "contracts", "next_view",
-- "open", "shown"; with buy_cosmetic the first "next_view" runs the cosmetic purchase
local _hub_step
local _hub_step_t
local _hub_failure -- the first failed hub check, the run's quit reason after "failed: "
local _hub_views -- views the hub checks open in turn, the credits vendor first
local _hub_view_index -- position in _hub_views of the view being opened or shown
local _contracts_blocked -- contracts: the facility's block reason from the journey check
-- run_through: the objective, zone and material work beside the path and the run's summary
-- ({ step, objective_ended, summary, reset }, set in its block below)
local _run_extras
-- create_operative: nil, then "class_selection", "ownership", "appearance", "upload", "leaving", "done"
local _create_step
local _create_step_t
local _character_create -- the creator's CharacterCreate, read for the upload result
-- create_operative: the archetype's ownership check, { state = "pending"|"owned"|"not_owned"|"failed",
-- archetype, reason }
local _ownership
-- board_mission: the hub's mission board view, how long each of its steps (shown with its missions,
-- a mission selected, Play enabled) may take before the run fails, and while the board starts the
-- mission step = "open"|"pick"|"ready"|"started", t and mission. havoc_mission uses the same steps
-- ("open"|"ready"|"started") on the Havoc terminal's view, horde_mission and expedition_mission
-- ("open"|"pick"|"ready"|"started") on the Psykhanium and expedition terminals. restore: undoes a
-- terminal's private-game switch once Play was pressed. One table: the chunk is near Lua's
-- 200-local limit.
local _board = { view = "mission_board_view", havoc_view = "havoc_background_view", step_s = 30 }
-- The hub mission starts that open a hub terminal instead of SoloPlay's menu, in the order the plan
-- check names two of them: plan key, view, its name in the log, why it needs FullSoloOffline, and
-- its _board runner. Online the board's Play queues party matchmaking
-- (mission_board_view_logic.lua:515-521), the Havoc terminal's activates the account's Havoc order
-- (havoc_play_view.lua:495-523), and the Mortis Trials' and expedition terminal's Play ask the party
-- for the mission (horde_play_view.lua:228-250, expedition_view.lua:1020-1060), which online
-- matchmakes; only FullSoloOffline hosts the mission locally.
_board.starts = {
	{
		key = "havoc_mission",
		view = _board.havoc_view,
		name = "the havoc terminal",
		online = "online the terminal activates the account's order",
		run = "run_havoc",
	},
	{
		key = "board_mission",
		view = _board.view,
		name = "the mission board",
		online = "online the board matchmakes",
		run = "run",
	},
	{
		key = "horde_mission",
		view = "training_grounds_view",
		name = "the psykhanium terminal",
		online = "online its Play matchmakes",
		run = "run_horde",
	},
	{
		key = "expedition_mission",
		view = "expedition_view",
		name = "the expedition terminal",
		online = "online its Play matchmakes",
		run = "run_expedition",
	},
}

local function _log(message)
	mod:echo("autopilot: " .. message)
end

-- select_archetype: ARCHETYPE or ARCHETYPE:K with K from 1; the archetype and K, or nil.
local function _archetype_choice(text)
	local archetype, k = text:match("^(%a+)$"), "1"
	if not archetype then
		archetype, k = text:match("^(%a+):([1-9]%d*)$")
	end
	if archetype and ARCHETYPE_NAMES[archetype] then
		return archetype, tonumber(k)
	end
end

-- Returns the parsed value, or nil when the text is not valid for the key.
local function _parse_value(key, text)
	if key == "select_archetype" then
		return _archetype_choice(text) and text or nil
	elseif key == "craft" then
		local ops = {}
		for op in (text .. ","):gmatch("([^,]*),") do
			if not CRAFT.OP_NAMES[op] then
				return nil
			end
			ops[#ops + 1] = op
		end
		return ops
	end
	if key == "board_map" then
		return text:match("^[a-z0-9_]+$")
	elseif key == "horde_first_wave" then
		if text == "true" or text == "false" then
			return text == "true"
		end
		return nil
	elseif key == "import_choices" then
		local choices = {}
		for choice in (text .. ","):gmatch("([^,]*),") do
			if choice ~= "import" and choice ~= "keep" then
				return nil
			end
			choices[#choices + 1] = choice
		end
		return choices
	end
	local default = PLAN_DEFAULTS[key]
	if PLAN_COUNTS[key] then
		local number = tonumber(text)
		return number and number >= 1 and number % 1 == 0 and number or nil
	elseif type(default) == "number" then
		local number = tonumber(text)
		return number and number >= 0 and number % 1 == 0 and number or nil
	elseif type(default) == "boolean" then
		if text == "true" then
			return true
		elseif text == "false" then
			return false
		end
		return nil
	end
	return PLAN_CHOICES[key][text] and text or nil
end

local function _parse_plan(text)
	local raw, plan = {}, {}
	for line in string.gmatch(text, "[^\r\n]+") do
		local key, value = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
		if key then
			raw[key] = value
		elseif line:match("%S") then
			_log("ignored plan line '" .. line .. "'")
		end
	end

	for _, key in ipairs(PLAN_KEYS) do
		local text_value = raw[key]
		---@type boolean|number|string|string[]|nil
		local value = text_value and _parse_value(key, text_value)
		if value == nil then
			value = PLAN_DEFAULTS[key]
			if text_value then
				_log(string.format("invalid %s '%s', using %s", key, text_value, tostring(value)))
			end
		end
		plan[key] = value
	end

	return raw, plan
end

-- DML keeps the io and os libraries in Mods.lua; the game removes the globals.
local function _read_plan()
	local mods_table = rawget(_G, "Mods")
	local lua_libs = mods_table and mods_table.lua
	local io_lib = lua_libs and lua_libs.io
	local file = io_lib and io_lib.open(PLAN_PATH, "r")
	if not file then
		return nil
	end

	local text = file:read("*a") or ""
	file:close()
	if lua_libs.os then
		lua_libs.os.remove(PLAN_PATH)
	end

	return _parse_plan(text)
end

local function _quit(reason)
	_finished = true
	_log("quitting (" .. reason .. ")")
	Application.quit()
end

local function _view_active(view_name)
	local ui_manager = Managers.ui
	return ui_manager ~= nil and ui_manager:view_active(view_name)
end

-- The title view stays open while sign-in runs (about 12 s), so the view alone cannot tell
-- whether a continue is still needed. StateTitle is "idle" before the first continue and
-- again after a failed sign-in resets it. The view also outlives StateTitle by a few frames,
-- and reading the destroyed state raises "Cannot access property ... on destroyed object".
local function _title_state()
	if _state_title_exited then
		return nil
	end

	local title_view = Managers.ui:view_instance("title_view")
	local state_title = title_view and title_view._parent
	return state_title and state_title:state()
end

local function _local_player_unit()
	local player_manager = Managers.player
	local player = player_manager and player_manager:local_player(1)
	local unit = player and player.player_unit
	return unit and Unit.alive(unit) and unit or nil
end

local function _game_mode_name()
	local game_mode_manager = Managers.state and Managers.state.game_mode
	return game_mode_manager and game_mode_manager:game_mode_name()
end

local function _in_mission()
	local game_mode_name = _game_mode_name()

	return game_mode_name ~= nil and not NON_MISSION_GAME_MODES[game_mode_name] and _local_player_unit() ~= nil
end

-- True once main_menu_view has been open for MENU.MAIN_MENU_SETTLE_S.
local function _main_menu_settled()
	if not _view_active("main_menu_view") then
		_main_menu_since_t = nil
		_operative_reported = nil
		return false
	end

	_main_menu_since_t = _main_menu_since_t or _clock
	return _clock - _main_menu_since_t >= MENU.MAIN_MENU_SETTLE_S
end

local function _menu_action_due()
	return not _last_menu_action_t or _clock - _last_menu_action_t >= MENU.RETRY_S
end

-- MainMenuView keeps one widget per operative in the shown list order and the selected widget's
-- position (main_menu_view.lua:427-449 sorts, :893-983 builds _character_list_widgets and
-- _selected_character_list_index). Only positions are logged, never ids or names.
local function _report_operative()
	_operative_reported = true
	local view = Managers.ui:view_instance("main_menu_view")
	local widgets = view and view._character_list_widgets
	if widgets then
		_log(string.format("main menu operative %s of %d", tostring(view._selected_character_list_index), #widgets))
	end
end

local function _short_reason(error)
	if type(error) == "table" then
		return tostring(error.code or error.status or error.message or "error")
	end
	return tostring(error)
end

-- select_archetype: the K-th operative of the archetype in the order the backend lists the
-- characters. The main menu shows them in an order kept in the local account save, which appends
-- operatives it has not seen in pairs order (main_menu_view.lua:115-165, sorted in place :427-447),
-- so the shown position differs between machines and saves. The backend's list is the characters
-- endpoint's (Characters.fetch characters.lua:153-160), the list the profiles service turns into
-- profiles in that order (profiles_service.lua:27-55). The operative is then selected like a click on
-- its entry: _on_character_widget_selected (main_menu_view.lua:495-517) triggers
-- event_request_select_new_profile, which StateMainMenu turns into _set_selected_profile
-- (state_main_menu.lua:111-113, :219-245). The continue then writes the selection through
-- AccountService.set_selected_character_id (state_main_menu.lua:176-197). stop_at=main_menu never
-- continues, so it makes that same call itself (account_service.lua:218-226).
local function _select_operative()
	_operative_selected = true
	local selection = { state = "pending" }
	_selection = selection
	local archetype, k = _archetype_choice(_plan.select_archetype)
	local function fail(reason)
		selection.state, selection.reason = "failed", reason
	end
	Managers.backend.interfaces.characters
		:fetch()
		:next(function(characters)
			local character_id, count = nil, 0
			for _, character in ipairs(characters or {}) do
				if character.archetype == archetype then
					count = count + 1
					if count == k then
						character_id = character.id
						break
					end
				end
			end
			if not character_id then
				return fail(string.format("no %s operative %d (backend lists %d)", archetype, k, count))
			end
			local view = Managers.ui:view_instance("main_menu_view")
			local index
			for i, widget in ipairs(view and view._character_list_widgets or {}) do
				local profile = widget.content.profile
				if profile and profile.character_id == character_id then
					index = i
					break
				end
			end
			if not index then
				return fail(string.format("main menu does not list %s operative %d", archetype, k))
			end

			view:_on_character_widget_selected(index, true)
			selection.state = "selected"
			_log(string.format("main menu operative archetype=%s k=%d", archetype, k))
			if _plan.stop_at == "main_menu" then
				_selection_write = "pending"
				Managers.data_service.account
					:set_selected_character_id(character_id)
					:next(function()
						_selection_write = "ok"
					end)
					:catch(function()
						_selection_write = "failed"
					end)
			end
		end)
		:catch(function(error)
			fail("characters fetch failed (" .. _short_reason(error) .. ")")
		end)
end

-- Wallets decorated by StoreService._decorate_wallets: by_type finds the wallet whose
-- balance.type matches (store_service.lua:339-364).
local function _wallet_amount(wallets, wallet_type)
	local wallet = wallets:by_type(wallet_type)
	return wallet and wallet.balance.amount
end

local function _selected_profile()
	local view = Managers.ui:view_instance("main_menu_view")
	local index = view and view._selected_character_list_index
	local widget = index and view._character_list_widgets[index]
	return widget and widget.content.profile
end

-- Reads the wallets the store buys with (StoreService.combined_wallets, store_service.lua:366-382:
-- account wallets, then the character's) and the gear list (GearService.fetch_gear,
-- gear_service.lua:57-73, served from its cache once loaded). Both run in the background;
-- _state_report_done echoes them.
local function _start_state_report()
	local report = { started_t = _clock }
	_state_report = report
	Managers.data_service.store
		:combined_wallets()
		:next(function(wallets)
			report.wallets = wallets
		end)
		:catch(function(error)
			report.wallets, report.wallet_error = false, _short_reason(error)
		end)
	Managers.data_service.gear
		:fetch_gear()
		:next(function(gear)
			local count = 0
			for _ in pairs(gear or {}) do
				count = count + 1
			end
			report.gear = count
		end)
		:catch(function()
			report.gear = false
		end)
end

-- True once the report has been echoed. A read that has not answered after MENU.RETRY_S is
-- reported as unavailable, so the run never waits on it longer. The operative's level comes from
-- the main menu profile (main_menu_view.lua:1090); the profile carries no XP.
local function _state_report_done()
	local report = _state_report
	if report.logged then
		return true
	end
	if (report.wallets == nil or report.gear == nil) and _clock - report.started_t < MENU.RETRY_S then
		return false
	end

	report.logged = true
	if report.wallets then
		local parts = {}
		for i, wallet_type in ipairs(WALLET_TYPES) do
			parts[i] = wallet_type .. "=" .. tostring(_wallet_amount(report.wallets, wallet_type) or "?")
		end
		_log("wallet " .. table.concat(parts, " "))
	else
		_log("wallet unavailable (" .. (report.wallet_error or "timeout") .. ")")
	end
	-- Outside the main menu (the hub), the local player's profile as the hub's view interaction
	-- reads it (view_interaction.lua:78-83; PlayerManager.local_player player_manager.lua:490,
	-- HumanPlayer.profile human_player.lua:127).
	local local_player = Managers.player:local_player(1)
	local profile = _selected_profile() or (local_player and local_player:profile())
	_log(
		string.format(
			"operative level=%s gear=%s",
			tostring(profile and profile.current_level or "?"),
			tostring(report.gear or "?")
		)
	)
	return true
end

-- The weapon unlock level of a weapon for an archetype, found as Brunt's armoury view finds it
-- (credits_goods_vendor_view.lua:214-230; WeaponUnlockSettings[archetype][level] is the list of
-- weapon names unlocked at that level, weapon_unlock_settings.lua:14-25). Nil when not on the list.
local function _weapon_unlock_level(unlocks, weapon_name)
	for level, weapon_names in ipairs(unlocks) do
		for _, name in ipairs(weapon_names) do
			if name == weapon_name then
				return level
			end
		end
	end
end

-- The armoury offers in the order the armoury view shows them (_convert_offers_to_layout_entries,
-- credits_goods_vendor_view.lua:187-253): item_instance offers whose weapon
-- (description.lootChoices[1], MasterItems.get_item master_items.lua:489) is on the archetype's
-- unlock list, each put first, then sorted by unlock level, highest first. The view's table.sort is
-- not stable; equal levels keep the inserted order here.
local function _armoury_entries(offers, archetype_name)
	local MasterItems = require("scripts/backend/master_items")
	local unlocks = require("scripts/settings/weapon_unlock/weapon_unlock_settings")[archetype_name] or {}
	local entries = {}
	for i, offer in ipairs(offers) do
		if offer.sku.category == "item_instance" then
			local master_item = MasterItems.get_item(offer.description.lootChoices[1])
			local level = master_item and _weapon_unlock_level(unlocks, master_item.name)
			if level then
				table.insert(entries, 1, { index = i, offer = offer, level = level, weapon = master_item.name })
			end
		end
	end
	for position, entry in ipairs(entries) do
		entry.position = position
	end
	table.sort(entries, function(a, b)
		if a.level ~= b.level then
			return a.level > b.level
		end
		return a.position < b.position
	end)
	return entries
end

-- Buys the first offer the vendor's purchase button allows (vendor_view_base.lua:100-118: price is
-- discounted_price or amount, the wallet of its currency covers it, state "active"); purchase_item
-- (store_service.lua:288-307: wallet by price type, then Offer.make_purchase, offer.lua:54-95).
-- buy_offer=credits takes the personal credits store (get_credits_store, store_service.lua:229-231)
-- in its order. buy_offer=marks takes Melk's requisitions as his marks vendor tab shows them
-- (MarksVendorView.show_items, marks_vendor_view.lua:20-41: get_marks_store_temporary, the
-- personal catalogue of marks_store_<archetype>, store_service.lua:249-251, store_names.lua:10)
-- in its order and pays with marks. buy_offer=armoury takes Brunt's armoury (get_credits_goods_store,
-- :233-235, the store the armoury view fetches, credits_goods_vendor_view.lua:149-153) in the view's order, and
-- only weapons the operative's level unlocks, as the view's purchase button
-- (credits_goods_vendor_view.lua:417-431, item_blueprints.lua:1462-1470: profile.current_level,
-- base_view.lua:294-300). All stores belong to the local player's archetype
-- (store_service.lua:178-186); the main menu sets the selected operative's profile on that player
-- (state_main_menu.lua:11-16,222-229), the hub's player is the operative. buy_kind keeps only the
-- credits or marks offers whose description.type is that kind; the armoury sells weapons only.
local function _start_purchase()
	local purchase = { state = "pending" }
	_purchase = purchase
	local currency = _plan.buy_offer == "marks" and "marks" or "credits"
	local balance = _state_report.wallets and _wallet_amount(_state_report.wallets, currency)
	if not balance then
		purchase.state, purchase.reason = "failed", currency .. " balance unknown"
		return
	end
	local armoury = _plan.buy_offer == "armoury"
	local local_player = Managers.player:local_player(1)
	local profile = local_player and local_player:profile()
	if armoury and not (profile and profile.archetype and profile.current_level) then
		purchase.state, purchase.reason = "failed", "operative profile unknown"
		return
	end

	local function affordable(offer)
		local price = offer.price.amount
		local amount = price.discounted_price or price.amount
		return offer.state == "active" and price.type == currency and amount <= balance and amount
	end

	local store = Managers.data_service.store
	local catalogue_promise = armoury and store:get_credits_goods_store()
		or currency == "marks" and store:get_marks_store_temporary()
		or store:get_credits_store()
	catalogue_promise
		:next(function(catalogue)
			local offers = catalogue and catalogue.offers or {}
			local chosen, text
			if armoury then
				for _, entry in ipairs(_armoury_entries(offers, profile.archetype.name)) do
					local amount = entry.level <= profile.current_level and affordable(entry.offer)
					if amount then
						chosen = entry.offer
						text = string.format(
							"armoury offer %d of %d price=%d credits weapon=%s",
							entry.index,
							#offers,
							amount,
							entry.weapon
						)
						break
					end
				end
			else
				local kind = _plan.buy_kind
				for i, offer in ipairs(offers) do
					local amount = (not kind or offer.description and offer.description.type == kind)
						and affordable(offer)
					if amount then
						chosen, text = offer, string.format("offer %d of %d price=%d %s", i, #offers, amount, currency)
						break
					end
				end
			end
			if not chosen then
				purchase.state = "failed"
				purchase.reason = currency == "marks" and not _plan.buy_kind and "no affordable offer"
					or string.format(
						"no affordable active %s%soffer of %d",
						armoury and "unlocked armoury " or "",
						_plan.buy_kind and _plan.buy_kind .. " " or "",
						#offers
					)
				return
			end
			purchase.text = text
			return store:purchase_item(chosen):next(function(result)
				purchase.state, purchase.items, purchase.item = "bought", #result.items, result.items[1]
			end)
		end)
		:catch(function(error)
			purchase.state, purchase.reason = "failed", _short_reason(error)
		end)
end

-- A failed purchase's echo and quit reason; buy_offer=marks names its currency.
local function _purchase_failure()
	return (_plan.buy_offer == "marks" and "buy marks failed (" or "purchase failed (") .. _purchase.reason .. ")"
end

-- Echoes the purchase once it resolved; a bought offer starts a second wallet read for the new
-- balance. True once nothing is left to wait for.
local function _purchase_done()
	if not _purchase or _purchase.logged then
		return true
	elseif _purchase.state == "pending" then
		return false
	end

	_purchase.logged = true
	if _purchase.state == "bought" then
		_log(string.format("bought %s; items=%d", _purchase.text, _purchase.items))
		_start_state_report()
		return false
	end
	_log(_purchase_failure())
	return true
end

-- equip_bought: equips the first bought item in its first slot as Items.equip_slot_items does
-- (items.lua:1245-1307): ProfilesService.equip_items_in_slots with the gear id by slot and no
-- names (profiles_service.lua:164-172; a PUT of instanceId and slotId, characters.lua:32-55), then
-- the profile refresh: a host refetches the operative's profile and syncs it
-- (ProfileSynchronizerHost.profile_changed profile_synchronizer_host.lua:232-268), a client asks the
-- server to; the main menu is neither (connection_manager.lua:245-251), the mission loads the
-- profile from the backend. The bought item is backend gear (offer.lua:85-93): uuid is its gear id
-- (store_service.lua:253-262), masterDataInstance.id its master item and slots its slots
-- (master_items.lua:54-58,126). The player's ids: human_player.lua:76-92.
local function _start_equip()
	local equip = { state = "pending" }
	_equip = equip
	local item = _purchase.item
	local slot = item and item.slots and item.slots[1]
	if not slot then
		equip.state, equip.reason = "failed", "bought item has no slot"
		return
	end
	-- A gadget slot opens at the operative level the inventory shows on it
	-- (inventory_background_view.lua:1133-1183: gadget_slot_<n> for slot_attachment_<n>), and the
	-- inventory keeps it locked below that level (inventory_view_content_blueprints.lua:1235-1249).
	local player = Managers.player:local_player(1)
	local gadget_slot = slot:match("^slot_attachment_(%d)$")
	local required_level = gadget_slot and require(PROGRESSION_UNLOCKS_PATH)["gadget_slot_" .. gadget_slot]
	local level = player:profile().current_level
	if required_level and not (level and level >= required_level) then
		equip.state, equip.reason =
			"failed",
			string.format("%s locked below level %d (operative level %s)", slot, required_level, tostring(level))
		return
	end

	equip.slot, equip.gear_id, equip.master_id = slot, item.uuid, item.masterDataInstance.id
	local peer_id, local_player_id = player:peer_id(), player:local_player_id()
	Managers.data_service.profiles
		:equip_items_in_slots(player:character_id(), { [slot] = item.uuid }, {})
		:next(function()
			local connection = Managers.connection
			if connection:is_host() then
				Managers.profile_synchronization:synchronizer_host():profile_changed(peer_id, local_player_id)
			elseif connection:is_client() then
				connection:send_rpc_server("rpc_notify_profile_changed", local_player_id)
			end
			equip.state = "equipped"
		end)
		:catch(function(error)
			equip.state, equip.reason = "failed", _short_reason(error)
		end)
end

-- craft: one line per item state: master id, rarity, item level, perks and blessings as
-- id:rarity, and the expertise the item cards show (Items.expertise_level items.lua:685-720; only
-- items with a base item level have one). The fields are the gear's master item with its overrides
-- (master_items.lua:164-215).
local function _item_summary(item)
	local function entries(list)
		local parts = {}
		for i, entry in ipairs(list or {}) do
			parts[i] = tostring(entry.id) .. ":" .. tostring(entry.rarity)
		end
		return #parts > 0 and table.concat(parts, ",") or "none"
	end
	local expertise, has_expertise = require("scripts/utilities/items").expertise_level(item, true)
	return string.format(
		"master=%s rarity=%s level=%s perks=%s blessings=%s%s",
		tostring(item.name),
		tostring(item.rarity),
		tostring(item.itemLevel),
		entries(item.perks),
		entries(item.traits),
		has_expertise and " expertise=" .. expertise or ""
	)
end

-- An operation the UI would not allow: its reason, and nil for the caller to return.
local function _refused(op, reason)
	op.reason = reason
end

-- A recipe's can_craft reason is a localized text, an empty string or nothing.
local function _recipe_refusal(reason)
	return type(reason) == "string" and reason ~= "" and "recipe refuses: " .. reason or "recipe refuses"
end

-- Each operation does what its view does with the item and the choices the view starts with, then
-- calls the crafting service as the recipe's craft does (crafting_view.lua:396-401 hands the view's
-- ingredients to it), with the recipe's own can_craft and get_costs. It returns the service's
-- promise (results.items[1] is the crafted item, crafting.lua:10-31), or nil after _refused. The
-- slot index is always the first perk or blessing. Indices are 1-based; crafting.lua subtracts 1.
local CRAFT_OPS = {}

-- The upgrade view crafts with the item alone (upgrade_item, crafting_mechanicus_settings.lua:66-130):
-- the gadget or the weapon rarity upgrade.
function CRAFT_OPS.upgrade_rarity(op, item, recipes)
	local recipe, ingredients = recipes.upgrade_item, { item = item }
	local allowed, reason = recipe.can_craft(ingredients)
	if not allowed then
		return _refused(op, _recipe_refusal(reason))
	end
	local crafting, costs = Managers.data_service.crafting, recipe.get_costs(ingredients)
	if item.item_type == "GADGET" then
		return crafting:upgrade_gadget_rarity(item.gear_id, costs)
	end
	return crafting:upgrade_weapon_rarity(item.gear_id, costs)
end

-- The expertise view reads the weapon family's mastery (upgrade_expertise_view.lua:54-60), starts
-- at the item's expertise with the caps of that mastery and preselects one level more when the
-- current cap allows it (:110-177). add_weapon_expertise takes the new level in levels, not in
-- the shown expertise (upgrade_expertise craft, crafting_mechanicus_settings.lua:293-298).
function CRAFT_OPS.add_expertise(op, item, recipes)
	local Items, Mastery = require("scripts/utilities/items"), require("scripts/utilities/mastery")
	return Managers.data_service.mastery:get_mastery_by_pattern(item.parent_pattern):next(function(mastery_data)
		local multiplier = Items.get_expertise_multiplier()
		local start = tonumber((Items.expertise_level(item, true)))
		local max_available = Mastery.get_current_expertise_cap(mastery_data)
		local max = Mastery.get_max_expertise_cap(mastery_data)
		max_available = max_available > 0 and max_available or start
		max = max > 0 and max or start
		local current = start + multiplier <= max_available and start + multiplier or start
		if start >= max_available then
			current = max_available
		end
		local recipe, ingredients = recipes.upgrade_expertise, { item = item }
		local additional_data =
			{ expertise_data = { start = start, current = current, max_available = max_available, max = max } }
		local allowed, reason = recipe.can_craft(ingredients, additional_data)
		if not allowed then
			return _refused(op, _recipe_refusal(reason))
		end
		local level = current / multiplier
		op.args = string.format(" level=%d", level)
		return Managers.data_service.crafting:add_weapon_expertise(
			item.gear_id,
			level,
			recipe.get_costs(ingredients, additional_data)
		)
	end)
end

-- The perk view lists the perks the item's crafting metadata offers per rank and opens on the
-- highest rank the family's mastery unlocked, or the top rank without mastery data
-- (view_element_perks_item.lua:250-300, _present :419-446). The first perk of that rank the recipe
-- allows replaces the first perk (replace_perk_view.lua:330-340 fills the ingredients from it).
-- replace_perk_in_weapon takes the costs before the tier (crafting_service.lua:141).
function CRAFT_OPS.replace_perk(op, item, recipes)
	-- The modify view disables the option for an item the recipe rejects, such as one without perks
	-- (view_element_crafting_recipe_blueprints.lua:139-152).
	local recipe = recipes.replace_perk
	local valid, reason = recipe.is_valid_item(item)
	if not valid then
		return _refused(op, _recipe_refusal(reason))
	end
	local crafting, perks_by_rank = Managers.data_service.crafting, nil
	return crafting
		:get_item_crafting_metadata(item.name)
		:next(function(data)
			perks_by_rank = data.perks
			return Managers.data_service.mastery:get_mastery_by_pattern(item.parent_pattern)
		end)
		:next(function(mastery_data)
			local rank = next(mastery_data)
					and require("scripts/utilities/mastery").get_max_perk_rarity_unlocked_level(mastery_data)
				or require("scripts/settings/item/rank_settings").max_perk_rank
			---@cast perks_by_rank table the metadata step above set it
			local rank_perks = perks_by_rank[rank] and perks_by_rank[rank].perks or {}
			for _, perk_name in ipairs(rank_perks) do
				local ingredients = {
					item = item,
					existing_perk_index = 1,
					perk_ids = { perk_name },
					perk_master_ids = { perk_name },
					tiers = { rank },
				}
				local context = { perk_items = { { name = perk_name, rarity = rank } }, max_rank = rank }
				if recipe.can_craft(ingredients, context) then
					op.args = string.format(" perk 1=%s rank=%d", perk_name, rank)
					return crafting:replace_perk_in_weapon(
						item.gear_id,
						1,
						perk_name,
						recipe.get_costs(ingredients),
						rank
					)
				end
			end
			return _refused(op, string.format("no allowed rank %d perk of %d", rank, #rank_perks))
		end)
end

-- The blessing view lists the family's trait sticker book (replace_trait_view.lua:55-58) by rank,
-- opening on rank 1 (view_element_trait_inventory.lua:299-304,444-486); a blessing is unlocked
-- when its rank's status is "seen" (crafting.lua:62-89; the recipe refuses unseen ones). The first
-- unlocked blessing the recipe allows, by rank from 1 and by name, replaces the first blessing. The
-- service's sticker book call fills the cache the view reads (crafting_service.lua:184-200).
function CRAFT_OPS.replace_blessing(op, item, recipes)
	local trait_category = require("scripts/utilities/items").trait_category(item)
	if not trait_category then
		return _refused(op, "item has no blessing family")
	end
	local crafting = Managers.data_service.crafting
	return crafting:trait_sticker_book(trait_category):next(function(sticker_book)
		local names = {}
		for name in pairs(sticker_book or {}) do
			names[#names + 1] = name
		end
		table.sort(names)
		local recipe = recipes.replace_trait
		for rank = 1, require("scripts/settings/item/rank_settings").max_trait_rank do
			for _, name in ipairs(names) do
				local ingredients = {
					item = item,
					existing_trait_index = 1,
					trait_ids = { name },
					trait_master_ids = { name },
					tiers = { rank },
				}
				if
					sticker_book[name][rank] == "seen"
					and recipe.can_craft(ingredients, { trait_items = { { name = name, rarity = rank } } })
				then
					op.args = string.format(" blessing 1=%s rank=%d", name, rank)
					return crafting:replace_trait_in_weapon(item.gear_id, 1, name, rank, recipe.get_costs(ingredients))
				end
			end
		end
		return _refused(op, string.format("no allowed unlocked blessing of %s", trait_category))
	end)
end

-- The barter view lists the weapons it can sacrifice (crafting_mechanicus_barter_items_view.lua:364-390:
-- craftable, with a family, the sacrifice settings' minimum rarity and expertise, not equipped) and
-- feeds the selection into the chosen family's mastery (:1512-1529). extract_weapon_mastery turns
-- the family into its track id from the mastery tracks, which get_mastery_by_pattern loads first
-- (mastery_service.lua:320-336,419-430,655-657), and swallows a rejected batch (crafting_service.lua:315-345),
-- so only the returned gear ids tell the sacrifice happened. The view then claims new mastery levels
-- (:1571); the autopilot does not.
function CRAFT_OPS.sacrifice(op, item)
	if not CRAFT.SACRIFICE_ITEM_TYPES[item.item_type] then
		return _refused(op, "not offered for " .. tostring(item.item_type))
	end
	local settings = Managers.data_service.crafting:get_sacrifice_mastery_costs() or {}
	local expertise_text, has_expertise = require("scripts/utilities/items").expertise_level(item, true)
	local min_rarity = settings.minimumRarity and settings.minimumRarity + 1 or 0
	if
		item.no_crafting
		or not item.parent_pattern
		or not item.rarity
		or min_rarity > item.rarity
		or not has_expertise
		or (tonumber(expertise_text) or 0) < (settings.minimumExpertiseLevel or 0)
	then
		return _refused(op, "not on the sacrifice list")
	end
	local pattern, mastery, xp_before = item.parent_pattern, Managers.data_service.mastery, nil
	op.args = " track=" .. pattern
	return mastery
		:get_mastery_by_pattern(pattern)
		:next(function(mastery_data)
			xp_before = mastery_data.current_xp
			return Managers.data_service.crafting:extract_weapon_mastery(pattern, { item.gear_id })
		end)
		:next(function(result)
			for _, gear_id in ipairs(result.gear_ids) do
				if gear_id == item.gear_id then
					op.amount = result.amount
					return mastery:get_mastery_by_pattern(pattern)
				end
			end
			return _refused(op, "item not sacrificed")
		end)
		:next(function(mastery_data)
			if not op.reason then
				op.after = string.format(
					"mastery_xp=%s->%s amount=%s",
					tostring(xp_before),
					tostring(mastery_data.current_xp),
					tostring(op.amount)
				)
			end
		end)
end

local function _start_craft_op(name, item)
	local op = { state = "pending", args = "", before = _item_summary(item) }
	local recipes = require(CRAFT.RECIPES_PATH).recipes
	local recipe = recipes[CRAFT.OP_RECIPES[name]]
	local promise
	if recipe and not recipe.validation_function(item) then
		_refused(op, "not offered for " .. tostring(item.item_type))
	else
		promise = CRAFT_OPS[name](op, item, recipes)
	end
	if not promise then
		op.state = "failed"
		return op
	end
	promise
		:next(function(results)
			local new_item = results and results.items and results.items[1]
			if op.reason then
				op.state = "failed"
			elseif not (op.after or new_item) then
				op.state, op.reason = "failed", "no item in the result"
			else
				op.after = op.after or _item_summary(new_item)
				op.state, op.item = "done", new_item
			end
		end)
		:catch(function(error)
			op.state, op.reason = "failed", _short_reason(error)
		end)
	return op
end

-- craft: the bought item as the modify view lists it, an item instance by gear id from
-- GearService.fetch_inventory with the view's filters (crafting_mechanicus_modify_view.lua:36-51,
-- gear_service.lua:250-306; it answers a failed read with nothing). The purchase's uuid is that
-- gear id (store_service.lua:253-262).
local function _start_craft()
	local craft = { index = 1 }
	_craft = craft
	local gear_id = _purchase.item and _purchase.item.uuid
	Managers.data_service.gear
		:fetch_inventory(Managers.player:local_player(1):character_id(), CRAFT.SLOTS, CRAFT.ITEM_TYPES)
		:next(function(items)
			craft.item = items and gear_id and items[gear_id]
			if not craft.item then
				craft.op = { state = "failed", reason = "bought item not in the crafting inventory" }
			end
		end)
end

-- Runs the plan's operations on the bought item one at a time, each on the item the previous one
-- returned, and echoes each once it resolved; the first failure ends the crafting. True once
-- nothing is left to wait for.
local function _craft_done()
	if not (_plan.craft and _purchase and _purchase.state == "bought") or (_craft and _craft.finished) then
		return true
	elseif not _craft then
		_start_craft()
		return false
	end

	local craft = _craft
	local name, op = _plan.craft[craft.index], craft.op
	if not op then
		if craft.item then
			craft.op = _start_craft_op(name, craft.item)
		end
		return false
	elseif op.state == "pending" then
		return false
	elseif op.state == "failed" then
		craft.finished, craft.failure = true, string.format("craft %s failed (%s)", name, op.reason)
		_log(craft.failure)
		return true
	end

	_log(string.format("craft %s%s: %s -> %s", name, op.args, op.before, op.after))
	craft.item, craft.op, craft.index = op.item, nil, craft.index + 1
	craft.finished = _plan.craft[craft.index] == nil
	return craft.finished
end

-- Echoes the equip once it resolved; with equip_bought a bought offer starts it first, after the
-- crafting, so the mission spawns the crafted item; a failed crafting skips it. True once nothing
-- is left to wait for.
local function _equip_done()
	if
		not (_plan.equip_bought and _purchase and _purchase.state == "bought")
		or (_craft and _craft.failure)
		or (_equip and _equip.logged)
	then
		return true
	elseif not _equip then
		_start_equip()
		return false
	elseif _equip.state == "pending" then
		return false
	end

	_equip.logged = true
	if _equip.state == "equipped" then
		_log(string.format("equipped %s in %s", _equip.master_id, _equip.slot))
	else
		_log("equip failed (" .. _equip.reason .. ")")
	end
	return true
end

-- buy_blessing: the blessing rank the mastery view lets the player buy that costs the fewest
-- points; the first in the view's order on equal cost. The view lists the mastery's traits (the
-- weapon family's sticker book sorted by name, mastery_service.lua:659-691) that have a master
-- item; per trait its ranks not "invalid", of which it offers the one after the highest "seen"
-- one at Mastery.get_trait_cost (mastery_view.lua:866-917). That rank can be bought when the cost
-- is within the available points, the rank within the rank the spent points unlocked and not
-- already bought (MasteryView._can_trait_be_acquired, mastery_view.lua:1132-1144).
local function _cheapest_blessing(Mastery, traits, points)
	local MasterItems = require("scripts/backend/master_items")
	local unlocked_rank = Mastery.get_max_blessing_rarity_unlocked_level_by_points_spent(traits)
	local best
	for index, trait in ipairs(traits) do
		local status = trait.trait_status
		if MasterItems.get_item(trait.trait_name) then
			local ranks, highest_seen = {}, 0
			for rank = 1, #status do
				if status[rank] ~= "invalid" then
					ranks[#ranks + 1] = rank
					highest_seen = status[rank] == "seen" and #ranks or highest_seen
				end
			end
			if #ranks > 0 then
				local current = highest_seen > 0 and ranks[highest_seen] or 0
				local next_rank = ranks[math.min(highest_seen + 1, #ranks)]
				local cost = Mastery.get_trait_cost(next_rank)
				if
					cost <= points
					and next_rank <= unlocked_rank
					and current ~= next_rank
					and not (best and best.cost <= cost)
				then
					best = { trait_name = trait.trait_name, rarity = next_rank, index = index, cost = cost }
				end
			end
		end
	end
	return best
end

-- buy_blessing: buys one blessing rank with mastery points as the mastery view does. First the
-- operative's masteries are claimed as the inventory claims them on open
-- (inventory_background_view.lua:3311-3321: get_all_masteries_by_archetype, then
-- MasteryService.check_and_claim_all_masteries_levels, mastery_service.lua:606-653), then read
-- again for the claimed points. The mastery is the first by pattern id that the overview lets the
-- player open (Mastery.is_mastery_unlocked, masteries_overview_view.lua:288,636) with available
-- points (Mastery.get_available_points, mastery.lua:636-643, as masteries_overview_view.lua:263)
-- and a rank to buy; the purchase is the view's on exit, MasteryService.purchase_traits with the
-- view's { trait_name, rarity, index } (mastery_view.lua:835-845,1198-1203), which resolves with the
-- traits the backend refused and reloads the sticker book (mastery_service.lua:443-509). The
-- mastery read afterwards (get_mastery_by_pattern, :419) shows the rank and the points left.
local function _start_blessing()
	local blessing = { state = "pending" }
	_blessing = blessing
	local Mastery = require("scripts/utilities/mastery")
	local mastery_service = Managers.data_service.mastery
	local archetype_name = Managers.player:local_player(1):profile().archetype.name
	local function fail(reason)
		blessing.state, blessing.reason = "failed", reason
	end

	mastery_service
		:get_all_masteries_by_archetype(archetype_name)
		:next(function(masteries_data)
			return mastery_service:check_and_claim_all_masteries_levels(masteries_data)
		end)
		:next(function()
			return mastery_service:get_all_masteries_by_archetype(archetype_name)
		end)
		:next(function(masteries_data)
			local patterns = {}
			for pattern in pairs(masteries_data or {}) do
				patterns[#patterns + 1] = pattern
			end
			table.sort(patterns)
			local first_with_points, points, pattern, trait
			for _, candidate in ipairs(patterns) do
				local mastery_data = masteries_data[candidate]
				local available = Mastery.is_mastery_unlocked(mastery_data)
						and Mastery.get_available_points(mastery_data, mastery_data.traits)
					or 0
				if available > 0 then
					first_with_points = first_with_points or string.format("pattern=%s points=%d", candidate, available)
					trait = _cheapest_blessing(Mastery, mastery_data.traits or {}, available)
					if trait then
						pattern, points = candidate, available
						break
					end
				end
			end
			if not first_with_points then
				return fail("no mastery with available points")
			elseif not trait then
				return fail("no blessing rank within the available points, first " .. first_with_points)
			end

			local purchase = { { trait_name = trait.trait_name, rarity = trait.rarity, index = trait.index } }
			return mastery_service:purchase_traits(pattern, purchase):next(function(failed_traits)
				if #failed_traits > 0 then
					return fail(string.format("purchase of %s rank %d refused", trait.trait_name, trait.rarity))
				end
				return mastery_service:get_mastery_by_pattern(pattern):next(function(mastery_data)
					local bought
					for _, entry in ipairs(mastery_data.traits or {}) do
						bought = bought
							or entry.trait_name == trait.trait_name and entry.trait_status[trait.rarity] == "seen"
					end
					if not bought then
						return fail(
							string.format("%s rank %d not unlocked after the purchase", trait.trait_name, trait.rarity)
						)
					end
					blessing.state = "bought"
					blessing.text = string.format(
						"blessing bought pattern=%s trait=%s rank=%d points=%d->%d",
						pattern,
						trait.trait_name,
						trait.rarity,
						points,
						Mastery.get_available_points(mastery_data, mastery_data.traits)
					)
				end)
			end)
		end)
		:catch(function(error)
			fail(_short_reason(error))
		end)
end

-- Echoes the blessing purchase once it resolved; it starts after the purchase, crafting and
-- equip. True once nothing is left to wait for.
local function _blessing_done()
	if not _plan.buy_blessing or (_blessing and _blessing.logged) then
		return true
	elseif not _blessing then
		_start_blessing()
		return false
	elseif _blessing.state == "pending" then
		return false
	end

	_blessing.logged = true
	if _blessing.state == "bought" then
		_log(_blessing.text)
	else
		_blessing.failure = "buy blessing failed (" .. _blessing.reason .. ")"
		_log(_blessing.failure)
	end
	return true
end

-- equip_bought: the equipped slot of the local player's profile in the mission. profile.loadout
-- holds by slot the item of the profile's loadout_item_ids entry (character.inventory, the gear id)
-- with its master item's fields, name included (profile_utils.lua:83-95,356-379,
-- master_items.lua:186-208).
local function _report_mission_loadout()
	if not (_equip and _equip.state == "equipped") then
		return
	end

	local profile = Managers.player:local_player(1):profile()
	local item = profile.loadout and profile.loadout[_equip.slot]
	_log(
		string.format(
			"mission loadout %s=%s%s",
			_equip.slot,
			tostring(item and item.name or "none"),
			item and item.gear_id == _equip.gear_id and "" or " mismatch"
		)
	)
end

local function _count_keys(map)
	local n = 0
	for _ in pairs(map) do
		n = n + 1
	end
	return n
end

local function _same_tiers(a, b)
	for name, tier in pairs(a) do
		if b[name] ~= tier then
			return false
		end
	end
	return _count_keys(a) == _count_keys(b)
end

-- The class tree's nodes of a profile as the talent builder reads them without a preset
-- (talent_builder_view.lua:113-124: profile.selected_nodes by layout node; filled from the
-- character's vocation.talents, profile_utils.lua:36-48,651-710).
local function _profile_tiers(profile)
	return require(TALENTS.LAYOUT_PARSER_PATH).filter_layout_talents(
		profile,
		"talent_layout_file_path",
		profile.selected_nodes or {}
	)
end

-- talents: the class tree's nodes of the local player's profile in the mission, as the talent
-- builder reads them, against the saved ones.
local function _report_mission_talents()
	if not (_talents and _talents.saved) then
		return
	end

	local profile = Managers.player:local_player(1):profile()
	local shown = _profile_tiers(profile)
	_log(
		string.format(
			"mission talents points=%d/%s nodes=%d%s",
			require(TALENTS.LAYOUT_PARSER_PATH).node_points_spent(_talents.layout, shown),
			tostring(profile.talent_points),
			_count_keys(shown),
			_same_tiers(shown, _talents.tiers) and "" or " mismatch"
		)
	)
end

-- The local player's companion once per mission: CompanionSpawnerExtension.should_have_companion
-- and companion_units (companion_spawner_extension.lua:295-333). The companion can spawn a few
-- frames after the player, so the line waits until one has spawned or MISSION.COMPANION_WAIT_S passed. A
-- player unit without the extension gets no line.
local function _report_mission_companion()
	local unit = _local_player_unit()
	local spawner = unit and ScriptUnit.has_extension(unit, "companion_spawner_system")
	if not spawner then
		_companion_reported = true
		return
	end
	local spawned = #spawner:companion_units()
	if spawned > 0 or _clock - _mission_start_t >= MISSION.COMPANION_WAIT_S then
		_companion_reported = true
		_log(
			string.format(
				"mission companion should_have=%s spawned=%d",
				tostring(spawner:should_have_companion()),
				spawned
			)
		)
	end
end

local function _create_failed(reason)
	_log("operative creation failed (" .. reason .. ")")
	_quit("failed: operative creation failed (" .. reason .. ")")
end

local function _next_create_step(step)
	_create_step, _create_step_t = step, _clock
end

-- The current creation step has not moved on: after MENU.CREATE_STEP_S the creation fails.
local function _create_step_waiting(what)
	if _clock - _create_step_t >= MENU.CREATE_STEP_S then
		_create_failed(string.format("%s after %d s", what, MENU.CREATE_STEP_S))
	end
end

-- Opens the operative creator like the main menu's create button (main_menu_view.lua:789-796):
-- event_create_new_character_start makes StateMainMenu create its CharacterCreate and open the
-- first of _character_create_state_views, class_selection_view (state_main_menu.lua:144-146,
-- :249-266). Without any operative StateMainMenu opens it by itself (:43-51), so open_creator is false.
local function _start_create(open_creator)
	-- After the creation the game leaves the main menu by itself; it cannot start SoloPlay there.
	if _plan.stop_at == "mission" then
		_quit("failed: create_operative needs stop_at main_menu, hub or hub_mission")
		return
	end

	_log("creating operative archetype=" .. _plan.create_operative)
	_next_create_step("class_selection")
	if open_creator then
		Managers.event:trigger("event_create_new_character_start")
	end
end

-- Walks the creator's views as their continue buttons do, setting the CharacterCreate state each
-- view sets:
-- class_selection: picks the archetype as ClassSelectionView._on_archetype_pressed does
--   (class_selection_view.lua:588-598, CharacterCreate.archetype_options character_create.lua:1084;
--   the view's CharacterCreate is its context's, :28) and starts the view's ownership check,
--   DLCUtils.is_archetype_available (:648, dlc_utils.lua:50-75). On Steam that asks Steam.is_subscribed
--   for the archetype's DLC (dlc_manager.lua:82-118, account_manager_steam.lua:71-75).
-- ownership: an archetype the account does not own fails the creation where the view's continue would
--   open the store instead (:657-691). Otherwise the archetype is set (set_archetype character_create.lua:915)
--   and event_create_new_character_continue opens character_appearance_view (state_main_menu.lua:148-150,
--   :321-323, :400-427). The DLC reconciliation of the view's continue (:216-259) is skipped.
-- appearance: the view randomizes appearance preset and personality and resets the backstory as it
--   enters (character_appearance_view.lua:81-213; _pages and the cleared _character_create_promise
--   mark that done, :110,171). The name is set as the name input does (character_create.lua:1271-1283,
--   companion name only for an archetype with a companion). The final popup (character_appearance_view.lua:
--   3028-3088 at 7c172513) always offers the prologue and offers the skip only when the account completed
--   onboarding and the archetype allows it (no disable_prologue_skip, cryptic_archetype.lua:34). The
--   autopilot takes the skip when offered, else the prologue; both upload (state_main_menu.lua:321-331,
--   CharacterCreate.upload_profile character_create.lua:1502-1569).
-- upload: StateMainMenu.update hands the result to _on_profile_create_completed (state_main_menu.lua:537-546),
--   read here through completed/failed (character_create.lua:1494-1500). That selects the new operative,
--   skips the onboarding story if asked and starts the game or the onboarding's next chapter
--   (:333-386, _start_game_or_onboarding :156-174).
-- leaving: on_game_state_changed takes over once StateMainMenu exits.
local function _run_create()
	if _create_step == "class_selection" then
		local view = _view_active("class_selection_view") and Managers.ui:view_instance("class_selection_view")
		if not view then
			_create_step_waiting("class selection not open")
			return
		end

		local character_create = view._character_create
		local archetype
		for _, option in ipairs(character_create:archetype_options()) do
			if option.name == _plan.create_operative then
				archetype = option
			end
		end
		if not archetype then
			_create_failed("archetype " .. _plan.create_operative .. " not offered")
			return
		end

		local ownership = { state = "pending", archetype = archetype }
		_ownership, _character_create = ownership, character_create
		require("scripts/utilities/dlc_utils")
			.is_archetype_available(archetype)
			:next(function(result)
				ownership.state = result.available and "owned" or "not_owned"
			end)
			:catch(function(rejection)
				ownership.state, ownership.reason = "failed", _short_reason(rejection.error)
			end)
		_next_create_step("ownership")
	elseif _create_step == "ownership" then
		if _ownership.state == "pending" then
			_create_step_waiting("no ownership result")
			return
		elseif _ownership.state == "failed" then
			_create_failed("ownership check failed (" .. _ownership.reason .. ")")
			return
		elseif _ownership.state == "not_owned" then
			_create_failed("archetype " .. _plan.create_operative .. " not owned")
			return
		end

		_character_create:set_archetype(_ownership.archetype)
		_next_create_step("appearance")
		Managers.event:trigger("event_create_new_character_continue")
	elseif _create_step == "appearance" then
		local view = _view_active("character_appearance_view")
			and Managers.ui:view_instance("character_appearance_view")
		if not (view and view._pages and not view._character_create_promise) then
			_create_step_waiting("appearance not ready")
			return
		end

		_character_create:set_name(MENU.OPERATIVE_NAME)
		_character_create:set_companion_name(MENU.OPERATIVE_NAME)
		local skip = Managers.data_service.account:has_completed_onboarding()
			and not _ownership.archetype.disable_prologue_skip
		_log("finishing the creator with " .. (skip and "the prologue skipped" or "the prologue"))
		_next_create_step("upload")
		Managers.event:trigger("event_create_new_character_continue", skip == true)
	elseif _create_step == "upload" then
		if not _character_create:completed() then
			_create_step_waiting("no upload result")
			return
		elseif _character_create:failed() then
			_create_failed("upload rejected")
			return
		end

		_log("created operative archetype=" .. _plan.create_operative)
		_next_create_step("leaving")
	elseif _create_step == "leaving" then
		_create_step_waiting("main menu not left")
	end
end

-- Use the shown popup's button callback, which also closes it. Match both FullSolo
-- import labels and the title so unrelated warnings never consume the script's choices.
do
	local index = 1
	function _board.answer_import()
		local elements = Managers.ui._ui_constant_elements
		local handler = elements and elements:element("ConstantElementPopupHandler")
		local popup = handler and handler:active_popup()
		if not popup or popup.closing then
			return
		end

		local data = popup.data
		local title, options = data.title_text_unlocalized, data.options
		if
			not title
			or not (title == "Import your account's online changes?" or title:match("^Import .+'s online progress%?$"))
			or not options
			or #options ~= 2
			or options[1].text ~= "Import"
			or options[2].text ~= "Keep offline"
		then
			return
		end

		local choice = _plan.import_choices[index]
		local widget = handler._content_widgets[choice == "import" and 1 or 2]
		if not widget or widget.content.hotspot.disabled then
			return
		end

		_log(string.format("offline import choice %d: %s", index, choice))
		index = index + 1
		handler:trigger_widget_callback(widget)
		if index > #_plan.import_choices then
			_quit("offline import choices answered")
		end
	end
end

local function _drive_menus()
	if _view_active("title_view") then
		-- A save without an accepted EULA gets the game's EULA popup during StateTitle's
		-- legal_verification when Steam is not connected (state_title.lua:171-176,270-328). The
		-- autopilot accepts it as a press on its accept button does (ConstantElementPopupHandler.
		-- _cb_on_button_pressed constant_element_popup_handler.lua:362-376 with no input widgets:
		-- the option's callback, then, as it closes on press, closing and event_remove_ui_popup;
		-- the popups are UIManager.active_popups, { id, data } ui_manager.lua:1468-1503). The
		-- callback saves the acceptance and verifies again (state_title.lua:293-304). Never declines.
		if _title_state() == "legal_verification" then
			for _, popup in ipairs(Managers.ui:active_popups()) do
				if popup.data.title_text == "loc_eula_title" and not popup.closing then
					for _, option in ipairs(popup.data.options) do
						if option.text == "loc_privacy_policy_accept_eula_button_label" then
							_log("EULA accepted")
							option.callback()
							popup.closing = true
							Managers.event:trigger("event_remove_ui_popup", popup.id)
							break
						end
					end
				end
			end
			return
		elseif not _menu_action_due() or _title_state() ~= "idle" then
			return
		end

		_last_menu_action_t = _clock
		_log("continuing past the title screen")
		Managers.event:trigger("event_state_title_continue")
	elseif _plan.import_choices then
		if _view_active("main_menu_view") then
			_board.answer_import()
		end
	elseif _plan.create_operative and not _create_step and _view_active("class_selection_view") then
		_start_create(false)
	elseif _main_menu_settled() then
		if not _operative_reported then
			_report_operative()
			_start_state_report()
		end
		if not _state_report_done() then
			return
		end
		if _plan.create_operative and not _create_step then
			_start_create(true)
			return
		end
		if _plan.select_archetype and not _operative_selected then
			-- The continue waits MENU.RETRY_S, so the new operative's narrative loads first.
			_last_menu_action_t = _clock
			_select_operative()
			return
		elseif _selection and _selection.state == "pending" then
			return
		elseif _selection and _selection.state == "failed" then
			_quit("failed: select archetype failed (" .. _selection.reason .. ")")
			return
		end
		-- stop_at=hub|hub_mission buys in the hub instead (_run_hub).
		if _plan.buy_offer and not _purchase and not HUB.STOPS[_plan.stop_at] then
			_start_purchase()
			return
		end
		if not _purchase_done() or not _equip_done() then
			return
		end
		if _plan.stop_at == "main_menu" then
			if _selection_write == "pending" then
				return
			elseif _selection_write then
				_log("selection write " .. (_selection_write == "ok" and "succeeded" or "failed"))
			end
			_log("reached the main menu")
			if _purchase and _purchase.state == "failed" then
				_quit("failed: " .. _purchase_failure())
			elseif _equip and _equip.state == "failed" then
				_quit("failed: equip failed (" .. _equip.reason .. ")")
			elseif _selection_write == "failed" then
				_quit("failed: selection write rejected")
			else
				_quit("reached main menu")
			end
			return
		end
		if not _menu_action_due() then
			return
		end

		_last_menu_action_t = _clock
		if HUB.STOPS[_plan.stop_at] then
			-- Continue like the main menu's Play button: with no session, StateMainMenu.update then
			-- calls find_available_session (state_main_menu.lua:565-580).
			_hub_phase = "launching"
			_log("continuing to the hub")
			Managers.event:trigger("event_state_main_menu_continue")
			return
		end

		local solo_play = get_mod("SoloPlay")
		if not (solo_play and solo_play.start_game) then
			_quit("failed: SoloPlay is not loaded")
			return
		end

		-- SoloPlay's StateMainMenu hook boots the mode's session once the menu continues (SoloPlay.lua:359-393).
		_log(
			string.format(
				"starting the SoloPlay %s from the main menu",
				_plan.soloplay_mode == "expedition" and "expedition" or "mission"
			)
		)
		solo_play.start_game(_plan.soloplay_mode)
	end
end

local function _make_player_invulnerable()
	_invulnerable_applied = true
	local player_unit = _local_player_unit()
	local health_extension = player_unit and ScriptUnit.has_extension(player_unit, "health_system")
	if not health_extension then
		_log("could not make the player invulnerable (no live player unit)")
		return
	end

	health_extension:set_invulnerable(true)
	_log("player is invulnerable")
end

-- Testify's run-through makes every player, bots included, invulnerable and unkillable
-- (player_manager_testify.lua:33-52); invulnerable blocks damage, unkillable keeps health above zero
-- (player_unit_health_extension.lua:381-387). Called every update, so respawned bots get both too.
local function _protect_players()
	for _, player in pairs(Managers.player:players()) do
		local player_unit = player.player_unit
		if player:unit_is_alive() and not _protected_units[player_unit] then
			local health_extension = ScriptUnit.has_extension(player_unit, "health_system")
			if health_extension then
				_protected_units[player_unit] = true
				health_extension:set_invulnerable(true)
				health_extension:set_unkillable(true)
				_log((player:is_human_controlled() and "player" or "bot") .. " is invulnerable and unkillable")
			end
		end
	end
end

local function _mission_elapsed_s()
	if not _mission_start_t or _mission_ended then
		return nil
	end

	local elapsed = _clock - _mission_start_t - MISSION.SETTLE_S
	return elapsed >= 0 and elapsed or nil
end

-- Objective log for mission_end=run_through. start_mission_objective returns the objective only
-- when it really starts (mission_objective_system.lua:199-248); end_mission_objective ignores names
-- that are not active (:332-341), so the hook asks active_objective (:523) first.
local function _hook_objectives(MissionObjectiveSystem)
	mod:hook(MissionObjectiveSystem, "start_mission_objective", function(func, self, objective_name, ...)
		local objective = func(self, objective_name, ...)
		if objective and not _finished then
			_objectives[#_objectives + 1] = { objective = objective, system = self, started_t = _clock }
			_log("objective started " .. objective_name)
		end
		return objective
	end)
	mod:hook(MissionObjectiveSystem, "end_mission_objective", function(func, self, objective_name, group_id)
		local objective = self:active_objective(objective_name, group_id)
		-- The engine deletes the objective when it ends. Read its kind while it is still active.
		-- Hidden objectives (penance trackers) never show on the HUD and do not count.
		local main_opening = objective
			and _run_through_t
			and _plan.mission_end == "opening"
			and not objective:is_side_mission()
			and objective:use_hud()
		func(self, objective_name, group_id)
		if not objective or _finished then
			return
		end

		local pushed = false
		for i, record in ipairs(_objectives) do
			if record.objective == objective then
				pushed = record.pushed_t ~= nil
				table.remove(_objectives, i)
				break
			end
		end
		_log(string.format("objective ended %s (%s)", objective_name, pushed and "autopilot" or "flow"))
		_run_extras.objective_ended(objective_name, pushed, main_opening)
	end)
end

local function _has_open_objective()
	for _, record in ipairs(_objectives) do
		if not record.objective:is_side_mission() then
			return true
		end
	end
	return false
end

-- Moves the oldest main objective on that has made no progress for MISSION.OBJECTIVE_STALL_S into the
-- run-through (or since the last push or autopilot action; record.progress_t, kept by
-- _run_extras.step) the way the game finishes its type. Objectives driven by an event
-- synchronizer end through stage_done (mission_objective_base.lua:196-214): earlier stages start the
-- next one, the last one fires the synchronizer's lua_event_finished flow event
-- (event_synchronizer_base_extension.lua:65-76), whose level flow ends the objective. Other types
-- (goal, plain timed) and a synchronizer objective whose flow did not react end directly through
-- end_mission_objective, as the flow callback does (mission_objective_system.lua:1135-1139).
local function _push_stalled_objective()
	for _, record in ipairs(_objectives) do
		local objective = record.objective
		local since = math.max(record.pushed_t or record.started_t, _run_through_t, record.progress_t or 0)
		if not objective:is_side_mission() and _clock - since >= MISSION.OBJECTIVE_STALL_S then
			record.pushed_t = _clock
			local name = objective:name()
			if objective:synchronizer_extension() and not record.finish_sent then
				local stage, stage_count = objective:stage(), objective:stage_count()
				record.finish_sent = stage >= stage_count
				_log(string.format("finishing stage %d/%d of stalled objective %s", stage, stage_count, name))
				objective:stage_done()
				-- The push's own stage change is no progress of the objective.
				record.progress = objective:stage() + objective:progression()
			else
				_log("ending stalled objective " .. name)
				record.system:end_mission_objective(name, objective:group_id())
			end
			return
		end
	end
end

local function _start_run_through()
	-- Game modules; DMF mods share the game's require.
	MainPathQueries = MainPathQueries or require("scripts/utilities/main_path_queries")
	PlayerMovement = PlayerMovement or require("scripts/utilities/player_movement")
	Attack = Attack or require("scripts/utilities/attack/attack")
	DamageProfileTemplates = DamageProfileTemplates or require("scripts/settings/damage/damage_profile_templates")
	PlayerUnitStatus = PlayerUnitStatus or require("scripts/utilities/attack/player_unit_status")
	_run_through_t = _clock
	_path_distance = 0
	_path_total = MainPathQueries.is_main_path_registered() and MainPathQueries.total_path_distance() or 0
	_protect_players()
	_log(string.format("running through the mission (main path %d)", math.floor(_path_total)))
	if _path_total <= 0 then
		_path_end_t = _clock
		_log("no main path to run")
	end
end

-- Materials the mission registered (PickupSystem.get_collected_materials, pickup_system.lua:1215;
-- register_material_collected counts per type and size, :1084-1096).
local function _log_mission_materials()
	local collected = Managers.state.extension:system("pickup_system"):get_collected_materials()
	local function total(sizes)
		return sizes and (sizes.small or 0) + (sizes.large or 0) or 0
	end
	_log(
		string.format(
			"mission materials plasteel=%d diamantine=%d",
			total(collected.plasteel),
			total(collected.diamantine)
		)
	)
end

-- mission_end=run_through work beside the path: objective interactions, objective zones, material
-- pickups near the player, with kill_enemies and side_pickups the player's kills and the side
-- mission's pickups, and the run's summary. _run_extras.step() returns true while the player
-- is held at an objective, so the path waits. The helpers stay in the block: the main chunk is at
-- Lua's limit of 200 locals.
do
	-- The autopilot's own distances and waits; the game has no such rule.
	local MATERIAL_RADIUS_SQ = 20 * 20 -- material pickups this close to the player are collected
	local INTERACT_RADIUS_SQ = 25 * 25 -- objective interactables this close are used
	local SCAN_INTERVAL_S = 1 -- between looks for pickups, interactables and zones
	local INTERACT_DELAY_S = 1 -- the player stands at an interactable this long before using it
	local ZONE_TELEPORT_S = 5 -- the player is put back into an active capture zone this often
	local KILL_RADIUS_SQ = 30 * 30 -- kill_enemies: minions this close to the player are killed
	-- kill_enemies alternates the attack type, so the kills count for melee and ranged tasks alike.
	local KILL_ATTACK_TYPES = { "melee", "ranged" }
	-- Interactions that move objectives on (interaction_templates.lua), used while a main objective
	-- is open. decoding is not used as an interaction: its stop starts the decode minigame that waits
	-- for the player's input (decoding_interaction.lua:11-31); the autopilot solves the minigame
	-- instead (decode_start). Left out: moveable_platform, which needs the pressed button's actor
	-- node (moveable_platform_interaction.lua:42-52), scanning, which only the auspex does, and every
	-- pickup, vendor, rescue, side mission and penance collectible interaction.
	local OBJECTIVE_INTERACTIONS = {
		default = true,
		door_control_panel = true,
		setup_decoding = true,
		decoding = true,
		servo_skull = true,
		servo_skull_activator = true,
		setup_breach_charge = true,
		luggable = true,
		luggable_socket = true,
		objective_pickup = true,
		objective_pickup_hold = true,
		objective_pickup_hidden_hold = true,
	}
	-- Used wherever they are: the servo skull flies its spline away from the zone
	-- (mission_objective_zone_synchronizer_extension.lua:115-160), a carried luggable's socket
	-- may lie far from where it was picked up, and the decoder that stalls is any placed device of
	-- the event, wherever the path has gone since (decoder_synchronizer_extension.lua:165-198,270-299).
	-- Their interactor conditions pass only when the skull waits for the confirmation
	-- (servo_skull_interaction.lua:47-61), the socket takes the carried luggable
	-- (luggable_socket_interaction.lua:8-24) or the device waits for its restart
	-- (decoding_interaction.lua:40-54, decoder_device_extension.lua:292-306).
	local ANYWHERE = { servo_skull = true, luggable_socket = true, decoding = true }
	-- Material pickups by pickup name (settings/pickup/pickups/consumable/{small,large}_{metal,platinum}_pickup.lua:
	-- their on_pickup_func registers plasteel or diamantine).
	local MATERIAL_PICKUPS = {
		small_metal = "plasteel",
		large_metal = "plasteel",
		small_platinum = "diamantine",
		large_platinum = "diamantine",
	}
	local MATERIAL_ORDER = { "plasteel", "diamantine" }
	local Component, NavQueries, Pickups, MinigameSettings, HackDurations, Breed
	-- flow and autopilot: objective names in the order they ended; materials: pickups by
	-- "<type> <size>"; used: units the autopilot went to, with the interaction type it went for (true
	-- for a visit); pending: { unit, extension,
	-- interaction_type, objective, t } the player stands at; zone: the capture zone held in;
	-- scan_t, zone_t, holding: the last look, the last zone teleport and whether it held the player;
	-- decode: the minigame being solved, { unit, minigame, minigame_type, objective, done_t };
	-- side: side mission pickups collected by name; kills: kills by attack type, the bosses killed
	-- and the attacks that left their target alive.
	local state

	local function reset()
		state = {
			flow = {},
			autopilot = {},
			materials = {},
			used = {},
			side = {},
			kills = { melee = 0, ranged = 0, bosses = {}, missed = 0 },
		}
	end
	reset()

	-- Collects the plasteel and diamantine pickups within MATERIAL_RADIUS_SQ of the player the way
	-- a successful pickup interaction does (pickup_interaction.lua:8-31): the pickup's
	-- on_pickup_func, then despawn_pickup (pickup_system.lua:1024-1054). The pickup name is the
	-- unit's "pickup_type" data (pickup_unit_template.lua:48), looked up in Pickups.by_name
	-- (pickups.lua:88-92); its size is the name's prefix (small_metal, large_platinum). The list is
	-- PickupSystem._spawned_pickups (pickup_system.lua:40, :998), read before despawn_pickup removes
	-- from it.
	local function collect_materials(player_unit, position)
		local pickup_system = Managers.state.extension:system("pickup_system")
		local units = {}
		for _, unit in ipairs(pickup_system._spawned_pickups) do
			if
				MATERIAL_PICKUPS[Unit.get_data(unit, "pickup_type")]
				and Vector3.distance_squared(Unit.world_position(unit, 1), position) <= MATERIAL_RADIUS_SQ
			then
				units[#units + 1] = unit
			end
		end

		-- The gameplay time GameplayStateRun.update reads (gameplay_state_run.lua:90).
		local t = Managers.time:time("gameplay")
		for _, unit in ipairs(units) do
			local pickup_name = Unit.get_data(unit, "pickup_type")
			local key = MATERIAL_PICKUPS[pickup_name] .. " " .. pickup_name:match("^(%a+)_")
			local pickup_data = Pickups.by_name[pickup_name]
			pickup_data.on_pickup_func(unit, player_unit, pickup_data, t)
			pickup_system:despawn_pickup(unit)
			state.materials[key] = (state.materials[key] or 0) + 1
			_log(string.format("collected %s at path %d", key, math.floor(_path_distance)))
		end
	end

	-- side_pickups: collects the pickups of the side mission's collect group (grimoire, tome and the
	-- relic consumable, group side_mission_collect in settings/pickup/pickups/side_mission/) wherever
	-- they lie, as their pickup interaction does: on_pickup_func, which adds to the side objective's
	-- progression (grimoire_pickup.lua:15-27; grimoire_carried and scriptures_carried follow it,
	-- mission_objective_side.lua:43-48, stat_definitions.lua:3545-3606), then despawn_pickup. A
	-- grimoire or tome does not go into the player's pocketable slot (pocketable_interaction.lua:
	-- 22-30), so several count at once. A pickup waits until its objective is active
	-- (is_current_active_objective, mission_objective_system.lua:528-536), since on_pickup_func
	-- adds nothing before.
	local function collect_side_pickups(player_unit)
		local pickup_system = Managers.state.extension:system("pickup_system")
		local objective_system = Managers.state.extension:system("mission_objective_system")
		local units = {}
		for _, unit in ipairs(pickup_system._spawned_pickups) do
			local pickup_data = Pickups.by_name[Unit.get_data(unit, "pickup_type")]
			if
				pickup_data
				and pickup_data.group == "side_mission_collect"
				and objective_system:is_current_active_objective(
					ScriptUnit.extension(unit, "mission_objective_target_system"):objective_name()
				)
			then
				units[#units + 1] = unit
			end
		end

		local t = Managers.time:time("gameplay")
		for _, unit in ipairs(units) do
			local pickup_name = Unit.get_data(unit, "pickup_type")
			local pickup_data = Pickups.by_name[pickup_name]
			pickup_data.on_pickup_func(unit, player_unit, pickup_data, t)
			pickup_system:despawn_pickup(unit)
			state.side[pickup_name] = (state.side[pickup_name] or 0) + 1
			_log(string.format("collected side mission %s at path %d", pickup_name, math.floor(_path_distance)))
		end
	end

	-- kill_enemies: kills the live minions of the player's enemy sides within KILL_RADIUS_SQ as the
	-- player's own hit would: Attack.execute with the player's unit as attacking_unit and an
	-- attack_type (attack.lua:45-84,92-187). Its _record_stats records hook_kill for the player who
	-- owns that unit, which the team_<faction>_killed_with_<attack type> stats count (attack.lua:
	-- 808-887, stat_definitions.lua:523-535,624-678), and hook_boss_died for a boss
	-- (session_boss_kills :1052-1060). The enemies are the relation units of the player's side
	-- (side.lua:184-199,281-283; side_by_unit side_system.lua:228-246), copied first: a death takes
	-- the unit off that list.
	local function kill_enemies(player_unit, position)
		Attack = Attack or require("scripts/utilities/attack/attack")
		DamageProfileTemplates = DamageProfileTemplates or require("scripts/settings/damage/damage_profile_templates")
		Breed = Breed or require("scripts/utilities/breed")
		local side = Managers.state.extension:system("side_system").side_by_unit[player_unit]
		local targets = {}
		for _, unit in ipairs(side and side:relation_units("enemy") or {}) do
			local unit_data_extension = HEALTH_ALIVE[unit] and ScriptUnit.has_extension(unit, "unit_data_system")
			local breed = unit_data_extension and unit_data_extension:breed()
			if
				Breed.is_minion(breed)
				and Vector3.distance_squared(Unit.world_position(unit, 1), position) <= KILL_RADIUS_SQ
			then
				targets[#targets + 1] = { unit = unit, breed = breed }
			end
		end

		local kills = state.kills
		for _, target in ipairs(targets) do
			local attack_type = KILL_ATTACK_TYPES[(kills.melee + kills.ranged) % 2 + 1]
			-- The attack result (attack.lua:446): attack_results.died for a kill (attack_settings.lua:5).
			local _, result = Attack.execute(
				target.unit,
				DamageProfileTemplates.default,
				"instakill",
				true,
				"hit_world_position",
				Unit.world_position(target.unit, 1),
				"attacking_unit",
				player_unit,
				"attack_type",
				attack_type
			)
			if result == "died" then
				kills[attack_type] = kills[attack_type] + 1
				if target.breed.is_boss then
					kills.bosses[#kills.bosses + 1] = target.breed.name
					_log(string.format("killed boss %s (%s)", target.breed.name, attack_type))
				end
			else
				kills.missed = kills.missed + 1
			end
		end
	end

	-- Puts the player at the unit: on the nav mesh below or above it when there is one
	-- (nav_queries.lua:7-26, Managers.state.nav_mesh:nav_world nav_mesh_manager.lua:600), 0.5 up,
	-- through the game mode's physics-safe teleport (player_movement.lua:5-9).
	local function teleport_to(unit)
		PlayerMovement = PlayerMovement or require("scripts/utilities/player_movement")
		local position = Unit.world_position(unit, 1)
		local target = NavQueries.position_on_mesh(Managers.state.nav_mesh:nav_world(), position, 2, 2) or position
		target.z = target.z + 0.5
		PlayerMovement.teleport(Managers.player:local_player(1), target)
	end

	-- Uses the target with the local player as InteractorExtension._check_current_state does once
	-- the interact input is pressed and the interaction's time is up (interactor_extension.lua:
	-- 290-397), in one call and without the input: interaction:start, the interactee's started and
	-- the component's interaction_started event, then interaction:stop with success, the
	-- interactee's stopped (its success flow events, event_on_interaction_success and only_once,
	-- interactee_extension.lua:634-707) and interaction_success (Component.event component.lua:85).
	-- The interactions read only target_unit and target_actor_node_index from the component they
	-- get (interactions/*.lua), so a plain table stands in for the player's networked interaction
	-- component, which stays waiting_to_interact and never puts the player in the interacting
	-- character state (player_character_state_walking.lua:150-153). As the server: SoloPlay hosts
	-- the mission locally. Interactions that equip a device in start (setup_decoding,
	-- servo_skull_activator, setup_breach_charge) leave it in slot_device unwielded; the next such
	-- start unequips it first (base_interaction.lua:100-108).
	local function interact(player_unit, target, interactee_extension)
		local interaction_type = interactee_extension:interaction_type()
		local interactor_extension = ScriptUnit.extension(player_unit, "interactor_system")
		-- The interactee's and the interaction's conditions (interactor_extension.lua:753-787).
		if not interactor_extension:can_interact(target, interaction_type) then
			return false
		end

		local interaction = interactor_extension:interaction(interaction_type)
		local context = { target_unit = target, target_actor_node_index = 0 }
		local world = Unit.world(player_unit)
		local t = Managers.time:time("gameplay")
		if interaction:start(world, player_unit, context, t, true) == false then
			return false
		end

		interactee_extension:started(player_unit)
		Component.event(target, "interaction_started", interaction_type, player_unit)
		interaction:stop(world, player_unit, context, t, "success", true)
		interactee_extension:stopped("success", player_unit)
		Component.event(target, "interaction_success", interaction_type, player_unit)
		return true
	end

	-- Solves the stalled decoder's minigame the way the game's automatic hack does, the cryptic's
	-- servo skull (bt_hack_decode_action.lua:97-108 with the skull's hacking_minigame_duration,
	-- minigame_time :208-214, companion_servo_skull_settings.lua:31-38): automatic_minigame_set_up,
	-- then start for the local player as the server (minigame_base.lua:56-70). decode_step finishes it.
	local function decode_start(player_unit, pending)
		local minigame_extension = ScriptUnit.has_extension(pending.unit, "minigame_system")
		if not (minigame_extension and pending.extension:can_interact(player_unit)) then
			_log("could not decode for " .. pending.objective)
			return
		end

		MinigameSettings = MinigameSettings or require("scripts/settings/minigame/minigame_settings")
		HackDurations = HackDurations
			or require("scripts/settings/companion/companion_servo_skull_settings").hacking_minigame_duration
		local minigame_type = minigame_extension:minigame_type()
		local duration = HackDurations[minigame_type] or HackDurations.default
		local minigame = minigame_extension:minigame()
		minigame:automatic_minigame_set_up(duration)
		minigame:start(Managers.player:local_player(1), true)
		state.decode = {
			unit = pending.unit,
			minigame = minigame,
			minigame_type = minigame_type,
			objective = pending.objective,
			done_t = _clock + duration,
		}
		_log(string.format("decoding %s for %s (%d s)", minigame_type, pending.objective, duration))
	end

	-- The automatic hack's end (bt_hack_decode_action.lua:123-156): once its time is up a minigame
	-- that completes manually is set complete; a completed one is stopped as automatic. The device's
	-- server update then sees the completed minigame and unblocks the decoding
	-- (decoder_device_extension.lua:74-88). A minigame still open MISSION.OBJECTIVE_STALL_S past
	-- its time is stopped as the hack's leave does (:181-188) and left to the stall push.
	local function decode_step()
		local decode = state.decode
		local minigame = decode.minigame
		local due = _clock >= decode.done_t
		if due and minigame:automatic_minigame_complete_manually() then
			minigame:set_state(MinigameSettings.game_states.complete)
		end
		local solved = minigame:is_completed()
		if not solved and not (due and _clock - decode.done_t >= MISSION.OBJECTIVE_STALL_S) then
			return
		end

		state.decode = nil
		minigame:stop(true)
		minigame:automatic_minigame_on_stop()
		if solved then
			-- The device stalls again later in the event.
			state.used[decode.unit] = nil
			_log(string.format("decode solved %s for %s", decode.minigame_type, decode.objective))
		else
			_log(string.format("decode abandoned %s for %s", decode.minigame_type, decode.objective))
		end
	end

	-- Banks the zone's selected scannables that are still active as the auspex's scan confirm does
	-- (action_scan_confirm.lua:114-139): the zone's set_scanned (mission_objective_zone_scan_extension.lua:
	-- 108-136; the last one finishes the zone or calls the servo skull back), then the scannable's
	-- marker goes. Returns whether one was banked.
	local function scan(zone, objective_name)
		local scanned = false
		for _, unit in ipairs(zone:selected_scannable_units() or {}) do
			local scannable_extension = ScriptUnit.has_extension(unit, "mission_objective_zone_scannable_system")
			if scannable_extension and scannable_extension:is_active() then
				_log("scanning an objective unit for " .. objective_name)
				zone:set_scanned(scannable_extension, Managers.player:local_player(1))
				local target_extension = ScriptUnit.has_extension(unit, "mission_objective_target_system")
				if target_extension then
					target_extension:remove_unit_marker()
				end
				scanned = true
			end
		end
		return scanned
	end

	-- The nearest unit to go to for the open main objectives: an interactable the player can use now,
	-- from the objectives' own units (objective_units, mission_objective_base.lua:362-374,418) or the
	-- level's interactees (ExtensionSystemBase.unit_to_extension_map extension_system_base.lua:90)
	-- with an OBJECTIVE_INTERACTIONS type within INTERACT_RADIUS_SQ (ANYWHERE types at any distance);
	-- failing that, an objective unit without interaction, which the player visits once so that the
	-- level's volumes around it see the player. Scannables are left to scan. A unit is skipped only
	-- for the interaction it was used for: a placed decoder turns its setup_decoding into decoding
	-- (decoder_device_extension.lua:161-185), which it offers once the event stalls it (:204-220,300-306).
	local function choose(records, player_unit, position, objective_only)
		local interactor_extension = ScriptUnit.extension(player_unit, "interactor_system")
		local best, best_distance, visit, visit_distance
		local function consider(unit, extension, record)
			local distance = Vector3.distance_squared(Unit.world_position(unit, 1), position)
			if extension and (not best or distance < best_distance) then
				best, best_distance = { unit = unit, extension = extension, record = record }, distance
			elseif not extension and (not visit or distance < visit_distance) then
				visit, visit_distance = { unit = unit, record = record }, distance
			end
		end

		for _, record in ipairs(records) do
			for unit in pairs(record.objective:objective_units()) do
				local extension = ScriptUnit.has_extension(unit, "interactee_system")
				local interaction_type = extension and extension:interaction_type()
				if state.used[unit] ~= (interaction_type or true) then
					if not extension then
						if not ScriptUnit.has_extension(unit, "mission_objective_zone_scannable_system") then
							consider(unit, nil, record)
						end
					elseif interactor_extension:can_interact(unit, interaction_type) then
						consider(unit, extension, record)
					end
				end
			end
		end
		if objective_only then
			return best and (not visit or best_distance <= visit_distance) and best or visit
		end
		local interactees = Managers.state.extension:system("interactee_system"):unit_to_extension_map()
		for unit, extension in pairs(interactees) do
			local interaction_type = extension:interaction_type()
			-- StyLua keeps the parenthesised reach check on one line past 120 columns.
			-- stylua: ignore
			if
				OBJECTIVE_INTERACTIONS[interaction_type]
				and state.used[unit] ~= interaction_type
				and (
					ANYWHERE[interaction_type]
					or Vector3.distance_squared(Unit.world_position(unit, 1), position) <= INTERACT_RADIUS_SQ
				)
				and interactor_extension:can_interact(unit, interaction_type)
			then
				consider(unit, extension, records[1])
			end
		end
		return best or visit
	end

	-- An autopilot action restarts the stall wait of every open main objective.
	local function acted(records)
		for _, record in ipairs(records) do
			record.progress_t = _clock
		end
	end

	local function step(only_objective)
		local player_unit = _local_player_unit()
		if not player_unit then
			return false
		end

		-- Game modules; DMF mods share the game's require.
		Component = Component or require("scripts/utilities/component")
		NavQueries = NavQueries or require("scripts/utilities/nav_queries")
		Pickups = Pickups or require("scripts/settings/pickup/pickups")
		Breed = Breed or require("scripts/utilities/breed")
		local records = {}
		if only_objective then
			records[1] = { objective = only_objective }
		end
		for _, record in ipairs(_objectives) do
			local objective = record.objective
			if not only_objective and not objective:is_side_mission() then
				records[#records + 1] = record
				-- Stage and progression (mission_objective_base.lua:478,490): a capture zone's timer,
				-- a timed objective's clock and banked scans all move them.
				local progress = objective:stage() + objective:progression()
				if progress ~= record.progress then
					record.progress, record.progress_t = progress, _clock
				end
			end
		end

		if state.decode then
			-- Solving is acting: the stall wait restarts while the minigame runs.
			acted(records)
			decode_step()
			return true
		end
		local pending = state.pending
		if pending then
			if _clock - pending.t < INTERACT_DELAY_S then
				return true
			end

			state.pending = nil
			acted(records)
			if pending.interaction_type == "decoding" then
				decode_start(player_unit, pending)
			elseif pending.extension then
				local used = interact(player_unit, pending.unit, pending.extension)
				_log(
					string.format(
						"%s %s for %s",
						used and "used" or "could not use",
						pending.interaction_type,
						pending.objective
					)
				)
			end
			return true
		end
		if state.scan_t and _clock - state.scan_t < SCAN_INTERVAL_S then
			return state.holding
		end

		state.scan_t, state.holding = _clock, false
		if only_objective and state.horde_target then
			return true
		end
		local position = Unit.world_position(player_unit, 1)
		if not only_objective then
			collect_materials(player_unit, position)
			if _plan.side_pickups then
				collect_side_pickups(player_unit)
			end
			if _plan.kill_enemies then
				kill_enemies(player_unit, position)
			end
		end
		if #records == 0 then
			return false
		end

		-- The active zone of each open main objective (MissionObjectiveZoneSystem.current_active_zone
		-- mission_objective_zone_system.lua:227-239). A capture zone counts the human players inside
		-- its volume (mission_objective_zone_capture_extension.lua:344-386), so the player stands in
		-- it, at the zone unit, until the zone ends; the objective's progression is its timer.
		local zone_system = Managers.state.extension:system("mission_objective_zone_system")
		for _, record in ipairs(records) do
			local objective = record.objective
			local zone = zone_system:current_active_zone(objective:name(), objective:group_id())
			if zone and zone:is_capture_zone() then
				if state.zone ~= zone or _clock - state.zone_t >= ZONE_TELEPORT_S then
					if state.zone ~= zone then
						_log("entering the capture zone of " .. objective:name())
					end
					state.zone, state.zone_t = zone, _clock
					teleport_to(zone:unit())
				end
				state.holding = true
				return true
			elseif zone and zone:is_scanning_zone() and scan(zone, objective:name()) then
				acted(records)
			end
		end
		state.zone = nil

		local target = choose(records, player_unit, position, only_objective ~= nil)
		if not target then
			return false
		end

		state.horde_target = only_objective or nil
		local objective_name = target.record.objective:name()
		local interaction_type = target.extension and target.extension:interaction_type()
		state.used[target.unit] = interaction_type or true
		state.pending = {
			unit = target.unit,
			extension = target.extension,
			interaction_type = interaction_type,
			objective = objective_name,
			t = _clock,
		}
		_log(
			interaction_type and string.format("going to %s for %s", interaction_type, objective_name)
				or "visiting an objective unit of " .. objective_name
		)
		teleport_to(target.unit)
		acted(records)
		return true
	end

	-- Expedition small Tech Remnants use the stock pickup interaction. Visit the nearest
	-- spawned remnant and wait a tick at it, then use it like any other mission interactable.
	local function expedition_pickup(player_unit)
		local pending = state.pending
		if pending then
			if _clock - pending.t < INTERACT_DELAY_S then
				return true
			end
			state.pending = nil
			local extension = Unit.alive(pending.unit) and ScriptUnit.has_extension(pending.unit, "interactee_system")
			if extension then
				interact(player_unit, pending.unit, extension)
			end
			return true
		elseif state.scan_t and _clock - state.scan_t < SCAN_INTERVAL_S then
			return false
		end

		state.scan_t = _clock
		local position = Unit.world_position(player_unit, 1)
		local pickup_system = Managers.state.extension:system("pickup_system")
		local target, distance
		for _, unit in ipairs(pickup_system._spawned_pickups) do
			local name = Unit.get_data(unit, "pickup_type")
			if not state.used[unit] and name and name:match("^expedition_loot_small_tier_[123]$") then
				local candidate_distance = Vector3.distance_squared(Unit.world_position(unit, 1), position)
				if not distance or candidate_distance < distance then
					target, distance = unit, candidate_distance
				end
			end
		end
		if not target then
			return false
		end

		state.used[target] = true
		state.pending = { unit = target, t = _clock }
		Component = Component or require("scripts/utilities/component")
		NavQueries = NavQueries or require("scripts/utilities/nav_queries")
		teleport_to(target)
		return true
	end

	local function objective_ended(name, pushed, main_opening)
		local list = pushed and state.autopilot or state.flow
		list[#list + 1] = name
		if main_opening and not pushed then
			state.opening_objective = state.opening_objective or name
		end
	end

	-- The run's summary once the mission ended: the objectives the level flow and the autopilot
	-- ended, the materials the autopilot collected by type and size, and with kill_enemies and
	-- side_pickups the player's kills and the side mission pickups.
	local function summary()
		_log("objectives ended by the level flow: " .. (#state.flow > 0 and table.concat(state.flow, ", ") or "none"))
		_log(
			"objectives ended by the autopilot: "
				.. (#state.autopilot > 0 and table.concat(state.autopilot, ", ") or "none")
		)
		local parts = {}
		for _, material in ipairs(MATERIAL_ORDER) do
			local small, large = state.materials[material .. " small"] or 0, state.materials[material .. " large"] or 0
			parts[#parts + 1] = string.format("%s=%d (small=%d large=%d)", material, small + large, small, large)
		end
		_log("materials collected " .. table.concat(parts, " "))
		if _plan.kill_enemies then
			local kills = state.kills
			_log(
				string.format(
					"enemies killed by the player melee=%d ranged=%d bosses=%s; attacks without a kill=%d",
					kills.melee,
					kills.ranged,
					#kills.bosses > 0 and table.concat(kills.bosses, ",") or "none",
					kills.missed
				)
			)
		end
		if _plan.side_pickups then
			local side = {}
			for name, n in pairs(state.side) do
				side[#side + 1] = name .. "=" .. n
			end
			table.sort(side)
			_log("side mission pickups collected " .. (#side > 0 and table.concat(side, " ") or "none"))
		end
	end

	_run_extras = {
		step = step,
		objective_ended = objective_ended,
		summary = summary,
		reset = reset,
		kill_enemies = kill_enemies,
		expedition_pickup = expedition_pickup,
		opening_objective = function()
			return state.opening_objective
		end,
	}
end

-- Every disabling state records its enemy in the disabled_character_state component and clears it
-- on exit (player_character_state_pounced.lua:60-63,93-96, _netted.lua:97-99, _consumed.lua:77,
-- _grabbed.lua:69, _mutant_charged.lua:63, _vortex_grabbed.lua:68, _warp_grabbed.lua:56; read as
-- in minion_target_selection.lua:41). Like Testify (player_manager_testify.lua:172-181) the
-- autopilot instakills a live disabling minion. Netted, knocked down, ledge hanging and hogtied
-- end only through an assist (PlayerUnitStatus REQUIRES_ALLIED_INTERACTION_HELP,
-- player_unit_status.lua:34-39,108-112; Assist users _netted.lua:56, _knocked_down.lua:55,
-- _ledge_hanging.lua:111, _hogtied.lua:37); force_assist starts and finishes that assist
-- (assist.lua:76-109) the way the engine rescues (shout_ability.lua:282-285,
-- training_grounds_steps.lua:4801-4803). Returns true while the local player is disabled; the
-- run-through then holds still and brings the bots to the player once.
local function _free_disabled_players()
	local local_unit = _local_player_unit()
	local local_disabled = false
	for _, player in pairs(Managers.player:players()) do
		local unit = player.player_unit
		if player:unit_is_alive() then
			local unit_data_extension = ScriptUnit.extension(unit, "unit_data_system")
			local character_state = unit_data_extension:read_component("character_state")
			local state = character_state.state_name
			if state ~= "dead" and PlayerUnitStatus.is_disabled(character_state) then
				local who = player:is_human_controlled() and "player" or "bot"
				local record = _disables[unit]
				if not record or record.state ~= state then
					record = { state = state }
					_disables[unit] = record
					_log(string.format("%s disabled (%s)", who, state))
				end

				local disabling_unit = unit_data_extension:read_component("disabled_character_state").disabling_unit
				local minion_data = disabling_unit
					and disabling_unit ~= unit
					and HEALTH_ALIVE[disabling_unit]
					and ScriptUnit.has_extension(disabling_unit, "unit_data_system")
				if minion_data and minion_data:breed() then
					_log("killing the enemy holding the " .. who)
					Attack.execute(
						disabling_unit,
						DamageProfileTemplates.default,
						"instakill",
						true,
						"hit_world_position",
						Unit.world_position(disabling_unit, 1)
					)
				end
				if not record.forced and PlayerUnitStatus.requires_allied_interaction_help(character_state) then
					record.forced = true
					_log(string.format("forcing the rescue of %s (%s)", who, state))
					unit_data_extension:write_component("assisted_state_input").force_assist = true
				end
				if unit == local_unit then
					local_disabled = true
					if not record.bots_sent then
						record.bots_sent = true
						_log("teleporting bots to the disabled player")
						local position = Unit.world_position(unit, 1)
						for _, bot in pairs(Managers.player:players()) do
							if not bot:is_human_controlled() and bot:unit_is_alive() then
								PlayerMovement.teleport(bot, position)
							end
						end
					end
				end
			else
				_disables[unit] = nil
			end
		end
	end
	return local_disabled
end

-- Testify's teleport_players_to_main_path_point (player_manager_testify.lua:152-192) for the local
-- player: the point on the main path (main_path_queries.lua:46), through the game mode's physics-safe
-- teleport (player_movement.lua:5-9). The rotation stays as it is. Testify lifts the player 0.5 every
-- frame, so he fell and landed all the time; here he keeps his own height while the point lies within
-- MISSION.RUN_THROUGH_STEP_BELOW/ABOVE of his feet, and only a step up or another floor puts him
-- onto the point MISSION.RUN_THROUGH_LIFT up.
local function _advance_path(dt, speed)
	if _path_end_t then
		return
	end

	_path_distance = math.min(_path_distance + dt * (speed or MISSION.RUN_THROUGH_SPEED), _path_total)
	local position = MainPathQueries.position_from_distance(_path_distance)
	local player_unit = _local_player_unit()
	if position and player_unit then
		local feet_z = Unit.world_position(player_unit, 1).z
		if
			position.z - feet_z > MISSION.RUN_THROUGH_STEP_BELOW
			or feet_z - position.z > MISSION.RUN_THROUGH_STEP_ABOVE
		then
			position.z = position.z + MISSION.RUN_THROUGH_LIFT
		else
			position.z = feet_z
		end
		PlayerMovement.teleport(Managers.player:local_player(1), position)
	end
	if _path_distance >= _path_total then
		_path_end_t = _clock
		_log("reached the end of the main path")
	end
end

-- Testify's teleport_bots_forward_on_main_path_if_blocked (player_manager_testify.lua:100-150): a bot
-- that has moved less than the blocked distance for MISSION.BOT_BLOCKED_S goes to the current path point,
-- 1 up. Unlike Testify the timer restarts after a teleport, so a bot left at the same spot is not
-- teleported every frame.
local function _teleport_blocked_bots()
	for _, player in pairs(Managers.player:players()) do
		if not player:is_human_controlled() and player:unit_is_alive() then
			-- A fresh Vector3 from the engine; POSITION_LOOKUP entries are frame temporaries that no
			-- longer hold a Vector3 at mod update time.
			local position = Unit.world_position(player.player_unit, 1)
			local stuck = _bots_stuck[player]
			if
				not stuck
				or Vector3.distance_squared(stuck.position:unbox(), position) >= MISSION.BOT_BLOCKED_DISTANCE_SQ
			then
				_bots_stuck[player] = { position = Vector3Box(position), t = _clock }
			elseif _clock - stuck.t > MISSION.BOT_BLOCKED_S then
				stuck.t = _clock
				local target = MainPathQueries.position_from_distance(_path_distance)
				if target then
					target.z = target.z + 1
					_log("teleporting a blocked bot forward")
					PlayerMovement.teleport(player, target)
				end
			end
		end
	end
end

-- Testify's run_through_mission (combat_test_cases.lua:103-259) without the forced win: the level
-- flow ends the mission. Only a run-through that stalls MISSION.RUN_THROUGH_END_GRACE_S past the path end
-- with no main objective left is completed by force.
local function _run_through(dt)
	local game_mode = Managers.state.game_mode
	-- Set once evaluate_end_conditions reports an outcome (game_mode_manager.lua:385-390,437-443);
	-- a loss comes from the failure conditions, e.g. all players disabled
	-- (game_mode_coop_complete_objective.lua:179-198,221-231), and fails the run.
	if game_mode:end_conditions_met() then
		if not _flow_end_logged then
			_flow_end_logged = true
			local outcome = game_mode:end_conditions_met_outcome()
			_log(
				string.format(
					"mission ended by %s (%s)",
					_completion_requested and "the forced completion" or "the level flow",
					tostring(outcome)
				)
			)
			_log_mission_materials()
			_run_extras.summary()
			if outcome == "lost" then
				if _plan.after_end == "quit" then
					_quit("failed: mission lost")
				else
					-- Leave through the end-of-round screen like a win; quitting from inside a
					-- finished mission hung the game's shutdown.
					_mission_lost = true
				end
			end
		end
		return
	elseif _completion_requested then
		return
	end

	if not _run_through_t then
		_start_run_through()
	end
	_protect_players()
	if not _free_disabled_players() and not _run_extras.step() then
		_advance_path(dt)
		_teleport_blocked_bots()
	end
	_push_stalled_objective()

	if _path_end_t and _clock - _path_end_t >= MISSION.RUN_THROUGH_END_GRACE_S and not _has_open_objective() then
		_completion_requested = true
		_log("completing the mission (forced, run_through stalled)")
		game_mode:complete_game_mode()
	end
end

do
	local walking, chose, entered, next_scan

	function _board.hook_horde_movement()
		mod:hook_require("scripts/extension_systems/input/human_unit_input", function(HumanUnitInput)
			mod:hook(HumanUnitInput, "get", function(original, self, action)
				if
					walking
					and not _finished
					and action == "move"
					and self._player == Managers.player:local_player(1)
				then
					return Vector3(0, 1, 0)
				end
				return original(self, action)
			end)
		end)
	end

	-- Choose through the real card UI and wait for the host to register that family.
	-- Never send a ready/portal/wave event: the level owns the transition and wave count.
	function _board.run_first_wave(elapsed)
		walking = false
		if _game_mode_name() ~= "survival" then
			_quit("failed: horde_first_wave: expected survival")
			return
		end
		local mode = Managers.state.game_mode:game_mode()
		local wave = mode:get_current_wave()
		local player = Managers.player:local_player(1)
		local elements = Managers.ui._ui_constant_elements
		local cards = elements and elements:element("ConstantElementMissionBuffs")
		local context = cards and cards._context
		local widget = cards and cards._buff_widgets and cards._buff_widgets[1]
		if
			not chose
			and wave == 0
			and context
			and context.is_choice
			and context.is_buff_family
			and not context.buff_chosen
			and cards:using_input()
			and widget
			and not widget.content.hotspot.disabled
		then
			chose = context.buffs[1].buff_name
			_log(string.format("horde: chose %s from %d buff families", chose, #context.buffs))
			cards:_handle_choice_resolution(1, false)
		end

		local family = chose and mode._mission_buffs_manager:get_buff_family_selected_by_player(player)
		local island = mode._current_island
		if family == chose and family and island and mode:get_total_waves_completed() >= 1 then
			_quit("Mortis Trial first wave completed")
		elseif elapsed and elapsed >= _plan.duration_s then
			local missing = not family and "buff family not selected"
				or not island and "arena not entered"
				or wave == 0 and "first wave not started"
				or "first wave not completed"
			_quit("failed: horde_first_wave: " .. missing)
		elseif island then
			if not entered then
				entered = true
				_log("horde: entered island " .. island)
			end
			local unit = _local_player_unit()
			if unit and mode:is_wave_in_progress() and (not next_scan or _clock >= next_scan) then
				next_scan = _clock + 1
				_run_extras.kill_enemies(unit, Unit.world_position(unit, 1))
			elseif unit and wave == 0 then
				-- The arena shows a separate start objective after the portal. The flow may
				-- scope it to a level group, so look it up among the active objectives.
				local system = Managers.state.extension:system("mission_objective_system")
				for objective in pairs(system:active_objectives()) do
					if objective:name() == "objective_psykhanium_start_waves" then
						_run_extras.step(objective)
						break
					end
				end
			end
		elseif not (cards and cards:using_input()) and not Managers.state.cinematic:is_playing() then
			walking = true
		end
	end
end

-- Opening smoke tests quit at a gameplay checkpoint. Nothing in this path pushes stalled
-- objectives, completes the game mode or writes a reward.
function _run_extras.run_opening(dt, elapsed)
	local manager = Managers.state.game_mode
	local expedition = _plan.expedition_mission
	local expected_mode = expedition and "expedition" or "coop_complete_objective"
	if _game_mode_name() ~= expected_mode then
		_quit("failed: opening: expected " .. expected_mode)
		return
	end

	local unit = _local_player_unit()
	if expedition then
		local loot = manager:game_mode():get_loot_handler():collected_team_loot_by_type("small")
		if loot > 0 then
			_quit(string.format("Expedition Tech Remnants collected (%d)", loot))
			return
		end
	else
		local objective = _run_extras.opening_objective()
		if objective then
			_quit("Havoc main objective completed (" .. objective .. ")")
			return
		end
	end

	if manager:end_conditions_met() or elapsed >= _plan.duration_s then
		if not expedition and _path_distance then
			_log(string.format("Havoc path distance %.0f of %.0f", _path_distance, _path_total))
		end
		local missing = expedition and "no Expedition loot collected" or "no Havoc objective cleared"
		_quit("failed: opening: " .. missing)
		return
	end
	if not unit then
		return
	end
	if expedition and _run_extras.expedition_pickup(unit) then
		return
	end

	MainPathQueries = MainPathQueries or require("scripts/utilities/main_path_queries")
	if not _run_through_t then
		if not MainPathQueries.is_main_path_registered() then
			return
		end
		_start_run_through()
	end
	_protect_players()
	if not _free_disabled_players() and (expedition or not _run_extras.step()) then
		_advance_path(dt, not expedition and MISSION.HAVOC_OPENING_SPEED)
		_teleport_blocked_bots()
	end
end

local function _run_mission(dt)
	local elapsed = _mission_elapsed_s()
	if elapsed and _plan.invulnerable and not _invulnerable_applied then
		_make_player_invulnerable()
	end
	if _plan.horde_first_wave then
		_board.run_first_wave(elapsed)
		return
	elseif not elapsed then
		return
	elseif _plan.mission_end == "opening" then
		_run_extras.run_opening(dt, elapsed)
		return
	end
	-- The outcome for the missions=N log, once evaluate_end_conditions set it
	-- (game_mode_manager.lua:385-390,437-443).
	local game_mode = Managers.state.game_mode
	if not _mission_outcome and game_mode:end_conditions_met() then
		_mission_outcome = tostring(game_mode:end_conditions_met_outcome())
	end

	if elapsed < _plan.duration_s then
		return
	elseif _plan.mission_end == "run_through" then
		-- Runs on after a forced completion to report its outcome.
		_run_through(dt)
		return
	elseif _completion_requested then
		return
	elseif _plan.mission_end == "quit" then
		_quit("mission duration reached")
		return
	end

	-- Win the mission the way the level flow does (scripts/script_flow_nodes/flow_callbacks.lua:1570).
	-- GameModeCoopCompleteObjective.complete only sets _completed (game_mode_coop_complete_objective.lua:272-275);
	-- the next evaluate_end_conditions turns that into _gamemode_complete("won") (:106-107). The reason is
	-- only logged, so nil matches the game's own callers (game_mode_manager_testify.lua:5). The manager
	-- ignores the call off the server (game_mode_manager.lua:425-428); SoloPlay hosts the mission locally.
	-- A Mortis Trial wins the same way: GameModeSurvival.complete sets _completed
	-- (game_mode_survival.lua:423-426), which its running state ends as won (:222-286). An expedition
	-- wins by extraction: its extraction check completes the game mode with the reason "extracted"
	-- (game_mode_expedition.lua:854-908), complete keeps it (:2028-2033), and the end report carries it
	-- (:623-728).
	local extraction = _game_mode_name() == "expedition"
	_completion_requested = true
	_log(extraction and "completing the mission as an extraction" or "completing the mission")
	Managers.state.game_mode:complete_game_mode(extraction and "extracted" or nil)
end

-- Mission work touches units (teleports, kills, rescues, health flags, objective pushes), and
-- POSITION_LOOKUP with what reads it is only valid between position_lookup:pre_update and
-- post_update (gameplay_state_run.lua:86,189). DMF's update event runs outside that window, so the
-- mission runs after GameplayStateRun.update (:77-155), where Testify polls its requests too
-- (:146-148), with the gameplay dt that update uses (:89-91).
local function _hook_gameplay_run(GameplayStateRun)
	mod:hook_safe(GameplayStateRun, "update", function(self)
		if
			_plan
			and not _finished
			and _mission_start_t
			and not _mission_ended
			and not _hub_phase
			and self._gameplay_timer_registered
		then
			_run_mission(Managers.time:delta_time("gameplay"))
		end
	end)
end

-- stop_at=hub_mission: once the hub checks passed, start a SoloPlay mission from the hub.
-- SoloPlay allows that unless a player hosts the session (SoloPlay.lua:410-420), and start_game
-- then hosts the mission locally (:422-455); the mission is then detected and run as with
-- stop_at=mission. soloplay_mode=expedition starts an expedition with SoloPlay's current expedition
-- settings (gen_expedition_mission_context :144-148, expedition_config.lua:128-231), as the view's
-- exp_start button does (pages.lua:9-14,95-99). With board_mission the mission board starts it
-- instead (_board.run), with havoc_mission the Havoc terminal (_board.run_havoc), with
-- horde_mission the Psykhanium terminal's Mortis Trials (_board.run_horde), with expedition_mission
-- the expedition terminal (_board.run_expedition).
local function _start_mission_from_hub()
	_board.active = nil
	for _, start in ipairs(_board.starts) do
		_board.active = _board.active or (_plan[start.key] and start or nil)
	end
	local start = _board.active
	if start then
		if not rawget(_G, "FULLSOLO_OFFLINE") then
			_quit(string.format("failed: %s needs FullSoloOffline (%s)", start.key, start.online))
			return
		end
		if start.key == "havoc_mission" then
			-- Havoc unlocks at level 30 (player_progression_unlocks.lua:13).
			local level = Managers.player:local_player(1):profile().current_level or 0
			local needed = require(PROGRESSION_UNLOCKS_PATH).havoc_missions
			if level < needed then
				_quit(string.format("failed: havoc_mission needs operative level %d (level=%d)", needed, level))
				return
			end
		end
		-- Opened as the hub's board or terminal interaction opens it (view_interaction.lua:133-153).
		_hub_phase, _board.step, _board.t, _board.restore = "board", "open", _clock, nil
		_log("opening " .. start.name)
		if not Managers.ui:open_view(start.view, nil, nil, nil, nil, { hub_interaction = true }) then
			_quit(string.format("failed: %s: %s did not open", start.key, start.name))
		end
		return
	end
	local solo_play = get_mod("SoloPlay")
	if not (solo_play and solo_play.start_game and solo_play.can_start_game) then
		_quit("failed: SoloPlay is not loaded")
		return
	elseif not solo_play.can_start_game() then
		_quit("failed: SoloPlay cannot start a mission from this hub")
		return
	end

	_hub_phase = nil
	_log(
		string.format(
			"starting the SoloPlay %s from the hub",
			_plan.soloplay_mode == "expedition" and "expedition" or "mission"
		)
	)
	solo_play.start_game(_plan.soloplay_mode)
end

-- missions=N: back in the hub after mission k < N, forgets the finished mission and starts the
-- next one from the hub as stop_at=hub_mission does; the hub checks ran on the first visit only.
local function _start_next_mission()
	_mission_start_t, _mission_ended, _completion_requested, _invulnerable_applied = nil, nil, nil, nil
	_companion_reported = nil
	_mission_outcome, _flow_end_logged = nil, nil
	_run_extras.reset()
	_objectives, _bots_stuck, _protected_units, _disables = {}, {}, {}, {}
	_run_through_t, _path_distance, _path_total, _path_end_t = nil, nil, nil, nil
	_hub_return_menu_seen, _hub_return_reached, _main_menu_since_t, _last_menu_action_t = nil, nil, nil, nil
	_start_mission_from_hub()
end

-- A view that did not open is reported; only the credits vendor and the inventory fail the run.
local function _hub_view_failed(view_name, reason)
	_log(string.format("hub view %s failed (%s)", view_name, reason))
	if view_name == HUB.VENDOR_VIEW or view_name == HUB.INVENTORY_VIEW then
		_hub_failure = _hub_failure or string.format("hub view %s (%s)", view_name, reason)
	end
	_hub_step = "next_view"
end

local function _contract_failed(failure)
	_log(failure)
	_contract.failure, _contract.step = failure, "close"
end

-- The contract as the contracts view lists it (contracts_view.lua:335-427): per task its backend
-- criteria (taskType; count the target, value the progress: contract_criteria_parser.lua:25-29),
-- its reward and whether it is fulfilled.
local function _log_contract(contract)
	local tasks = contract.tasks or {}
	local fulfilled = 0
	for _, task in ipairs(tasks) do
		fulfilled = task.fulfilled and fulfilled + 1 or fulfilled
	end
	_log(string.format("contract tasks=%d fulfilled=%d/%d", #tasks, fulfilled, #tasks))
	for i, task in ipairs(tasks) do
		local criteria, reward = task.criteria or {}, task.reward or {}
		_log(
			string.format(
				"contract task %d: type=%s count=%s value=%s reward=%s %s%s",
				i,
				tostring(criteria.taskType),
				tostring(criteria.count),
				tostring(criteria.value),
				tostring(reward.amount),
				tostring(reward.type),
				task.fulfilled and " fulfilled" or ""
			)
		)
	end
end

-- contract_reroll: rerolls the contract's first unfulfilled task as the view's reroll button does
-- (contracts_view.lua:133-160,480-552): the wallet of the contract's rerollCost type from the
-- combined wallets, the confirmation only when its balance covers the cost (otherwise the view's
-- insufficient-funds popup ends it), then ContractsService.reroll_task with the wallet's
-- lastTransactionId (contracts_service.lua:10-20), which answers with the refreshed contract
-- (contracts.lua:28-34) and charges the cached wallet (store_service.lua:503-510).
local function _start_contract_reroll()
	local reroll = { state = "pending" }
	_contract.reroll = reroll
	local task
	for _, candidate in ipairs(_contract.data.tasks or {}) do
		if not candidate.fulfilled then
			task = candidate
			break
		end
	end
	if not task then
		reroll.state, reroll.reason = "failed", "no unfulfilled task"
		return
	end

	local cost = _contract.data.rerollCost
	Managers.data_service.store
		:combined_wallets()
		:next(function(wallets)
			local wallet = wallets:by_type(cost.type)
			local balance = wallet and wallet.balance.amount or 0
			if cost.amount > balance then
				reroll.state, reroll.reason =
					"failed", string.format("%s %d below the cost %d", cost.type, balance, cost.amount)
				return
			end
			local character_id = Managers.player:local_player(1):character_id()
			return Managers.data_service.contracts
				:reroll_task(character_id, task.id, wallet.lastTransactionId, cost)
				:next(function(refreshed)
					if refreshed then
						reroll.state, reroll.data = "ok", refreshed
					else
						reroll.state, reroll.reason = "failed", "no contract in the result"
					end
				end)
		end)
		:catch(function(error)
			reroll.state, reroll.reason = "failed", _short_reason(error)
		end)
end

-- contracts: opens Melk's facility as its hub interaction does and presses its contracts option as
-- the player does. ContractsBackgroundView.on_enter completes the narrative event
-- level_unlock_contract_store_visited on the first visit (contracts_background_view.lua:23-31; the
-- hub asks the backend for a contract only once it is complete, mechanism_hub.lua:76-89); the
-- option's tab view asks for the current contract with createIfMissing
-- (ContractsView._fetch_task_list contracts_view.lua:309-321, contracts.lua:6-12). The option
-- button's hotspot callback is the press (vendor_interaction_view_base.lua:76-86,384,414-418).
-- True once done; _contract.failure is the hub failure, if any.
local function _run_contracts()
	local contract = _contract
	if not contract then
		contract = { step = "open", t = _clock, rerolls = 0 }
		_contract = contract
		if _contracts_blocked then
			_contract_failed("contract failed (" .. CONTRACTS.VIEW .. " blocked)")
		elseif not Managers.ui:open_view(CONTRACTS.VIEW, nil, nil, nil, nil, { hub_interaction = true }) then
			_contract_failed("contract failed (open_view refused)")
		end
		return false
	end

	local ui_manager = Managers.ui
	if contract.step == "open" then
		local view = _view_active(CONTRACTS.VIEW) and ui_manager:view_instance(CONTRACTS.VIEW)
		local button = view and view._button_widgets and view._button_widgets[1]
		if button then
			button.content.hotspot.pressed_callback()
			contract.step, contract.t = "fetch", _clock
		elseif _clock - contract.t >= CONTRACTS.WAIT_S then
			_contract_failed(
				string.format("contract failed (%s not active after %d s)", CONTRACTS.VIEW, CONTRACTS.WAIT_S)
			)
		end
	elseif contract.step == "fetch" then
		local tab = ui_manager:view_instance(CONTRACTS.TAB_VIEW)
		local data = tab and tab._contract_data
		if data then
			contract.data, contract.step = data, "reroll"
			_log_contract(data)
		elseif _clock - contract.t >= CONTRACTS.WAIT_S then
			_contract_failed(string.format("contract failed (no contract after %d s)", CONTRACTS.WAIT_S))
		end
	elseif contract.step == "reroll" then
		local reroll = contract.reroll
		if reroll and reroll.state == "pending" then
			return false
		elseif reroll then
			contract.reroll = nil
			local index = contract.rerolls + 1
			if reroll.state == "failed" then
				_log(string.format("contract reroll %d: failed (%s)", index, reroll.reason))
				contract.failure = string.format("contract reroll %d failed (%s)", index, reroll.reason)
				contract.step = "close"
				return false
			end
			_log(string.format("contract reroll %d: ok", index))
			contract.rerolls, contract.data = index, reroll.data
		end
		if contract.rerolls < (_plan.contract_reroll or 0) then
			_start_contract_reroll()
		else
			if contract.rerolls > 0 then
				_log_contract(contract.data)
			end
			contract.step = "close"
		end
	elseif contract.step == "close" then
		ui_manager:close_view(CONTRACTS.VIEW) -- ui_manager.lua:643-645
		contract.step = "done"
	end
	return contract.step == "done"
end

-- buy_cosmetic: opens the cosmetics vendor as its hub interaction does and presses its character
-- cosmetics option (the option button's hotspot callback, as for contracts), which opens the
-- operative's archetype tab (cosmetics_vendor_background_view_definitions.lua:519-545). The tab view
-- fetches the credits cosmetics store and marks an item offer owned when its gear id is in the
-- operative's gear (cosmetics_vendor_view.lua:681-743) before it sets _offers
-- (vendor_view_base.lua:256-266). The cheapest active item offer in credits within the credits
-- wallet (StoreService.combined_wallets, store_service.lua:366-382) is bought through the view's own
-- purchase (CosmeticsVendorView._purchase_item cosmetics_vendor_view.lua:745-790; the purchase button
-- requires active and affordable, vendor_view_base.lua:100-118), whose result items are gear
-- (offer.lua:85-93). The item is then equipped as _start_equip does. Before buying, the operative's
-- equipped cosmetics are echoed by master id (profile.loadout, master_items.lua:164-215), so a later
-- run shows that a bought cosmetic stayed equipped.
--
-- Then the weapon cosmetics: back to the vendor's options as the back input does
-- (VendorInteractionViewBase._handle_back_pressed vendor_interaction_view_base.lua:248-293 closes the
-- tab view), and its second option, weapon cosmetics, is pressed: the same tab view on the weapon
-- cosmetics store (cosmetics_vendor_background_view_definitions.lua:342-354,547-581). The cheapest
-- such offer whose skin fits an equipped ranged or melee weapon is bought the same way; a skin fits
-- when its master item's weapon_template_restriction holds the weapon's weapon_template, as the
-- inventory's weapon cosmetics view filters (inventory_weapon_cosmetics_view.lua:868-877). It is
-- applied as that view applies a skin on exit (Items.equip_weapon_skin items.lua:1180-1186 from
-- _equip_items_on_server inventory_weapon_cosmetics_view.lua:202-264, the skin an inventory item
-- instance, MasterItems.get_item_instance master_items.lua:306), then the profile refresh of
-- _start_equip. With a trinket in the operative's inventory (GearService.fetch_inventory
-- gear_service.lua:250-301, items in a slot_trinket* slot) the one with the lowest gear id goes
-- on the skinned weapon the same way (Items.equip_weapon_trinket items.lua:1199-1209, which finds the
-- attach point from the weapon and its skin) and is read back with Items.get_current_equipped_trinket
-- (items.lua:571-585). Which weapon and which trinket are the autopilot's own choice.
-- Every hub visit echoes the equipped weapons' skin override and trinket, so a later run shows that
-- they stayed.
do
	local VIEW = "cosmetics_vendor_background_view"
	local TAB_VIEW = "cosmetics_vendor_view"
	local WAIT_S = 10 -- for each view, option and store to answer
	-- The character cosmetic slots its items go to (master items' slots, items of type
	-- GEAR_HEAD/UPPERBODY/LOWERBODY/EXTRA_COSMETIC), and the weapon slots skins go on.
	local SLOTS = { "slot_gear_head", "slot_gear_upperbody", "slot_gear_lowerbody", "slot_gear_extra_cosmetic" }
	local WEAPON_SLOTS = { "slot_primary", "slot_secondary" }
	-- { step = "open"|"offers"|"buying"|"equipping"|"weapon_back"|"weapon_option"|"weapon_offers"|"weapon_buying"
	-- |"close"|"done", t, text, master_id, slot, tab, failure }; tab is the character cosmetics tab view.
	local state

	local function failed(reason)
		state.failure, state.step = "buy_cosmetic failed (" .. reason .. ")", "close"
		_log(state.failure)
	end

	-- The profile refresh _start_equip sends after an equip.
	local function profile_changed()
		local player = Managers.player:local_player(1)
		local connection = Managers.connection
		if connection:is_host() then
			Managers.profile_synchronization
				:synchronizer_host()
				:profile_changed(player:peer_id(), player:local_player_id())
		elseif connection:is_client() then
			connection:send_rpc_server("rpc_notify_profile_changed", player:local_player_id())
		end
	end

	-- The weapon skin override of an inventory item instance (its gear's masterDataInstance.overrides,
	-- master_items.lua:126-137) and its trinket.
	local function weapon_cosmetics(Items, item)
		local gear = item.gear
		local overrides = gear and gear.masterDataInstance and gear.masterDataInstance.overrides
		return tostring(overrides and overrides.slot_weapon_skin or "none"),
			tostring(Items.get_current_equipped_trinket(item) or "none")
	end

	local function log_weapons()
		local Items = require("scripts/utilities/items")
		local profile = Managers.player:local_player(1):profile()
		local loadout = profile and profile.loadout or {}
		for _, slot in ipairs(WEAPON_SLOTS) do
			local item = loadout[slot]
			if item then
				local skin, trinket = weapon_cosmetics(Items, item)
				_log(string.format("weapon %s=%s skin=%s trinket=%s", slot, tostring(item.name), skin, trinket))
			end
		end
	end

	-- The cheapest active unowned item offer in credits within the balance that fits.
	local function cheapest(tab, offers, balance, fits)
		local chosen, index
		for i, offer in ipairs(offers) do
			local price = offer.price.amount
			if
				offer.sku.category == "item_instance"
				and offer.state == "active"
				and price.type == "credits"
				and price.amount <= balance
				and not tab:is_item_owned(offer.description.gearId)
				and (not chosen or price.amount < chosen.price.amount.amount)
				and fits(offer)
			then
				chosen, index = offer, i
			end
		end
		return chosen, index
	end

	-- The tab's offers once its store answered; a failure after WAIT_S. The weapon tab is a new
	-- instance of the same view, so the character tab's instance does not count.
	local function offers_shown(what)
		local tab = _view_active(TAB_VIEW) and Managers.ui:view_instance(TAB_VIEW)
		local offers = tab and tab ~= state.tab and tab._offers
		if offers then
			local owned = 0
			for _, offer in ipairs(offers) do
				owned = offer.state == "owned" and owned + 1 or owned
			end
			_log(string.format("%s offers=%d owned=%d", what, #offers, owned))
			return tab, offers
		elseif _clock - state.t >= WAIT_S then
			failed(string.format("no %s offers after %d s", what, WAIT_S))
		end
	end

	local function buy_character_cosmetic(tab, offers)
		state.step, state.tab = "buying", tab
		Managers.data_service.store
			:combined_wallets()
			:next(function(wallets)
				local balance = _wallet_amount(wallets, "credits") or 0
				local chosen, index = cheapest(tab, offers, balance, function()
					return true
				end)
				if not chosen then
					failed(string.format("no affordable unowned item offer of %d (credits=%d)", #offers, balance))
					return
				end
				state.text = string.format(
					"offer %d of %d price=%d credits=%d master=%s",
					index,
					#offers,
					chosen.price.amount.amount,
					balance,
					tostring(chosen.description.id)
				)
				tab:_purchase_item(chosen)
				return tab._purchase_promise:next(function(result)
					local item = result.items[1]
					local slot = item and item.slots and item.slots[1]
					_log(string.format("bought cosmetic %s; items=%d", state.text, #result.items))
					if not slot then
						failed("bought cosmetic has no slot")
						return
					end
					state.slot, state.master_id, state.step = slot, item.masterDataInstance.id, "equipping"
					local character_id = Managers.player:local_player(1):character_id()
					return Managers.data_service.profiles
						:equip_items_in_slots(character_id, { [slot] = item.uuid }, {})
						:next(function()
							profile_changed()
							_log(string.format("equipped cosmetic master=%s in %s", tostring(state.master_id), slot))
							state.step, state.t = "weapon_back", _clock
						end)
				end)
			end)
			:catch(function(error)
				failed(_short_reason(error))
			end)
	end

	-- The trinket with the lowest gear id in the operative's inventory goes on the skinned weapon.
	local function apply_trinket(MasterItems, Items, weapon)
		local character_id = Managers.player:local_player(1):character_id()
		return Managers.data_service.gear:fetch_inventory(character_id):next(function(items)
			local trinket
			for gear_id, item in pairs(items or {}) do
				local slot = item.slots and item.slots[1]
				if slot and slot:find("^slot_trinket") and (not trinket or gear_id < trinket.gear_id) then
					trinket = item
				end
			end
			if not trinket then
				_log("no trinket in the inventory; none applied")
				state.step = "close"
				return
			end
			return Items.equip_weapon_trinket(weapon, trinket):next(function(result)
				profile_changed()
				local applied = result and result.item and MasterItems.get_item_instance(result.item, weapon.gear_id)
				local _, equipped = weapon_cosmetics(Items, applied or weapon)
				_log(
					string.format(
						"applied trinket master=%s on %s (equipped trinket=%s)",
						tostring(trinket.name),
						tostring(weapon.name),
						equipped
					)
				)
				state.step = "close"
			end)
		end)
	end

	local function buy_weapon_skin(tab, offers)
		state.step = "weapon_buying"
		local MasterItems, Items = require("scripts/backend/master_items"), require("scripts/utilities/items")
		local profile = Managers.player:local_player(1):profile()
		local loadout = profile and profile.loadout or {}
		local weapons = {}
		for _, slot in ipairs(WEAPON_SLOTS) do
			weapons[#weapons + 1] = loadout[slot]
		end
		-- The equipped weapon the skin fits, if any.
		local function fitting_weapon(offer)
			local skin = MasterItems.get_item(offer.description.id)
			local restriction = skin and skin.weapon_template_restriction
			for _, weapon in ipairs(restriction and weapons or {}) do
				for _, template in ipairs(restriction) do
					if template == weapon.weapon_template then
						return weapon
					end
				end
			end
		end
		Managers.data_service.store
			:combined_wallets()
			:next(function(wallets)
				local balance = _wallet_amount(wallets, "credits") or 0
				local chosen, index = cheapest(tab, offers, balance, fitting_weapon)
				if not chosen then
					failed(
						string.format(
							"no affordable unowned weapon skin for the equipped weapons of %d (credits=%d)",
							#offers,
							balance
						)
					)
					return
				end
				local weapon = fitting_weapon(chosen)
				_log(
					string.format(
						"buying weapon skin offer %d of %d price=%d credits=%d master=%s for %s",
						index,
						#offers,
						chosen.price.amount.amount,
						balance,
						tostring(chosen.description.id),
						tostring(weapon.name)
					)
				)
				tab:_purchase_item(chosen)
				return tab._purchase_promise:next(function(result)
					local gear = result.items[1]
					if not gear then
						failed("bought weapon skin has no item")
						return
					end
					local skin = MasterItems.get_item_instance(gear, gear.uuid)
					return Items.equip_weapon_skin(weapon, skin):next(function(skin_result)
						profile_changed()
						_log(
							string.format(
								"applied weapon skin master=%s on %s",
								tostring(gear.masterDataInstance.id),
								tostring(weapon.name)
							)
						)
						local skinned = skin_result
							and skin_result.item
							and MasterItems.get_item_instance(skin_result.item, weapon.gear_id)
						return apply_trinket(MasterItems, Items, skinned or weapon)
					end)
				end)
			end)
			:catch(function(error)
				failed(_short_reason(error))
			end)
	end

	local function run()
		local ui_manager = Managers.ui
		if not state then
			state = { step = "open", t = _clock }
			local profile = Managers.player:local_player(1):profile()
			local parts = {}
			for i, slot in ipairs(SLOTS) do
				local item = profile and profile.loadout and profile.loadout[slot]
				parts[i] = slot .. "=" .. tostring(item and item.name or "none")
			end
			_log("cosmetics equipped " .. table.concat(parts, " "))
			if not ui_manager:open_view(VIEW, nil, nil, nil, nil, { hub_interaction = true }) then
				failed("open_view refused")
			end
			return false
		end

		local view = _view_active(VIEW) and ui_manager:view_instance(VIEW)
		if state.step == "open" or state.step == "weapon_option" then
			-- The character cosmetics option first, the weapon cosmetics option once the first tab closed.
			local index = state.step == "open" and 1 or 2
			local button = view and view._button_widgets and view._button_widgets[index]
			if button and not (index == 2 and _view_active(TAB_VIEW)) then
				button.content.hotspot.pressed_callback()
				state.step, state.t = index == 1 and "offers" or "weapon_offers", _clock
			elseif _clock - state.t >= WAIT_S then
				failed(string.format("%s option %d not shown after %d s", VIEW, index, WAIT_S))
			end
		elseif state.step == "offers" then
			local tab, offers = offers_shown("cosmetics")
			if tab then
				buy_character_cosmetic(tab, offers)
			end
		elseif state.step == "weapon_back" then
			if not view then
				failed(VIEW .. " closed before the weapon cosmetics")
			else
				view:_handle_back_pressed()
				state.step, state.t = "weapon_option", _clock
			end
		elseif state.step == "weapon_offers" then
			local tab, offers = offers_shown("weapon cosmetics")
			if tab then
				buy_weapon_skin(tab, offers)
			end
		elseif state.step == "close" then
			ui_manager:close_view(VIEW) -- ui_manager.lua:643-645
			state.step = "done"
		end
		return state.step == "done"
	end

	-- run is true once done; failure is the hub failure, if any.
	_cosmetic = {
		run = run,
		done = function()
			return state ~= nil and state.step == "done"
		end,
		failure = function()
			return state and state.failure
		end,
		log_weapons = log_weapons,
	}
end

local function _talents_failed(reason)
	_talents.step, _talents.failure = "done", "talents failed (" .. reason .. ")"
	_log(_talents.failure)
end

-- The talent builder on the operative's class tree, without its widgets: an instance of the view
-- class (class.lua:58-108 copies the node builder base's functions into it) with the fields its node
-- rules read: the layout (get_active_layout node_builder_view_base.lua:603-605), the tiers and the
-- incompatible talents (:17-46; _refresh_all_nodes collects those, :536-550) and the player whose
-- profile.talent_points are the points in player mode (talent_builder_view.lua:1378-1387). Its
-- presentation (tooltips, render order, sounds, the base talent panel) is left out.
local function _talent_builder(player, layout, tiers)
	local widgets, widgets_by_name, incompatible = {}, {}, {}
	for i, node in ipairs(layout.nodes) do
		local widget = { name = node.widget_name, content = { node_data = node } }
		widgets[i], widgets_by_name[node.widget_name] = widget, widget
		local incompatible_talent = node.requirements and node.requirements.incompatible_talent
		if incompatible_talent and incompatible_talent ~= "" then
			incompatible[incompatible_talent] = true
		end
	end
	local function skip() end
	return setmetatable({
		_active_layout = layout,
		_node_widget_tiers = tiers,
		_incompatible_talents = incompatible,
		_player_mode = true,
		_preview_player = player,
		_is_own_player = true,
		_node_widgets = widgets,
		_widgets_by_name = widgets_by_name,
		_setup_tooltip_info = skip,
		_increase_render_priority_of_node = skip,
		_play_sound = skip,
		_update_base_talent_loadout_presentation = skip,
	}, require(TALENTS.BUILDER_VIEW_PATH))
end

-- The first node in layout order that a left press takes: never a start node
-- (talent_builder_view.lua:1340-1357), below its tier cap and available
-- (node_builder_view_base.lua:187-202; _node_availability_status :899-1011 checks the points left,
-- exclusive groups, incompatible talents, parents and points spent). A node whose ability conflicts
-- with a chosen one is left out: the view's press would remove the chosen one
-- (talent_builder_view.lua:333-345,1495-1519), and no press here undoes an earlier one.
local function _next_talent_widget(view)
	local available = view.NODE_STATUS.available
	for _, widget in ipairs(view._node_widgets) do
		local node = widget.content.node_data
		local tiers, max_tiers = view:_node_tiers_by_widget(widget)
		if node.type ~= "start" and tiers < max_tiers and view:_node_availability_status(node) == available then
			local conflict = false
			for name in pairs(view._node_widget_tiers) do
				conflict = conflict or view:_has_conflicting_abilities(widget, view._widgets_by_name[name])
			end
			if not conflict then
				return widget
			end
		end
	end
end

-- talents: spends the operative's talent points in the talent builder, as the inventory's talents
-- tab shows it for the own operative, and saves them as the inventory does when it closes. The
-- builder starts from the active profile preset's talents or the profile's
-- (talent_builder_view.lua:94-140, validated by validate_talent_layouts). Presses go to the first
-- node the builder allows until no point is left or no node allowed. The inventory saves only a
-- valid selection (inventory_background_view.lua:781-800, is_talent_selection_valid) through
-- TalentsService.set_talents_v2 (:2731-2758; talents_service.lua:36-54 packs the tiers, saves them
-- with Characters.set_talents_v2 characters.lua:171-176 and has the profile synced), with the
-- preset's specialization talents when a preset is active (:2178-2209), and writes the active
-- preset (:2620-2676).
local function _start_talents()
	local talents = { step = "save", t = _clock }
	_talents = talents
	local player = Managers.player:local_player(1)
	local profile = player:profile()
	local archetype = profile.archetype
	local layout_path = archetype.talent_layout_file_path
	if not layout_path then
		return _talents_failed("no talent layout for " .. tostring(archetype.name))
	end
	local TalentLayoutParser = require(TALENTS.LAYOUT_PARSER_PATH)
	local ProfileUtils = require(TALENTS.PROFILE_UTILS_PATH)
	local layout = require(layout_path)
	local preset_id = ProfileUtils.get_active_profile_preset_id()
	local preset = preset_id and ProfileUtils.get_profile_preset(preset_id)
	local tiers = preset
			and TalentLayoutParser.filter_layout_talents(profile, "talent_layout_file_path", preset.talents or {})
		or _profile_tiers(profile)
	TalentLayoutParser.validate_talent_layouts(tiers, { layout }, true)
	local view = _talent_builder(player, layout, tiers)
	local max_points = view:_max_layout_points()
	talents.layout, talents.tiers, talents.max_points = layout, tiers, max_points
	_log(
		string.format("talents before points=%d/%d nodes=%d", view:_node_points_spent(), max_points, _count_keys(tiers))
	)

	local added = 0
	while view:_points_available() > 0 do
		local widget = _next_talent_widget(view)
		if not widget then
			break
		end
		local tier = tiers[widget.name]
		view:_on_node_widget_left_pressed(widget)
		if tiers[widget.name] == tier then
			return _talents_failed("view refused " .. tostring(widget.content.node_data.talent))
		end
		added = added + 1
	end
	talents.added = added
	if added == 0 then
		local left = view:_points_available()
		return _talents_failed(
			left > 0 and string.format("no node allowed with %d points left", left)
				or string.format("no points left, spent %d of %d", view:_node_points_spent(), max_points)
		)
	elseif not TalentLayoutParser.is_talent_selection_valid(profile, "talent_layout_file_path", tiers) then
		return _talents_failed("view refused the selection")
	end

	local specialization
	local specialization_path = preset and archetype.specialization_talent_layout_file_path
	if specialization_path then
		local specialization_layout = require(specialization_path)
		local specialization_tiers = TalentLayoutParser.filter_layout_talents(
			profile,
			"specialization_talent_layout_file_path",
			preset.talents or {}
		)
		TalentLayoutParser.validate_talent_layouts(specialization_tiers, { specialization_layout }, true)
		specialization = { layout = specialization_layout, node_tiers = specialization_tiers }
	end
	Managers.data_service.talents
		:set_talents_v2(player, { layout = layout, node_tiers = tiers }, specialization)
		:next(function()
			if preset then
				local all = TalentLayoutParser.filter_layout_talents(
					profile,
					"specialization_talent_layout_file_path",
					preset.talents or {}
				)
				TalentLayoutParser.filter_layout_talents(profile, "talent_layout_file_path", tiers, all)
				ProfileUtils.save_talent_nodes_for_profile_preset(
					preset_id,
					all,
					TalentLayoutParser.talents_version(profile)
				)
			end
			talents.step, talents.t = "sync", _clock
		end)
		:catch(function(error)
			_talents_failed("save failed (" .. _short_reason(error) .. ")")
		end)
end

-- After the save the profile has to show the saved talents, read as the builder reads them; the
-- mission loads the operative's profile from the same character data. True once done;
-- _talents.failure is the hub failure, if any.
local function _run_talents()
	local talents = _talents
	if not talents then
		_start_talents()
		return false
	elseif talents.step == "sync" then
		local profile = Managers.player:local_player(1):profile()
		local shown = _profile_tiers(profile)
		local points = require(TALENTS.LAYOUT_PARSER_PATH).node_points_spent(talents.layout, talents.tiers)
		if _same_tiers(shown, talents.tiers) then
			talents.step, talents.saved = "done", true
			_log(
				string.format(
					"talents saved points=%d/%d nodes=%d added=%d",
					points,
					talents.max_points,
					_count_keys(talents.tiers),
					talents.added
				)
			)
		elseif _clock - talents.t >= TALENTS.SYNC_WAIT_S then
			_talents_failed(
				string.format(
					"profile shows nodes=%d after %d s, saved nodes=%d points=%d",
					_count_keys(shown),
					TALENTS.SYNC_WAIT_S,
					_count_keys(talents.tiers),
					points
				)
			)
		end
	end
	return talents.step == "done"
end

-- claim_penances: claims what the penance overview view lets a player claim, through the calls its
-- claims make. The view loads the penances that have a reward bundle to claim
-- (PlayerRewards.get_penance_rewards_by_source player_rewards.lua:6-15; penance_overview_view.lua:
-- 141-149,178-186), the penance track (PenanceTrackService.get_track penance_track_service.lua:11-25)
-- and the account's state in it (penance_overview_view.lua:198-216, Tracks.get_track_state
-- tracks.lua:18-44). A penance is claimable exactly when it has a bundle
-- (_can_claim_achievement_by_id :2346-2350, the claim animation aside); the view claims it with
-- PlayerRewards.claim_bundle_reward (:2308-2316,3296-3350; player_rewards.lua:25-46). Track tiers:
-- claimable_track_tiers below, claimed with Tracks.claim_track_tier (tracks.lua:54-64). The view
-- opens without a track state as an error (:203-208) and shows no penance rewards when their fetch
-- fails (:188-192); the run fails on either.
-- _run_penances returns true once every claim ran or one failed, and the failure, if any. Its
-- helpers stay in the block: the main chunk is at Lua's limit of 200 locals.
local _run_penances
do
	-- The penance track, as the penance overview view names it (penance_overview_view.lua:51).
	local PENANCE_TRACK_ID = "dec942ce-b6ba-439c-95e2-022c5d71394d"
	-- The penance view's track shows 100 points per tier (penance_overview_view.lua:1677).
	local POINTS_PER_TIER = 100
	-- { step = "fetch"|"claim"|"done", bundles, track, tiers, failure }; bundles are the penance
	-- reward bundles still to claim, tiers the track tiers still to claim (backend numbers).
	local penances

	local function failed(reason)
		penances.step, penances.failure = "done", "penances claim failed (" .. reason .. ")"
		_log(penances.failure)
	end

	-- The penance track tiers the penance view lets a player claim, as backend tier numbers in claim
	-- order. The view's track shows the account state's xpTracked as points, capped at 100 per tier
	-- (penance_overview_view.lua:1604-1621,1675-1692; view_element_wintrack.lua:183,986-1025), and
	-- marks its first state.rewarded + 1 tiers claimed (penance_overview_view.lua:1618-1620,1874-1884).
	-- It offers the first unclaimed tier whose 100 points per tier the points reach
	-- (view_element_wintrack.lua:458-488,1069), claims it as backend tier index - 1 when the points
	-- also reach the tier's xpLimit (penance_overview_view.lua:1950-1987, xpLimit :1641,1667) and
	-- then offers the next. Without a state the view adds no points, so nothing is claimable.
	-- Returns the claimable tiers and, when there is none, why: the next tier's backend number and the
	-- experience it needs by both rules, or that every tier is claimed.
	local function claimable_track_tiers(track, track_state)
		local tiers, claimable = track and track.tiers or {}, {}
		local state = track_state.state
		if not state then
			return claimable, "no track state xp"
		end
		local points = math.min(state.xpTracked or 0, POINTS_PER_TIER * #tiers)
		local next_index = state.rewarded + 2
		for index = next_index, #tiers do
			if POINTS_PER_TIER * index > points or tiers[index].xpLimit > points then
				break
			end
			claimable[#claimable + 1] = index - 1
		end
		if #claimable > 0 then
			return claimable
		end
		if next_index > #tiers then
			return claimable, string.format("xp=%d, all %d tiers claimed", state.xpTracked or 0, #tiers)
		end
		return claimable,
			string.format(
				"xp=%d, tier %d needs %d",
				state.xpTracked or 0,
				next_index - 1,
				math.max(POINTS_PER_TIER * next_index, tiers[next_index].xpLimit)
			)
	end

	-- Claims the next penance bundle, then the next track tier, one at a time as the view's claims
	-- run; done when none is left.
	local function claim_next()
		local bundle = table.remove(penances.bundles, 1)
		if bundle then
			local penance_id = bundle.sourceInfo.sourceIdentifier
			-- One bundle's claim answers its rewards in body.rewards, otherwise the view takes the claim
			-- as an issue (penance_overview_view.lua:3375-3389). Item rewards the master items know
			-- become gear as the view adds them (:3417-3450, _static_add_new_item :3526-3536, the same
			-- steps as Items.register_reward items.lua:1975-1998).
			Managers.backend.interfaces.player_rewards
				:claim_bundle_reward(bundle.id)
				:next(function(data)
					local rewards = data and data.body and data.body.rewards
					if not rewards then
						return failed("penance " .. penance_id .. " returned no rewards")
					end
					local MasterItems, Items =
						require("scripts/backend/master_items"), require("scripts/utilities/items")
					local items = 0
					for _, reward in pairs(rewards) do
						if reward.type == "item" and MasterItems.item_exists(reward.id) then
							Items.register_reward(reward.id, reward.gearId, false)
							items = items + 1
						end
					end
					_log(string.format("penance claimed %s items=%d", penance_id, items))
					claim_next()
				end)
				:catch(function(error)
					failed("penance " .. penance_id .. ": " .. _short_reason(error))
				end)
			return
		end

		local tier = table.remove(penances.tiers, 1)
		if tier then
			-- A tier's claim answers its rewards in body.rewards, otherwise the view takes it as
			-- failed; the item rewards are registered as gear (penance_overview_view.lua:3559-3574,
			-- Items.register_track_reward items.lua).
			Managers.backend.interfaces.tracks
				:claim_track_tier(PENANCE_TRACK_ID, tier)
				:next(function(data)
					local rewards = data and data.body and data.body.rewards
					if not rewards then
						return failed(string.format("track tier %d returned no rewards", tier))
					end
					local Items = require("scripts/utilities/items")
					local names = {}
					for _, reward in pairs(rewards) do
						if reward.type == "item" then
							Items.register_track_reward(reward, true)
							names[#names + 1] = tostring(reward.id)
						end
					end
					table.sort(names)
					_log(
						string.format(
							"penance track tier %d claimed items=%s",
							tier,
							#names > 0 and table.concat(names, ",") or "none"
						)
					)
					claim_next()
				end)
				:catch(function(error)
					failed(string.format("track tier %d: %s", tier, _short_reason(error)))
				end)
			return
		end
		penances.step = "done"
	end

	local function start()
		penances = { step = "fetch", bundles = {} }
		local interfaces = Managers.backend.interfaces
		interfaces.player_rewards
			:get_penance_rewards_by_source()
			:next(function(rewards)
				for i, reward in ipairs(rewards) do
					penances.bundles[i] = reward.reward_bundle
				end
				return Managers.data_service.penance_track:get_track(PENANCE_TRACK_ID)
			end)
			:next(function(track)
				penances.track = track
				return interfaces.tracks:get_track_state(PENANCE_TRACK_ID)
			end)
			:next(function(track_state)
				if not track_state then
					return failed("no penance track state")
				end
				local why
				penances.tiers, why = claimable_track_tiers(penances.track, track_state)
				_log(string.format("penances claimable=%d track_tiers=%d", #penances.bundles, #penances.tiers))
				if why then
					_log("penance track no tier reachable (" .. why .. ")")
				end
				penances.step = "claim"
				claim_next()
			end)
			:catch(function(error)
				failed("fetch failed (" .. _short_reason(error) .. ")")
			end)
	end

	_run_penances = function()
		if not penances then
			start()
		end
		return penances.step == "done", penances.failure
	end
end

-- Gives the board logic back the operative's private-game toggle that the pick switched on. The
-- logic's destroy, run by close_view now or later, writes _is_private into the save and queues it
-- (mission_board_view_logic.lua:97-106), so both get it back.
_board.restore_private = function(logic)
	local private = _board.private
	if private == nil then
		return
	end
	_board.private = nil
	logic._is_private = private
	if logic._save_data then
		logic._save_data.private_match = private
	end
	Managers.save:queue_save()
end

-- Selects the picked board mission and readies Play. The board keeps the operative's private-game
-- toggle in his save (mission_board_view_logic.lua:58-61). Online it refuses a private game alone
-- (private_error, mission_board_view.lua:1080-1085); FullSoloOffline starts it offline (FullSolo
-- early.lua skip_private_start_check). A toggle that is off is switched on through the logic's
-- setter (:543-545) for this start only, so every board run proves that; without FullSoloOffline
-- Play stays disabled. The board save's default is off (save_data.lua:154-158).
_board.select = function(view, logic, mission)
	view:set_selected_mission(mission.id) -- mission_board_view.lua:1392-1394
	_board.step, _board.t, _board.mission = "ready", _clock, mission
	_board.private = nil
	if not logic:is_private_match() then
		_board.private = false
		logic:set_private_matchmaking(true)
		_log("board: private game switched on for the start (the operative's setting is restored afterwards)")
	end
end

-- board_campaign: the board's Special Assignments page, opened as its button does
-- (_callback_open_replay_campaign_missions_view mission_board_view.lua:1806-1819). Its mission list
-- lists the story missions of the board page's danger for the campaign its panel shows
-- (refresh_mission_list view_element_campaign_mission_list.lua:1286-1358); another campaign is
-- switched to through its panel button (:1202-1236). The pick is the first mission in the campaign's
-- order (_get_campaign_missions :1276-1284, found by map as _get_mission_by_key :1012-1024 finds it)
-- that the board does not lock (is_mission_locked, as _update_info_state asks it,
-- mission_board_view.lua:1094-1101). With the list shown, Play starts the selected mission by id
-- among all board missions (:1862-1872, _mission :1291-1297). The mission, or nil while the page
-- is not ready.
_board.campaign_mission = function(view, logic)
	local campaign, list = _plan.board_campaign, view:_element("mission_list")
	if not list or list:is_playing_transition_animation() then
		return nil
	elseif not list:visible() then
		if not _board.campaign_opened then
			_board.campaign_opened = true
			_log("board: opening Special Assignments")
		end
		view:_callback_open_replay_campaign_missions_view()
		return nil
	elseif list:selected_campaign_id() ~= campaign then
		for _, button in ipairs(list._panel_button_widgets or {}) do
			if button.content.id == campaign then
				_log("board: switching Special Assignments to campaign " .. campaign)
				button.content.panel_button_hotspot.pressed_callback()
				return nil
			end
		end
		_quit("failed: board_mission: campaign " .. campaign .. " is not on the Special Assignments page")
		return nil
	end
	for _, entry in ipairs(list:_get_campaign_missions(campaign)) do
		if not _plan.board_map or entry.mission == _plan.board_map then
			local mission = list:_get_mission_by_key(entry.mission)
			if mission and not logic:is_mission_locked(mission, mission.campaign) then
				return mission
			end
		end
	end
	return nil
end

-- board_mission: in the open mission board, select the first unlocked common mission of the page the
-- board shows (lowest displayIndex) and start it with the view's own Play callback
-- (mission_board_view.lua:1862-1892) once the view enables Play (_refresh_issue :863-889, issues
-- :1066-1102). The callback closes the view only when the start went through (:1882-1891); once it
-- closed, the mission is detected and run as with stop_at=mission. A view still open after step_s
-- fails the run. board_page first turns the board to that page, board_category takes its missions
-- of that category instead of common ones. board_circumstance prefers the first of those whose
-- circumstance the board marks (not "default", mission_board_view_blueprints.lua:1802-1805),
-- side_pickups one with a side mission (the board's test, view_element_mission_board_objectives_info.lua:
-- 131), each falling back to the first one. board_campaign takes a story mission from the Special
-- Assignments page instead (_board.campaign_mission).
_board.run = function()
	local view = _view_active(_board.view) and Managers.ui:view_instance(_board.view)
	if _board.step == "started" and not view then
		_hub_phase, _board.step, _board.mission = nil, nil, nil
		return
	elseif _clock - _board.t >= _board.step_s then
		local campaign = _plan.board_campaign
		local what = _board.step == "open" and "the board showed no missions"
			or _board.step == "pick" and _plan.board_map and "story mission " .. _plan.board_map .. " missing or locked"
			or _board.step == "pick" and campaign and "no unlocked " .. campaign .. " story mission on the board page"
			or _board.step == "pick" and "no unlocked " .. (_plan.board_category or "common") .. " mission on the board page"
			or _board.step == "started" and "the board stayed open after Play"
			or "Play stayed disabled (" .. tostring(view and view._current_issue_key) .. ")"
		if view then
			_board.restore_private(view._mission_board_logic)
		end
		_quit(string.format("failed: board_mission: %s after %d s", what, _board.step_s))
		return
	elseif not view or _board.step == "started" then
		return
	elseif _board.step == "open" then
		-- Set once the board fetch resolved (mission_board_view.lua:1232-1239).
		if view._has_synced_missions_data then
			_board.step, _board.t, _board.page_requested, _board.campaign_opened = "pick", _clock, nil, nil
		end
		return
	elseif _board.step == "pick" then
		local logic, page = view._mission_board_logic, _plan.board_page
		if page then
			local pages = logic:get_page_settings()
			local index = page == "highest" and logic:get_last_unlocked_page() or nil
			for i, setting in ipairs(pages) do
				index = setting.name == page and i or index
			end
			if view._page_index ~= index then
				-- Requested as the page indicator does (on_indicator_pressed mission_board_view_settings.lua:
				-- 424, _request_page_at mission_board_view.lua:238-240). The logic turns only to an
				-- unlocked page (mission_board_view_logic.lua:147-158,187-198); the view then opens it
				-- with that page's missions (mission_board_view.lua:1104-1126,317-355).
				if not (index and logic:page_is_unlocked(index)) then
					_quit("failed: board_mission: board page " .. page .. " is locked for the operative")
				elseif not _board.page_requested then
					_board.page_requested = true
					_log("board: turning to page " .. pages[index].name)
					view:_request_page_at(index)
				end
				return
			end
		end
		if _plan.board_campaign then
			local mission = _board.campaign_mission(view, logic)
			if mission then
				_board.select(view, logic, mission)
			end
			return
		end
		-- The page's missions by id (mission_board_view.lua:1238,1291-1297); is_mission_locked as the
		-- view asks it (:1098). A mission without displayIndex comes last. Only a mission with its widget
		-- shown is taken: the view clears a selection without one (:771-777), and a turned-to page adds its
		-- widgets only once the old page's have left (:779-818; run 32a pressed Play on a cleared selection).
		local category, best, marked = _plan.board_category or "common", nil, nil
		local function before(mission, other)
			return not other or (mission.displayIndex or math.huge) < (other.displayIndex or math.huge)
		end
		local function wanted(mission)
			return (not _plan.board_circumstance or mission.circumstance ~= nil and mission.circumstance ~= "default")
				and (not _plan.side_pickups or not not mission.sideMission)
		end
		for _, mission in pairs(view._filtered_missions or {}) do
			if
				mission.category == category
				and not logic:is_mission_locked(mission, mission.campaign)
				and view._widgets_by_name[mission.id]
			then
				best = before(mission, best) and mission or best
				marked = wanted(mission) and before(mission, marked) and mission or marked
			end
		end
		if best and (_plan.board_circumstance or _plan.side_pickups) then
			if marked then
				best = marked
			else
				local wants = _plan.board_circumstance and _plan.side_pickups and "a circumstance and a side mission"
					or _plan.board_circumstance and "a circumstance"
					or "a side mission"
				_log(
					string.format(
						"board: no unlocked %s mission with %s on the board page; taking the first %s mission",
						category,
						wants,
						category
					)
				)
			end
		end
		if best then
			_board.select(view, logic, best)
		end
		return
	elseif not view.can_start_mission then
		return
	end

	local mission = _board.mission
	_log(
		string.format(
			"board mission started (map=%s category=%s challenge=%s resistance=%s circumstance=%s"
				.. " side_mission=%s credits=%s xp=%s)",
			mission.map,
			mission.category,
			tostring(mission.challenge),
			tostring(mission.resistance),
			tostring(mission.circumstance),
			tostring(mission.sideMission or "none"),
			tostring(mission.credits),
			tostring(mission.xp)
		)
	)
	_board.step, _board.t, _board.mission = "started", _clock, nil
	local logic = view._mission_board_logic
	view:_callback_start_selected_mission()
	-- The callback read the toggle before starting (mission_board_view.lua:1869) and closes the view
	-- (:1891) when the start went through.
	_board.restore_private(logic)
end

-- havoc_mission: in the open Havoc terminal, once the view fetched the operative's order it is in
-- state "key" (havoc_background_view.lua:358-416; "no_key" or "off_cadence" have no mission to
-- start) and its key option opens HavocPlayView as the active tab view (:205-219, the option's tab
-- havoc_background_view_definitions.lua:206-275, set_active_view_instance
-- tabbed_menu_view_base.lua:132-133). Play is pressed through the play view's own callback once the
-- view enables its button (_update_can_play havoc_play_view.lua:795-871, the callback's checks
-- :495-498); a started mission closes the terminal (:511-523, on_back_pressed :644-664). The mission
-- is then detected as for board_mission. The order's rank and charges come from the order the view
-- shows (havoc_order.data.rank, havoc_order.charges; havoc_play_view.lua:123-142).
_board.run_havoc = function()
	local view = _view_active(_board.havoc_view) and Managers.ui:view_instance(_board.havoc_view)
	-- The havoc view's engine objects; the step checks below rule out nil before any field read.
	---@type any
	local play = view and view._active_view_instance
	---@type any
	local button = play and play._widgets_by_name and play._widgets_by_name.play_button
	if _board.step == "started" and not view then
		_hub_phase, _board.step = nil, nil
		return
	elseif view and _board.step == "open" and view._current_state and view._current_state ~= "key" then
		_quit(
			string.format(
				"failed: havoc_mission: the havoc terminal has no order to play (state=%s)",
				view._current_state
			)
		)
		return
	elseif _clock - _board.t >= _board.step_s then
		local info = play and play._widgets_by_name and play._widgets_by_name.play_button_disabled_info
		local what = _board.step == "open" and "the havoc terminal showed no order"
			or _board.step == "started" and "the havoc terminal stayed open after Play"
			or "Play stayed disabled (" .. tostring(info and info.content and info.content.text) .. ")"
		_quit(string.format("failed: havoc_mission: %s after %d s", what, _board.step_s))
		return
	elseif not view or _board.step == "started" then
		return
	elseif _board.step == "open" then
		if view._current_state == "key" and button then
			_board.step, _board.t = "ready", _clock
		end
		return
	elseif not (play.can_start_mission and button.content.hotspot.disabled == false) then
		return
	end

	local order = view.havoc_order
	_log(
		string.format(
			"havoc mission started (rank=%s charges=%s)",
			tostring(order and order.data and order.data.rank),
			tostring(order and order.charges)
		)
	)
	_board.step, _board.t = "started", _clock
	play:_cb_on_mission_start()
end

-- horde_mission: the Psykhanium terminal (TrainingGroundsView, a vendor interaction view) has the
-- Mortis Trials as its first option, whose press opens HordePlayView as its tab view
-- (training_grounds_view_definitions.lua:463-498). The option button gets its press only once the
-- onboarding chapter play_training is complete and the journey unlocked the hordes mode (:834-853);
-- the press is its hotspot callback, as for contracts. The play view keeps one horde mission per
-- danger from the board, sorted by danger, and disables the options of dangers the operative has
-- not unlocked (_fetch_success horde_play_view.lua:265-332); _initialized is set once it shows
-- missions. The highest enabled option is selected as its press does (_set_selected_option :343-366,
-- _cb_on_options_button_pressed :368-371) and Play goes through the view's callback once
-- _update_can_start_mission allows it (:529-574); the callback closes the terminal and asks the
-- party for the mission (:230-249). Online a private game alone locks Play (:550-555);
-- FullSoloOffline starts it offline (FullSolo early.lua skip_private_start_check). A private game
-- that is off is switched on through the view's toggle (:780-803), so every trial run proves that;
-- without FullSoloOffline Play stays locked. The board save gets the operative's setting back after
-- the start.
_board.run_horde = function()
	local terminal = _view_active("training_grounds_view") and Managers.ui:view_instance("training_grounds_view")
	-- The horde views' engine objects; the step checks below rule out nil before any field read.
	---@type any
	local play = terminal and _view_active("horde_play_view") and Managers.ui:view_instance("horde_play_view")
	if _board.step == "started" and not terminal then
		_hub_phase, _board.step = nil, nil
		return
	elseif _clock - _board.t >= _board.step_s then
		local what = _board.step == "open" and "the psykhanium terminal showed no Mortis Trials option"
			or _board.step == "pick" and "the Mortis Trials showed no trial"
			or _board.step == "started" and "the psykhanium terminal stayed open after Play"
			or "Play stayed locked (" .. tostring(play and play._info_text) .. ")"
		if _board.restore then
			_board.restore()
			_board.restore = nil
		end
		_quit(string.format("failed: horde_mission: %s after %d s", what, _board.step_s))
		return
	elseif not terminal or _board.step == "started" then
		return
	elseif _board.step == "open" then
		local button = terminal._button_widgets and terminal._button_widgets[1]
		if not button then
			return
		end
		local press = button.content.hotspot.pressed_callback
		if not press then
			local reason = button.content.level_requirement_met == false and "the player journey has not unlocked them"
				or "the onboarding training is not complete"
			_quit("failed: horde_mission: Mortis Trials are locked for the operative (" .. reason .. ")")
			return
		end
		_log("horde: opening the Mortis Trials")
		press()
		_board.step, _board.t = "pick", _clock
		return
	elseif _board.step == "pick" then
		if not (play and play._initialized and play._option_widgets) then
			return
		end
		local index
		for i, widget in ipairs(play._option_widgets) do
			index = widget.content.hotspot.disabled and index or i
		end
		if not index then
			_quit("failed: horde_mission: no Mortis Trial danger is unlocked for the operative")
			return
		end
		play:_set_selected_option(index, true)
		_board.step, _board.t = "ready", _clock
		_log(string.format("horde: selected trial %d of %d", index, #play._option_widgets))
		local save_data = play._mission_board_save_data
		if not play._private_match then
			local private = save_data and save_data.private_matchmaking
			play:_callback_toggle_private_matchmaking()
			_board.restore = function()
				if save_data then
					save_data.private_matchmaking = private
					Managers.save:queue_save()
				end
			end
			_log("horde: private game switched on for the start (the operative's setting is restored afterwards)")
		end
		return
	elseif not (play and play.can_start_mission) then
		return
	end

	local mission = play._selected_mission or {}
	_log(
		string.format(
			"horde mission started (map=%s challenge=%s resistance=%s circumstance=%s credits=%s xp=%s)",
			tostring(mission.map),
			tostring(mission.challenge),
			tostring(mission.resistance),
			tostring(mission.circumstance),
			tostring(mission.credits),
			tostring(mission.xp)
		)
	)
	_board.step, _board.t = "started", _clock
	play:_cb_on_mission_start()
	if _board.restore then
		_board.restore()
		_board.restore = nil
	end
end

-- expedition_mission: the expedition terminal (ExpeditionView) fetches the expedition nodes and the
-- journey data and then sets _has_fetched (_fetch_data expedition_view.lua:65-142; a failed fetch
-- closes it). Once its nodes' enter animation finished it preselects the quickplay button
-- (:479-488, :523-530). The pick takes the highest danger page that is unlocked (pages: the dangers
-- above uprising, is_unlocked from the threat level, _create_page_settings :1100-1133) and has an
-- unlocked node with a mission of that danger: nodes in _selectables order, not the quickplay button
-- (:1204-1206), unlock_status unlocked (expedition_service.lua:13; the view's check :894-900), the
-- mission found as get_selected_mission_data finds it (:1434-1447, _find_mission_of_difficulty
-- :1006-1018). The page is turned to as request_page_at does (:1182-1190) and the node selected as
-- the quickplay preselect does (_set_hovered and _set_selection :523-530,1284-1358). Play goes
-- through the view's callback once _update_can_start_mission allows it (:823-903); the callback asks
-- the party for the node's mission and closes the view (:1020-1060). Online a private game alone
-- locks Play (:880-891); FullSoloOffline starts it offline (FullSolo early.lua
-- skip_private_start_check). A public game is switched to private through the view's toggle
-- (:955-976), so every expedition run proves that; without FullSoloOffline Play stays locked. The
-- expedition save gets the operative's setting back after the start (set_saved_match_visibility
-- :1425-1432).
_board.run_expedition = function()
	-- The expedition view's engine object; the step checks below rule out nil before any field read.
	---@type any
	local view = _view_active("expedition_view") and Managers.ui:view_instance("expedition_view")
	if _board.step == "started" and not view then
		_hub_phase, _board.step = nil, nil
		return
	elseif _clock - _board.t >= _board.step_s then
		-- The lock's reason as get_can_start_mission returns it (expedition_view.lua:1415-1423).
		local what = _board.step == "open" and "the expedition terminal showed no nodes"
			or _board.step == "started" and "the expedition terminal stayed open after Play"
			or "Play stayed locked (" .. tostring(view and view._info_text) .. ")"
		if _board.restore then
			_board.restore()
			_board.restore = nil
		end
		_quit(string.format("failed: expedition_mission: %s after %d s", what, _board.step_s))
		return
	elseif not view or _board.step == "started" then
		return
	elseif _board.step == "open" then
		if view:get_has_fetched() and view:node_enter_anim_finished() then
			_board.step, _board.t = "pick", _clock
		end
		return
	elseif _board.step == "pick" then
		local pages, nodes = view._page_settings, view._selectables or {}
		local indices = {}
		for index in pairs(nodes) do
			indices[#indices + 1] = index
		end
		table.sort(indices)
		local page_index, node
		for i = #pages, 1, -1 do
			local filter = pages[i].filter
			for _, index in ipairs(pages[i].is_unlocked and not node and indices or {}) do
				local candidate = nodes[index]
				if
					not node
					and not view:_is_quickplay_button(candidate)
					and candidate.unlock_status == "unlocked"
					and view:_find_mission_of_difficulty(candidate.missions, filter.challenge, filter.resistance)
				then
					page_index, node = i, candidate
				end
			end
		end
		if not node then
			_quit("failed: expedition_mission: no unlocked expedition node has a mission at an unlocked danger")
			return
		end
		view:request_page_at(page_index)
		view:_set_hovered(node)
		view:_set_selection(node)
		_board.step, _board.t = "ready", _clock
		_log(string.format("expedition: selected node %s on page %s", tostring(node.id), pages[page_index].name))
		local save_data = view.save_data
		if view._current_match_visibility == "public" then
			local private = save_data.private_match
			view:cb_toggle_private_match()
			_board.restore = function()
				save_data.private_match = private
				Managers.save:queue_save()
			end
			_log("expedition: private game switched on for the start (the operative's setting is restored afterwards)")
		end
		return
	elseif not view:get_can_start_mission() then
		return
	end

	local mission = view:get_selected_mission_data() or {}
	_log(
		string.format(
			"expedition mission started (node=%s map=%s challenge=%s resistance=%s credits=%s xp=%s)",
			tostring(view:get_selection().id),
			tostring(mission.map),
			tostring(mission.challenge),
			tostring(mission.resistance),
			tostring(mission.credits),
			tostring(mission.xp)
		)
	)
	_board.step, _board.t = "started", _clock
	view:cb_start_selected_mission()
	if _board.restore then
		_board.restore()
		_board.restore = nil
	end
end

-- havoc_reward and exchange_offers: hub check steps beside the facility views; reward and exchange
-- hold their state, with failure the hub failure, if any. One table: the chunk is near Lua's
-- 200-local limit.
local _hub_extra = {}

-- havoc_reward: after the contracts, opens the Havoc terminal as its hub interaction does. Before it
-- enters, the terminal asks for the latest Havoc week; an ended week without its reward syncs the
-- account's Havoc state, which claims the reward, and keeps it as _rewards of type "week" with the
-- amount per currency (_initialize_havoc_state havoc_background_view.lua:264-303,
-- havoc_service.lua:303-318). A rank or charge change since the last visit is a "promotion" reward
-- (:26-42). The view enters once that fetch completed (is_view_requirements_complete :445-450,
-- base_view.lua:254-269) and then presents _rewards through its rewarding option, which opens
-- HavocRewardPresentationView as its tab view (on_enter havoc_background_view.lua:245-262,
-- _setup_rewarding_ui :232-243). The presentation shows FACILITY_SHOWN_S, then its continue
-- (havoc_reward_presentation_view.lua:135-138) resets the terminal to its order (:425-443), and the
-- terminal closes. Havoc unlocks at level 30 (player_progression_unlocks.lua:13). True once done.
_hub_extra.run_havoc_reward = function()
	local reward = _hub_extra.reward
	local function finish(failure)
		reward.failure, reward.step = failure, "done"
		if failure then
			_log(failure)
		end
		if _view_active(_board.havoc_view) then
			Managers.ui:close_view(_board.havoc_view)
		end
	end
	if not reward then
		reward = { step = "open", t = _clock }
		_hub_extra.reward = reward
		local level = Managers.player:local_player(1):profile().current_level or 0
		local needed = require(PROGRESSION_UNLOCKS_PATH).havoc_missions
		if level < needed then
			finish(string.format("havoc reward needs operative level %d (level=%d)", needed, level))
		elseif not Managers.ui:open_view(_board.havoc_view, nil, nil, nil, nil, { hub_interaction = true }) then
			finish("havoc reward: the havoc terminal did not open")
		else
			_log("havoc reward: opening the havoc terminal")
		end
		return reward.step == "done"
	end

	-- The havoc views' engine objects; the step checks below rule out nil before any field read.
	---@type any
	local view = _view_active(_board.havoc_view) and Managers.ui:view_instance(_board.havoc_view)
	---@type any
	local presentation = view
		and _view_active("havoc_reward_presentation_view")
		and Managers.ui:view_instance("havoc_reward_presentation_view")
	if _clock - reward.t >= _board.step_s then
		local what = reward.step == "open" and "the havoc terminal did not enter"
			or reward.step == "present" and "the reward presentation did not show"
			or "the havoc terminal kept the reward after its continue"
		finish(string.format("havoc reward: %s after %d s", what, _board.step_s))
	elseif not (view and view:entered()) then
		return false
	elseif reward.step == "open" then
		local rewards = view._rewards
		if not rewards then
			_log("havoc reward: none offered (state=" .. tostring(view._current_state) .. ")")
			finish(nil)
		elseif rewards.type == "week" then
			local amounts = {}
			for currency, amount in pairs(rewards.rewards or {}) do
				amounts[#amounts + 1] = currency .. "=" .. tostring(amount)
			end
			table.sort(amounts)
			_log(
				string.format(
					"havoc reward week rank=%s %s",
					tostring(rewards.previous and rewards.previous.rank),
					#amounts > 0 and table.concat(amounts, " ") or "none"
				)
			)
			reward.step, reward.t = "present", _clock
		else
			local previous, current = rewards.previous or {}, rewards.current or {}
			_log(
				string.format(
					"havoc reward %s rank=%s->%s charges=%s->%s",
					tostring(rewards.type),
					tostring(previous.rank),
					tostring(current.rank),
					tostring(previous.charges),
					tostring(current.charges)
				)
			)
			reward.step, reward.t = "present", _clock
		end
	elseif reward.step == "present" then
		if presentation and presentation:entered() then
			reward.step, reward.t = "shown", _clock
		end
	elseif reward.step == "shown" then
		if _clock - reward.t >= HUB.FACILITY_SHOWN_S then
			presentation:cb_on_continue_pressed()
			reward.step, reward.t = "continue", _clock
		end
	elseif not view._rewards then
		_log("havoc reward: presentation closed")
		finish(nil)
	end
	return reward.step == "done"
end

-- exchange_offers: in the credits vendor's shown step, presses its first option, the Armoury
-- Exchange's weapons (credits_vendor_background_view_definitions.lua:99-160; the press as for
-- contracts, vendor_interaction_view_base.lua:339-418). Its tab view CreditsVendorView fetches the
-- personal credits store and marks the offers the inventory holds as owned
-- (credits_vendor_view.lua:42-83); the store's offers become _offers (vendor_view_base.lua:231-262).
-- The background view's close closes the tab (tabbed_menu_view_base.lua:42-52,499-510). True once
-- done.
_hub_extra.run_exchange = function()
	local exchange = _hub_extra.exchange
	if not exchange then
		exchange = { step = "press", t = _clock }
		_hub_extra.exchange = exchange
	end
	if exchange.step == "press" then
		local view = Managers.ui:view_instance(HUB.VENDOR_VIEW)
		local button = view and view._button_widgets and view._button_widgets[1]
		local press = button and button.content.hotspot.pressed_callback
		if press then
			_log("exchange: opening the weapon tab")
			press()
			exchange.step, exchange.t = "fetch", _clock
		end
	else
		local tab = _view_active("credits_vendor_view") and Managers.ui:view_instance("credits_vendor_view")
		local offers = tab and tab._offers
		if offers then
			local active, owned = 0, 0
			for _, offer in ipairs(offers) do
				active = offer.state == "active" and active + 1 or active
				owned = offer.state == "owned" and owned + 1 or owned
			end
			_log(string.format("exchange offers=%d active=%d owned=%d", #offers, active, owned))
			exchange.step = "done"
		end
	end
	if exchange.step ~= "done" and _clock - exchange.t >= HUB.VIEW_WAIT_S then
		exchange.failure = string.format(
			"exchange offers: %s after %d s",
			exchange.step == "press" and "the credits vendor showed no weapon option"
				or "the weapon tab fetched no store",
			HUB.VIEW_WAIT_S
		)
		_log(exchange.failure)
		exchange.step = "done"
	end
	return exchange.step == "done"
end

local function _run_hub()
	if _hub_phase == "board" then
		_board[_board.active.run]()
		return
	end
	if _hub_phase == "launching" then
		if _game_mode_name() == "hub" and _local_player_unit() then
			_hub_phase, _hub_reached_t, _hub_step = "in_hub", _clock, "journey"
			_hub_views, _hub_view_index = { HUB.VENDOR_VIEW }, 0
			_log("hub reached")
			_cosmetic.log_weapons()
		end
		return
	end

	local mission_board = Managers.data_service.mission_board
	if _hub_step == "journey" then
		-- The mission board's own readiness check (mission_board_view_logic.lua:975,
		-- mission_board_service.lua:178-180); get_block_reason as ViewInteraction._is_blocked
		-- asks it for each facility (view_interaction.lua:97-104).
		if mission_board:has_cached_progression_data() then
			local PlayerProgressionUnlocks = require("scripts/settings/player/player_progression_unlocks")
			_hub_views = { HUB.VENDOR_VIEW }
			for _, view_name in ipairs(HUB.FACILITIES) do
				local block_reason = mission_board:get_block_reason(
					"hub_facility",
					PlayerProgressionUnlocks[HUB.FACILITY_UNLOCKS[view_name]]
				)
				if block_reason then
					_log(string.format("hub facility %s blocked (%s)", view_name, block_reason))
				else
					_log(string.format("hub facility %s unlocked", view_name))
				end
				if view_name == CONTRACTS.VIEW and _plan.contracts then
					-- The contracts step opens it.
					_contracts_blocked = block_reason
				elseif view_name ~= HUB.VENDOR_VIEW and not block_reason then
					_hub_views[#_hub_views + 1] = view_name
				end
			end
		elseif _clock - _hub_reached_t < HUB.JOURNEY_WAIT_S then
			return
		else
			_log("hub journey data missing")
			_hub_failure = _hub_failure or "hub journey data missing"
		end
		_hub_views[#_hub_views + 1] = HUB.INVENTORY_VIEW
		_hub_step = "wallet"
		_start_state_report()
		return
	elseif _hub_step == "wallet" then
		-- The main menu's wallet echo, purchase and equip, in the hub; the crafting runs between
		-- the purchase and the equip, the blessing purchase after them. Then the contracts, before
		-- the facility views.
		if not _state_report_done() then
			return
		elseif _plan.buy_offer and not _purchase then
			_start_purchase()
			return
		elseif not _purchase_done() or not _craft_done() or not _equip_done() or not _blessing_done() then
			return
		end
		if _purchase and _purchase.state == "failed" then
			_hub_failure = _hub_failure or _purchase_failure()
		elseif _craft and _craft.failure then
			_hub_failure = _hub_failure or _craft.failure
		elseif _equip and _equip.state == "failed" then
			_hub_failure = _hub_failure or ("equip failed (" .. _equip.reason .. ")")
		elseif _blessing and _blessing.failure then
			_hub_failure = _hub_failure or _blessing.failure
		end

		_hub_step = _plan.talents and "talents"
			or _plan.claim_penances and "penances"
			or _plan.contracts and "contracts"
			or _plan.havoc_reward and "havoc_reward"
			or "next_view"
		return
	elseif _hub_step == "talents" then
		if _run_talents() then
			_hub_failure = _hub_failure or _talents.failure
			_hub_step = _plan.claim_penances and "penances"
				or _plan.contracts and "contracts"
				or _plan.havoc_reward and "havoc_reward"
				or "next_view"
		end
		return
	elseif _hub_step == "penances" then
		local done, failure = _run_penances()
		if done then
			_hub_failure = _hub_failure or failure
			_hub_step = _plan.contracts and "contracts" or _plan.havoc_reward and "havoc_reward" or "next_view"
		end
		return
	elseif _hub_step == "contracts" then
		if _run_contracts() then
			_hub_failure = _hub_failure or _contract.failure
			_hub_step = _plan.havoc_reward and "havoc_reward" or "next_view"
		end
		return
	elseif _hub_step == "havoc_reward" then
		if _hub_extra.run_havoc_reward() then
			_hub_failure = _hub_failure or _hub_extra.reward.failure
			_hub_step = "next_view"
		end
		return
	elseif _hub_step == "next_view" and _plan.buy_cosmetic and not _cosmetic.done() then
		if _cosmetic.run() then
			_hub_failure = _hub_failure or _cosmetic.failure()
		end
		return
	elseif _hub_step == "next_view" then
		-- Opens each view as ViewInteraction._start does without its first-visit video
		-- (view_interaction.lua:133-153; UIManager.open_view ui_manager.lua:591-621 returns false
		-- when the view is unavailable or fails its validation): the credits vendor, then every
		-- other facility reported unlocked, then the inventory as its hotkey does (no context).
		_hub_view_index = _hub_view_index + 1
		local view_name = _hub_views[_hub_view_index]
		if view_name then
			_hub_step, _hub_step_t = "open", _clock
			local context = view_name ~= HUB.INVENTORY_VIEW and { hub_interaction = true } or nil
			if not Managers.ui:open_view(view_name, nil, nil, nil, nil, context) then
				_hub_view_failed(view_name, "open_view refused")
			end
			return
		end
	elseif _hub_step == "open" then
		-- UIManager.view_active (ui_manager.lua:651-653).
		local view_name = _hub_views[_hub_view_index]
		if _view_active(view_name) then
			_log(string.format("hub view %s opened", view_name))
			_hub_step, _hub_step_t = "shown", _clock
		elseif _clock - _hub_step_t >= HUB.VIEW_WAIT_S then
			_hub_view_failed(view_name, string.format("not active after %d s", HUB.VIEW_WAIT_S))
		end
		return
	elseif _hub_step == "shown" then
		local view_name = _hub_views[_hub_view_index]
		local exchange = _hub_extra.exchange
		if view_name == HUB.VENDOR_VIEW and _plan.exchange_offers and not (exchange and exchange.step == "done") then
			if _hub_extra.run_exchange() then
				_hub_failure = _hub_failure or _hub_extra.exchange.failure
			end
			return
		end
		local shown_s = view_name == HUB.VENDOR_VIEW and HUB.VIEW_SHOWN_S
			or view_name == HUB.INVENTORY_VIEW and HUB.INVENTORY_SHOWN_S
			or HUB.FACILITY_SHOWN_S
		if _clock - _hub_step_t >= shown_s then
			Managers.ui:close_view(view_name) -- ui_manager.lua:643-645
			_hub_step = "next_view"
		end
		return
	end

	_log("hub checks done")
	-- The first failed check fails the run; blocked facilities are only reported.
	if _hub_failure then
		_quit("failed: " .. _hub_failure)
		return
	elseif _plan.stop_at == "hub_mission" then
		_start_mission_from_hub()
		return
	elseif _plan.after_end ~= "main_menu" then
		_quit("hub checks done")
		return
	end
	_hub_phase = "leaving"
	_main_menu_since_t, _last_menu_action_t = nil, nil
end

local function _return_to_main_menu()
	if _main_menu_settled() then
		if not _operative_reported then
			_report_operative()
			_start_state_report()
		end
		if not _state_report_done() then
			return
		end
		_log("reached the main menu")
		_quit(_mission_lost and "failed: mission lost" or "returned to main menu")
		return
	elseif _view_active("main_menu_view") then
		_main_menu_arrived = true
		return
	elseif _main_menu_arrived then
		-- The game left the main menu again before it settled (FullSolo continues to its hub from
		-- there by itself). The return happened; leaving again would only start over.
		_log("reached the main menu (left again before it settled)")
		_quit(_mission_lost and "failed: mission lost" or "returned to main menu")
		return
	end

	-- Leave only once the end-of-round screen is done; StateGameScore then moves on by itself
	-- (state_game_score.lua:84-103, mechanism_adventure.lua:348-362).
	if _in_game_score or _view_active("end_view") or not _menu_action_due() then
		return
	end

	-- Same call as the system menu's "Exit to main menu" (system_view_content_list.lua:410).
	_last_menu_action_t = _clock
	_log("exiting to the main menu")
	Managers.multiplayer_session:leave("exit_to_main_menu")
end

-- after_end=hub: back to the hub after the mission. A game that stays in the finished mission
-- after the end-of-round screen is left to the main menu as with after_end=main_menu; from there
-- the game itself must go on to the hub (FullSolo presses the main menu's Play button), so once the
-- main menu was seen the autopilot only waits. The hub counts as reached as with stop_at=hub; there
-- the mission count, wallet and level are echoed, then the next of missions=N starts or the run quits.
local function _return_to_hub()
	if _hub_return_reached then
		if not _state_report_done() then
			return
		elseif _mission_lost then
			_quit("failed: mission lost")
		elseif _missions_ended < _plan.missions then
			_start_next_mission()
		else
			_quit("returned to the hub")
		end
		return
	elseif _game_mode_name() == "hub" and _local_player_unit() then
		_hub_return_reached = true
		_log("hub reached")
		_cosmetic.log_weapons()
		_log(
			string.format(
				"mission %d of %d ended (%s)",
				_missions_ended,
				_plan.missions,
				_mission_outcome or "outcome unknown"
			)
		)
		_start_state_report()
		return
	elseif _view_active("main_menu_view") then
		if not _hub_return_menu_seen then
			_hub_return_menu_seen = true
			_log("reached the main menu; waiting for the hub")
		end
		_main_menu_since_t = _main_menu_since_t or _clock
		if _clock - _main_menu_since_t >= HUB.RETURN_MENU_S then
			_quit(string.format("failed: main menu open for %d s, hub not reached", HUB.RETURN_MENU_S))
		end
		return
	end

	_main_menu_since_t = nil
	-- Leave only from the finished mission itself, once the end-of-round screen is done: not while
	-- the game loads on (no game mode) or once it is on its way from the main menu to the hub.
	local game_mode_name = _game_mode_name()
	if
		_hub_return_menu_seen
		or game_mode_name == nil
		or NON_MISSION_GAME_MODES[game_mode_name]
		or _in_game_score
		or _view_active("end_view")
		or not _menu_action_due()
	then
		return
	end

	_last_menu_action_t = _clock
	_log("exiting to the main menu")
	Managers.multiplayer_session:leave("exit_to_main_menu")
end

function mod.is_active()
	return _plan ~= nil and not _finished
end

function mod.plan_value(key)
	return _raw_plan and _raw_plan[key]
end

function mod.mission_elapsed_s()
	return _mission_elapsed_s()
end

function mod.update(dt)
	if not _plan or _finished then
		return
	end

	_clock = _clock + dt
	if _clock >= _plan.timeout_s then
		_quit("timeout")
	elseif _plan_refusal then
		_quit("failed: " .. _plan_refusal)
	elseif _account_key and not rawget(_G, "FULLSOLO_OFFLINE") then
		_quit("failed: " .. _account_key .. " needs FullSoloOffline (it changes the account)")
	elseif _mission_ended and _plan.after_end == "hub" then
		_return_to_hub()
	elseif _mission_ended or _hub_phase == "leaving" then
		_return_to_main_menu()
	elseif _hub_phase then
		_run_hub()
	elseif _create_step and _create_step ~= "done" then
		_run_create()
	elseif _mission_start_t then
		if not _companion_reported then
			_report_mission_companion()
		end
		-- the mission runs in the GameplayStateRun.update hook
	elseif _in_mission() then
		_mission_start_t = _clock
		_log("mission started")
		_report_mission_loadout()
		_report_mission_talents()
	else
		_drive_menus()
	end
end

function mod.on_game_state_changed(status, state)
	if state == "StateTitle" then
		_state_title_exited = status == "exit"
	elseif state == "StateGameScore" then
		_in_game_score = status == "enter"
	end

	-- The created operative is selected and the game leaves the main menu by itself, to the hub
	-- through find_available_session (state_main_menu.lua:493-498, :567-580): stop_at=main_menu ends
	-- here, hub and hub_mission run the hub checks as after the Play button. With backend answers
	-- that resolve at once StateMainMenu can leave in the update that took the upload result
	-- (:537-580), before _run_create saw it, so the upload step is read here first.
	if
		_plan
		and not _finished
		and status == "exit"
		and state == "StateMainMenu"
		and (_create_step == "upload" or _create_step == "leaving")
	then
		if _create_step == "upload" then
			_run_create()
		end
		if _create_step ~= "leaving" then
			return
		end

		_create_step = "done"
		if _plan.stop_at == "main_menu" then
			_quit("operative created")
		else
			_hub_phase = "launching"
			_log("continuing to the hub")
		end
		return
	end

	-- Between the main menu and the end of the hub checks only loading and gameplay states belong
	-- to the run; anything else (StateError, a fall back to StateMainMenu) ends it.
	if _plan and not _finished and (_hub_phase == "launching" or _hub_phase == "in_hub") then
		if status == "enter" and not HUB.PATH_STATES[state] and not state:find("^Gameplay") then
			_log("hub run entered " .. state)
			_quit("failed: hub run left the path (" .. state .. ")")
		end
		return
	end

	if not _plan or _finished or _mission_ended or not _mission_start_t then
		return
	end

	if status == "exit" and state == "GameplayStateRun" then
		if _plan.horde_first_wave then
			_quit("failed: horde_first_wave: mission ended before first-wave proof")
			return
		elseif _plan.mission_end == "opening" then
			_quit("failed: opening: mission ended before the checkpoint")
			return
		end
		_mission_ended = true
		_missions_ended = _missions_ended + 1
		_log("mission ended")
		if _plan.after_end == "quit" then
			_quit("mission ended")
		else
			-- Give the game MENU.RETRY_S to enter StateGameScore before the first leave.
			_last_menu_action_t = _clock
			_main_menu_since_t = nil
		end
	end
end

---@diagnostic disable-next-line: cast-local-type -- nil without a plan file; the hooks return before reading it then
_raw_plan, _plan = _read_plan()
if _plan then
	---@cast _raw_plan table<string, string> _read_plan returns both tables or neither
	local parts = {}
	for _, key in ipairs(PLAN_KEYS) do
		local value = _plan[key]
		if value ~= nil then
			parts[#parts + 1] = key .. "=" .. (type(value) == "table" and table.concat(value, ",") or tostring(value))
		end
	end
	_log("plan loaded (" .. table.concat(parts, ", ") .. ")")
	local craft = _plan.craft or {}
	local sacrifice_at
	for i, op in ipairs(craft) do
		sacrifice_at = sacrifice_at or op == "sacrifice" and i or nil
	end
	for _, key in ipairs(ACCOUNT_KEYS) do
		_account_key = _account_key or _plan[key] and key or nil
	end
	-- The plan's hub terminal starts, in _board.starts order.
	local starts = {}
	for _, start in ipairs(_board.starts) do
		starts[#starts + 1] = _plan[start.key] and start.key or nil
	end
	-- Only hub_mission starts missions from the hub, only after_end=hub comes back there, and
	-- mission_end=quit quits the game inside the first mission.
	if
		_plan.missions > 1
		and not (
			_plan.stop_at == "hub_mission"
			and _plan.after_end == "hub"
			and (_plan.mission_end == "complete" or _plan.mission_end == "run_through")
		)
	then
		_plan_refusal =
			"missions above 1 need stop_at=hub_mission, after_end=hub and mission_end complete or run_through"
	elseif _plan.equip_bought and not _plan.buy_offer then
		_plan_refusal = "equip_bought needs buy_offer"
	elseif _plan.buy_kind and not _plan.buy_offer then
		_plan_refusal = "buy_kind needs buy_offer"
	elseif _plan.buy_kind == "gadget" and _plan.buy_offer == "armoury" then
		_plan_refusal = "buy_kind=gadget needs buy_offer credits or marks"
	elseif _raw_plan.import_choices and not _plan.import_choices then
		_plan_refusal = "invalid import_choices (use import and keep)"
	elseif
		_plan.import_choices
		and (_plan.stop_at ~= "main_menu" or _plan.create_operative or _plan.buy_offer or _plan.select_archetype)
	then
		_plan_refusal = "import_choices needs stop_at=main_menu, without creating, buying or selecting an operative"
	elseif _raw_plan.craft and not _plan.craft then
		_plan_refusal = "invalid craft '" .. _raw_plan.craft .. "'"
	elseif _plan.craft and not _plan.buy_offer then
		_plan_refusal = "craft needs buy_offer"
	-- Hadron is a hub facility; the crafting runs in the hub's purchase step.
	elseif _plan.craft and not HUB.STOPS[_plan.stop_at] then
		_plan_refusal = "craft needs stop_at=hub or hub_mission"
	-- A sacrifice destroys the item, so nothing can craft or equip it afterwards.
	elseif sacrifice_at and sacrifice_at < #craft then
		_plan_refusal = "craft sacrifice must be the last operation"
	elseif sacrifice_at and _plan.equip_bought then
		_plan_refusal = "craft sacrifice destroys the item equip_bought equips"
	elseif _plan.contracts and not HUB.STOPS[_plan.stop_at] then
		_plan_refusal = "contracts needs stop_at=hub or hub_mission"
	elseif _plan.contract_reroll and not _plan.contracts then
		_plan_refusal = "contract_reroll needs contracts"
	-- The mastery view opens from the inventory, which the hub's run reaches.
	elseif _plan.buy_blessing and not HUB.STOPS[_plan.stop_at] then
		_plan_refusal = "buy_blessing needs stop_at=hub or hub_mission"
	-- The talent builder opens from the inventory, which the hub's run reaches.
	elseif _plan.talents and not HUB.STOPS[_plan.stop_at] then
		_plan_refusal = "talents needs stop_at=hub or hub_mission"
	elseif _plan.buy_cosmetic and not HUB.STOPS[_plan.stop_at] then
		_plan_refusal = "buy_cosmetic needs stop_at=hub or hub_mission"
	-- The claims run in the hub's run, after the talents.
	elseif _plan.claim_penances and not HUB.STOPS[_plan.stop_at] then
		_plan_refusal = "claim_penances needs stop_at=hub or hub_mission"
	-- The Havoc terminal and the credits vendor are hub facilities; both steps run in the hub's checks.
	elseif _plan.havoc_reward and not HUB.STOPS[_plan.stop_at] then
		_plan_refusal = "havoc_reward needs stop_at=hub or hub_mission"
	elseif _plan.exchange_offers and not HUB.STOPS[_plan.stop_at] then
		_plan_refusal = "exchange_offers needs stop_at=hub or hub_mission"
	-- The board or a hub terminal starts the mission that stop_at=hub_mission starts from the hub.
	elseif starts[1] and _plan.stop_at ~= "hub_mission" then
		_plan_refusal = starts[1] .. " needs stop_at=hub_mission"
	elseif starts[2] then
		_plan_refusal = starts[1] .. " and " .. starts[2] .. " both start the hub mission; pick one"
	elseif _plan.mission_end == "opening" and not (_plan.havoc_mission or _plan.expedition_mission) then
		_plan_refusal = "mission_end=opening needs havoc_mission or expedition_mission"
	elseif _plan.mission_end == "opening" and _plan.after_end ~= "quit" then
		_plan_refusal = "mission_end=opening needs after_end=quit"
	-- The run-through walks one main path to the level flow's end. A Mortis Trial ends when its waves
	-- are done (game_mode_survival.lua:222-286); an expedition builds its levels at run time
	-- (expedition_generation_handler.lua:203).
	elseif _raw_plan.horde_first_wave and _plan.horde_first_wave == nil then
		_plan_refusal = "invalid horde_first_wave (use true or false)"
	elseif _plan.horde_first_wave and (not _plan.horde_mission or _plan.mission_end ~= "quit") then
		_plan_refusal = "horde_first_wave needs horde_mission and mission_end=quit"
	elseif (_plan.horde_mission or _plan.expedition_mission) and _plan.mission_end == "run_through" then
		_plan_refusal = starts[1] .. " needs mission_end quit or complete"
	-- The Special Assignments page lists story missions only (view_element_campaign_mission_list.lua:19-26).
	elseif _raw_plan.board_map and not _plan.board_map then
		_plan_refusal = "invalid board_map (use a map ID)"
	elseif _plan.board_map and not _plan.board_campaign then
		_plan_refusal = "board_map needs board_campaign"
	elseif _plan.board_campaign and not _plan.board_mission then
		_plan_refusal = "board_campaign needs board_mission"
	elseif _plan.board_campaign and (_plan.board_category or _plan.board_circumstance) then
		_plan_refusal = "board_campaign picks a story mission; not with board_category or board_circumstance"
	elseif _plan.board_circumstance and not _plan.board_mission then
		_plan_refusal = "board_circumstance needs board_mission"
	elseif _plan.board_page and not _plan.board_mission then
		_plan_refusal = "board_page needs board_mission"
	elseif _plan.board_category and not _plan.board_mission then
		_plan_refusal = "board_category needs board_mission"
	-- The kills and side pickups run beside the run-through's path.
	elseif _plan.kill_enemies and _plan.mission_end ~= "run_through" then
		_plan_refusal = "kill_enemies needs mission_end=run_through"
	elseif _plan.side_pickups and _plan.mission_end ~= "run_through" then
		_plan_refusal = "side_pickups needs mission_end=run_through"
	-- SoloPlay's launcher starts the expedition, at the main menu or from the hub.
	elseif _plan.soloplay_mode == "expedition" and starts[1] then
		_plan_refusal = "soloplay_mode=expedition starts through SoloPlay; not with " .. starts[1]
	elseif _plan.soloplay_mode == "expedition" and _plan.stop_at ~= "mission" and _plan.stop_at ~= "hub_mission" then
		_plan_refusal = "soloplay_mode=expedition needs stop_at=mission or hub_mission"
	-- An expedition builds its levels at run time (expedition_generation_handler.lua:203); the
	-- run-through follows one main path.
	elseif _plan.soloplay_mode == "expedition" and _plan.mission_end == "run_through" then
		_plan_refusal = "soloplay_mode=expedition needs mission_end quit or complete"
	end

	if _plan.stop_at == "mission" or _plan.stop_at == "hub_mission" then
		mod:hook_require(MISSION.GAMEPLAY_STATE_RUN_PATH, _hook_gameplay_run)
		if _plan.horde_first_wave then
			_board.hook_horde_movement()
		elseif _plan.mission_end == "run_through" or (_plan.mission_end == "opening" and _plan.havoc_mission) then
			mod:hook_require(MISSION.OBJECTIVE_SYSTEM_PATH, _hook_objectives)
		end
	end
end
