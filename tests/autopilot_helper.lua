-- The autopilot specs' shared mocks and fixtures: tests/autopilot_*_spec.lua load this file, and each
-- load() runs the mod on a fresh mock state. Run the specs from the repository root:
-- luajit /usr/lib/luarocks/rocks-5.1/busted/2.3.0-1/bin/busted
-- Mocks only the engine, manager and DMF members the mod calls; each was checked against the
-- decompiled game source (UIManager.view_active/view_instance ui_manager.lua:651,679,
-- StateTitle.state state_title.lua:121, GameModeManager.complete_game_mode/fail_game_mode/
-- end_conditions_met/end_conditions_met_outcome game_mode_manager.lua:414,420,426,430,
-- MultiplayerSessionManager.leave/boot_singleplayer_session
-- multiplayer_session_manager.lua:98,136, PlayerManager.players player_manager.lua:419,
-- HumanPlayer.is_human_controlled/unit_is_alive human_player.lua:94,188,
-- PlayerUnitHealthExtension.set_unkillable/set_invulnerable player_unit_health_extension.lua:381,385,
-- MainPathQueries.position_from_distance/total_path_distance/is_main_path_registered
-- main_path_queries.lua:46,114,118, PlayerMovement.teleport player_movement.lua:5,
-- MissionObjectiveSystem.start_mission_objective/end_mission_objective/active_objective
-- mission_objective_system.lua:199,332,523, MissionObjectiveBase.name/group_id/is_side_mission/
-- synchronizer_extension/stage/stage_count/stage_done mission_objective_base.lua:434,438,717,426,478,486,196,
-- StateMainMenu._continue/_waiting_for_synchronizations state_main_menu.lua:497,282,
-- MechanismManager.change_mechanism/wanted_transition/trigger_event mechanism_manager.lua:239,277,307,
-- UnitDataExtension.read_component("disabled_character_state") minion_target_selection.lua:41,
-- HEALTH_ALIVE global_tables.lua:6, Unit.world_position for live positions,
-- Attack.execute attack.lua:45 (called as in player_manager_testify.lua:172-181),
-- MainMenuView._character_list_widgets/_selected_character_list_index/_on_character_widget_selected
-- main_menu_view.lua:893-983,495, AccountService.set_selected_character_id account_service.lua:218,
-- Characters.fetch characters.lua:153-160 (the characters in the backend's order, as
-- profiles_service.lua:27-55 reads them),
-- StoreService.combined_wallets/get_credits_store/get_credits_goods_store/purchase_item
-- store_service.lua:366,229,233,288, MasterItems.get_item master_items.lua:489,
-- WeaponUnlockSettings weapon_unlock_settings.lua:14-25,
-- wallets:by_type store_service.lua:339-364, GearService.fetch_gear gear_service.lua:57,
-- GameplayStateRun.update/_gameplay_timer_registered and Managers.time:delta_time("gameplay")
-- gameplay_state_run.lua:77,89-91, PickupSystem._spawned_pickups/despawn_pickup/get_collected_materials
-- pickup_system.lua:40,1024,1215, Pickups.by_name[...].on_pickup_func pickups.lua:88-92 and
-- small_metal_pickup.lua:12, Unit.get_data "pickup_type" pickup_unit_template.lua:48,
-- MissionObjectiveBase.progression/objective_units mission_objective_base.lua:490,418,
-- InteractorExtension.can_interact/interaction interactor_extension.lua:753,789 and the interactions'
-- start/stop (base_interaction.lua:11-17), InteracteeExtension.interaction_type/started/stopped
-- interactee_extension.lua:266,634,649, Component.event component.lua:85, Unit.world,
-- ExtensionSystemBase.unit_to_extension_map extension_system_base.lua:90,
-- MissionObjectiveZoneSystem.current_active_zone mission_objective_zone_system.lua:227,
-- NavQueries.position_on_mesh nav_queries.lua:7, NavMeshManager.nav_world nav_mesh_manager.lua:600,
-- UIManager.active_popups ui_manager.lua:1468 (popups { id, data }, :1477-1482) with StateTitle's EULA
-- popup options (state_title.lua:270-328),
-- MissionBoardService.has_cached_progression_data/get_block_reason mission_board_service.lua:178,346,
-- PlayerProgressionUnlocks player_progression_unlocks.lua:5-8, UIManager.open_view/close_view
-- ui_manager.lua:591,643, ClassSelectionView._character_create class_selection_view.lua:28,
-- CharacterAppearanceView._pages/_character_create_promise character_appearance_view.lua:82,110,171,
-- CharacterCreate.archetype_options/set_archetype/set_name/set_companion_name/completed/failed
-- character_create.lua:1030,868,1271,1279,1440,1444), ProfilesService.equip_items_in_slots
-- profiles_service.lua:164, HumanPlayer.peer_id/local_player_id/character_id human_player.lua:76,80,88,
-- ConnectionManager.is_client/is_host connection_manager.lua:245,249,
-- ProfileSynchronizationManager.synchronizer_host profile_synchronization_manager.lua:37,
-- ProfileSynchronizerHost.profile_changed profile_synchronizer_host.lua:263, bought items as backend
-- gear (uuid, masterDataInstance.id, slots: offer.lua:85-93, store_service.lua:253-262,
-- master_items.lua:54-58), profile.loadout items' name/gear_id (profile_utils.lua:356-379,
-- master_items.lua:186-208), and for craft: GearService.fetch_inventory gear_service.lua:250 (item
-- instances by gear id), CraftingService.upgrade_weapon_rarity/upgrade_gadget_rarity/
-- replace_trait_in_weapon/replace_perk_in_weapon/trait_sticker_book/get_item_crafting_metadata/
-- add_weapon_expertise/extract_weapon_mastery/get_sacrifice_mastery_costs
-- crafting_service.lua:53,75,119,141,192,262,270,288,351 (results.items[1] the crafted item,
-- crafting.lua:10-31; extract_weapon_mastery's { amount, gear_ids } :315-345; the sticker book's
-- status per rank crafting.lua:62-89), MasteryService.get_mastery_by_pattern mastery_service.lua:419
-- (current_xp :61-68), Items.get_expertise_multiplier/expertise_level/trait_category
-- items.lua:14,37,685,1726, Mastery.get_max_perk_rarity_unlocked_level/get_current_expertise_cap/
-- get_max_expertise_cap mastery.lua:211,332,364, RankSettings.max_trait_rank/max_perk_rank
-- rank_settings.lua:84-85, the crafting_mechanicus_settings recipes' can_craft/get_costs
-- crafting_mechanicus_settings.lua:100,111,233,278,332,348,433,450, item instance fields
-- name/rarity/itemLevel/perks/traits/item_type/parent_pattern/gear_id (master_items.lua:164-215)
-- and DMF (DMFMod.hook_safe/hook/hook_require dmf hooks.lua:430,438,455), and the local player's
-- CompanionSpawnerExtension.companion_units/should_have_companion companion_spawner_extension.lua:295,319.
-- Melk: StoreService.get_marks_store_temporary store_service.lua:249 (offers as get_credits_store's),
-- wallets' lastTransactionId (store_service.lua:470), the contracts option button's
-- hotspot.pressed_callback in ContractsBackgroundView._button_widgets (vendor_interaction_view_base.lua:
-- 86,384, contracts_background_view_definitions.lua:15-32) opening contracts_view
-- (tabbed_menu_view_base.lua:380-421), ContractsView._contract_data (contracts_view.lua:309-321;
-- tasks' id/criteria.taskType/count/value, reward, fulfilled, the contract's rerollCost:
-- contracts_view.lua:155-156,400-407, contract_criteria_parser.lua:25-29) and
-- ContractsService.reroll_task contracts_service.lua:10 (the refreshed contract, contracts.lua:28-34).
-- buy_kind: offers' description.type (offer.lua:39). Gadget crafting: the recipes'
-- validation_function (view_element_crafting_recipe.lua:164-177) and replace_perk's is_valid_item
-- (view_element_crafting_recipe_blueprints.lua:139-152), the barter view's item types
-- (crafting_mechanicus_barter_items_view.lua:41-46).
-- buy_blessing: MasteryService.get_all_masteries_by_archetype/check_and_claim_all_masteries_levels/
-- purchase_traits mastery_service.lua:362,606,443 (masteries by pattern id with traits as
-- { trait_name, trait_status } :256-266,659-691; purchase_traits resolves with the refused
-- operations :452-508), Mastery.get_available_points/get_trait_cost/
-- get_max_blessing_rarity_unlocked_level_by_points_spent/is_mastery_unlocked mastery.lua:636,559,188,750
-- and the profile's archetype.name (mastery.lua:755-759).
-- talents: TalentBuilderView node rules node_builder_view_base.lua:187-202,899-1062 and
-- talent_builder_view.lua:1340-1387,1495-1519 (points are profile.talent_points in player mode),
-- archetype layouts layouts/*_tree.lua, TalentsService.set_talents_v2 talents_service.lua:36-56 as the
-- inventory saves (inventory_background_view.lua:2731-2758), profile.selected_nodes profile_utils.lua:36-48.
-- Decoding: InteracteeExtension.can_interact interactee_extension.lua:137, MinigameExtension.minigame/
-- minigame_type minigame_extension.lua:108,104, MinigameBase.start/set_state/stop/is_completed/
-- automatic_minigame_set_up/automatic_minigame_on_stop/automatic_minigame_complete_manually
-- minigame_base.lua:56,72,145,200,369-379, MinigameSettings.game_states minigame_settings.lua:6 and
-- the skull's hacking_minigame_duration companion_servo_skull_settings.lua:31-38. soloplay_mode:
-- SoloPlay's start_game(mode) (SoloPlay.lua:422).
-- luacheck: globals CLASS HEALTH_ALIVE Vector3 Vector3Box package

-- The mocks' state the specs read and write, as ap.<name>; load resets it. Among it:
-- ap.gameplay_run: the GameplayStateRun class; a fresh one per load, so hooks do not stack.
-- ap.equipping (equip_bought): the profile's loadout, equip calls, the equip's promise, host or not,
-- profile syncs.
-- ap.forge (craft): the crafting inventory, the item each operation returns, service calls, recipe
-- checks and refusals, rejected methods, masteries by family, perk metadata, sticker books.
-- ap.melk (contracts and buy_offer=marks): Melk's marks store offers, the contract his contracts tab
-- shows (nil: it never answers), the refreshed contract each reroll returns, reroll calls, a rejection,
-- presses of the contracts option and the facility view it is pressed in.
-- ap.shop (buy_blessing): the operative's masteries by pattern id as the mastery service returns them
-- ({ points, locked, traits } with traits.unlocked_rank), points each pattern's claim adds, blessing
-- costs by rank, service calls, and whether the backend refuses the purchase.
local ap = {}

local SCRIPT = "mods/autopilot/scripts/mods/autopilot/autopilot.lua"
local PLAN_PATH = "./devkit_autopilot.txt"
local OBJECTIVE_SYSTEM_PATH = "scripts/extension_systems/mission_objective/mission_objective_system"
local GAMEPLAY_STATE_RUN_PATH = "scripts/game_states/game/gameplay_sub_states/gameplay_state_run"

-- Resets of per-feature mock state that load runs.
local resets = {}
resets[#resets + 1] = function()
	ap.forge = {
		inventory = {},
		results = {},
		calls = {},
		checks = {},
		refuse = {},
		reject = {},
		masteries = {},
		perks = {},
		sticker_books = {},
	}
end
resets[#resets + 1] = function()
	ap.melk = { marks_offers = {}, refreshed = {}, rerolls = {}, pressed = 0 }
	local press = function()
		ap.melk.pressed = ap.melk.pressed + 1
		ap.views.contracts_view = true
	end
	ap.melk.background = { _button_widgets = { { content = { hotspot = { pressed_callback = press } } } } }
end
-- run_through objectives and the title's popups: the level's interactees by unit, the active zone
-- current_active_zone returns, the interaction steps in order, and UIManager's active popups;
-- the local player's teleport heights and the main path's height; SoloPlay's started modes.
-- buy_cosmetic: the cosmetics vendor (background view, whose two option buttons open its tab view
-- on the character and on the weapon cosmetics store), the offers of each store, gear ids the tabs
-- call owned, skin restrictions by master id, and the skin and trinket applications in order.
-- board_mission: the mission board view (nil until the test builds it). ui: other view instances by
-- name, returned while the view is active.
resets[#resets + 1] = function()
	ap.scene = {
		ui = {},
		interactees = {},
		zone = nil,
		used = {},
		popups = {},
		offers = { character = {}, weapon = {} },
		owned = {},
		restrictions = {},
		applied = {},
		back = 0,
		heights = {},
		path_z = 0,
		solo_modes = {},
		enemies = {},
		tough = {},
		side_picked = {},
	}
	local function open_tab(store)
		return function()
			ap.views.cosmetics_vendor_view = true
			ap.scene.tab = {
				_offers = ap.scene.offers[store],
				is_item_owned = function(_, gear_id)
					return ap.scene.owned[gear_id] == true
				end,
				-- CosmeticsVendorView._purchase_item: the store purchase, kept as _purchase_promise.
				_purchase_item = function(self, offer)
					self._purchase_promise = Managers.data_service.store:purchase_item(offer)
				end,
			}
		end
	end
	ap.scene.vendor = {
		_button_widgets = {
			{ content = { hotspot = { pressed_callback = open_tab("character") } } },
			{ content = { hotspot = { pressed_callback = open_tab("weapon") } } },
		},
		_handle_back_pressed = function()
			ap.scene.back = ap.scene.back + 1
			ap.views.cosmetics_vendor_view = false
		end,
	}
end
-- An interactee of the given interaction type; its success runs on_success, as a level flow
-- answers the interactee's success flow events (interactee_extension.lua:684-688).
local function new_interactee(interaction_type, on_success)
	return {
		interaction_type = function()
			return interaction_type
		end,
		can_interact = function()
			return true
		end,
		started = function()
			ap.scene.used[#ap.scene.used + 1] = "started"
		end,
		stopped = function(_, result)
			ap.scene.used[#ap.scene.used + 1] = "stopped " .. result
			if result == "success" and on_success then
				on_success()
			end
		end,
	}
end
-- The local player's interactor: can use a unit with an interactee of that type. The interaction
-- records its world, whether the local player and the server use it, and its target.
local interactor = {
	can_interact = function(_, target, interaction_type)
		-- An interactee without an active interaction offers none (interactee_extension.lua:150-154).
		return target.interactee ~= nil
			and interaction_type ~= nil
			and target.interactee:interaction_type() == interaction_type
	end,
	interaction = function(_, interaction_type)
		return {
			start = function(_, world, unit, context, _, is_server)
				ap.scene.used[#ap.scene.used + 1] = string.format(
					"start %s %s %s %s",
					interaction_type,
					world,
					tostring(unit == ap.player_unit),
					tostring(is_server)
				)
				ap.scene.target = context.target_unit
			end,
			stop = function(_, _, _, context, _, result)
				ap.scene.used[#ap.scene.used + 1] = "stop " .. result
				ap.scene.stopped_target = context.target_unit
			end,
		}
	end,
}
resets[#resets + 1] = function()
	ap.shop = { masteries = {}, claim = {}, costs = { 1, 2, 3, 4 }, calls = {}, refuse = false }
end
-- talents: the operative's talent points and class tree nodes (profile.selected_nodes), the nodes
-- the builder's presses took in order, saves, whether the builder refuses a press or the selection,
-- a save rejection, whether the saved talents reach the profile and the nodes it shows instead.
resets[#resets + 1] = function()
	ap.sage = {
		points = 0,
		nodes = {},
		pressed = {},
		saves = {},
		refuse = false,
		invalid = false,
		save_error = nil,
		no_sync = false,
		shown = nil,
	}
end
-- select_archetype: the characters as the backend lists them, in an order unlike the main menu's
-- (a, b, c), and a rejection of that fetch.
resets[#resets + 1] = function()
	ap.roster = {
		characters = {
			{ id = "b", archetype = "veteran" },
			{ id = "c", archetype = "zealot" },
			{ id = "a", archetype = "veteran" },
		},
	}
end
-- create_operative: archetypes the account does not own, and a rejection of the ownership check.
resets[#resets + 1] = function()
	ap.dlc = { unowned = {}, error = nil }
end

-- claim_penances: the penances the backend lists a reward bundle for, the penance track's tier
-- xpLimits, the account's state in the track, the claims made in order and the gear registered;
-- fail names a call that is rejected or answers without rewards.
resets[#resets + 1] = function()
	ap.penance = {
		ids = {},
		limits = { 100, 200, 300, 400 },
		state = { xpTracked = 0, rewarded = -1 },
		claims = {},
		gear = {},
		fail = {},
	}
end

-- The creator's CharacterCreate: every archetype on offer, cryptic without the prologue skip
-- (cryptic_archetype.lua:34); the test sets done and fail as the upload's promise would
-- (character_create.lua:1494-1569).
local function new_character_create()
	local archetypes = {}
	for i, name in ipairs({ "veteran", "zealot", "psyker", "ogryn", "adamant", "broker", "cryptic", "dauntless" }) do
		archetypes[i] = { name = name, disable_prologue_skip = name == "cryptic" or nil }
	end
	return {
		archetype_options = function()
			return archetypes
		end,
		set_archetype = function(self, archetype)
			self.archetype = archetype.name
		end,
		set_name = function(self, name)
			self.name = name
		end,
		set_companion_name = function(self, name)
			self.companion_name = name
		end,
		completed = function(self)
			return self.done
		end,
		failed = function(self)
			return self.fail
		end,
	}
end

-- A pickup system with one spawned pickup unit per name; despawn_pickup removes the unit from
-- _spawned_pickups as the game does, so iterating the live list would skip units.
local function new_pickup_system(names)
	local system = { _spawned_pickups = {}, collected = {}, despawned = {} }
	for i, name in ipairs(names) do
		system._spawned_pickups[i] = { pickup_type = name }
	end
	function system:despawn_pickup(unit)
		for i, spawned in ipairs(self._spawned_pickups) do
			if spawned == unit then
				table.remove(self._spawned_pickups, i)
				break
			end
		end
		self.despawned[#self.despawned + 1] = unit
	end
	function system:get_collected_materials()
		return self.collected
	end
	return system
end

-- A promise that already resolved (ok) or was rejected: callbacks run at once, as the game's
-- Promise does for a settled promise; a callback returning a promise hands that one on.
local function settled(ok, value)
	local function chain(result)
		if type(result) == "table" and result.next then
			return result
		end
		return settled(true, result)
	end
	return {
		next = function(self, on_done)
			if ok then
				return chain(on_done(value))
			end
			return self
		end,
		catch = function(self, on_error)
			if ok then
				return self
			end
			return chain(on_error(value))
		end,
	}
end

-- A promise the test settles later through its stored on_done/on_error callbacks.
local function pending()
	return {
		next = function(self, on_done)
			self.on_done = on_done
			return self
		end,
		catch = function(self, on_error)
			self.on_error = on_error
			return self
		end,
	}
end

local function credits_offer(state, amount)
	return { state = state, price = { amount = { type = "credits", amount = amount } } }
end

-- A Brunt's armoury offer (credits_goods_vendor_view.lua:196-205): the weapon's master id is the
-- first loot choice; the master item mock names it after the id.
local function armoury_offer(state, amount, weapon, category)
	local offer = credits_offer(state, amount)
	offer.sku = { category = category or "item_instance" }
	offer.description = { id = "random-item", lootChoices = { weapon } }
	return offer
end

-- The main menu's operative list: three operatives "a", "b", "c", the given one selected.
local function new_menu_view(selected)
	local widgets = {}
	for i, character_id in ipairs({ "a", "b", "c" }) do
		widgets[i] = { content = { profile = { character_id = character_id, current_level = i } } }
	end
	return {
		_character_list_widgets = widgets,
		_selected_character_list_index = selected,
		_on_character_widget_selected = function(self, index)
			ap.selections[#ap.selections + 1] = index
			self._selected_character_list_index = index
		end,
	}
end

-- A bot player whose unit stands at the origin until teleported.
local function new_bot()
	return {
		player_unit = { x = 0, y = 0, z = 0 },
		bot = true,
		is_human_controlled = function()
			return false
		end,
		unit_is_alive = function()
			return true
		end,
	}
end

-- Bot teleports that went to the given position.
local function teleports_to(position)
	local n = 0
	for _, target in ipairs(ap.bot_teleports) do
		if target == position then
			n = n + 1
		end
	end
	return n
end

local function has_echo(text)
	for _, line in ipairs(ap.echoes) do
		if line:find(text, 1, true) then
			return true
		end
	end
	return false
end

local function count(list, value)
	local n = 0
	for _, entry in ipairs(list) do
		if entry == value then
			n = n + 1
		end
	end
	return n
end

-- Position of an exact echo, so "mission ended" does not match "mission ended by the level flow".
local function echo_index(text)
	for i, line in ipairs(ap.echoes) do
		if line == text then
			return i
		end
	end
	return nil
end

-- A mission objective system with objectives defined in system.definitions: { stages = n } has an
-- event synchronizer whose last stage_done the level flow answers by ending the objective,
-- { side = true } is a side mission, {} is a goal without synchronizer; units are its objective units.
local function new_objective_system()
	local system = { active = {}, definitions = {} }
	function system:start_mission_objective(name)
		local definition = self.definitions[name]
		if not definition or self.active[name] then
			return nil
		end
		local stage = 1
		self.active[name] = {
			name = function()
				return name
			end,
			group_id = function()
				return 0
			end,
			progression = function()
				return 0
			end,
			objective_units = function()
				return definition.units or {}
			end,
			is_side_mission = function()
				return definition.side == true
			end,
			use_hud = function()
				return definition.hidden ~= true
			end,
			synchronizer_extension = function()
				return definition.stages and {} or nil
			end,
			stage = function()
				return stage
			end,
			stage_count = function()
				return definition.stages or 1
			end,
			stage_done = function()
				if stage < definition.stages then
					stage = stage + 1
				else
					system:end_mission_objective(name, 0)
				end
			end,
		}
		return self.active[name]
	end
	function system:end_mission_objective(name)
		local objective = self.active[name]
		if objective then
			-- The game deletes the objective, so its methods cannot be called after this.
			objective.name, objective.is_side_mission, objective.use_hud = nil, nil, nil
			self.active[name] = nil
		end
	end
	function system:active_objective(name)
		return self.active[name]
	end
	function system:is_current_active_objective(name)
		return self.active[name] ~= nil
	end
	function system:active_objectives()
		local objectives = {}
		for _, objective in pairs(self.active) do
			objectives[objective] = false
		end
		return objectives
	end
	return system
end

local mod = {
	echo = function(_, message)
		ap.echoes[#ap.echoes + 1] = message
	end,
	hook = function(_, obj, method, handler)
		local func = obj[method]
		obj[method] = function(...)
			return handler(func, ...)
		end
	end,
	hook_safe = function(_, obj, method, handler)
		local func = obj[method]
		obj[method] = function(...)
			func(...)
			handler(...)
		end
	end,
	hook_require = function(_, path, callback)
		if path == OBJECTIVE_SYSTEM_PATH then
			callback(ap.objective_system)
		elseif path == GAMEPLAY_STATE_RUN_PATH then
			callback(ap.gameplay_run)
		end
	end,
	-- DMF runs "<path>.lua" below the mods directory and returns the file's result
	-- (dmf io.lua io_dofile); the repo's mods directory stands in for it.
	io_dofile = function(_, path)
		return dofile("mods/" .. path .. ".lua")
	end,
}
local KEPT_MOD_KEYS = { echo = true, hook = true, hook_safe = true, hook_require = true, io_dofile = true }
local solo_play = {
	start_game = function(mode)
		ap.solo_play_starts = ap.solo_play_starts + 1
		ap.scene.solo_modes[#ap.scene.solo_modes + 1] = mode
	end,
	can_start_game = function()
		return ap.solo_play_can_start
	end,
}
_G.get_mod = function(name)
	if name == "autopilot" then
		return mod
	end
	return name == "SoloPlay" and ap.solo_play_loaded and solo_play or nil
end
_G.Mods = {
	lua = {
		io = {
			open = function(path)
				local text = ap.files[path]
				return text and {
					read = function()
						return text
					end,
					close = function() end,
				}
			end,
		},
		os = {
			remove = function(path)
				ap.files[path] = nil
			end,
		},
	},
}
_G.Application = {
	quit = function()
		ap.quits = ap.quits + 1
	end,
}
_G.Unit = {
	alive = function(unit)
		return unit ~= nil
	end,
	-- A unit placed nowhere stands at the origin.
	world_position = function(unit)
		unit.x, unit.y, unit.z = unit.x or 0, unit.y or 0, unit.z or 0
		return unit
	end,
	get_data = function(unit, key)
		return unit[key]
	end,
	world = function()
		return "world"
	end,
}
_G.Vector3 = {
	distance_squared = function(a, b)
		return (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2
	end,
}
_G.Vector3Box = function(position)
	local x, y, z = position.x, position.y, position.z
	return {
		unbox = function()
			return { x = x, y = y, z = z }
		end,
	}
end
_G.ScriptUnit = {
	has_extension = function(unit, system)
		if system == "unit_data_system" then
			return {
				breed = function()
					return unit.breed or {}
				end,
			}
		elseif system == "companion_spawner_system" then
			return unit.companion_spawner -- the test's spawner on the unit, or none
		elseif system == "interactee_system" or system == "mission_objective_zone_scannable_system" then
			return unit.interactee -- the test's interactee on the unit; no scannables
		elseif system == "minigame_system" then
			return unit.minigame -- the test's minigame extension on the unit, or none
		end
		return {
			set_invulnerable = function() end,
			set_unkillable = function(_, value)
				ap.unkillable = value
				ap.protected[unit] = (ap.protected[unit] or 0) + 1
			end,
		}
	end,
	extension = function(unit, system)
		if system == "interactor_system" then
			return interactor
		end
		if system == "mission_objective_target_system" then
			return {
				objective_name = function()
					return unit.objective
				end,
			}
		end
		return {
			read_component = function(_, name)
				if name == "character_state" then
					return { state_name = ap.char_states[unit] or "walking" }
				end
				return { disabling_unit = ap.disabling[unit] }
			end,
			write_component = function()
				ap.assisted[unit] = ap.assisted[unit] or {}
				return ap.assisted[unit]
			end,
		}
	end,
}
-- talents: the class tree the preloaded talent layout returns (tests/autopilot_preload.lua).
local TALENT_TREE = "test/talent_tree"
-- FullSoloOffline's descriptor sets this once no backend request can reach the live account; the
-- purchase, crafting, contract, talent, penance and creation tests run under it.
rawset(_G, "FULLSOLO_OFFLINE", true)

local function load(plan_text)
	ap.files = { [PLAN_PATH] = plan_text }
	ap.echoes, ap.quits, ap.events, ap.event_args, ap.leaves, ap.views = {}, 0, {}, {}, {}, {}
	ap.class_view, ap.appearance_view = nil, nil
	ap.title_state, ap.game_mode_name, ap.player_unit = nil, nil, nil
	ap.completions, ap.solo_play_starts, ap.solo_play_loaded, ap.solo_play_can_start = 0, 0, true, true
	ap.failures = 0
	ap.end_conditions, ap.unkillable, ap.teleports, ap.path_total, ap.mechanism_calls = false, nil, {}, 1000, {}
	ap.kills, ap.menu_view, ap.selections, ap.writes = {}, new_menu_view(1), {}, {}
	ap.bots, ap.protected, ap.bot_teleports, ap.outcome = {}, {}, {}, "won"
	ap.char_states, ap.disabling, ap.assisted, _G.HEALTH_ALIVE = {}, {}, {}, {}
	ap.selection_promise = pending()
	ap.wallet_amounts, ap.wallet_error = { credits = 1000, marks = 50, plasteel = 7 }, nil
	ap.offers, ap.armoury_offers, ap.purchases, ap.purchase_promise = { credits_offer("active", 300) }, {}, {}, nil
	ap.equipping = { loadout = {}, calls = {}, host = false, synced = {} }
	for _, reset in ipairs(resets) do
		reset()
	end
	ap.pickup_system, ap.picked_by = new_pickup_system({}), {}
	ap.journey_ready, ap.blocked, ap.block_queries, ap.opened, ap.closed, ap.vendor_activates =
		false, {}, {}, {}, {}, true
	ap.objective_system = new_objective_system()
	_G.CLASS = { StateMainMenu = {
		update = function()
			return nil
		end,
	} }
	ap.gameplay_run = { update = function() end }
	for key in pairs(mod) do
		if not KEPT_MOD_KEYS[key] then
			mod[key] = nil
		end
	end
	dofile(SCRIPT)
end

-- Each second: DMF's update event, then the gameplay state's update, as in a running game.
local function run(seconds)
	for _ = 1, seconds do
		mod.update(1)
		ap.gameplay_run.update({ _gameplay_timer_registered = true })
	end
end

-- Mission work runs only in the gameplay state's update, never from DMF's update event.

-- From the main menu into the hub, where the hub checks run with the views the test put in scene.ui.
local function to_hub(plan, level)
	load(plan)
	ap.journey_ready = true
	ap.blocked = {
		omnissiah = "loc_narrative_unknown_lock_reason",
		requisitorium = "loc_narrative_unknown_lock_reason",
		commissary = "loc_narrative_unknown_lock_reason",
	}
	ap.scene.level = level
	return function(seconds)
		ap.views.main_menu_view = true
		run(6)
		for _, state in ipairs({ "StateLoading", "StateGameplay", "GameplayStateInit", "GameplayStateRun" }) do
			mod.on_game_state_changed("enter", state)
		end
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = false, "hub", {}
		run(seconds)
	end
end

-- The mission the hub terminal started loads; it runs as a mission of that game mode. The first
-- second ends the hub phase the terminal's close left, the next detects the mission, which then
-- settles 20 s and runs duration_s=30 before it completes.
local function into_mission(mode, seconds)
	mod.on_game_state_changed("exit", "GameplayStateRun")
	mod.on_game_state_changed("enter", "StateLoading")
	ap.game_mode_name, ap.player_unit = mode, {}
	run(seconds or 52)
end

local function refused(plan, refusal)
	load(plan .. "\ntimeout_s=2000")
	run(1)
	return ap.quits == 1 and has_echo("autopilot: quitting (failed: " .. refusal .. ")")
end

ap.PLAN_PATH = PLAN_PATH
ap.new_interactee = new_interactee
ap.new_character_create = new_character_create
ap.new_pickup_system = new_pickup_system
ap.settled = settled
ap.pending = pending
ap.credits_offer = credits_offer
ap.armoury_offer = armoury_offer
ap.new_bot = new_bot
ap.teleports_to = teleports_to
ap.has_echo = has_echo
ap.count = count
ap.echo_index = echo_index
ap.mod = mod
ap.TALENT_TREE = TALENT_TREE
ap.load = load
ap.run = run
ap.to_hub = to_hub
ap.into_mission = into_mission
ap.refused = refused

-- The game's managers.
dofile("tests/autopilot_managers.lua")(ap)
-- The game modules the autopilot requires.
dofile("tests/autopilot_preload.lua")(ap)

return ap
