-- Run from the repository root: luajit /usr/lib/luarocks/rocks-5.1/busted/2.3.0-1/bin/busted tests/autopilot_spec.lua
-- Mocks only the engine, manager and DMF members the mod calls; each was checked against the
-- decompiled game source (UIManager.view_active/view_instance ui_manager.lua:651,679,
-- StateTitle.state state_title.lua:121, GameModeManager.complete_game_mode/end_conditions_met/
-- end_conditions_met_outcome game_mode_manager.lua:425,437,441,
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
-- archetype layouts layouts/*_tree.lua, TalentsService.set_talents_v2 talents_service.lua:36-54 as the
-- inventory saves (inventory_background_view.lua:2731-2758), profile.selected_nodes profile_utils.lua:36-48.
-- Decoding: InteracteeExtension.can_interact interactee_extension.lua:137, MinigameExtension.minigame/
-- minigame_type minigame_extension.lua:108,104, MinigameBase.start/set_state/stop/is_completed/
-- automatic_minigame_set_up/automatic_minigame_on_stop/automatic_minigame_complete_manually
-- minigame_base.lua:56,72,145,200,369-379, MinigameSettings.game_states minigame_settings.lua:6 and
-- the skull's hacking_minigame_duration companion_servo_skull_settings.lua:31-38. soloplay_mode:
-- SoloPlay's start_game(mode) (SoloPlay.lua:422).
-- luacheck: globals CLASS HEALTH_ALIVE Vector3 Vector3Box package
describe("autopilot", function()
	local SCRIPT = "mods/autopilot/scripts/mods/autopilot/autopilot.lua"
	local PLAN_PATH = "./devkit_autopilot.txt"
	local OBJECTIVE_SYSTEM_PATH = "scripts/extension_systems/mission_objective/mission_objective_system"
	local GAMEPLAY_STATE_RUN_PATH = "scripts/game_states/game/gameplay_sub_states/gameplay_state_run"
	local gameplay_run -- the GameplayStateRun class; a fresh one per load, so hooks do not stack

	local files, echoes, quits, events, leaves, views
	local title_state, game_mode_name, player_unit, completions, solo_play_starts, solo_play_loaded, solo_play_can_start
	local end_conditions, unkillable, teleports, path_total, objective_system, mechanism_calls
	local kills, menu_view, selections, writes, selection_promise
	local bots, protected, bot_teleports, char_states, disabling, assisted, outcome
	local wallet_amounts, wallet_error, offers, armoury_offers, purchases, purchase_promise
	local pickup_system, picked_by, journey_ready, blocked, block_queries, opened, closed, vendor_activates
	local class_view, appearance_view, event_args
	-- equip_bought: the profile's loadout, equip calls, the equip's promise, host or not, profile syncs
	local equipping
	-- craft: the crafting inventory, the item each operation returns, service calls, recipe checks
	-- and refusals, rejected methods, masteries by family, perk metadata, sticker books
	local forge
	-- contracts and buy_offer=marks: Melk's marks store offers, the contract his contracts tab shows
	-- (nil: it never answers), the refreshed contract each reroll returns, reroll calls, a rejection,
	-- presses of the contracts option and the facility view it is pressed in.
	local melk
	-- buy_blessing: the operative's masteries by pattern id as the mastery service returns them
	-- ({ points, locked, traits } with traits.unlocked_rank), points each pattern's claim adds, blessing
	-- costs by rank, service calls, and whether the backend refuses the purchase.
	local shop
	-- Resets of per-feature mock state that load runs.
	local resets = {}
	resets[#resets + 1] = function()
		forge = {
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
		melk = { marks_offers = {}, refreshed = {}, rerolls = {}, pressed = 0 }
		local press = function()
			melk.pressed = melk.pressed + 1
			views.contracts_view = true
		end
		melk.background = { _button_widgets = { { content = { hotspot = { pressed_callback = press } } } } }
	end
	-- run_through objectives and the title's popups: the level's interactees by unit, the active zone
	-- current_active_zone returns, the interaction steps in order, and UIManager's active popups;
	-- the local player's teleport heights and the main path's height; SoloPlay's started modes.
	-- buy_cosmetic: the cosmetics vendor (background view, whose two option buttons open its tab view
	-- on the character and on the weapon cosmetics store), the offers of each store, gear ids the tabs
	-- call owned, skin restrictions by master id, and the skin and trinket applications in order.
	-- board_mission: the mission board view (nil until the test builds it). ui: other view instances by
	-- name, returned while the view is active.
	local scene
	resets[#resets + 1] = function()
		scene = {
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
				views.cosmetics_vendor_view = true
				scene.tab = {
					_offers = scene.offers[store],
					is_item_owned = function(_, gear_id)
						return scene.owned[gear_id] == true
					end,
					-- CosmeticsVendorView._purchase_item: the store purchase, kept as _purchase_promise.
					_purchase_item = function(self, offer)
						self._purchase_promise = Managers.data_service.store:purchase_item(offer)
					end,
				}
			end
		end
		scene.vendor = {
			_button_widgets = {
				{ content = { hotspot = { pressed_callback = open_tab("character") } } },
				{ content = { hotspot = { pressed_callback = open_tab("weapon") } } },
			},
			_handle_back_pressed = function()
				scene.back = scene.back + 1
				views.cosmetics_vendor_view = false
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
				scene.used[#scene.used + 1] = "started"
			end,
			stopped = function(_, result)
				scene.used[#scene.used + 1] = "stopped " .. result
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
					scene.used[#scene.used + 1] = string.format(
						"start %s %s %s %s",
						interaction_type,
						world,
						tostring(unit == player_unit),
						tostring(is_server)
					)
					scene.target = context.target_unit
				end,
				stop = function(_, _, _, context, _, result)
					scene.used[#scene.used + 1] = "stop " .. result
					scene.stopped_target = context.target_unit
				end,
			}
		end,
	}
	resets[#resets + 1] = function()
		shop = { masteries = {}, claim = {}, costs = { 1, 2, 3, 4 }, calls = {}, refuse = false }
	end
	-- talents: the operative's talent points and class tree nodes (profile.selected_nodes), the nodes
	-- the builder's presses took in order, saves, whether the builder refuses a press or the selection,
	-- a save rejection and whether the saved talents reach the profile.
	local sage
	resets[#resets + 1] = function()
		sage = {
			points = 0,
			nodes = {},
			pressed = {},
			saves = {},
			refuse = false,
			invalid = false,
			save_error = nil,
			no_sync = false,
		}
	end
	-- select_archetype: the characters as the backend lists them, in an order unlike the main menu's
	-- (a, b, c), and a rejection of that fetch.
	local roster
	resets[#resets + 1] = function()
		roster = {
			characters = {
				{ id = "b", archetype = "veteran" },
				{ id = "c", archetype = "zealot" },
				{ id = "a", archetype = "veteran" },
			},
		}
	end
	-- create_operative: archetypes the account does not own, and a rejection of the ownership check.
	local dlc
	resets[#resets + 1] = function()
		dlc = { unowned = {}, error = nil }
	end

	-- claim_penances: the penances the backend lists a reward bundle for, the penance track's tier
	-- xpLimits, the account's state in the track, the claims made in order and the gear registered;
	-- fail names a call that is rejected or answers without rewards.
	local PENANCE_TRACK = "dec942ce-b6ba-439c-95e2-022c5d71394d"
	local penance
	resets[#resets + 1] = function()
		penance = {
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
				selections[#selections + 1] = index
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
		for _, target in ipairs(bot_teleports) do
			if target == position then
				n = n + 1
			end
		end
		return n
	end

	local function has_echo(text)
		for _, line in ipairs(echoes) do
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
		for i, line in ipairs(echoes) do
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
			echoes[#echoes + 1] = message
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
				callback(objective_system)
			elseif path == GAMEPLAY_STATE_RUN_PATH then
				callback(gameplay_run)
			end
		end,
	}
	local KEPT_MOD_KEYS = { echo = true, hook = true, hook_safe = true, hook_require = true }
	local solo_play = {
		start_game = function(mode)
			solo_play_starts = solo_play_starts + 1
			scene.solo_modes[#scene.solo_modes + 1] = mode
		end,
		can_start_game = function()
			return solo_play_can_start
		end,
	}
	_G.get_mod = function(name)
		if name == "autopilot" then
			return mod
		end
		return name == "SoloPlay" and solo_play_loaded and solo_play or nil
	end
	_G.Mods = {
		lua = {
			io = {
				open = function(path)
					local text = files[path]
					return text
						and {
							read = function()
								return text
							end,
							close = function() end,
						}
				end,
			},
			os = {
				remove = function(path)
					files[path] = nil
				end,
			},
		},
	}
	_G.Application = {
		quit = function()
			quits = quits + 1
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
					unkillable = value
					protected[unit] = (protected[unit] or 0) + 1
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
						return { state_name = char_states[unit] or "walking" }
					end
					return { disabling_unit = disabling[unit] }
				end,
				write_component = function()
					assisted[unit] = assisted[unit] or {}
					return assisted[unit]
				end,
			}
		end,
	}
	package.preload["scripts/utilities/main_path_queries"] = function()
		return {
			is_main_path_registered = function()
				return true
			end,
			total_path_distance = function()
				return path_total
			end,
			position_from_distance = function(distance)
				return { x = distance, y = 0, z = scene.path_z }
			end,
		}
	end
	-- The local player's unit moves to where it is teleported.
	package.preload["scripts/utilities/player_movement"] = function()
		return {
			teleport = function(player, position)
				if player.bot then
					bot_teleports[#bot_teleports + 1] = position
				else
					teleports[#teleports + 1] = position.x
					scene.heights[#scene.heights + 1] = position.z
					player.player_unit.x, player.player_unit.y, player.player_unit.z =
						position.x, position.y, position.z
				end
			end,
		}
	end
	-- No nav mesh: position_on_mesh gives the position as it is, in a new table.
	package.preload["scripts/utilities/nav_queries"] = function()
		return {
			position_on_mesh = function(_, position)
				return { x = position.x, y = position.y, z = position.z }
			end,
		}
	end
	-- The settings the decode solve reads (minigame_settings.lua:6, companion_servo_skull_settings.lua:31-38).
	package.preload["scripts/settings/minigame/minigame_settings"] = function()
		return { game_states = { complete = "complete" } }
	end
	package.preload["scripts/settings/companion/companion_servo_skull_settings"] = function()
		return { hacking_minigame_duration = { balance = 45, decode_symbols = 15, default = 15 } }
	end
	package.preload["scripts/utilities/component"] = function()
		return {
			event = function(_, event)
				scene.used[#scene.used + 1] = event
			end,
		}
	end
	-- Attack.execute takes its arguments as name/value pairs (attack.lua:45-84) and answers the damage
	-- and the attack result (:446), "died" for a kill; the death manager then removes the minion's
	-- health extension, and its HEALTH_ALIVE entry, before the next second (minion_death_manager.lua:
	-- 203-243, health_system.lua:53-58). A unit in scene.tough survives.
	package.preload["scripts/utilities/attack/attack"] = function()
		return {
			execute = function(unit, profile, ...)
				local args = {}
				for i = 1, select("#", ...), 2 do
					local name, value = select(i, ...)
					args[name] = value
				end
				kills[#kills + 1] = { unit = unit, profile = profile, kind = (...), args = args }
				if scene.tough[unit] then
					return 0, "damaged"
				end
				HEALTH_ALIVE[unit] = nil
				return 1, "died"
			end,
		}
	end
	-- Breed.is_minion breed.lua:46-48.
	package.preload["scripts/utilities/breed"] = function()
		return {
			is_minion = function(breed)
				return breed and breed.breed_type == "minion"
			end,
		}
	end
	-- PlayerUnitStatus disabled and assist-only states (player_unit_status.lua:9-39).
	package.preload["scripts/utilities/attack/player_unit_status"] = function()
		local disabled = { pounced = true, netted = true, knocked_down = true, dead = true }
		local assist_only = { netted = true, knocked_down = true }
		return {
			is_disabled = function(component)
				return disabled[component.state_name]
			end,
			requires_allied_interaction_help = function(component)
				return assist_only[component.state_name]
			end,
		}
	end
	package.preload["scripts/settings/damage/damage_profile_templates"] = function()
		return { default = "default_profile" }
	end
	-- Material pickups register their type and size like register_material_collected
	-- (pickup_system.lua:1084-1096); small_clip is a pickup the collection must leave alone.
	package.preload["scripts/settings/pickup/pickups"] = function()
		local by_name = {
			small_clip = {
				on_pickup_func = function()
					picked_by[#picked_by + 1] = "small_clip"
				end,
			},
		}
		for name, material in pairs({
			small_metal = "plasteel/small",
			large_metal = "plasteel/large",
			small_platinum = "diamantine/small",
			large_platinum = "diamantine/large",
		}) do
			local material_type, size = material:match("(%a+)/(%a+)")
			by_name[name] = {
				on_pickup_func = function(_, interactor_unit)
					picked_by[#picked_by + 1] = interactor_unit
					local sizes = pickup_system.collected[material_type] or {}
					pickup_system.collected[material_type] = sizes
					sizes[size] = (sizes[size] or 0) + 1
				end,
			}
		end
		-- Side mission pickups add to their objective's progression (grimoire_pickup.lua:15-27).
		for _, name in ipairs({ "grimoire", "tome" }) do
			by_name[name] = {
				group = "side_mission_collect",
				on_pickup_func = function(unit, interactor_unit)
					scene.side_picked[#scene.side_picked + 1] = { name = name, unit = unit, by = interactor_unit }
				end,
			}
		end
		return { by_name = by_name }
	end
	package.preload["scripts/settings/player/player_progression_unlocks"] = function()
		return {
			contracts = "requisitorium",
			cosmetics_vendor = "commissary",
			crafting = "omnissiah",
			credits_vendor = "armoury",
			havoc_missions = 30,
		}
	end
	-- get_item: a master item named after its id, with the test's weapon_template_restriction;
	-- get_item_instance: an inventory item of the gear (master_items.lua:306), whose trinket the test
	-- keeps in the gear's overrides.
	package.preload["scripts/backend/master_items"] = function()
		return {
			get_item = function(id)
				return id ~= "unknown" and { name = id, weapon_template_restriction = scene.restrictions[id] } or nil
			end,
			item_exists = function(id)
				return id ~= "unknown"
			end,
			get_item_instance = function(gear, gear_id)
				return {
					name = gear.masterDataInstance.id,
					gear_id = gear_id,
					gear = gear,
					slots = gear.slots,
					weapon_template = gear.weapon_template,
				}
			end,
		}
	end
	-- Veteran unlocks: w1 at level 1, w3 at 3, w4 at 4, w20 at 20 (the test operative is level 12).
	package.preload["scripts/settings/weapon_unlock/weapon_unlock_settings"] = function()
		local veteran = {}
		for level = 1, 20 do
			veteran[level] = {}
		end
		veteran[1], veteran[3], veteran[4], veteran[20] = { "w1" }, { "w3" }, { "w4" }, { "w20" }
		return { veteran = veteran }
	end
	-- equip_weapon_skin/equip_weapon_trinket answer like GearService.attach_item_as_override
	-- (gear_service.lua:376-391): { item = gear } with the override set.
	package.preload["scripts/utilities/items"] = function()
		local function attached(weapon, key, value)
			local overrides = {}
			for name, old in pairs(weapon.gear and weapon.gear.masterDataInstance.overrides or {}) do
				overrides[name] = old
			end
			overrides[key] = value
			return settled(true, {
				item = {
					masterDataInstance = { id = weapon.name, overrides = overrides },
					weapon_template = weapon.weapon_template,
				},
			})
		end
		return {
			get_expertise_multiplier = function()
				return 10
			end,
			expertise_level = function(item)
				return tostring(item.expertise or 0), item.expertise ~= nil
			end,
			trait_category = function(item)
				return item.trait_category
			end,
			register_reward = function(id, gear_id)
				penance.gear[#penance.gear + 1] = id .. "=" .. gear_id
			end,
			register_track_reward = function(reward)
				penance.gear[#penance.gear + 1] = reward.id .. "=" .. reward.gearId
			end,
			equip_weapon_skin = function(weapon, skin)
				scene.applied[#scene.applied + 1] = "skin " .. weapon.gear_id .. " " .. skin.gear_id
				return attached(weapon, "slot_weapon_skin", skin.name)
			end,
			equip_weapon_trinket = function(weapon, trinket)
				local overrides = weapon.gear and weapon.gear.masterDataInstance.overrides or {}
				scene.applied[#scene.applied + 1] = string.format(
					"trinket %s %s skin=%s",
					weapon.gear_id,
					trinket.gear_id,
					tostring(overrides.slot_weapon_skin)
				)
				return attached(weapon, "trinket", trinket.name)
			end,
			get_current_equipped_trinket = function(item)
				local gear = item.gear
				return gear and gear.masterDataInstance.overrides and gear.masterDataInstance.overrides.trinket
			end,
		}
	end
	package.preload["scripts/utilities/mastery"] = function()
		return {
			get_max_perk_rarity_unlocked_level = function(mastery_data)
				return mastery_data.perk_rank
			end,
			get_current_expertise_cap = function(mastery_data)
				return mastery_data.expertise_cap
			end,
			get_max_expertise_cap = function(mastery_data)
				return mastery_data.max_expertise_cap
			end,
			get_available_points = function(mastery_data)
				return mastery_data.points
			end,
			get_trait_cost = function(rarity)
				return shop.costs[rarity]
			end,
			get_max_blessing_rarity_unlocked_level_by_points_spent = function(traits)
				return traits.unlocked_rank
			end,
			is_mastery_unlocked = function(mastery_data)
				return not mastery_data.locked
			end,
		}
	end
	package.preload["scripts/settings/item/rank_settings"] = function()
		return { max_trait_rank = 4, max_perk_rank = 4 }
	end
	-- Recipes whose can_craft refuses the candidates the test lists in forge.refuse (by perk or
	-- blessing name, or "item") and whose costs name the recipe. validation_function offers the
	-- expertise and blessing recipes for weapons only (crafting_mechanicus_settings.lua:207-209,319-321;
	-- the others for any craftable item, :75-77,424-426); replace_perk's is_valid_item wants perks (:427-432).
	package.preload["scripts/settings/item/crafting_mechanicus_settings"] = function()
		local recipes = {}
		local weapons_only = { upgrade_expertise = true, replace_trait = true }
		for _, name in ipairs({ "upgrade_item", "upgrade_expertise", "replace_perk", "replace_trait" }) do
			recipes[name] = {
				validation_function = function(item)
					return not weapons_only[name]
						or item.item_type == "WEAPON_MELEE"
						or item.item_type == "WEAPON_RANGED"
				end,
				can_craft = function(ingredients, context)
					forge.checks[#forge.checks + 1] = { recipe = name, ingredients = ingredients, context = context }
					local candidate = context
						and (
							context.perk_items and context.perk_items[1]
							or context.trait_items and context.trait_items[1]
						)
					local refusal = forge.refuse[candidate and candidate.name or "item"]
					return not refusal, refusal
				end,
				get_costs = function()
					return { name .. "-costs" }
				end,
			}
		end
		recipes.replace_perk.is_valid_item = function(item)
			local valid = item.perks and #item.perks > 0
			return valid, not valid and "loc_crafting_error_no_perks" or ""
		end
		return { recipes = recipes }
	end
	-- A crafting operation: records its arguments and answers with the next crafted item, or rejects
	-- when the test lists it in forge.reject.
	local function crafting_operation(method)
		return function(_, ...)
			forge.calls[#forge.calls + 1] = { method, ... }
			if forge.reject[method] then
				return settled(false, forge.reject[method])
			end
			return settled(true, { items = { table.remove(forge.results, 1) } })
		end
	end
	-- talents: a class tree like the archetype layouts (layouts/*_tree.lua: a start node with cost 0,
	-- nodes of cost 1 and max_points 1, parents, requirements.exclusive_group, ability nodes with a
	-- target_slot), in this layout order: start s, d and e on the same ability slot, a and b in one
	-- exclusive group, c below a.
	local TALENT_TREE = "test/talent_tree"
	local function talent_node(name, node_type, parents, group, slot)
		return {
			widget_name = name,
			type = node_type,
			talent = "talent_" .. name,
			cost = node_type == "start" and 0 or 1,
			max_points = 1,
			parents = parents,
			target_slot = slot,
			requirements = { exclusive_group = group },
		}
	end
	package.preload[TALENT_TREE] = function()
		return {
			version = 1,
			nodes = {
				talent_node("s", "start", {}),
				talent_node("d", "ability", { "s" }, nil, "slot_x"),
				talent_node("e", "ability", { "s" }, nil, "slot_x"),
				talent_node("a", "default", { "s" }, "g1"),
				talent_node("b", "default", { "s" }, "g1"),
				talent_node("c", "default", { "a" }),
			},
		}
	end
	-- The talent builder's node rules in short (node_builder_view_base.lua:187-202,899-1062;
	-- talent_builder_view.lua:1378-1387,1495-1519): points from profile.talent_points, a node is available
	-- when the points cover it, no other node of its exclusive group is taken and a parent is the start
	-- or taken; two nodes on one ability slot conflict.
	package.preload["scripts/ui/views/talent_builder_view/talent_builder_view"] = function()
		local View = { NODE_STATUS = { locked = "locked", available = "available" } }
		View.__index = View
		function View:_node_by_name(name)
			for _, node in ipairs(self._active_layout.nodes) do
				if node.widget_name == name then
					return node
				end
			end
		end
		function View:_max_layout_points()
			return self._preview_player:profile().talent_points
		end
		function View:_node_points_spent()
			local spent = 0
			for _, node in ipairs(self._active_layout.nodes) do
				spent = spent + (self._node_widget_tiers[node.widget_name] or 0) * node.cost
			end
			return spent
		end
		function View:_points_available()
			return self:_max_layout_points() - self:_node_points_spent()
		end
		function View:_node_tiers_by_widget(widget)
			return self._node_widget_tiers[widget.name] or 0, widget.content.node_data.max_points
		end
		function View:_node_availability_status(node)
			local tiers, group = self._node_widget_tiers, node.requirements.exclusive_group
			for _, other in ipairs(self._active_layout.nodes) do
				if
					group
					and other ~= node
					and other.requirements.exclusive_group == group
					and tiers[other.widget_name]
				then
					return "locked"
				end
			end
			if self:_points_available() >= node.cost then
				for _, parent in ipairs(node.parents) do
					if self:_node_by_name(parent).type == "start" or tiers[parent] then
						return "available"
					end
				end
			end
			return "locked"
		end
		function View._has_conflicting_abilities(_, widget, other)
			local slot = widget.content.node_data.target_slot
			return widget.name ~= other.name and slot ~= nil and slot == other.content.node_data.target_slot
		end
		function View:_on_node_widget_left_pressed(widget)
			if sage.refuse then
				return
			end
			sage.pressed[#sage.pressed + 1] = widget.name
			self._node_widget_tiers[widget.name] = (self._node_widget_tiers[widget.name] or 0) + 1
		end
		return View
	end
	package.preload["scripts/ui/views/talent_builder_view/utilities/talent_layout_parser"] = function()
		return {
			filter_layout_talents = function(profile, _, selected_nodes, out)
				out = out or {}
				for _, node in ipairs(require(profile.archetype.talent_layout_file_path).nodes) do
					out[node.widget_name] = selected_nodes[node.widget_name]
				end
				return out
			end,
			validate_talent_layouts = function() end,
			is_talent_selection_valid = function()
				return not sage.invalid
			end,
			node_points_spent = function(layout, selected_nodes)
				local spent = 0
				for _, node in ipairs(layout.nodes) do
					spent = spent + (selected_nodes[node.widget_name] or 0) * node.cost
				end
				return spent
			end,
		}
	end
	package.preload["scripts/utilities/profile_utils"] = function()
		return {
			get_active_profile_preset_id = function()
				return nil
			end,
		}
	end
	-- DLCUtils.is_archetype_available (dlc_utils.lua:50-75): resolves { archetype, available }, rejects
	-- { archetype, error }.
	package.preload["scripts/utilities/dlc_utils"] = function()
		return {
			is_archetype_available = function(archetype)
				if dlc.error then
					return settled(false, { archetype = archetype, error = dlc.error })
				end
				return settled(true, { archetype = archetype, available = not dlc.unowned[archetype.name] })
			end,
		}
	end
	_G.Managers = {
		time = {
			delta_time = function(_, timer)
				return timer == "gameplay" and 1 or nil
			end,
			time = function(_, timer)
				return timer == "gameplay" and 0 or nil
			end,
		},
		-- SaveManager.queue_save save_manager.lua:69: counted.
		save = {
			queue_save = function()
				scene.saves = (scene.saves or 0) + 1
			end,
		},
		ui = {
			_ui_constant_elements = {
				element = function(_, name)
					return scene[name]
				end,
			},
			view_active = function(_, name)
				return views[name] == true
			end,
			active_popups = function()
				return scene.popups
			end,
			view_instance = function(_, name)
				if views[name] and scene.ui[name] ~= nil then
					return scene.ui[name]
				end
				if name == "main_menu_view" then
					return menu_view
				end
				if name == "class_selection_view" then
					return class_view
				end
				if name == "character_appearance_view" then
					return appearance_view
				end
				if name == "contracts_background_view" and views[name] then
					return melk.background
				end
				if name == "contracts_view" and views[name] then
					return { _contract_data = melk.contract }
				end
				if name == "cosmetics_vendor_background_view" and views[name] then
					return scene.vendor
				end
				if name == "cosmetics_vendor_view" and views[name] then
					return scene.tab
				end
				if name == "mission_board_view" and views[name] then
					return scene.board
				end
				if name == "havoc_background_view" and views[name] then
					return scene.havoc
				end
				return name == "title_view"
						and { _parent = {
							state = function()
								return title_state
							end,
						} }
					or nil
			end,
			open_view = function(_, name, _, _, _, _, context)
				opened[#opened + 1] = { name = name, context = context }
				views[name] = vendor_activates
				return true
			end,
			close_view = function(_, name)
				closed[#closed + 1] = name
				views[name] = false
			end,
		},
		event = {
			trigger = function(_, name, ...)
				events[#events + 1] = name
				event_args[#events] = { ... }
			end,
		},
		player = {
			local_player = function()
				return {
					player_unit = player_unit,
					profile = function()
						return {
							current_level = scene.level or 12,
							archetype = { name = "veteran", talent_layout_file_path = TALENT_TREE },
							loadout = equipping.loadout,
							talent_points = sage.points,
							selected_nodes = sage.nodes,
						}
					end,
					character_id = function()
						return "char-1"
					end,
					peer_id = function()
						return "peer-1"
					end,
					local_player_id = function()
						return 1
					end,
				}
			end,
			players = function()
				local players = {
					{
						player_unit = player_unit,
						is_human_controlled = function()
							return true
						end,
						unit_is_alive = function()
							return player_unit ~= nil
						end,
					},
				}
				for _, bot in ipairs(bots) do
					players[#players + 1] = bot
				end
				return players
			end,
		},
		state = {
			cinematic = {
				is_playing = function()
					return false
				end,
			},
			game_mode = {
				game_mode = function()
					return scene.mode
				end,
				game_mode_name = function()
					return game_mode_name
				end,
				-- GameModeManager.complete_game_mode(reason): counted, the reason kept.
				complete_game_mode = function(_, reason)
					completions = completions + 1
					scene.completion_reason = reason
				end,
				end_conditions_met = function()
					return end_conditions
				end,
				end_conditions_met_outcome = function()
					return end_conditions and outcome or nil
				end,
			},
			extension = {
				system = function(_, name)
					if name == "interactee_system" then
						return {
							unit_to_extension_map = function()
								return scene.interactees
							end,
						}
					elseif name == "mission_objective_zone_system" then
						return {
							current_active_zone = function()
								return scene.zone
							end,
						}
					elseif name == "mission_objective_system" then
						return objective_system
					elseif name == "side_system" then
						-- SideSystem.side_by_unit and Side.relation_units (side_system.lua:228-246, side.lua:281-283):
						-- the player's side has scene.enemies as its enemy units.
						local side = {
							relation_units = function(_, relation)
								return relation == "enemy" and scene.enemies or {}
							end,
						}
						return { side_by_unit = { [player_unit] = side } }
					end
					return name == "pickup_system" and pickup_system or nil
				end,
			},
			nav_mesh = {
				nav_world = function()
					return "nav_world"
				end,
			},
		},
		backend = {
			interfaces = {
				characters = {
					fetch = function()
						if roster.error then
							return settled(false, roster.error)
						end
						return settled(true, roster.characters)
					end,
				},
				player_rewards = {
					get_penance_rewards_by_source = function()
						if penance.fail.fetch then
							return settled(false, { code = 503 })
						end
						local rewards = {}
						for i, id in ipairs(penance.ids) do
							rewards[i] = {
								penance_id = id,
								reward_bundle = { id = "bundle_" .. id, sourceInfo = { sourceIdentifier = id } },
							}
						end
						return settled(true, rewards)
					end,
					claim_bundle_reward = function(_, bundle_id)
						local id = bundle_id:gsub("^bundle_", "")
						penance.claims[#penance.claims + 1] = bundle_id
						if penance.fail[id] == "reject" then
							return settled(false, { code = 409 })
						end
						if penance.fail[id] == "empty" then
							return settled(true, { body = {} })
						end
						return settled(true, {
							body = {
								rewards = {
									{ type = "track-xp", xp = 10 },
									{
										type = "item",
										id = id == "p_unknown" and "unknown" or "item_" .. id,
										gearId = "gear_" .. id,
									},
								},
							},
						})
					end,
				},
				tracks = {
					get_track_state = function(_, track_id)
						return settled(
							true,
							track_id == PENANCE_TRACK and penance.state ~= "missing" and { state = penance.state }
								or nil
						)
					end,
					claim_track_tier = function(_, track_id, tier)
						penance.claims[#penance.claims + 1] = track_id == PENANCE_TRACK and "tier " .. tier
							or "other track"
						if penance.fail[tier] == "reject" then
							return settled(false, { code = 500 })
						end
						if penance.fail[tier] == "empty" then
							return settled(true, { body = {} })
						end
						return settled(true, {
							body = {
								rewards = { { type = "item", id = "tier_item", gearId = "gear_tier_" .. tier } },
							},
						})
					end,
				},
			},
		},
		multiplayer_session = {
			leave = function(_, reason)
				leaves[#leaves + 1] = reason
			end,
			boot_singleplayer_session = function()
				mechanism_calls[#mechanism_calls + 1] = "boot"
			end,
		},
		data_service = {
			penance_track = {
				get_track = function(_, track_id)
					local tiers = {}
					for i, limit in ipairs(penance.limits) do
						tiers[i] = { xpLimit = limit, rewards = {} }
					end
					return settled(true, track_id == PENANCE_TRACK and { tiers = tiers } or nil)
				end,
			},
			account = {
				set_selected_character_id = function(_, character_id)
					writes[#writes + 1] = character_id
					return selection_promise
				end,
				has_completed_onboarding = function()
					return true
				end,
			},
			store = {
				combined_wallets = function()
					if wallet_error then
						return settled(false, wallet_error)
					end
					return settled(true, {
						by_type = function(_, wallet_type)
							local amount = wallet_amounts[wallet_type]
							return amount
								and { balance = { type = wallet_type, amount = amount }, lastTransactionId = 7 }
						end,
					})
				end,
				get_credits_store = function()
					return settled(true, { offers = offers })
				end,
				get_credits_goods_store = function()
					return settled(true, { offers = armoury_offers })
				end,
				get_marks_store_temporary = function()
					return settled(true, { offers = melk.marks_offers })
				end,
				purchase_item = function(_, offer)
					purchases[#purchases + 1] = offer
					if purchase_promise then
						return purchase_promise
					end
					local price = offer.price.amount
					wallet_amounts[price.type] = wallet_amounts[price.type] - price.amount
					return settled(true, { items = { offer.gear or {} } })
				end,
			},
			contracts = {
				reroll_task = function(_, character_id, task_id, last_transaction_id, reroll_cost)
					melk.rerolls[#melk.rerolls + 1] =
						table.concat({ character_id, task_id, last_transaction_id, reroll_cost.amount }, " ")
					if melk.reject then
						return settled(false, melk.reject)
					end
					return settled(true, table.remove(melk.refreshed, 1))
				end,
			},
			gear = {
				fetch_gear = function()
					return settled(true, { g1 = {}, g2 = {} })
				end,
				fetch_inventory = function(_, character_id, slots, item_types)
					forge.calls[#forge.calls + 1] = { "fetch_inventory", character_id, slots, item_types }
					return settled(true, forge.inventory)
				end,
			},
			crafting = {
				upgrade_weapon_rarity = crafting_operation("upgrade_weapon_rarity"),
				upgrade_gadget_rarity = crafting_operation("upgrade_gadget_rarity"),
				add_weapon_expertise = crafting_operation("add_weapon_expertise"),
				replace_perk_in_weapon = crafting_operation("replace_perk_in_weapon"),
				replace_trait_in_weapon = crafting_operation("replace_trait_in_weapon"),
				get_item_crafting_metadata = function(_, master_id)
					forge.calls[#forge.calls + 1] = { "get_item_crafting_metadata", master_id }
					return settled(true, { perks = forge.perks[master_id] })
				end,
				trait_sticker_book = function(_, trait_category)
					forge.calls[#forge.calls + 1] = { "trait_sticker_book", trait_category }
					return settled(true, forge.sticker_books[trait_category])
				end,
				get_sacrifice_mastery_costs = function()
					return { minimumRarity = 1, minimumExpertiseLevel = 10 }
				end,
				-- Like the service, a rejected extraction answers with no gear ids.
				extract_weapon_mastery = function(_, pattern, gear_ids)
					forge.calls[#forge.calls + 1] = { "extract_weapon_mastery", pattern, gear_ids }
					if forge.reject.extract_weapon_mastery then
						return settled(true, { amount = 0, gear_ids = {} })
					end
					forge.masteries[pattern].current_xp = forge.masteries[pattern].current_xp + 150
					return settled(true, { amount = 150, gear_ids = gear_ids })
				end,
			},
			mastery = {
				get_mastery_by_pattern = function(_, pattern)
					forge.calls[#forge.calls + 1] = { "get_mastery_by_pattern", pattern }
					if shop.masteries[pattern] then
						shop.calls[#shop.calls + 1] = "get_mastery_by_pattern " .. pattern
						return settled(true, shop.masteries[pattern])
					end
					local mastery_data = forge.masteries[pattern] or {}
					return settled(true, {
						current_xp = mastery_data.current_xp,
						perk_rank = mastery_data.perk_rank,
						expertise_cap = mastery_data.expertise_cap,
						max_expertise_cap = mastery_data.max_expertise_cap,
					})
				end,
				get_all_masteries_by_archetype = function(_, archetype_name)
					shop.calls[#shop.calls + 1] = "get_all_masteries_by_archetype " .. archetype_name
					return settled(true, shop.masteries)
				end,
				check_and_claim_all_masteries_levels = function(_, masteries_data)
					shop.calls[#shop.calls + 1] = "check_and_claim_all_masteries_levels"
					for pattern, points in pairs(shop.claim) do
						masteries_data[pattern].points = masteries_data[pattern].points + points
					end
					shop.claim = {}
					return settled(true, {})
				end,
				purchase_traits = function(_, pattern, traits_data)
					local op = traits_data[1]
					shop.calls[#shop.calls + 1] = string.format(
						"purchase_traits %s %d %s %d %d",
						pattern,
						#traits_data,
						op.trait_name,
						op.rarity,
						op.index
					)
					if shop.refuse then
						return settled(true, { op })
					end
					local mastery_data = shop.masteries[pattern]
					mastery_data.traits[op.index].trait_status[op.rarity] = "seen"
					mastery_data.points = mastery_data.points - shop.costs[op.rarity]
					return settled(true, {})
				end,
			},
			talents = {
				set_talents_v2 = function(_, _, talent_info, specialization_talent_info)
					sage.saves[#sage.saves + 1] = { info = talent_info, specialization = specialization_talent_info }
					if sage.save_error then
						return settled(false, sage.save_error)
					end
					if not sage.no_sync then
						sage.nodes = {}
						for name, tier in pairs(talent_info.node_tiers) do
							sage.nodes[name] = tier
						end
					end
					return settled(true, {})
				end,
			},
			profiles = {
				equip_items_in_slots = function(_, character_id, gear_ids, names)
					equipping.calls[#equipping.calls + 1] =
						{ character_id = character_id, gear_ids = gear_ids, names = names }
					return equipping.promise or settled(true, {})
				end,
			},
			mission_board = {
				has_cached_progression_data = function()
					return journey_ready
				end,
				get_block_reason = function(_, kind, key)
					block_queries[#block_queries + 1] = kind .. ":" .. key
					return blocked[key]
				end,
			},
		},
		connection = {
			is_host = function()
				return equipping.host
			end,
			is_client = function()
				return false
			end,
		},
		profile_synchronization = {
			synchronizer_host = function()
				return {
					profile_changed = function(_, peer_id, local_player_id)
						equipping.synced[#equipping.synced + 1] = peer_id .. ":" .. local_player_id
					end,
				}
			end,
		},
		mechanism = {
			change_mechanism = function(_, name)
				mechanism_calls[#mechanism_calls + 1] = "change_mechanism " .. name
			end,
			trigger_event = function(_, event)
				mechanism_calls[#mechanism_calls + 1] = "trigger_event " .. event
			end,
			wanted_transition = function()
				return "StateLoading", {}
			end,
		},
	}

	-- FullSoloOffline's descriptor sets this once no backend request can reach the live account; the
	-- purchase, crafting, contract, talent, penance and creation tests run under it.
	rawset(_G, "FULLSOLO_OFFLINE", true)

	local function load(plan_text)
		files = { [PLAN_PATH] = plan_text }
		echoes, quits, events, event_args, leaves, views = {}, 0, {}, {}, {}, {}
		class_view, appearance_view = nil, nil
		title_state, game_mode_name, player_unit = nil, nil, nil
		completions, solo_play_starts, solo_play_loaded, solo_play_can_start = 0, 0, true, true
		end_conditions, unkillable, teleports, path_total, mechanism_calls = false, nil, {}, 1000, {}
		kills, menu_view, selections, writes = {}, new_menu_view(1), {}, {}
		bots, protected, bot_teleports, outcome = {}, {}, {}, "won"
		char_states, disabling, assisted, _G.HEALTH_ALIVE = {}, {}, {}, {}
		selection_promise = pending()
		wallet_amounts, wallet_error = { credits = 1000, marks = 50, plasteel = 7 }, nil
		offers, armoury_offers, purchases, purchase_promise = { credits_offer("active", 300) }, {}, {}, nil
		equipping = { loadout = {}, calls = {}, host = false, synced = {} }
		for _, reset in ipairs(resets) do
			reset()
		end
		pickup_system, picked_by = new_pickup_system({}), {}
		journey_ready, blocked, block_queries, opened, closed, vendor_activates = false, {}, {}, {}, {}, true
		objective_system = new_objective_system()
		_G.CLASS = { StateMainMenu = {
			update = function()
				return nil
			end,
		} }
		gameplay_run = { update = function() end }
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
			gameplay_run.update({ _gameplay_timer_registered = true })
		end
	end

	-- Mission work runs only in the gameplay state's update, never from DMF's update event.
	it("runs mission work only in the gameplay state's update", function()
		load("duration_s=30\nmission_end=run_through\ntimeout_s=2000")
		views.main_menu_view = true
		run(6)
		views.main_menu_view, game_mode_name, player_unit = false, "coop_complete_objective", {}
		run(1)
		for _ = 1, 60 do
			mod.update(1)
		end
		assert.is_true(#teleports == 0 and unkillable == nil, "mission work ran in DMF's update event")
		gameplay_run.update({ _gameplay_timer_registered = false })
		assert.is_true(#teleports == 0, "mission work ran before the gameplay timer was registered")
		run(1)
		assert.is_true(#teleports == 1 and unkillable == true, "mission work did not run in the gameplay update")
	end)

	-- No plan: inert.
	it("stays inert without a plan", function()
		load(nil)
		run(2000)
		assert.is_true(quits == 0 and #echoes == 0 and #events == 0, "acted without a plan")
		assert.is_true(not mod.is_active() and mod.plan_value("timeout_s") == nil, "active without a plan")
	end)

	-- Plan parsing: defaults, invalid values fall back, unknown keys kept raw, file deleted.
	it("parses the plan: defaults, invalid values, unknown keys, file deletion", function()
		load("timeout_s=abc\nstop_at=nowhere\nmission_end=complete\nscenarios=a,b\n")
		assert.is_true(files[PLAN_PATH] == nil, "plan file not deleted")
		assert.is_true(has_echo("autopilot: invalid timeout_s 'abc', using 1200"), "invalid number not reported")
		assert.is_true(has_echo("autopilot: invalid stop_at 'nowhere', using mission"), "invalid choice not reported")
		assert.is_true(
			has_echo(
				"autopilot: plan loaded (timeout_s=1200, stop_at=mission, duration_s=600, "
					.. "mission_end=complete, after_end=quit, invulnerable=false, "
					.. "equip_bought=false, buy_blessing=false, talents=false, "
					.. "claim_penances=false, contracts=false, missions=1, "
					.. "buy_cosmetic=false, board_mission=false, havoc_mission=false, "
					.. "board_circumstance=false, soloplay_mode=normal, kill_enemies=false, side_pickups=false, "
					.. "horde_mission=false, expedition_mission=false, havoc_reward=false, exchange_offers=false)"
			),
			"plan loaded line wrong"
		)
		assert.is_true(mod.is_active() and mod.plan_value("scenarios") == "a,b", "unknown key not preserved")
		assert.is_true(
			mod.plan_value("timeout_s") == "abc" and mod.mission_elapsed_s() == nil,
			"raw value or elapsed wrong"
		)
		load("stop_at=hub\nmission_end=run_through\n")
		assert.is_true(
			has_echo(
				"autopilot: plan loaded (timeout_s=1200, stop_at=hub, duration_s=600, "
					.. "mission_end=run_through, after_end=quit, invulnerable=false, "
					.. "equip_bought=false, buy_blessing=false, talents=false, "
					.. "claim_penances=false, contracts=false, missions=1, "
					.. "buy_cosmetic=false, board_mission=false, havoc_mission=false, "
					.. "board_circumstance=false, soloplay_mode=normal, kill_enemies=false, side_pickups=false, "
					.. "horde_mission=false, expedition_mission=false, havoc_reward=false, exchange_offers=false)"
			),
			"hub or run_through not parsed"
		)
		load("mission_end=run\n")
		assert.is_true(has_echo("autopilot: invalid mission_end 'run', using quit"), "invalid mission_end not reported")
		load("select_archetype=veteran:2\n")
		assert.is_true(
			has_echo(
				"invulnerable=false, select_archetype=veteran:2, equip_bought=false, buy_blessing=false, talents=false, "
					.. "claim_penances=false, contracts=false, missions=1, "
					.. "buy_cosmetic=false, board_mission=false, havoc_mission=false, "
					.. "board_circumstance=false, soloplay_mode=normal, kill_enemies=false, side_pickups=false, "
					.. "horde_mission=false, expedition_mission=false, havoc_reward=false, exchange_offers=false)"
			),
			"select_archetype not parsed"
		)
		for _, value in ipairs({ "veteran:0", "veteran:", "space_marine", "2" }) do
			load("select_archetype=" .. value .. "\n")
			assert.is_true(
				has_echo("autopilot: invalid select_archetype '" .. value .. "', using nil"),
				"invalid select_archetype not reported: " .. value
			)
		end
		load("create_operative=ogryn\n")
		assert.is_true(
			has_echo(
				"invulnerable=false, equip_bought=false, buy_blessing=false, talents=false, "
					.. "claim_penances=false, contracts=false, create_operative=ogryn, missions=1, "
					.. "buy_cosmetic=false, board_mission=false, havoc_mission=false, "
					.. "board_circumstance=false, soloplay_mode=normal, kill_enemies=false, side_pickups=false, "
					.. "horde_mission=false, expedition_mission=false, havoc_reward=false, exchange_offers=false)"
			),
			"create_operative not parsed"
		)
		load("missions=0\n")
		assert.is_true(has_echo("autopilot: invalid missions '0', using 1"), "invalid missions not reported")
		load("missions=3\nstop_at=hub_mission\nafter_end=main_menu\nmission_end=complete\n")
		run(1)
		assert.is_true(
			quits == 1
				and has_echo(
					"autopilot: quitting (failed: missions above 1 need stop_at=hub_mission, after_end=hub "
						.. "and mission_end complete or run_through)"
				)
				and solo_play_starts == 0,
			"missions=3 without after_end=hub not refused"
		)
		load("create_operative=space_marine\n")
		assert.is_true(
			has_echo("autopilot: invalid create_operative 'space_marine', using nil"),
			"invalid archetype not reported"
		)
	end)

	-- Title: continue only while StateTitle is idle, never after StateTitle exited.
	it("continues the title only while StateTitle is idle", function()
		load("timeout_s=1000")
		views.title_view, title_state = true, "signing_in"
		run(30)
		assert.is_true(#events == 0, "continued while signing in")
		title_state = "idle"
		run(1)
		assert.is_true(count(events, "event_state_title_continue") == 1, "no continue from idle title")
		run(9)
		assert.is_true(#events == 1, "continue retried before MENU_RETRY_S")
		mod.on_game_state_changed("exit", "StateTitle")
		run(30)
		assert.is_true(#events == 1, "read the destroyed StateTitle")
	end)

	-- Title: the game's EULA popup during legal_verification is accepted through its accept option and
	-- closed as a press on it does; the decline and the EULA link are never pressed, nothing happens
	-- without the popup, and a closing popup is not pressed again.
	it("accepts the title's EULA popup through its accept option", function()
		load("timeout_s=1000")
		views.title_view, title_state = true, "legal_verification"
		run(3)
		assert.is_true(#events == 0 and not has_echo("EULA accepted"), "acted at the title without an EULA popup")
		local eula = { accepted = 0, declined = 0, read = 0 }
		scene.popups[1] = {
			id = 7,
			data = {
				title_text = "loc_eula_title",
				options = {
					{
						template_type = "url_button",
						text = "loc_privacy_policy_read_eula",
						callback = function()
							eula.read = eula.read + 1
						end,
					},
					{
						close_on_pressed = true,
						text = "loc_privacy_policy_accept_eula_button_label",
						callback = function()
							eula.accepted = eula.accepted + 1
						end,
					},
					{
						close_on_pressed = true,
						hotkey = "back",
						text = "loc_privacy_policy_decline_button_label",
						callback = function()
							eula.declined = eula.declined + 1
						end,
					},
				},
			},
		}
		run(1)
		assert.is_true(
			eula.accepted == 1 and eula.declined == 0 and eula.read == 0 and has_echo("autopilot: EULA accepted"),
			"EULA not accepted through its accept option"
		)
		assert.is_true(
			count(events, "event_remove_ui_popup") == 1 and event_args[1][1] == 7 and scene.popups[1].closing == true,
			"accepted EULA popup not closed"
		)
		run(5)
		assert.is_true(
			eula.accepted == 1 and count(events, "event_state_title_continue") == 0,
			"EULA accepted twice or continued"
		)
	end)

	it("answers only the shown offline import popups in order", function()
		local plan = "stop_at=main_menu\nimport_choices=import,keep"
		rawset(_G, "FULLSOLO_OFFLINE", nil)
		load(plan)
		views.main_menu_view = true
		run(1)
		rawset(_G, "FULLSOLO_OFFLINE", true)
		assert.is_true(
			has_echo("autopilot: quitting (failed: import_choices needs FullSoloOffline (it changes the account))")
		)

		load(plan)
		views.main_menu_view = true
		local answers = {}
		local function button(answer)
			return {
				content = {
					hotspot = {},
					callback = function()
						answers[#answers + 1] = answer
					end,
				},
			}
		end
		local popup = {
			data = {
				title_text_unlocalized = "Other warning",
				options = { { text = "Import" }, { text = "Keep offline" } },
			},
		}
		scene.ConstantElementPopupHandler = {
			_content_widgets = { button("import"), button("keep") },
			active_popup = function()
				return popup
			end,
			trigger_widget_callback = function(_, widget)
				widget.content.callback()
				popup.closing = true
			end,
		}
		run(8)
		assert.is_true(#answers == 0 and quits == 0, "unrelated warning consumed a choice or the run quit")
		popup.data.title_text_unlocalized = "Import Test's online progress?"
		run(3)
		assert.is_true(table.concat(answers, ",") == "import" and quits == 0, "operative popup answered twice")
		popup.closing = false
		popup.data.title_text_unlocalized = "Import your account's online changes?"
		run(2)
		assert.is_true(
			table.concat(answers, ",") == "import,keep"
				and has_echo("autopilot: quitting (offline import choices answered)"),
			"account popup not declined after the operative was accepted"
		)
	end)

	-- stop_at=main_menu: quit after the main menu settles, never start SoloPlay.
	it("stop_at=main_menu quits after the main menu settles", function()
		load("stop_at=main_menu")
		views.main_menu_view = true
		run(5)
		assert.is_true(quits == 0, "quit before the main menu settled")
		run(1)
		assert.is_true(quits == 1 and solo_play_starts == 0, "stop_at=main_menu did not quit cleanly")
		assert.is_true(has_echo("autopilot: quitting (reached main menu)") and not mod.is_active(), "wrong quit reason")
		assert.is_true(
			has_echo("autopilot: main menu operative 1 of 3") and #selections == 0 and #writes == 0,
			"operative position not reported or selected without select_archetype"
		)
		assert.is_true(
			has_echo("autopilot: wallet credits=1000 marks=50 plasteel=7 diamantine=?")
				and has_echo("autopilot: operative level=1 gear=2")
				and #purchases == 0,
			"main menu state not reported"
		)
		run(100)
		assert.is_true(quits == 1, "quit twice")
	end)

	-- Missing SoloPlay ends the run instead of waiting for the timeout.
	it("ends the run when SoloPlay is missing", function()
		load("timeout_s=1000")
		solo_play_loaded, views.main_menu_view = false, true
		run(6)
		assert.is_true(
			quits == 1 and has_echo("autopilot: quitting (failed: SoloPlay is not loaded)"),
			"missing SoloPlay not reported"
		)
	end)

	-- mission_end=complete, after_end=main_menu.
	it("mission_end=complete with after_end=main_menu", function()
		load("duration_s=30\nmission_end=complete\nafter_end=main_menu\ntimeout_s=1000")
		views.main_menu_view = true
		run(6)
		assert.is_true(
			solo_play_starts == 1
				and scene.solo_modes[1] == "normal"
				and has_echo("autopilot: starting the SoloPlay mission from the main menu"),
			"SoloPlay mission not started"
		)
		views.main_menu_view, game_mode_name, player_unit = false, "coop_complete_objective", {}
		run(1)
		assert.is_true(has_echo("autopilot: mission started"), "mission start not detected")
		run(25)
		assert.is_true(mod.mission_elapsed_s() == 5, "mission_elapsed_s not counted from settle")
		run(24)
		assert.is_true(completions == 0, "completed before duration")
		run(1)
		assert.is_true(
			completions == 1 and has_echo("autopilot: completing the mission"),
			"mission not completed at duration"
		)
		run(60)
		assert.is_true(completions == 1 and quits == 0, "completed twice or quit early")
		mod.on_game_state_changed("exit", "GameplayStateRun")
		assert.is_true(has_echo("autopilot: mission ended") and quits == 0, "after_end=main_menu quit at mission end")
		assert.is_true(mod.mission_elapsed_s() == nil, "elapsed reported after mission end")
		mod.on_game_state_changed("enter", "StateGameScore")
		views.end_view, game_mode_name, player_unit = true, nil, nil
		run(60)
		assert.is_true(#leaves == 0, "left during the end-of-round screen")
		mod.on_game_state_changed("exit", "StateGameScore")
		views.end_view = false
		run(1)
		assert.is_true(count(leaves, "exit_to_main_menu") == 1, "no exit to main menu after the score screen")
		run(9)
		assert.is_true(#leaves == 1, "exit retried before MENU_RETRY_S")
		run(1)
		assert.is_true(#leaves == 2, "exit not retried")
		views.main_menu_view = true
		run(5)
		assert.is_true(quits == 0, "quit before the main menu settled")
		run(1)
		assert.is_true(
			quits == 1 and has_echo("autopilot: quitting (returned to main menu)"),
			"did not quit at the main menu"
		)
		assert.is_true(solo_play_starts == 1 and #leaves == 2, "restarted SoloPlay or left again at the main menu")
	end)

	-- mission_end=run_through, the level flow ends the mission: teleports along the main path from
	-- duration_s on, logs objectives, never completes the mission itself.
	it("mission_end=run_through follows the main path until the level flow ends the mission", function()
		load("duration_s=30\nmission_end=run_through\ntimeout_s=2000")
		objective_system.definitions = { goal_a = {} }
		views.main_menu_view = true
		run(6)
		views.main_menu_view, game_mode_name, player_unit = false, "coop_complete_objective", {}
		run(1)
		objective_system:start_mission_objective("goal_a")
		assert.is_true(has_echo("autopilot: objective started goal_a"), "objective start not logged")
		objective_system:end_mission_objective("goal_a", 0)
		assert.is_true(has_echo("autopilot: objective ended goal_a (flow)"), "flow objective end not logged")
		run(49)
		assert.is_true(#teleports == 0 and unkillable == nil, "ran through before duration")
		bots[1] = new_bot()
		run(1)
		assert.is_true(
			unkillable == true and has_echo("autopilot: player is invulnerable and unkillable"),
			"player not made unkillable"
		)
		assert.is_true(
			protected[bots[1].player_unit] == 1 and has_echo("autopilot: bot is invulnerable and unkillable"),
			"bot not made invulnerable and unkillable"
		)
		assert.is_true(#teleports == 1 and teleports[1] == 2, "first teleport not 2 units along the path")
		run(20)
		assert.is_true(#teleports == 21 and teleports[21] == 42, "path not advanced at 2 units per second")
		bots[2] = new_bot()
		run(1)
		assert.is_true(
			protected[bots[2].player_unit] == 1 and protected[bots[1].player_unit] == 1 and protected[player_unit] == 1,
			"spawned bot not protected, or a unit protected twice"
		)
		assert.is_true(#teleports == 22, "path not advanced")
		-- Pounced: the live pouncer is killed, the run holds and the bots come to the player once.
		local pouncer = {}
		HEALTH_ALIVE[pouncer] = true
		char_states[player_unit], disabling[player_unit] = "pounced", pouncer
		run(1)
		assert.is_true(
			#kills == 1
				and kills[1].unit == pouncer
				and kills[1].profile == "default_profile"
				and kills[1].kind == "instakill"
				and has_echo("autopilot: killing the enemy holding the player"),
			"disabling enemy not killed"
		)
		assert.is_true(
			has_echo("autopilot: player disabled (pounced)")
				and has_echo("autopilot: teleporting bots to the disabled player")
				and teleports_to(player_unit) == 2,
			"bots not brought to the disabled player"
		)
		HEALTH_ALIVE[pouncer] = nil
		run(5)
		assert.is_true(
			#teleports == 22
				and #kills == 1
				and teleports_to(player_unit) == 2
				and not assisted[player_unit]
				and count(echoes, "autopilot: player disabled (pounced)") == 1,
			"advanced, forced a rescue or repeated during one disable"
		)
		char_states[player_unit], disabling[player_unit] = nil, nil
		run(1)
		assert.is_true(#teleports == 23, "path not resumed after the disable")
		-- Netted: the rescue is forced once, the run holds, the player itself is never attacked.
		HEALTH_ALIVE[player_unit] = true
		char_states[player_unit], disabling[player_unit] = "netted", player_unit
		run(30)
		assert.is_true(
			#teleports == 23
				and #kills == 1
				and has_echo("autopilot: player disabled (netted)")
				and teleports_to(player_unit) == 4,
			"netted player advanced, attacked or bots not sent"
		)
		assert.is_true(
			assisted[player_unit]
				and assisted[player_unit].force_assist == true
				and count(echoes, "autopilot: forcing the rescue of player (netted)") == 1,
			"netted rescue not forced once"
		)
		-- A knocked-down bot is rescued too, while the run goes on.
		char_states[player_unit], disabling[player_unit] = nil, nil
		char_states[bots[1].player_unit] = "knocked_down"
		run(1)
		assert.is_true(
			#teleports == 24
				and has_echo("autopilot: bot disabled (knocked_down)")
				and has_echo("autopilot: forcing the rescue of bot (knocked_down)")
				and assisted[bots[1].player_unit].force_assist == true,
			"bot rescue not forced or the run held"
		)
		char_states[bots[1].player_unit] = nil
		end_conditions = true
		run(600)
		assert.is_true(
			#teleports == 24 and completions == 0,
			"kept running or completed after the level flow ended the mission"
		)
		mod.on_game_state_changed("exit", "GameplayStateRun")
		local flow_end = echo_index("autopilot: mission ended by the level flow (won)")
		local mission_end = echo_index("autopilot: mission ended")
		assert.is_true(
			flow_end and mission_end and flow_end < mission_end,
			"level flow end not logged before mission ended"
		)
		assert.is_true(
			quits == 1 and not has_echo("completing the mission") and not has_echo("quitting (failed:"),
			"after_end=quit did not quit, completed or failed"
		)
	end)

	-- mission_end=run_through, nothing advances: stalled main objectives are ended by the autopilot,
	-- side objectives left alone, and only then is the mission completed by force.
	it("mission_end=run_through ends stalled main objectives when nothing advances", function()
		load("duration_s=30\nmission_end=run_through\ntimeout_s=2000")
		path_total = 100
		objective_system.definitions = { side_c = { side = true }, goal_a = {}, event_b = { stages = 2 } }
		views.main_menu_view = true
		run(6)
		views.main_menu_view, game_mode_name, player_unit = false, "coop_complete_objective", {}
		run(1)
		objective_system:start_mission_objective("side_c")
		objective_system:start_mission_objective("goal_a")
		objective_system:start_mission_objective("event_b")
		run(50) -- the run-through starts on the last update
		run(29)
		assert.is_true(not has_echo("objective ended"), "objective pushed before OBJECTIVE_STALL_S")
		run(1)
		assert.is_true(
			has_echo("autopilot: ending stalled objective goal_a")
				and has_echo("autopilot: objective ended goal_a (autopilot)"),
			"stalled goal not ended"
		)
		run(1)
		assert.is_true(
			has_echo("autopilot: finishing stage 1/2 of stalled objective event_b"),
			"synchronizer stage not finished"
		)
		assert.is_true(not has_echo("objective ended event_b"), "synchronizer objective ended at its first stage")
		run(30)
		assert.is_true(
			has_echo("autopilot: finishing stage 2/2 of stalled objective event_b")
				and has_echo("autopilot: objective ended event_b (autopilot)"),
			"last synchronizer stage not finished"
		)
		assert.is_true(has_echo("autopilot: reached the end of the main path"), "path end not reached")
		run(160) -- the path ended 49 updates in; RUN_THROUGH_END_GRACE_S runs out 229 updates in
		assert.is_true(
			completions == 0 and not has_echo("objective ended side_c"),
			"completed early or pushed a side objective"
		)
		run(10)
		local forced = echo_index("autopilot: completing the mission (forced, run_through stalled)")
		assert.is_truthy(completions == 1 and forced, "stalled run-through not completed by force")
		assert.is_true(
			forced and forced > echo_index("autopilot: objective ended event_b (autopilot)"),
			"forced before objectives ended"
		)
		run(60)
		assert.is_true(completions == 1, "forced completion repeated")
		end_conditions = true
		run(1)
		assert.is_true(
			has_echo("autopilot: mission ended by the forced completion (won)") and quits == 0,
			"forced win not reported"
		)
	end)

	-- mission_end=run_through, the mission is lost: the run fails.
	it("mission_end=run_through fails a lost mission", function()
		load("duration_s=30\nmission_end=run_through\ntimeout_s=2000")
		views.main_menu_view = true
		run(6)
		views.main_menu_view, game_mode_name, player_unit = false, "coop_complete_objective", {}
		run(51)
		assert.is_true(#teleports == 1, "run-through not started")
		end_conditions, outcome = true, "lost"
		run(1)
		assert.is_true(
			has_echo("autopilot: mission ended by the level flow (lost)")
				and quits == 1
				and has_echo("autopilot: quitting (failed: mission lost)"),
			"lost mission not a failure"
		)
	end)

	-- A lost run_through with after_end=main_menu leaves through the end-of-round screen and fails at
	-- the main menu instead of quitting inside the finished mission.
	it("a lost run_through with after_end=main_menu fails at the main menu", function()
		load("duration_s=30\nmission_end=run_through\nafter_end=main_menu\ntimeout_s=2000")
		views.main_menu_view = true
		run(6)
		views.main_menu_view, game_mode_name, player_unit = false, "coop_complete_objective", {}
		run(51)
		end_conditions, outcome = true, "lost"
		run(10)
		assert.is_true(
			has_echo("autopilot: mission ended by the level flow (lost)") and quits == 0,
			"lost mission quit in the mission"
		)
		mod.on_game_state_changed("exit", "GameplayStateRun")
		mod.on_game_state_changed("enter", "StateGameScore")
		views.end_view, game_mode_name, player_unit = true, nil, nil
		run(10)
		mod.on_game_state_changed("exit", "StateGameScore")
		views.end_view = false
		run(1)
		assert.is_true(
			count(leaves, "exit_to_main_menu") == 1 and quits == 0,
			"lost mission did not exit to the main menu"
		)
		views.main_menu_view = true
		run(6)
		assert.is_true(
			quits == 1 and has_echo("autopilot: quitting (failed: mission lost)"),
			"lost mission did not fail at the main menu"
		)
	end)

	-- mission_end=run_through, an open main objective's interactable: the path waits while the player
	-- goes to it and uses it a second later through the interaction's own start and stop, as the
	-- server; the level flow's end of the objective counts as the flow's. Interactables of other types
	-- or too far off are left alone, and the run reports what ended the objectives.
	it("mission_end=run_through uses an open main objective's interactable", function()
		load("duration_s=30\nmission_end=run_through\ntimeout_s=2000")
		local panel, station, lever = { x = 500, y = 0, z = 0 }, { x = 5, y = 0, z = 0 }, { x = 100, y = 0, z = 0 }
		panel.interactee = new_interactee("door_control_panel", function()
			objective_system:end_mission_objective("goal_a", 0)
		end)
		station.interactee, lever.interactee = new_interactee("health_station"), new_interactee("default")
		scene.interactees = { [panel] = panel.interactee, [station] = station.interactee, [lever] = lever.interactee }
		objective_system.definitions = { goal_a = { units = { [panel] = true } } }
		views.main_menu_view = true
		run(6)
		views.main_menu_view, game_mode_name, player_unit = false, "coop_complete_objective", { x = 0, y = 0, z = 0 }
		run(1)
		objective_system:start_mission_objective("goal_a")
		run(50) -- the run-through starts on the last update
		assert.is_true(
			has_echo("autopilot: going to door_control_panel for goal_a") and #teleports == 1 and teleports[1] == 500,
			"player not taken to the objective's interactable"
		)
		assert.is_true(#scene.used == 0, "interactable used before INTERACT_DELAY_S")
		run(1)
		local interaction_steps = "start door_control_panel world true true,started,interaction_started,"
			.. "stop success,stopped success,interaction_success"
		assert.is_true(
			table.concat(scene.used, ",") == interaction_steps
				and scene.target == panel
				and scene.stopped_target == panel,
			"interaction not run as the interactor runs it"
		)
		assert.is_true(
			has_echo("autopilot: objective ended goal_a (flow)")
				and has_echo("autopilot: used door_control_panel for goal_a")
				and #teleports == 1,
			"flow end not logged, or the path advanced at the interactable"
		)
		run(1)
		assert.is_true(#teleports == 2 and teleports[2] == 2, "path not resumed after the objective")
		run(10)
		assert.is_true(
			#scene.used == 6 and not has_echo("going to default") and not has_echo("going to health_station"),
			"far or non-objective interactable used"
		)
		end_conditions = true
		run(1)
		assert.is_true(
			has_echo("autopilot: mission ended by the level flow (won)")
				and completions == 0
				and has_echo("autopilot: objectives ended by the level flow: goal_a")
				and has_echo("autopilot: objectives ended by the autopilot: none"),
			"objective summary wrong"
		)
	end)

	-- run_through keeps the player's own height while the path point lies from 0.3 above to 1.5 below
	-- his feet, so he walks on the ground instead of being dropped 0.5 every frame; a point beyond that
	-- band (a step up, another floor) puts him onto it 0.5 up.
	it("run_through keeps the player's own height within the path point's band", function()
		load("duration_s=30\nmission_end=run_through\ntimeout_s=2000")
		views.main_menu_view = true
		run(6)
		views.main_menu_view, game_mode_name, player_unit = false, "coop_complete_objective", { x = 0, y = 0, z = 0 }
		run(51)
		assert.is_true(#scene.heights == 1 and scene.heights[1] == 0, "player lifted on level ground")
		player_unit.z = 0.2
		run(1)
		assert.is_true(scene.heights[2] == 0.2, "player not kept at his height above a lower point")
		scene.path_z = 1
		run(1)
		assert.is_true(scene.heights[3] == 1.5, "player not put onto a higher point")
		scene.path_z = 1.2
		run(1)
		assert.is_true(scene.heights[4] == 1.5, "player not kept at his height just above the point")
		scene.path_z = -1
		run(1)
		assert.is_true(scene.heights[5] == -0.5 and teleports[5] == 10, "player not put onto a point on a lower floor")
	end)

	-- run_through solves a stalled decoder's minigame as the cryptic's servo skull hacks it: the player
	-- goes to the device wherever it is, a second later the minigame is set up as automatic for the
	-- skull's time and started for the local player; once the time is up it is set complete, stopped as
	-- automatic, and the path waits meanwhile. A minigame that does not complete manually and stays
	-- open 30 s past its time is stopped and left to the stall push.
	it("run_through solves a stalled decoder's minigame", function()
		do
			local function new_device(minigame_type, manual)
				local device = { x = 300, y = 0, z = 0, calls = {} }
				local calls, completed = device.calls, false
				local game = {
					automatic_minigame_set_up = function(_, duration)
						calls[#calls + 1] = "set_up " .. duration
					end,
					start = function(_, player, send_to_self_client)
						calls[#calls + 1] = string.format(
							"start %s %s",
							tostring(player.player_unit == player_unit),
							tostring(send_to_self_client)
						)
					end,
					automatic_minigame_complete_manually = function()
						return manual
					end,
					set_state = function(_, state)
						calls[#calls + 1] = "state " .. state
						completed = state == "complete"
					end,
					is_completed = function()
						return completed
					end,
					-- A solved device leaves its restart wait (decoder_device_extension.lua:300-306).
					stop = function(_, is_automatic)
						calls[#calls + 1] = "stop " .. tostring(is_automatic)
						if completed then
							device.interactee = nil
						end
					end,
					automatic_minigame_on_stop = function()
						calls[#calls + 1] = "on_stop"
					end,
				}
				device.interactee = new_interactee("decoding")
				device.minigame = {
					minigame_type = function()
						return minigame_type
					end,
					minigame = function()
						return game
					end,
				}
				scene.interactees = { [device] = device.interactee }
				return device
			end
			local function to_decoder(minigame_type, manual)
				load("duration_s=30\nmission_end=run_through\ntimeout_s=2000")
				local device = new_device(minigame_type, manual)
				objective_system.definitions = { goal_a = {} }
				views.main_menu_view = true
				run(6)
				views.main_menu_view, game_mode_name, player_unit =
					false, "coop_complete_objective", { x = 0, y = 0, z = 0 }
				run(1)
				objective_system:start_mission_objective("goal_a")
				run(50)
				return device
			end

			local device = to_decoder("decode_symbols", true)
			assert.is_true(
				has_echo("autopilot: going to decoding for goal_a") and #teleports == 1 and teleports[1] == 300,
				"player not taken to the stalled decoder"
			)
			run(1)
			assert.is_true(
				table.concat(device.calls, ",") == "set_up 15,start true true"
					and has_echo("autopilot: decoding decode_symbols for goal_a (15 s)"),
				"minigame not started as the skull's hack"
			)
			run(14)
			assert.is_true(
				#device.calls == 2 and #teleports == 1 and not has_echo("decode solved"),
				"minigame finished early, or the path went on while decoding"
			)
			run(1)
			assert.is_true(
				table.concat(device.calls, ",") == "set_up 15,start true true,state complete,stop true,on_stop"
					and has_echo("autopilot: decode solved decode_symbols for goal_a"),
				"minigame not completed as the skull's hack"
			)
			run(1)
			assert.is_true(#teleports == 2, "path not resumed after the decode")
			run(5)
			assert.is_true(#device.calls == 5 and #teleports == 7, "solved device decoded again")

			device = to_decoder("balance", false)
			run(1)
			assert.is_true(
				table.concat(device.calls, ",") == "set_up 45,start true true",
				"balance not started for the skull's time"
			)
			run(74)
			assert.is_true(
				#device.calls == 2 and not has_echo("decode abandoned"),
				"open balance minigame stopped early"
			)
			run(1)
			assert.is_true(
				table.concat(device.calls, ",") == "set_up 45,start true true,stop true,on_stop"
					and has_echo("autopilot: decode abandoned balance for goal_a")
					and not has_echo("decode solved"),
				"open balance minigame not left to the stall push"
			)

			-- The decoder the autopilot set up is the same unit that stalls later: placing it turns its
			-- setup_decoding into decoding (decoder_device_extension.lua:161-185), offered only once the event
			-- interrupts the device (:204-220,300-306). Run decode1 skipped it as already used.
			load("duration_s=30\nmission_end=run_through\ntimeout_s=2000")
			device = new_device("decode_symbols", true)
			device.x, device.kind = 10, "setup_decoding"
			device.interactee = new_interactee("setup_decoding", function()
				device.kind = nil
			end)
			device.interactee.interaction_type = function()
				return device.kind
			end
			scene.interactees = { [device] = device.interactee }
			objective_system.definitions = { goal_a = { units = { [device] = true } } }
			views.main_menu_view = true
			run(6)
			views.main_menu_view, game_mode_name, player_unit =
				false, "coop_complete_objective", { x = 0, y = 0, z = 0 }
			run(1)
			objective_system:start_mission_objective("goal_a")
			run(51)
			assert.is_true(
				has_echo("autopilot: used setup_decoding for goal_a") and #device.calls == 0,
				"decoder not set up"
			)
			run(5)
			assert.is_true(
				not has_echo("going to decoding") and #device.calls == 0,
				"decoder decoded before the event stalled it"
			)
			device.kind = "decoding"
			run(3)
			assert.is_true(
				has_echo("autopilot: going to decoding for goal_a") and device.calls[1] == "set_up 15",
				"stalled decoder skipped because its setup was used"
			)
		end
	end)

	-- run_through collects material pickups within 20 of the player as the path goes on, for the local
	-- player, leaves other pickups and far ones alone, and reports them by type and size at the end
	-- beside the mission's own count.
	it("run_through collects material pickups near the player", function()
		load("duration_s=30\nmission_end=run_through\ntimeout_s=2000")
		pickup_system = new_pickup_system({ "small_metal", "small_clip", "large_platinum", "large_metal" })
		for i, position in ipairs({ { 10, 0 }, { 10, 0 }, { 59, 0 }, { 30, 50 } }) do
			local unit = pickup_system._spawned_pickups[i]
			unit.x, unit.y, unit.z = position[1], position[2], 0
		end
		views.main_menu_view = true
		run(6)
		views.main_menu_view, game_mode_name, player_unit = false, "coop_complete_objective", { x = 0, y = 0, z = 0 }
		run(50)
		assert.is_true(#picked_by == 0, "collected before the run-through")
		run(1)
		assert.is_true(
			has_echo("autopilot: collected plasteel small at path 0")
				and #picked_by == 1
				and picked_by[1] == player_unit,
			"near material not collected for the player"
		)
		run(19)
		assert.is_true(#picked_by == 1, "material collected beyond 20 of the player")
		run(1)
		assert.is_true(
			has_echo("autopilot: collected diamantine large at path 40")
				and #picked_by == 2
				and picked_by[2] == player_unit,
			"material not collected once the player came near"
		)
		run(30)
		assert.is_true(
			#pickup_system.despawned == 2
				and #pickup_system._spawned_pickups == 2
				and pickup_system._spawned_pickups[1].pickup_type == "small_clip",
			"wrong pickups despawned"
		)
		end_conditions = true
		run(1)
		assert.is_true(
			has_echo("autopilot: mission materials plasteel=1 diamantine=1")
				and has_echo(
					"autopilot: materials collected plasteel=1 (small=1 large=0) diamantine=1 (small=0 large=1)"
				),
			"materials not reported by type and size"
		)
	end)

	-- kill_enemies: each second of the run-through the player kills the live minions of its enemy side
	-- within 30 as its own hit (attacking_unit is the player's unit), alternating melee and ranged; a
	-- boss is named, a far minion waits until the player comes near, props and dead units are left
	-- alone, a minion that survives counts as an attack without a kill, and the end reports the kills.
	it("kill_enemies kills live enemy minions near the player", function()
		load("duration_s=30\nmission_end=run_through\nkill_enemies=true\ntimeout_s=2000")
		do
			local cultist = { x = 10, breed = { breed_type = "minion", name = "cultist_melee" } }
			local renegade = { x = 25, breed = { breed_type = "minion", name = "renegade_rifleman" } }
			local beast = { x = 20, breed = { breed_type = "minion", name = "chaos_beast_of_nurgle", is_boss = true } }
			local far = { x = 80, breed = { breed_type = "minion", name = "cultist_assault" } }
			local barrel = { x = 5, breed = { breed_type = "prop", name = "barrel" } }
			local corpse = { x = 5, breed = { breed_type = "minion", name = "cultist_melee" } }
			local captain = { x = 15, breed = { breed_type = "minion", name = "renegade_captain", is_boss = true } }
			scene.enemies, scene.tough[captain] = { cultist, renegade, beast, far, barrel, corpse, captain }, true
			for _, unit in ipairs({ cultist, renegade, beast, far, barrel, captain }) do
				HEALTH_ALIVE[unit] = true
			end
			views.main_menu_view = true
			run(6)
			views.main_menu_view, game_mode_name, player_unit =
				false, "coop_complete_objective", { x = 0, y = 0, z = 0 }
			run(50)
			assert.is_true(#kills == 0, "enemies killed before the run-through")
			run(1)
			local function hit(i, unit, attack_type)
				local args = kills[i] and kills[i].args or {}
				return kills[i]
					and kills[i].unit == unit
					and args.attacking_unit == player_unit
					and args.attack_type == attack_type
					and args.instakill == true
			end
			assert.is_true(
				#kills == 4
					and hit(1, cultist, "melee")
					and hit(2, renegade, "ranged")
					and hit(3, beast, "melee")
					and hit(4, captain, "ranged"),
				"near minions not killed as the player's alternating melee and ranged hits"
			)
			assert.is_true(
				has_echo("autopilot: killed boss chaos_beast_of_nurgle (melee)")
					and not has_echo("killed boss renegade_captain"),
				"boss kill not named, or a surviving boss named"
			)
			run(23)
			assert.is_true(HEALTH_ALIVE[far] and kills[#kills].unit == captain, "minion beyond 30 of the player killed")
			run(2)
			assert.is_true(
				not HEALTH_ALIVE[far] and HEALTH_ALIVE[barrel],
				"minion not killed once the player came near, or a prop killed"
			)
			local missed = 0
			for _, attack in ipairs(kills) do
				missed = missed + (attack.unit == captain and 1 or 0)
				assert.is_true(attack.unit ~= barrel and attack.unit ~= corpse, "prop or dead unit attacked")
			end
			end_conditions = true
			run(1)
			assert.is_true(
				has_echo(
					"autopilot: enemies killed by the player melee=2 ranged=2 bosses=chaos_beast_of_nurgle; attacks without "
						.. "a kill="
						.. missed
				),
				"kills not reported"
			)
		end
	end)

	-- side_pickups: once the side objective is active the run-through collects its grimoires for the
	-- player wherever they lie; a tome whose objective is not active and other pickups stay, and the end
	-- reports the pickups by name.
	it("side_pickups collects the active side objective's grimoires", function()
		load("duration_s=30\nmission_end=run_through\nside_pickups=true\ntimeout_s=2000")
		do
			pickup_system = new_pickup_system({ "grimoire", "small_clip", "grimoire", "tome" })
			local spawned = pickup_system._spawned_pickups
			local grimoire_a, clip, grimoire_b, tome = spawned[1], spawned[2], spawned[3], spawned[4]
			grimoire_a.x, grimoire_a.objective = 500, "side_mission_grimoire"
			grimoire_b.x, grimoire_b.objective = 900, "side_mission_grimoire"
			clip.x, tome.objective = 1, "side_mission_tome"
			objective_system.definitions = { side_mission_grimoire = { side = true } }
			views.main_menu_view = true
			run(6)
			views.main_menu_view, game_mode_name, player_unit =
				false, "coop_complete_objective", { x = 0, y = 0, z = 0 }
			run(52)
			assert.is_true(
				#scene.side_picked == 0 and #picked_by == 0,
				"side pickup collected before its objective was active"
			)
			objective_system:start_mission_objective("side_mission_grimoire")
			run(1)
			assert.is_true(
				#scene.side_picked == 2
					and scene.side_picked[1].unit == grimoire_a
					and scene.side_picked[2].unit == grimoire_b
					and scene.side_picked[1].by == player_unit
					and scene.side_picked[2].by == player_unit
					and has_echo("autopilot: collected side mission grimoire at path"),
				"grimoires not collected for the player"
			)
			assert.is_true(
				#pickup_system._spawned_pickups == 2
					and pickup_system._spawned_pickups[1] == clip
					and pickup_system._spawned_pickups[2] == tome
					and #picked_by == 0,
				"wrong pickups collected or despawned"
			)
			end_conditions = true
			run(1)
			assert.is_true(
				has_echo("autopilot: side mission pickups collected grimoire=2"),
				"side pickups not reported"
			)
		end
	end)

	-- stop_at=hub: the main menu continues like its Play button (the game then finds the session
	-- itself); in the hub the run waits for the journey data,
	-- reports the facilities, buys, opens the credits vendor for HUB_VIEW_SHOWN_S, then every other
	-- unlocked facility for HUB_FACILITY_SHOWN_S, then the inventory as its hotkey does for
	-- HUB_INVENTORY_SHOWN_S, and quits.
	it("stop_at=hub visits the hub's facilities and quits", function()
		load("stop_at=hub\nbuy_offer=credits\ntimeout_s=1000")
		views.main_menu_view = true
		run(6)
		assert.is_true(
			has_echo("autopilot: continuing to the hub")
				and count(events, "event_state_main_menu_continue") == 1
				and solo_play_starts == 0
				and #purchases == 0,
			"hub not continued from the main menu, or bought there"
		)
		assert.is_true(#mechanism_calls == 0, "the hub was booted by the autopilot instead of the game")
		for _, state in ipairs({ "StateLoading", "StateGameplay", "GameplayStateInit", "GameplayStateRun" }) do
			mod.on_game_state_changed("enter", state)
		end
		views.main_menu_view, game_mode_name, player_unit, menu_view = false, "hub", {}, nil
		run(1)
		assert.is_true(has_echo("autopilot: hub reached") and quits == 0, "hub not reached")
		run(5)
		assert.is_true(
			not has_echo("hub facility") and #opened == 0,
			"facilities checked before the journey data loaded"
		)
		journey_ready, blocked = true, { omnissiah = "loc_narrative_unknown_lock_reason" }
		run(1)
		local facility_echoes = {
			"autopilot: hub facility credits_vendor_background_view unlocked",
			"autopilot: hub facility crafting_view blocked (loc_narrative_unknown_lock_reason)",
			"autopilot: hub facility contracts_background_view unlocked",
			"autopilot: hub facility cosmetics_vendor_background_view unlocked",
		}
		for i = 2, #facility_echoes do
			local before, after = echo_index(facility_echoes[i - 1]), echo_index(facility_echoes[i])
			assert.is_true(
				before and after and before < after,
				"facility echo missing or out of order: " .. facility_echoes[i]
			)
		end
		assert.is_true(
			table.concat(block_queries, ",")
				== "hub_facility:armoury,hub_facility:omnissiah,hub_facility:requisitorium,"
					.. "hub_facility:commissary",
			"block reasons not asked as the view interaction does"
		)
		run(4)
		local hub_bought = echo_index("autopilot: bought offer 1 of 1 price=300 credits; items=1")
		local hub_balance = echo_index("autopilot: wallet credits=700 marks=50 plasteel=7 diamantine=?")
		assert.is_true(
			hub_bought and hub_balance and hub_bought < hub_balance and #purchases == 1,
			"hub purchase not reported"
		)
		assert.is_true(has_echo("autopilot: operative level=12 gear=2"), "hub level not read from the local player")
		assert.is_true(
			#opened == 1
				and opened[1].name == "credits_vendor_background_view"
				and opened[1].context.hub_interaction == true,
			"vendor not opened like the hub interaction"
		)
		run(1)
		assert.is_true(
			has_echo("autopilot: hub view credits_vendor_background_view opened"),
			"vendor open not reported"
		)
		run(4)
		assert.is_true(#closed == 0 and quits == 0, "vendor closed early")
		run(1)
		assert.is_true(#closed == 1 and closed[1] == "credits_vendor_background_view", "vendor not closed")
		-- crafting_view is blocked; contracts and cosmetics open in turn, each for 3 s.
		for _, view_name in ipairs({ "contracts_background_view", "cosmetics_vendor_background_view" }) do
			local opened_before = #opened
			run(1)
			assert.is_true(
				#opened == opened_before + 1
					and opened[#opened].name == view_name
					and opened[#opened].context.hub_interaction == true,
				view_name .. " not opened"
			)
			run(1)
			assert.is_true(
				has_echo("autopilot: hub view " .. view_name .. " opened"),
				view_name .. " open not reported"
			)
			run(2)
			assert.is_true(closed[#closed] ~= view_name, view_name .. " closed early")
			run(1)
			assert.is_true(closed[#closed] == view_name, view_name .. " not closed")
		end
		assert.is_true(#opened == 3 and quits == 0, "a blocked facility was opened, or quit early")
		run(1)
		assert.is_true(
			#opened == 4 and opened[4].name == "inventory_background_view" and opened[4].context == nil,
			"inventory not opened like its hotkey"
		)
		run(1)
		assert.is_true(has_echo("autopilot: hub view inventory_background_view opened"), "inventory open not reported")
		run(4)
		assert.is_true(closed[#closed] ~= "inventory_background_view" and quits == 0, "inventory closed early")
		run(1)
		assert.is_true(closed[#closed] == "inventory_background_view" and quits == 0, "inventory not closed")
		run(1)
		assert.is_true(quits == 1 and has_echo("autopilot: quitting (hub checks done)"), "hub checks did not quit")
	end)

	-- Missing journey data and a vendor that never opens are reported; the checks still finish and
	-- the run fails with the first failure.
	it("reports missing journey data and a vendor that never opens", function()
		load("stop_at=hub\ntimeout_s=1000")
		vendor_activates = false
		views.main_menu_view = true
		run(6)
		views.main_menu_view, game_mode_name, player_unit = false, "hub", {}
		run(1)
		run(29)
		assert.is_true(not has_echo("hub journey data missing"), "journey data given up before 30 s")
		run(1)
		assert.is_true(
			has_echo("autopilot: hub journey data missing") and #block_queries == 0,
			"missing journey data not reported"
		)
		run(2)
		assert.is_true(
			#opened == 1 and #purchases == 0 and quits == 0,
			"vendor not opened, or bought without buy_offer"
		)
		run(10)
		assert.is_true(
			has_echo("autopilot: hub view credits_vendor_background_view failed (not active after 10 s)"),
			"vendor open failure not reported"
		)
		run(1)
		assert.is_true(
			#opened == 2 and opened[2].name == "inventory_background_view" and quits == 0,
			"inventory not opened"
		)
		run(10)
		assert.is_true(
			has_echo("autopilot: hub view inventory_background_view failed (not active after 10 s)"),
			"inventory open failure not reported"
		)
		run(1)
		assert.is_true(
			quits == 1 and has_echo("autopilot: quitting (failed: hub journey data missing)"),
			"hub run did not fail with the first failure"
		)
	end)

	-- A vendor view that never opens fails the run; blocked facilities and other facility views that
	-- do not open are only reported.
	it("fails on a vendor view that never opens, only reports other facilities", function()
		load("stop_at=hub\nafter_end=main_menu\ntimeout_s=1000")
		vendor_activates, journey_ready, blocked = false, true, { omnissiah = "loc_narrative_unknown_lock_reason" }
		views.main_menu_view = true
		run(6)
		views.main_menu_view, game_mode_name, player_unit = false, "hub", {}
		run(4)
		assert.is_true(#opened == 1 and quits == 0, "vendor not opened")
		run(9)
		assert.is_true(not has_echo("hub view credits_vendor_background_view failed"), "vendor given up before 10 s")
		run(1)
		assert.is_true(
			has_echo("autopilot: hub view credits_vendor_background_view failed (not active after 10 s)") and quits == 0,
			"vendor failure not reported"
		)
		run(1)
		assert.is_true(
			#opened == 2 and opened[2].name == "contracts_background_view",
			"next unlocked facility not opened"
		)
		run(10)
		assert.is_true(
			has_echo("autopilot: hub view contracts_background_view failed (not active after 10 s)") and quits == 0,
			"facility view failure not reported"
		)
		run(11)
		assert.is_true(
			#opened == 3
				and has_echo("autopilot: hub view cosmetics_vendor_background_view failed (not active after 10 s)")
				and quits == 0,
			"last facility view not tried"
		)
		run(12)
		assert.is_true(
			#opened == 4 and has_echo("autopilot: hub view inventory_background_view failed (not active after 10 s)"),
			"inventory not tried after the facilities"
		)
		assert.is_true(
			quits == 1
				and has_echo(
					"autopilot: quitting (failed: hub view credits_vendor_background_view (not active "
						.. "after 10 s))"
				)
				and count(leaves, "exit_to_main_menu") == 0,
			"vendor failure did not fail the run"
		)
	end)

	-- A failed hub purchase is reported, the vendor still opens, and the run fails with the purchase.
	it("reports a failed hub purchase and fails the run with it", function()
		load("stop_at=hub\nbuy_offer=credits\ntimeout_s=1000")
		offers = { credits_offer("active", 5000) }
		journey_ready = true
		blocked = {
			omnissiah = "loc_narrative_unknown_lock_reason",
			requisitorium = "loc_narrative_unknown_lock_reason",
			commissary = "loc_narrative_unknown_lock_reason",
		}
		views.main_menu_view = true
		run(6)
		views.main_menu_view, game_mode_name, player_unit = false, "hub", {}
		run(5)
		assert.is_true(
			has_echo("autopilot: purchase failed (no affordable active offer of 1)") and #opened == 1 and quits == 0,
			"failed hub purchase not reported, or the vendor skipped"
		)
		run(14)
		assert.is_true(
			quits == 1 and has_echo("autopilot: quitting (failed: purchase failed (no affordable active offer of 1))"),
			"failed hub purchase not a failure"
		)
	end)

	-- stop_at=hub ends the run on StateError instead of waiting for the timeout.
	it("stop_at=hub ends the run on StateError", function()
		load("stop_at=hub\ntimeout_s=1000")
		views.main_menu_view = true
		run(6)
		mod.on_game_state_changed("enter", "StateError")
		assert.is_true(
			quits == 1 and has_echo("autopilot: quitting (failed: hub run left the path (StateError))"),
			"StateError did not end the hub run"
		)
	end)

	-- stop_at=hub_mission: the hub checks pass, then a SoloPlay mission starts from the hub and runs
	-- as with stop_at=mission.
	it("stop_at=hub_mission starts a SoloPlay mission after the hub checks", function()
		load("stop_at=hub_mission\nduration_s=30\nmission_end=complete\ntimeout_s=2000")
		journey_ready = true
		blocked = {
			omnissiah = "loc_narrative_unknown_lock_reason",
			requisitorium = "loc_narrative_unknown_lock_reason",
			commissary = "loc_narrative_unknown_lock_reason",
		}
		views.main_menu_view = true
		run(6)
		assert.is_true(
			has_echo("autopilot: continuing to the hub") and solo_play_starts == 0,
			"hub_mission did not continue to the hub"
		)
		for _, state in ipairs({ "StateLoading", "StateGameplay", "GameplayStateInit", "GameplayStateRun" }) do
			mod.on_game_state_changed("enter", state)
		end
		views.main_menu_view, game_mode_name, player_unit = false, "hub", {}
		run(10)
		assert.is_true(
			has_echo("autopilot: hub view credits_vendor_background_view opened")
				and solo_play_starts == 0
				and quits == 0,
			"mission started before the hub checks finished"
		)
		run(7)
		assert.is_true(
			has_echo("autopilot: hub view inventory_background_view opened") and solo_play_starts == 0,
			"mission started before the inventory closed"
		)
		run(1)
		assert.is_true(
			solo_play_starts == 1
				and scene.solo_modes[1] == "normal"
				and quits == 0
				and has_echo("autopilot: starting the SoloPlay mission from the hub")
				and not has_echo("quitting (hub checks done)"),
			"SoloPlay mission not started from the hub"
		)
		mod.on_game_state_changed("exit", "GameplayStateRun")
		mod.on_game_state_changed("enter", "StateLoading")
		assert.is_true(quits == 0, "leaving the hub ended the run")
		game_mode_name, player_unit = "coop_complete_objective", {}
		run(1)
		assert.is_true(has_echo("autopilot: mission started"), "mission from the hub not detected")
		run(49)
		assert.is_true(completions == 0, "completed before duration_s")
		run(1)
		assert.is_true(
			completions == 1 and has_echo("autopilot: completing the mission"),
			"mission from the hub not completed"
		)
		mod.on_game_state_changed("exit", "GameplayStateRun")
		assert.is_true(
			quits == 1 and has_echo("autopilot: quitting (mission ended)"),
			"mission from the hub did not end the run"
		)
	end)

	-- soloplay_mode=expedition: SoloPlay's launcher starts its expedition at the main menu or from the
	-- hub, and the expedition game mode runs and completes as a mission.
	it("soloplay_mode=expedition starts and completes an expedition", function()
		load("soloplay_mode=expedition\nduration_s=30\nmission_end=complete\ntimeout_s=2000")
		views.main_menu_view = true
		run(6)
		assert.is_true(
			solo_play_starts == 1
				and scene.solo_modes[1] == "expedition"
				and has_echo("autopilot: starting the SoloPlay expedition from the main menu"),
			"expedition not started at the main menu"
		)
		load("stop_at=hub_mission\nsoloplay_mode=expedition\nduration_s=30\nmission_end=complete\ntimeout_s=2000")
		journey_ready = true
		blocked = {
			omnissiah = "loc_narrative_unknown_lock_reason",
			requisitorium = "loc_narrative_unknown_lock_reason",
			commissary = "loc_narrative_unknown_lock_reason",
		}
		views.main_menu_view = true
		run(6)
		for _, state in ipairs({ "StateLoading", "StateGameplay", "GameplayStateInit", "GameplayStateRun" }) do
			mod.on_game_state_changed("enter", state)
		end
		views.main_menu_view, game_mode_name, player_unit = false, "hub", {}
		run(18)
		assert.is_true(
			solo_play_starts == 1
				and scene.solo_modes[1] == "expedition"
				and has_echo("autopilot: starting the SoloPlay expedition from the hub"),
			"expedition not started from the hub"
		)
		mod.on_game_state_changed("exit", "GameplayStateRun")
		mod.on_game_state_changed("enter", "StateLoading")
		game_mode_name, player_unit = "expedition", {}
		run(51)
		assert.is_true(
			has_echo("autopilot: mission started")
				and completions == 1
				and has_echo("autopilot: completing the mission as an extraction")
				and scene.completion_reason == "extracted",
			"expedition not completed as an extraction"
		)
		-- Refusals: the board and the terminal start their own missions, only the main menu and the hub
		-- start one, and an expedition has no single main path to run through.
		for plan, refusal in pairs({
			["stop_at=hub_mission\nsoloplay_mode=expedition\nboard_mission=true"] = "soloplay_mode=expedition starts through "
				.. "SoloPlay; not with board_mission",
			["stop_at=hub_mission\nsoloplay_mode=expedition\nexpedition_mission=true"] = "soloplay_mode=expedition starts "
				.. "through SoloPlay; not with expedition_mission",
			["stop_at=hub\nsoloplay_mode=expedition"] = "soloplay_mode=expedition needs stop_at=mission or hub_mission",
			["soloplay_mode=expedition\nmission_end=run_through"] = "soloplay_mode=expedition"
				.. " needs mission_end quit or complete",
		}) do
			load(plan .. "\ntimeout_s=2000")
			views.main_menu_view = true
			run(6)
			assert.is_true(
				quits == 1 and solo_play_starts == 0 and has_echo("autopilot: quitting (failed: " .. refusal .. ")"),
				"expedition plan not refused: " .. refusal
			)
		end
	end)

	-- missions=2 with after_end=hub: after the first mission the game returns to the hub by itself;
	-- the run reports the mission and the operative there and starts the next mission from the hub
	-- without the hub checks, and quits back in the hub after the second.
	it("missions=2 with after_end=hub runs a second mission from the hub", function()
		load("stop_at=hub_mission\nafter_end=hub\nmissions=2\nduration_s=30\nmission_end=complete\ntimeout_s=3000")
		journey_ready = true
		blocked = {
			omnissiah = "loc_narrative_unknown_lock_reason",
			requisitorium = "loc_narrative_unknown_lock_reason",
			commissary = "loc_narrative_unknown_lock_reason",
		}
		views.main_menu_view = true
		run(6)
		views.main_menu_view, game_mode_name, player_unit, menu_view = false, "hub", {}, nil
		run(18)
		assert.is_true(solo_play_starts == 1 and #opened == 2, "first mission not started after the hub checks")
		local hub_queries = #block_queries
		for mission = 1, 2 do
			mod.on_game_state_changed("exit", "GameplayStateRun")
			game_mode_name, player_unit, end_conditions = "coop_complete_objective", {}, false
			run(1)
			assert.is_true(
				count(echoes, "autopilot: mission started") == mission,
				"mission " .. mission .. " not detected"
			)
			run(50)
			assert.is_true(completions == mission, "mission " .. mission .. " not completed")
			end_conditions = true
			run(1)
			mod.on_game_state_changed("exit", "GameplayStateRun")
			game_mode_name, player_unit = nil, nil
			run(5)
			assert.is_true(quits == 0 and #leaves == 0, "left or quit while the game went back to the hub")
			game_mode_name, player_unit = "hub", {}
			run(2)
			assert.is_true(
				has_echo(string.format("autopilot: mission %d of 2 ended (won)", mission)),
				"mission " .. mission .. " not reported"
			)
		end
		assert.is_true(
			count(echoes, "autopilot: operative level=12 gear=2") >= 3
				and solo_play_starts == 2
				and #opened == 2
				and #block_queries == hub_queries,
			"second hub visit ran the hub checks, or the operative not reported"
		)
		assert.is_true(
			quits == 1 and has_echo("autopilot: quitting (returned to the hub)"),
			"did not quit after the last mission"
		)
	end)

	-- stop_at=hub_mission: a failed hub check quits before any mission; SoloPlay refusing the hub
	-- start fails the run.
	it("stop_at=hub_mission quits on a failed hub check or a refused hub start", function()
		load("stop_at=hub_mission\ntimeout_s=2000")
		views.main_menu_view = true
		run(6)
		views.main_menu_view, game_mode_name, player_unit = false, "hub", {}
		run(55)
		assert.is_true(
			quits == 1 and has_echo("autopilot: quitting (failed: hub journey data missing)") and solo_play_starts == 0,
			"failed hub check did not stop hub_mission before the mission"
		)
		load("stop_at=hub_mission\ntimeout_s=2000")
		journey_ready, solo_play_can_start = true, false
		views.main_menu_view = true
		run(6)
		views.main_menu_view, game_mode_name, player_unit = false, "hub", {}
		run(45)
		assert.is_true(
			quits == 1
				and has_echo("autopilot: quitting (failed: SoloPlay cannot start a mission from this hub)")
				and solo_play_starts == 0,
			"SoloPlay refusal not a failure"
		)
	end)

	-- board_mission: after the hub checks the mission board opens as its hub interaction does; once the
	-- board synced its missions the unlocked common mission with the lowest displayIndex is selected
	-- (a locked one, a story one and one without displayIndex are passed over), Play is pressed only
	-- once the view enables it, and the run goes on with the mission once the board closed.
	it("board_mission starts a mission from the mission board", function()
		do
			local function board()
				local view = {
					_has_synced_missions_data = false,
					_page_index = 1,
					_filtered_missions = {
						m1 = { id = "m1", category = "common", displayIndex = 3, map = "dm_a" },
						m2 = { id = "m2", category = "common", displayIndex = 1, map = "dm_b", locked = true },
						m3 = { id = "m3", category = "story", displayIndex = 0, map = "dm_c" },
						m4 = {
							id = "m4",
							category = "common",
							displayIndex = 2,
							map = "dm_d",
							challenge = 3,
							resistance = 2,
							credits = 500,
							xp = 900,
						},
						m5 = { id = "m5", category = "common", map = "dm_e" },
					},
					-- The private-game toggle as the logic loads it from the operative's save
					-- (mission_board_view_logic.lua:58-61,543-548). The pages: uprising to heresy unlocked
					-- (mission_board_view_logic.lua:726-756).
					_mission_board_logic = {
						is_mission_locked = function(_, mission)
							return mission.locked == true
						end,
						_is_private = false,
						_save_data = { private_match = false },
						is_private_match = function(self)
							return self._is_private
						end,
						set_private_matchmaking = function(self, value)
							self._is_private = value
						end,
						_page_settings = {
							{ name = "uprising", is_unlocked = true },
							{ name = "malice", is_unlocked = true },
							{ name = "heresy", is_unlocked = true },
							{ name = "damnation" },
							{ name = "auric" },
						},
						get_page_settings = function(self)
							return self._page_settings
						end,
						page_is_unlocked = function(self, index)
							return self._page_settings[index] ~= nil and self._page_settings[index].is_unlocked == true
						end,
						get_last_unlocked_page = function()
							return 3
						end,
					},
					_current_issue_key = "loc_mission_board_view_issue_unknown",
					can_start_mission = false,
					selected = {},
					starts = 0,
					-- Pages turned to, and each page's missions (the first page's are _filtered_missions).
					requested = {},
					pages = {},
					set_selected_mission = function(self, id)
						self.selected[#self.selected + 1] = id
					end,
					-- The page indicator's request; the view then opens the page with its missions
					-- (mission_board_view.lua:1104-1126,317-355), but adds their widgets only once the old
					-- page's widgets have left (`turning`, :766-818).
					_request_page_at = function(self, index)
						self.requested[#self.requested + 1] = index
						self._page_index, self._filtered_missions, self.turning = index, self.pages[index] or {}, true
					end,
					-- The Play callback reads the toggle (mission_board_view.lua:1869) and closes the board only
					-- when the start went through (:1882-1891); the close destroys the logic, which writes the
					-- toggle into the save (mission_board_view_logic.lua:97-106).
					_callback_start_selected_mission = function(self)
						self.starts = self.starts + 1
						self.started_private = self._mission_board_logic:is_private_match()
						if self.closes then
							views.mission_board_view = false
							self._mission_board_logic._save_data.private_match = self._mission_board_logic._is_private
						end
					end,
				}
				-- The view's mission widgets by mission id: one for each mission of the shown page (mission_board_view.lua:
				-- 810-818), none yet while a turned-to page's widgets wait for the old ones to leave.
				view._widgets_by_name = setmetatable({}, {
					__index = function(_, id)
						return not view.turning and view._filtered_missions[id] and {} or nil
					end,
				})
				return view
			end
			-- The Havoc terminal: no state until the order fetch resolved; its play view, Play disabled with
			-- the reason the view shows, closes the terminal on a started mission.
			local function havoc()
				local play = {
					can_start_mission = true,
					starts = 0,
					_widgets_by_name = {
						play_button = { content = { hotspot = { disabled = true } } },
						play_button_disabled_info = { content = { text = "loc_havoc_play_party_prohibited" } },
					},
					_cb_on_mission_start = function(self)
						self.starts = self.starts + 1
						if self.closes then
							views.havoc_background_view = false
						end
					end,
				}
				return { havoc_order = { data = { rank = 7 }, charges = 2 }, play = play }
			end
			local function to_board(plan, level)
				load(plan)
				journey_ready = true
				blocked = {
					omnissiah = "loc_narrative_unknown_lock_reason",
					requisitorium = "loc_narrative_unknown_lock_reason",
					commissary = "loc_narrative_unknown_lock_reason",
				}
				scene.board, scene.havoc, scene.level = board(), havoc(), level
				views.main_menu_view = true
				run(6)
				for _, state in ipairs({ "StateLoading", "StateGameplay", "GameplayStateInit", "GameplayStateRun" }) do
					mod.on_game_state_changed("enter", state)
				end
				views.main_menu_view, game_mode_name, player_unit = false, "hub", {}
				run(18)
			end

			to_board("stop_at=hub_mission\nboard_mission=true\nduration_s=30\nmission_end=complete\ntimeout_s=2000")
			local board_view = scene.board
			assert.is_true(
				has_echo("autopilot: opening the mission board")
					and opened[#opened].name == "mission_board_view"
					and opened[#opened].context.hub_interaction == true
					and solo_play_starts == 0
					and quits == 0,
				"board_mission did not open the mission board after the hub checks"
			)
			run(3)
			assert.is_true(#board_view.selected == 0, "mission selected before the board synced its missions")
			board_view._has_synced_missions_data = true
			run(2)
			assert.is_true(
				#board_view.selected == 1 and board_view.selected[1] == "m4" and board_view.starts == 0,
				"board_mission did not select the first unlocked common mission"
			)
			run(3)
			assert.is_true(board_view.starts == 0, "Play pressed while the board kept it disabled")
			board_view.can_start_mission, board_view.closes = true, true
			run(1)
			assert.is_true(
				board_view.starts == 1
					and has_echo(
						"autopilot: board mission started (map=dm_d category=common challenge=3 "
							.. "resistance=2 circumstance=nil side_mission=none credits=500 xp=900)"
					),
				"board mission not started"
			)
			mod.on_game_state_changed("exit", "GameplayStateRun")
			mod.on_game_state_changed("enter", "StateLoading")
			game_mode_name, player_unit = "coop_complete_objective", {}
			run(2)
			assert.is_true(
				has_echo("autopilot: mission started") and quits == 0 and solo_play_starts == 0,
				"mission from the board not detected, or SoloPlay started it"
			)

			-- Play stays disabled: the run fails with the board's issue instead of waiting forever.
			to_board("stop_at=hub_mission\nboard_mission=true\ntimeout_s=2000")
			scene.board._has_synced_missions_data = true
			run(40)
			assert.is_true(
				quits == 1
					and has_echo(
						"autopilot: quitting (failed: board_mission: Play stayed disabled "
							.. "(loc_mission_board_view_issue_unknown) after 30 s)"
					)
					and scene.board.starts == 0,
				"disabled Play not a failure"
			)

			-- Play pressed but the board stays open (the start did not go through): a failure, not a hang.
			to_board("stop_at=hub_mission\nboard_mission=true\ntimeout_s=2000")
			scene.board._has_synced_missions_data, scene.board.can_start_mission = true, true
			run(40)
			assert.is_true(
				quits == 1
					and scene.board.starts == 1
					and has_echo(
						"autopilot: quitting (failed: board_mission: the board stayed open after Play after 30 s)"
					),
				"board left open after Play not a failure"
			)

			-- Refusals: online the board matchmakes, and only stop_at=hub_mission starts a mission from the hub.
			rawset(_G, "FULLSOLO_OFFLINE", nil)
			to_board("stop_at=hub_mission\nboard_mission=true\ntimeout_s=2000")
			rawset(_G, "FULLSOLO_OFFLINE", true)
			assert.is_true(
				quits == 1
					and has_echo(
						"autopilot: quitting (failed: board_mission needs FullSoloOffline (online the board "
							.. "matchmakes))"
					)
					and opened[#opened].name ~= "mission_board_view",
				"board_mission ran without FullSoloOffline"
			)
			load("stop_at=hub\nboard_mission=true\ntimeout_s=2000")
			run(1)
			assert.is_true(
				quits == 1 and has_echo("autopilot: quitting (failed: board_mission needs stop_at=hub_mission)"),
				"board_mission accepted without stop_at=hub_mission"
			)

			-- board_circumstance: the first unlocked common mission whose circumstance the board marks (not
			-- "default"); locked and story missions with one are passed over. None marked: the first common
			-- mission, with a line saying so.
			to_board(
				"stop_at=hub_mission\nboard_mission=true\nboard_circumstance=true\nduration_s=30\nmission_end=complete"
					.. "\ntimeout_s=2000"
			)
			local missions = scene.board._filtered_missions
			missions.m1.circumstance, missions.m2.circumstance = "hunting_grounds_01", "darkness_01"
			missions.m3.circumstance, missions.m4.circumstance, missions.m5.circumstance =
				"ventilation_purge_01", "default", "gas_01"
			missions.m6 = { id = "m6", category = "common", displayIndex = 4, map = "dm_f", circumstance = "heat_01" }
			scene.board._has_synced_missions_data, scene.board.can_start_mission, scene.board.closes = true, true, true
			run(3)
			assert.is_true(
				table.concat(scene.board.selected, ",") == "m1"
					and has_echo(
						"autopilot: board mission started (map=dm_a "
							.. "category=common challenge=nil resistance=nil circumstance=hunting_grounds_01 side_mission=none credits=nil "
							.. "xp=nil)"
					)
					and not has_echo("board: no"),
				"board_circumstance did not take the first marked mission"
			)
			to_board("stop_at=hub_mission\nboard_mission=true\nboard_circumstance=true\ntimeout_s=2000")
			scene.board._filtered_missions.m4.circumstance = "default"
			scene.board._has_synced_missions_data, scene.board.can_start_mission, scene.board.closes = true, true, true
			run(3)
			assert.is_true(
				table.concat(scene.board.selected, ",") == "m4"
					and has_echo(
						"autopilot: board: no unlocked "
							.. "common mission with a circumstance on the board page; taking the first common mission"
					),
				"board_circumstance did not fall back to the first common mission"
			)
			load("stop_at=hub_mission\nboard_circumstance=true\ntimeout_s=2000")
			run(1)
			assert.is_true(
				quits == 1 and has_echo("autopilot: quitting (failed: board_circumstance needs board_mission)"),
				"board_circumstance accepted without board_mission"
			)

			-- side_pickups prefers the first unlocked common mission with a side mission, with board_circumstance
			-- one that also has a circumstance.
			for _, case in ipairs({ { "", "m1" }, { "\nboard_circumstance=true", "m6" } }) do
				to_board(
					"stop_at=hub_mission\nboard_mission=true\nmission_end=run_through\nside_pickups=true"
						.. case[1]
						.. "\ntimeout_s=2000"
				)
				local board_missions = scene.board._filtered_missions
				board_missions.m1.sideMission, board_missions.m2.sideMission =
					"side_mission_grimoire", "side_mission_tome"
				board_missions.m6 = {
					id = "m6",
					category = "common",
					displayIndex = 4,
					map = "dm_f",
					circumstance = "heat_01",
					sideMission = "side_mission_tome",
				}
				scene.board._has_synced_missions_data = true
				run(2)
				assert.is_true(
					table.concat(scene.board.selected, ",") == case[2] and not has_echo("board: no"),
					"side_pickups did not prefer a mission with a side mission" .. case[1]
				)
			end

			-- board_page and board_category: the board turns to the named page as its page indicator does,
			-- then, once the page's mission widgets are shown (a selection without one is cleared,
			-- mission_board_view.lua:771-777; run 32a), takes the first unlocked mission of the category there
			-- (a locked one and a common one are passed over); highest is the last unlocked page; a locked page
			-- fails at once, a page without the category after step_s.
			local function heresy()
				return {
					m7 = {
						id = "m7",
						category = "maelstrom",
						displayIndex = 2,
						map = "dm_g",
						challenge = 4,
						resistance = 4,
						circumstance = "flash_01",
					},
					m8 = { id = "m8", category = "common", displayIndex = 0, map = "dm_h" },
					m9 = { id = "m9", category = "maelstrom", displayIndex = 1, map = "dm_i", locked = true },
				}
			end
			to_board(
				"stop_at=hub_mission\nboard_mission=true\nboard_page=heresy\nboard_category=maelstrom\nduration_s=30"
					.. "\nmission_end=complete\ntimeout_s=2000"
			)
			scene.board.pages[3] = heresy()
			scene.board._has_synced_missions_data, scene.board.can_start_mission, scene.board.closes = true, true, true
			run(4)
			assert.is_true(
				#scene.board.selected == 0,
				"mission selected on a turned-to page before its widgets were shown"
			)
			scene.board.turning = false
			run(2)
			assert.is_true(
				table.concat(scene.board.requested, ",") == "3"
					and has_echo("autopilot: board: turning to page heresy")
					and table.concat(scene.board.selected, ",") == "m7"
					and has_echo(
						"autopilot: board mission started (map=dm_g "
							.. "category=maelstrom challenge=4 resistance=4 circumstance=flash_01 side_mission=none credits=nil xp=nil)"
					),
				"board_page and board_category did not start the page's Maelstrom mission"
			)
			to_board("stop_at=hub_mission\nboard_mission=true\nboard_page=highest\ntimeout_s=2000")
			scene.board.pages[3] = heresy()
			scene.board._has_synced_missions_data = true
			run(3)
			scene.board.turning = false
			run(1)
			assert.is_true(
				table.concat(scene.board.requested, ",") == "3" and table.concat(scene.board.selected, ",") == "m8",
				"board_page=highest did not turn to the last unlocked page"
			)
			to_board("stop_at=hub_mission\nboard_mission=true\nboard_page=damnation\ntimeout_s=2000")
			scene.board._has_synced_missions_data = true
			run(2)
			assert.is_true(
				quits == 1
					and #scene.board.requested == 0
					and #scene.board.selected == 0
					and has_echo(
						"autopilot: quitting (failed: board_mission: board page damnation is locked for the operative)"
					),
				"locked board page not a failure"
			)
			to_board("stop_at=hub_mission\nboard_mission=true\nboard_category=maelstrom\ntimeout_s=2000")
			scene.board._has_synced_missions_data = true
			run(40)
			assert.is_true(
				quits == 1
					and #scene.board.selected == 0
					and has_echo(
						"autopilot: quitting (failed: board_mission: no unlocked "
							.. "maelstrom mission on the board page after 30 s)"
					),
				"missing Maelstrom mission not a failure"
			)
			for plan, refusal in pairs({
				["stop_at=hub_mission\nboard_page=heresy"] = "board_page needs board_mission",
				["stop_at=mission\nmission_end=complete\nkill_enemies=true"] = "kill_enemies needs mission_end=run_through",
			}) do
				load(plan .. "\ntimeout_s=2000")
				run(1)
				assert.is_true(
					quits == 1 and has_echo("autopilot: quitting (failed: " .. refusal .. ")"),
					"not refused: " .. refusal
				)
			end

			-- The operative's saved private-game toggle is off: the start runs as a private game, which
			-- FullSoloOffline starts alone, and the save has it off again afterwards.
			to_board("stop_at=hub_mission\nboard_mission=true\ntimeout_s=2000")
			local logic = scene.board._mission_board_logic
			scene.board._has_synced_missions_data, scene.board.can_start_mission, scene.board.closes = true, true, true
			run(3)
			assert.is_true(
				scene.board.starts == 1
					and scene.board.started_private == true
					and logic._is_private == false
					and logic._save_data.private_match == false
					and (scene.saves or 0) >= 1
					and has_echo(
						"autopilot: board: private game switched on for the start (the operative's setting is restored "
							.. "afterwards)"
					),
				"private game not switched on for the start, or the operative's setting not restored"
			)

			-- havoc_mission: at level 30 the Havoc terminal opens as its hub interaction does; once its order
			-- fetch put it in state "key" with the play view active, Play is pressed only when the view enables
			-- it, and the run goes on with the mission once the terminal closed.
			to_board("stop_at=hub_mission\nhavoc_mission=true\nduration_s=90\nmission_end=opening\ntimeout_s=2000", 30)
			local terminal = scene.havoc
			local play = terminal.play
			assert.is_true(
				has_echo("autopilot: opening the havoc terminal")
					and opened[#opened].name == "havoc_background_view"
					and opened[#opened].context.hub_interaction == true
					and solo_play_starts == 0
					and quits == 0,
				"havoc_mission did not open the Havoc terminal after the hub checks"
			)
			run(3)
			terminal._current_state, terminal._active_view_instance = "key", play
			run(4)
			assert.is_true(play.starts == 0 and quits == 0, "Play pressed while the terminal kept it disabled")
			play._widgets_by_name.play_button.content.hotspot.disabled, play.closes = false, true
			run(1)
			assert.is_true(
				play.starts == 1 and has_echo("autopilot: havoc mission started (rank=7 charges=2)"),
				"havoc mission not started"
			)
			mod.on_game_state_changed("exit", "GameplayStateRun")
			mod.on_game_state_changed("enter", "StateLoading")
			game_mode_name, player_unit = "coop_complete_objective", {}
			run(2)
			assert.is_true(
				has_echo("autopilot: mission started")
					and quits == 0
					and solo_play_starts == 0
					and #scene.board.selected == 0,
				"mission from the Havoc terminal not detected, or another start path ran"
			)
			objective_system.definitions = { bonus = { side = true }, penance = { hidden = true }, main = {} }
			objective_system:start_mission_objective("bonus")
			objective_system:start_mission_objective("penance")
			objective_system:start_mission_objective("main")
			run(21)
			objective_system:end_mission_objective("bonus", 0)
			objective_system:end_mission_objective("penance", 0)
			run(35)
			assert.is_true(
				quits == 0 and objective_system:active_objective("main") ~= nil,
				"a side or hidden objective passed the smoke test, or a stalled objective was pushed"
			)
			objective_system:end_mission_objective("main", 0)
			run(1)
			assert.is_true(
				quits == 1
					and completions == 0
					and has_echo("autopilot: quitting (Havoc main objective completed (main))"),
				"Havoc did not wait for the game's own main objective completion"
			)

			-- A terminal without an order (no_key, off_cadence) fails at once; Play kept disabled fails with
			-- the view's reason after 30 s; below level 30 the terminal is not opened.
			to_board("stop_at=hub_mission\nhavoc_mission=true\ntimeout_s=2000", 30)
			scene.havoc._current_state = "no_key"
			run(1)
			assert.is_true(
				quits == 1
					and has_echo(
						"autopilot: quitting (failed: havoc_mission: the havoc terminal has no order to play "
							.. "(state=no_key))"
					),
				"terminal without an order not a failure"
			)
			to_board("stop_at=hub_mission\nhavoc_mission=true\ntimeout_s=2000", 30)
			scene.havoc._current_state, scene.havoc._active_view_instance = "key", scene.havoc.play
			run(40)
			assert.is_true(
				quits == 1
					and scene.havoc.play.starts == 0
					and has_echo(
						"autopilot: quitting (failed: havoc_mission: Play stayed "
							.. "disabled (loc_havoc_play_party_prohibited) after 30 s)"
					),
				"disabled havoc Play not a failure"
			)
			to_board("stop_at=hub_mission\nhavoc_mission=true\ntimeout_s=2000", 29)
			assert.is_true(
				quits == 1
					and has_echo("autopilot: quitting (failed: havoc_mission needs operative level 30 (level=29))")
					and opened[#opened].name ~= "havoc_background_view",
				"havoc_mission ran below level 30"
			)

			-- Refusals: offline only, stop_at=hub_mission only, and not together with board_mission.
			rawset(_G, "FULLSOLO_OFFLINE", nil)
			to_board("stop_at=hub_mission\nhavoc_mission=true\ntimeout_s=2000", 30)
			rawset(_G, "FULLSOLO_OFFLINE", true)
			assert.is_true(
				quits == 1
					and has_echo(
						"autopilot: quitting (failed: havoc_mission needs FullSoloOffline (online the terminal "
							.. "activates the account's order))"
					)
					and opened[#opened].name ~= "havoc_background_view",
				"havoc_mission ran without FullSoloOffline"
			)
			load("stop_at=hub\nhavoc_mission=true\ntimeout_s=2000")
			run(1)
			assert.is_true(
				quits == 1 and has_echo("autopilot: quitting (failed: havoc_mission needs stop_at=hub_mission)"),
				"havoc_mission accepted without stop_at=hub_mission"
			)
			load("stop_at=hub_mission\nhavoc_mission=true\nboard_mission=true\ntimeout_s=2000")
			run(1)
			assert.is_true(
				quits == 1
					and has_echo(
						"autopilot: quitting (failed: havoc_mission and board_mission both start the hub "
							.. "mission; pick one)"
					),
				"havoc_mission accepted together with board_mission"
			)
		end
	end)

	-- From the main menu into the hub, where the hub checks run with the views the test put in scene.ui.
	local function to_hub(plan, level)
		load(plan)
		journey_ready = true
		blocked = {
			omnissiah = "loc_narrative_unknown_lock_reason",
			requisitorium = "loc_narrative_unknown_lock_reason",
			commissary = "loc_narrative_unknown_lock_reason",
		}
		scene.level = level
		return function(seconds)
			views.main_menu_view = true
			run(6)
			for _, state in ipairs({ "StateLoading", "StateGameplay", "GameplayStateInit", "GameplayStateRun" }) do
				mod.on_game_state_changed("enter", state)
			end
			views.main_menu_view, game_mode_name, player_unit = false, "hub", {}
			run(seconds)
		end
	end

	-- The mission the hub terminal started loads; it runs as a mission of that game mode. The first
	-- second ends the hub phase the terminal's close left, the next detects the mission, which then
	-- settles 20 s and runs duration_s=30 before it completes.
	local function into_mission(mode, seconds)
		mod.on_game_state_changed("exit", "GameplayStateRun")
		mod.on_game_state_changed("enter", "StateLoading")
		game_mode_name, player_unit = mode, {}
		run(seconds or 52)
	end

	local function refused(plan, refusal)
		load(plan .. "\ntimeout_s=2000")
		run(1)
		return quits == 1 and has_echo("autopilot: quitting (failed: " .. refusal .. ")")
	end

	it("does not pass the Mortis smoke on a card press or portal entry alone", function()
		local family, waves
		local context = {
			is_choice = true,
			is_buff_family = true,
			buffs = { { buff_name = "family_a" }, { buff_name = "family_b" }, { buff_name = "family_c" } },
		}
		load("stop_at=hub_mission\nhorde_mission=true\nhorde_first_wave=true\nduration_s=30")
		scene.ConstantElementMissionBuffs = {
			_context = context,
			_buff_widgets = { { content = { hotspot = {} } } },
			using_input = function()
				return not context.buff_chosen
			end,
			_handle_choice_resolution = function(_, index)
				context.buff_chosen = index
			end,
		}
		scene.mode = {
			_mission_buffs_manager = {
				get_buff_family_selected_by_player = function()
					return family
				end,
			},
			is_wave_in_progress = function()
				return false
			end,
			get_total_waves_completed = function()
				return waves or 0
			end,
			get_current_wave = function()
				return waves or 0
			end,
		}
		game_mode_name, player_unit = "survival", {}
		run(2)
		assert.is_true(context.buff_chosen == 1 and quits == 0)
		family, scene.mode._current_island = "family_a", "island"
		run(2)
		assert.is_true(quits == 0 and completions == 0, "entering the island passed or forced the wave")
		waves = 1
		run(1)
		assert.is_true(
			has_echo("autopilot: quitting (Mortis Trial first wave completed)") and completions == 0,
			"the engine count did not pass the first-wave smoke"
		)
	end)

	-- horde_mission: the Psykhanium terminal opens as its hub interaction does, its Mortis Trials option
	-- is pressed, the highest enabled danger selected once the trials view showed them, the private
	-- game switched on for the start and restored in the board save, Play pressed only once the view
	-- allows it, and the trial then runs and wins as a mission (no extraction reason).
	it("horde_mission starts the highest unlocked Mortis Trial from the Psykhanium terminal", function()
		local function horde(locked)
			local function option(disabled)
				return { content = { hotspot = { disabled = disabled } } }
			end
			-- The test opens Play (can_start_mission) for a private game alone, as FullSoloOffline does;
			-- left closed, the view shows the online refusal.
			local play = {
				_initialized = false,
				_private_match = false,
				_mission_board_save_data = { private_matchmaking = false },
				_info_text = "loc_mission_board_cannot_private_match",
				can_start_mission = false,
				starts = 0,
				selected = {},
				_missions = {
					{ id = "h1", map = "horde_a", challenge = 2, resistance = 2 },
					{ id = "h2", map = "horde_a", challenge = 3, resistance = 3, credits = 150, xp = 300 },
					{ id = "h3", map = "horde_a", challenge = 4, resistance = 4 },
				},
				options = { option(false), option(false), option(true) },
				_set_selected_option = function(self, index)
					self.selected[#self.selected + 1] = index
					self._selected_mission = self._missions[index]
				end,
				_callback_toggle_private_matchmaking = function(self)
					self._private_match = not self._private_match
					self._mission_board_save_data.private_matchmaking = self._private_match
				end,
				_cb_on_mission_start = function(self)
					self.starts = self.starts + 1
					self.started_private = self._private_match
					views.training_grounds_view, views.horde_play_view = false, false
				end,
			}
			-- The option button: a press only while unlocked (training_grounds_view_definitions.lua:834-853).
			local content = { hotspot = {}, level_requirement_met = not locked }
			if not locked then
				content.hotspot.pressed_callback = function()
					views.horde_play_view = true
				end
			end
			scene.ui.training_grounds_view = { _button_widgets = { { content = content } } }
			scene.ui.horde_play_view = play
			return play
		end

		local enter =
			to_hub("stop_at=hub_mission\nhorde_mission=true\nduration_s=30\nmission_end=complete\ntimeout_s=2000")
		local play = horde(false)
		enter(18)
		run(2)
		assert.is_true(
			has_echo("autopilot: opening the psykhanium terminal")
				and opened[#opened].name == "training_grounds_view"
				and opened[#opened].context.hub_interaction == true
				and has_echo("autopilot: horde: opening the Mortis Trials")
				and solo_play_starts == 0
				and quits == 0,
			"horde_mission did not open the Mortis Trials after the hub checks"
		)
		assert.is_true(#play.selected == 0, "trial selected before the trials view showed its trials")
		play._initialized, play._option_widgets = true, play.options
		run(1)
		assert.is_true(
			table.concat(play.selected, ",") == "2"
				and play._private_match == true
				and has_echo("autopilot: horde: selected trial 2 of 3")
				and has_echo(
					"autopilot: horde: private game switched on for the start (the operative's setting is restored "
						.. "afterwards)"
				),
			"horde_mission did not select the highest enabled danger with the private game on"
		)
		run(2)
		assert.is_true(play.starts == 0, "Play pressed while the trials view kept it locked")
		play.can_start_mission = true
		run(1)
		assert.is_true(
			play.starts == 1
				and play.started_private == true
				and play._mission_board_save_data.private_matchmaking == false
				and has_echo(
					"autopilot: horde mission started (map=horde_a challenge=3 resistance=3 circumstance=nil "
						.. "credits=150 xp=300)"
				),
			"Mortis Trial not started, or the private-game setting not restored"
		)
		into_mission("survival")
		assert.is_true(
			has_echo("autopilot: mission started")
				and completions == 1
				and scene.completion_reason == nil
				and not has_echo("as an extraction")
				and solo_play_starts == 0,
			"Mortis Trial not completed as a mission"
		)

		-- A locked option fails at once; Play kept locked fails with the view's reason after 30 s.
		enter = to_hub("stop_at=hub_mission\nhorde_mission=true\ntimeout_s=2000")
		horde(true)
		enter(18)
		run(2)
		assert.is_true(
			quits == 1
				and has_echo(
					"autopilot: quitting (failed: horde_mission: Mortis Trials are locked for the operative "
						.. "(the player journey has not unlocked them))"
				),
			"locked Mortis Trials not a failure"
		)
		enter = to_hub("stop_at=hub_mission\nhorde_mission=true\ntimeout_s=2000")
		play = horde(false)
		play._initialized, play._option_widgets = true, play.options
		enter(18)
		run(40)
		assert.is_true(
			quits == 1
				and play.starts == 0
				and play._mission_board_save_data.private_matchmaking == false
				and has_echo(
					"autopilot: quitting (failed: horde_mission: Play stayed locked "
						.. "(loc_mission_board_cannot_private_match) after 30 s)"
				),
			"locked trial Play not a failure"
		)

		-- Online the trials view's Play matchmakes.
		rawset(_G, "FULLSOLO_OFFLINE", nil)
		enter = to_hub("stop_at=hub_mission\nhorde_mission=true\ntimeout_s=2000")
		horde(false)
		enter(18)
		rawset(_G, "FULLSOLO_OFFLINE", true)
		assert.is_true(
			quits == 1
				and has_echo(
					"autopilot: quitting (failed: horde_mission needs FullSoloOffline (online its Play matchmakes))"
				)
				and opened[#opened].name ~= "training_grounds_view",
			"horde_mission ran without FullSoloOffline"
		)
	end)

	-- expedition_mission: the expedition terminal opens; once it fetched its nodes and their enter
	-- animation finished, the highest unlocked danger page with an unlocked node that has a mission of
	-- that danger is turned to (a locked node and the quickplay button are passed over), the node
	-- selected, the private game switched on and restored in the save, Play pressed once allowed, and
	-- the expedition completes as an extraction.
	it("expedition_mission starts a node mission from the expedition terminal", function()
		local function expedition()
			-- The test opens Play (can) for a private game alone, as FullSoloOffline does; left closed, the
			-- view shows the online refusal.
			local view = {
				fetched = false,
				anim = false,
				can = false,
				starts = 0,
				_page_index = 1,
				_current_match_visibility = "public",
				_info_text = "loc_mission_board_cannot_private_match",
				save_data = { private_match = false },
				_page_settings = {
					{ name = "malice", is_unlocked = true, filter = { challenge = 2, resistance = 2 } },
					{ name = "heresy", is_unlocked = true, filter = { challenge = 3, resistance = 3 } },
					{ name = "damnation", is_unlocked = false, filter = { challenge = 4, resistance = 4 } },
				},
				_selectables = {
					{
						id = "n1",
						unlock_status = "locked",
						missions = { { id = "e0", challenge = 3, resistance = 3 } },
					},
					{
						id = "n2",
						unlock_status = "unlocked",
						missions = { { id = "e1", map = "exp_a", challenge = 2, resistance = 2 } },
					},
					{
						id = "n3",
						unlock_status = "unlocked",
						missions = {
							{ id = "e2", map = "exp_b", challenge = 3, resistance = 3, credits = 700, xp = 1200 },
							{ id = "e3", map = "exp_b", challenge = 4, resistance = 4 },
						},
					},
					{ id = "quickplay_button", unlock_status = "unlocked" },
				},
				get_has_fetched = function(self)
					return self.fetched
				end,
				node_enter_anim_finished = function(self)
					return self.anim
				end,
				_is_quickplay_button = function(_, node)
					return node ~= nil and node.id == "quickplay_button"
				end,
				_find_mission_of_difficulty = function(_, missions, challenge, resistance)
					for _, mission in ipairs(missions or {}) do
						if mission.challenge == challenge and mission.resistance == resistance then
							return mission
						end
					end
					return nil
				end,
				-- request_page_at turns only to an unlocked page (expedition_view.lua:1182-1190).
				request_page_at = function(self, index)
					if self._page_settings[index].is_unlocked then
						self._page_index = index
					end
				end,
				_set_hovered = function(self, node)
					self.hovered = node
				end,
				_set_selection = function(self, node)
					self.selection = node
				end,
				get_selection = function(self)
					return self.selection
				end,
				get_selected_mission_data = function(self)
					local filter = self._page_settings[self._page_index].filter
					return self:_find_mission_of_difficulty(
						self.selection and self.selection.missions,
						filter.challenge,
						filter.resistance
					)
				end,
				get_can_start_mission = function(self)
					return self.can, "warning", self._info_text
				end,
				cb_toggle_private_match = function(self)
					self._current_match_visibility = "private"
					self.save_data.private_match = true
				end,
				cb_start_selected_mission = function(self)
					self.starts = self.starts + 1
					self.started_private = self._current_match_visibility == "private"
					self.started_mission = self:get_selected_mission_data()
					views.expedition_view = false
				end,
			}
			scene.ui.expedition_view = view
			return view
		end

		local enter =
			to_hub("stop_at=hub_mission\nexpedition_mission=true\nduration_s=30\nmission_end=complete\ntimeout_s=2000")
		local view = expedition()
		enter(18)
		assert.is_true(
			has_echo("autopilot: opening the expedition terminal")
				and opened[#opened].name == "expedition_view"
				and opened[#opened].context.hub_interaction == true
				and solo_play_starts == 0
				and quits == 0,
			"expedition_mission did not open the expedition terminal after the hub checks"
		)
		view.fetched = true
		run(2)
		assert.is_true(view.selection == nil, "node selected before the nodes' enter animation finished")
		view.anim = true
		run(2)
		assert.is_true(
			view.selection == view._selectables[3]
				and view.hovered == view._selectables[3]
				and view._page_index == 2
				and view._current_match_visibility == "private"
				and has_echo("autopilot: expedition: selected node n3 on page heresy")
				and has_echo(
					"autopilot: expedition: private game switched on for the start (the operative's setting is "
						.. "restored afterwards)"
				),
			"expedition_mission did not select the highest unlocked danger's node with the private game on"
		)
		run(2)
		assert.is_true(view.starts == 0, "Play pressed while the terminal kept it locked")
		view.can = true
		run(1)
		assert.is_true(
			view.starts == 1
				and view.started_private == true
				and view.started_mission.id == "e2"
				and view.save_data.private_match == false
				and has_echo(
					"autopilot: expedition mission started (node=n3 map=exp_b challenge=3 resistance=3 "
						.. "credits=700 xp=1200)"
				),
			"expedition node mission not started, or the private-game setting not restored"
		)
		into_mission("expedition")
		assert.is_true(
			has_echo("autopilot: mission started")
				and completions == 1
				and scene.completion_reason == "extracted"
				and has_echo("autopilot: completing the mission as an extraction"),
			"expedition from the terminal not completed as an extraction"
		)

		enter =
			to_hub("stop_at=hub_mission\nexpedition_mission=true\nduration_s=30\nmission_end=opening\ntimeout_s=2000")
		view = expedition()
		view.fetched, view.anim, view.can = true, true, true
		local loot = 0
		scene.mode = {
			get_loot_handler = function()
				return {
					collected_team_loot_by_type = function(_, kind)
						return kind == "small" and loot or 0
					end,
				}
			end,
		}
		pickup_system = new_pickup_system({ "small_clip", "expedition_loot_small_tier_1" })
		local remnant = pickup_system._spawned_pickups[2]
		remnant.interactee = new_interactee("expeditions_loot")
		enter(18)
		run(3)
		into_mission("expedition", 26)
		assert.is_true(scene.stopped_target == remnant and quits == 0, "pickup input alone passed the Expedition check")
		loot = 5
		run(1)
		assert.is_true(
			quits == 1 and completions == 0 and has_echo("autopilot: quitting (Expedition Tech Remnants collected (5))"),
			"Expedition did not wait for the game's own loot total"
		)

		-- No unlocked node with a mission at an unlocked danger: a failure at once.
		enter = to_hub("stop_at=hub_mission\nexpedition_mission=true\ntimeout_s=2000")
		view = expedition()
		view.fetched, view.anim = true, true
		view._selectables[2].unlock_status, view._selectables[3].unlock_status = "unlockable", "locked"
		enter(18)
		run(2)
		assert.is_true(
			quits == 1
				and view.selection == nil
				and has_echo(
					"autopilot: quitting (failed: expedition_mission: no unlocked expedition node has a mission "
						.. "at an unlocked danger)"
				),
			"expedition terminal without a playable node not a failure"
		)
	end)

	-- board_campaign: the board opens its Special Assignments page, switches to the campaign's panel and
	-- selects the first mission in the campaign's order that the page lists and the board does not
	-- lock (a mission of another danger and a locked one are passed over); a campaign missing from the
	-- panel fails at once, a campaign without an unlocked mission after 30 s.
	it("board_campaign starts a story mission from the Special Assignments page", function()
		local function campaign_board()
			local list = {
				shown = false,
				opens = 0,
				campaign = "player-journey",
				orders = {
					["player-journey"] = { { mission = "km_a" }, { mission = "km_b" } },
					["no-mans-land"] = { { mission = "nml_a" }, { mission = "nml_b" }, { mission = "nml_c" } },
				},
				-- The page danger's story missions by map (refresh_mission_list
				-- view_element_campaign_mission_list.lua:1286-1315); nml_a has none at this danger.
				page = {
					km_a = { id = "s1", map = "km_a", category = "story", campaign = "player-journey", locked = true },
					km_b = { id = "s2", map = "km_b", category = "story", campaign = "player-journey", locked = true },
					nml_b = {
						id = "s5",
						map = "nml_b",
						category = "story",
						campaign = "no-mans-land",
						challenge = 3,
						resistance = 2,
						credits = 300,
						xp = 500,
					},
					nml_c = { id = "s6", map = "nml_c", category = "story", campaign = "no-mans-land" },
				},
				visible = function(self)
					return self.shown
				end,
				is_playing_transition_animation = function()
					return false
				end,
				selected_campaign_id = function(self)
					return self.campaign
				end,
				_get_campaign_missions = function(self, campaign)
					return self.orders[campaign] or {}
				end,
				_get_mission_by_key = function(self, map)
					return self.page[map]
				end,
			}
			local function panel(id)
				return {
					content = {
						id = id,
						panel_button_hotspot = {
							pressed_callback = function()
								list.campaign = id
							end,
						},
					},
				}
			end
			list._panel_button_widgets = { panel("player-journey"), panel("no-mans-land") }
			local board = {
				_has_synced_missions_data = false,
				_page_index = 1,
				_filtered_missions = { m1 = { id = "m1", category = "common", displayIndex = 1, map = "dm_a" } },
				_widgets_by_name = { m1 = {} },
				_mission_board_logic = {
					is_mission_locked = function(_, mission)
						return mission.locked == true
					end,
					_is_private = false,
					is_private_match = function(self)
						return self._is_private
					end,
					set_private_matchmaking = function(self, value)
						self._is_private = value
					end,
				},
				_current_issue_key = "loc_mission_board_view_issue_unknown",
				can_start_mission = false,
				selected = {},
				starts = 0,
				list = list,
				_element = function(_, name)
					return name == "mission_list" and list or nil
				end,
				_callback_open_replay_campaign_missions_view = function()
					list.opens, list.shown = list.opens + 1, true
				end,
				set_selected_mission = function(self, id)
					self.selected[#self.selected + 1] = id
				end,
				_callback_start_selected_mission = function(self)
					self.starts = self.starts + 1
					views.mission_board_view = false
				end,
			}
			scene.board = board
			return board
		end

		local enter = to_hub(
			"stop_at=hub_mission\nboard_mission=true\nboard_campaign=no-mans-land\nduration_s=30\nmission_end=complete"
				.. "\ntimeout_s=2000"
		)
		local board = campaign_board()
		enter(18)
		assert.is_true(
			has_echo("soloplay_mode=normal, board_campaign=no-mans-land, kill_enemies=false")
				and has_echo("autopilot: opening the mission board"),
			"board_campaign not parsed, or the board not opened"
		)
		board._has_synced_missions_data = true
		run(5)
		assert.is_true(
			board.list.opens == 1
				and has_echo("autopilot: board: opening Special Assignments")
				and has_echo("autopilot: board: switching Special Assignments to campaign no-mans-land")
				and table.concat(board.selected, ",") == "s5",
			"board_campaign did not select the campaign's first unlocked story mission"
		)
		board.can_start_mission = true
		run(1)
		assert.is_true(
			board.starts == 1
				and has_echo(
					"autopilot: board mission started (map=nml_b category=story challenge=3 resistance=2 "
						.. "circumstance=nil side_mission=none credits=300 xp=500)"
				),
			"Special Assignments mission not started"
		)

		enter = to_hub("stop_at=hub_mission\nboard_mission=true\nboard_campaign=spillway\ntimeout_s=2000")
		board = campaign_board()
		board._has_synced_missions_data = true
		enter(18)
		run(3)
		assert.is_true(
			quits == 1
				and #board.selected == 0
				and has_echo(
					"autopilot: quitting (failed: board_mission: campaign spillway is not on the Special Assignments page)"
				),
			"campaign missing from the panel not a failure"
		)
		enter = to_hub("stop_at=hub_mission\nboard_mission=true\nboard_campaign=player-journey\ntimeout_s=2000")
		board = campaign_board()
		board._has_synced_missions_data = true
		enter(18)
		run(40)
		assert.is_true(
			quits == 1
				and #board.selected == 0
				and has_echo(
					"autopilot: quitting (failed: board_mission: no unlocked player-journey story mission "
						.. "on the board page after 30 s)"
				),
			"campaign without an unlocked mission not a failure"
		)

		local plan =
			"stop_at=hub_mission\nboard_mission=true\nboard_campaign=no-mans-land\nboard_map=nml_c\nhorde_first_wave=false"
		enter = to_hub(plan)
		board = campaign_board()
		board._has_synced_missions_data = true
		enter(18)
		run(5)
		assert.same({ "s6" }, board.selected, "first eligible mission took precedence over the requested map")

		enter = to_hub(plan)
		board = campaign_board()
		board._has_synced_missions_data, board.list.page.nml_c.locked = true, true
		enter(18)
		run(40)
		assert.same({}, board.selected, "the locked requested map fell back to an earlier mission")
		assert.is_true(
			has_echo("autopilot: quitting (failed: board_mission: story mission nml_c missing or locked after 30 s)")
		)
	end)

	-- havoc_reward: after the contracts the Havoc terminal opens; once it entered, an ended week's
	-- reward is logged by currency, its presentation shown and continued, and the terminal closed;
	-- without a reward that is logged. Below level 30 the step fails without opening the terminal.
	it("havoc_reward logs and continues the Havoc terminal's weekly reward", function()
		local function terminal(rewards)
			local view = {
				_entered = true,
				_current_state = "key",
				_rewards = rewards,
				entered = function(self)
					return self._entered
				end,
			}
			local presentation = {
				continues = 0,
				entered = function()
					return true
				end,
				-- The continue resets the terminal (havoc_background_view.lua:425-443).
				cb_on_continue_pressed = function(self)
					self.continues = self.continues + 1
					view._rewards = nil
					views.havoc_reward_presentation_view = false
				end,
			}
			scene.ui.havoc_background_view, scene.ui.havoc_reward_presentation_view = view, presentation
			-- The terminal presents the reward on entering (on_enter :245-262).
			views.havoc_reward_presentation_view = rewards ~= nil
			return view, presentation
		end

		local enter = to_hub("stop_at=hub\nhavoc_reward=true\ntimeout_s=2000", 30)
		local _, presentation =
			terminal({ type = "week", rewards = { marks = 500, credits = 2000 }, previous = { rank = 12 } })
		enter(60)
		assert.is_true(
			has_echo("autopilot: havoc reward: opening the havoc terminal")
				and has_echo("autopilot: havoc reward week rank=12 credits=2000 marks=500")
				and presentation.continues == 1
				and has_echo("autopilot: havoc reward: presentation closed")
				and count(closed, "havoc_background_view") == 1
				and quits == 1
				and has_echo("autopilot: quitting (hub checks done)"),
			"weekly Havoc reward not logged, continued and closed"
		)
		local havoc_opened = false
		for _, entry in ipairs(opened) do
			havoc_opened = havoc_opened
				or entry.name == "havoc_background_view" and entry.context.hub_interaction == true
		end
		assert.is_true(havoc_opened, "Havoc terminal not opened as its hub interaction does")

		enter = to_hub("stop_at=hub\nhavoc_reward=true\ntimeout_s=2000", 30)
		terminal(nil)
		enter(60)
		assert.is_true(
			has_echo("autopilot: havoc reward: none offered (state=key)")
				and count(closed, "havoc_background_view") == 1
				and has_echo("autopilot: quitting (hub checks done)"),
			"terminal without a reward not logged as none"
		)

		enter = to_hub("stop_at=hub\nhavoc_reward=true\ntimeout_s=2000", 29)
		terminal(nil)
		enter(60)
		local havoc_opened_low = false
		for _, entry in ipairs(opened) do
			havoc_opened_low = havoc_opened_low or entry.name == "havoc_background_view"
		end
		assert.is_true(
			not havoc_opened_low
				and has_echo("autopilot: quitting (failed: havoc reward needs operative level 30 (level=29))"),
			"havoc_reward ran below level 30"
		)

		-- The terminal's reward sync claims the week's reward: an account step.
		rawset(_G, "FULLSOLO_OFFLINE", nil)
		load("stop_at=hub\nhavoc_reward=true\ntimeout_s=2000")
		run(1)
		rawset(_G, "FULLSOLO_OFFLINE", true)
		assert.is_true(
			quits == 1
				and has_echo(
					"autopilot: quitting (failed: havoc_reward needs FullSoloOffline (it changes the account))"
				),
			"havoc_reward ran without FullSoloOffline"
		)
	end)

	-- exchange_offers: in the credits vendor's shown step its weapon option is pressed and the weapon
	-- tab's offers logged by state before the vendor closes; a tab without a store fails the hub checks.
	it("exchange_offers logs the Armoury Exchange weapon tab's offers", function()
		local function vendor(tab_offers)
			local vendor_view = { presses = 0 }
			vendor_view._button_widgets = {
				{
					content = {
						hotspot = {
							pressed_callback = function()
								vendor_view.presses = vendor_view.presses + 1
								views.credits_vendor_view = true
							end,
						},
					},
				},
			}
			scene.ui.credits_vendor_background_view = vendor_view
			scene.ui.credits_vendor_view = { _offers = tab_offers }
			return vendor_view
		end

		local enter = to_hub("stop_at=hub\nexchange_offers=true\ntimeout_s=2000")
		local vendor_view =
			vendor({ { state = "active" }, { state = "owned" }, { state = "active" }, { state = "sold_out" } })
		enter(60)
		assert.is_true(
			vendor_view.presses == 1
				and has_echo("autopilot: exchange: opening the weapon tab")
				and has_echo("autopilot: exchange offers=4 active=2 owned=1")
				and count(closed, "credits_vendor_background_view") == 1
				and has_echo("autopilot: quitting (hub checks done)"),
			"Exchange weapon offers not logged"
		)

		enter = to_hub("stop_at=hub\nexchange_offers=true\ntimeout_s=2000")
		vendor(nil)
		enter(60)
		assert.is_true(
			has_echo("autopilot: quitting (failed: exchange offers: the weapon tab fetched no store after 10 s)"),
			"weapon tab without a store not a failure"
		)
	end)

	-- The new hub keys' plan checks.
	it("refuses hub terminal and hub check plans it cannot run", function()
		for plan, refusal in pairs({
			["stop_at=mission\nhorde_mission=true"] = "horde_mission needs stop_at=hub_mission",
			["stop_at=hub\nexpedition_mission=true"] = "expedition_mission needs stop_at=hub_mission",
			["stop_at=hub_mission\nexpedition_mission=true\nmission_end=run_through"] = "expedition_mission needs "
				.. "mission_end quit or complete",
			["stop_at=hub_mission\nhorde_mission=true\nmission_end=run_through"] = "horde_mission needs mission_end "
				.. "quit or complete",
			["stop_at=hub_mission\nhorde_mission=true\nexpedition_mission=true"] = "horde_mission and "
				.. "expedition_mission both start the hub mission; pick one",
			["stop_at=hub_mission\nboard_mission=true\nhorde_mission=true"] = "board_mission and horde_mission both "
				.. "start the hub mission; pick one",
			["stop_at=hub_mission\nboard_campaign=spillway"] = "board_campaign needs board_mission",
			["stop_at=hub_mission\nboard_mission=true\nboard_campaign=spillway\nboard_category=maelstrom"] = "board_campaign "
				.. "picks a story mission; not with board_category or board_circumstance",
			["stop_at=hub_mission\nboard_mission=true\nboard_campaign=spillway\nboard_circumstance=true"] = "board_campaign "
				.. "picks a story mission; not with board_category or board_circumstance",
			["stop_at=mission\nhavoc_reward=true"] = "havoc_reward needs stop_at=hub or hub_mission",
			["stop_at=mission\nexchange_offers=true"] = "exchange_offers needs stop_at=hub or hub_mission",
		}) do
			assert.is_true(refused(plan, refusal), "not refused: " .. refusal)
		end
		load("board_campaign=tertium\n")
		assert.is_true(
			has_echo("autopilot: invalid board_campaign 'tertium', using nil"),
			"invalid board_campaign not reported"
		)
	end)

	-- buy_cosmetic: in the hub the cheapest affordable unowned character cosmetic is bought through the
	-- vendor tab's own purchase and equipped; then the weapon cosmetics option opens, the cheapest
	-- affordable skin that fits an equipped weapon is bought and applied to that weapon, and the
	-- inventory trinket with the lowest gear id goes on the skinned weapon. Each hub arrival echoes the
	-- equipped weapons' skin and trinket.
	it("buy_cosmetic buys and equips a character cosmetic and a weapon skin", function()
		do
			local function cosmetic_offer(state, amount, master, gear_id, slot)
				local offer = credits_offer(state, amount)
				offer.sku = { category = "item_instance" }
				offer.description = { id = master, gearId = gear_id }
				offer.gear = { uuid = gear_id, slots = { slot }, masterDataInstance = { id = master } }
				return offer
			end
			local function to_cosmetics(weapon_offers)
				load("stop_at=hub\nbuy_cosmetic=true\ntimeout_s=2000")
				journey_ready, wallet_amounts.credits, equipping.host = true, 1000, true
				blocked = {
					omnissiah = "loc_narrative_unknown_lock_reason",
					requisitorium = "loc_narrative_unknown_lock_reason",
					commissary = "loc_narrative_unknown_lock_reason",
				}
				equipping.loadout = {
					slot_primary = {
						name = "melee_a",
						gear_id = "gw1",
						weapon_template = "tmpl_melee",
						gear = {
							masterDataInstance = {
								id = "melee_a",
								overrides = { slot_weapon_skin = "skin_old", trinket = "trinket_old" },
							},
						},
					},
					slot_secondary = {
						name = "ranged_a",
						gear_id = "gw2",
						weapon_template = "tmpl_ranged",
						gear = { masterDataInstance = { id = "ranged_a", overrides = {} } },
					},
				}
				scene.offers.character = {
					cosmetic_offer("owned", 50, "c_owned", "go1", "slot_gear_head"),
					cosmetic_offer("active", 300, "c_head", "gc1", "slot_gear_head"),
					cosmetic_offer("active", 100, "c_mine", "gc3", "slot_gear_lowerbody"),
					cosmetic_offer("active", 200, "c_body", "gc2", "slot_gear_upperbody"),
				}
				scene.owned.gc3 = true
				scene.offers.weapon = weapon_offers
				scene.restrictions = {
					skin_other = { "tmpl_x" },
					skin_ranged = { "tmpl_ranged" },
					skin_melee = { "tmpl_melee" },
					skin_dear = { "tmpl_ranged" },
				}
				forge.inventory = {
					gt2 = { name = "trinket_b", gear_id = "gt2", slots = { "slot_trinket_1" } },
					gt1 = { name = "trinket_a", gear_id = "gt1", slots = { "slot_trinket_1" } },
					gx1 = { name = "skin_x", gear_id = "gx1", slots = { "slot_weapon_skin" } },
				}
				views.main_menu_view = true
				run(6)
				views.main_menu_view, game_mode_name, player_unit = false, "hub", {}
				run(60)
			end

			to_cosmetics({
				cosmetic_offer("active", 50, "skin_other", "gs0", "slot_weapon_skin"),
				cosmetic_offer("active", 120, "skin_ranged", "gs1", "slot_weapon_skin"),
				cosmetic_offer("active", 300, "skin_melee", "gs2", "slot_weapon_skin"),
				cosmetic_offer("active", 5000, "skin_dear", "gs3", "slot_weapon_skin"),
			})
			assert.is_true(
				has_echo("autopilot: weapon slot_primary=melee_a skin=skin_old trinket=trinket_old")
					and has_echo("autopilot: weapon slot_secondary=ranged_a skin=none trinket=none"),
				"equipped weapons' skin and trinket not echoed in the hub"
			)
			assert.is_true(
				has_echo("autopilot: cosmetics offers=4 owned=1")
					and has_echo(
						"autopilot: bought cosmetic offer 4 of 4 price=200 credits=1000 master=c_body; items=1"
					)
					and has_echo("autopilot: equipped cosmetic master=c_body in slot_gear_upperbody")
					and #equipping.calls == 1
					and equipping.calls[1].gear_ids.slot_gear_upperbody == "gc2",
				"cheapest affordable unowned character cosmetic not bought and equipped"
			)
			assert.is_true(
				scene.back == 1
					and has_echo("autopilot: weapon cosmetics offers=4 owned=0")
					and has_echo(
						"autopilot: buying weapon skin offer 2 of 4 price=120 credits=800 master=skin_ranged for ranged_a"
					)
					and has_echo("autopilot: applied weapon skin master=skin_ranged on ranged_a"),
				"cheapest affordable fitting weapon skin not bought and applied"
			)
			assert.is_true(
				#scene.applied == 2
					and scene.applied[1] == "skin gw2 gs1"
					and scene.applied[2] == "trinket gw2 gt1 skin=skin_ranged"
					and has_echo("autopilot: applied trinket master=trinket_a on ranged_a (equipped trinket=trinket_a)"),
				"trinket not applied to the skinned weapon"
			)
			assert.is_true(
				#purchases == 2 and #equipping.synced == 3 and wallet_amounts.credits == 680,
				"purchases or profile refreshes wrong"
			)
			assert.is_true(
				count(closed, "cosmetics_vendor_background_view") == 1
					and quits == 1
					and has_echo("autopilot: quitting (hub checks done)"),
				"cosmetics vendor not closed, or the hub run failed"
			)

			-- No skin fits an equipped weapon: the hub run fails after closing the vendor; nothing is applied.
			to_cosmetics({ cosmetic_offer("active", 50, "skin_other", "gs0", "slot_weapon_skin") })
			assert.is_true(
				#scene.applied == 0
					and #purchases == 1
					and count(closed, "cosmetics_vendor_background_view") == 1
					and quits == 1
					and has_echo(
						"autopilot: quitting (failed: buy_cosmetic failed (no affordable unowned weapon skin "
							.. "for the equipped weapons of 1 (credits=800)))"
					),
				"no fitting weapon skin not a hub failure"
			)

			-- Outside the hub there is no vendor: the plan is refused.
			load("stop_at=mission\nbuy_cosmetic=true\ntimeout_s=2000")
			run(1)
			assert.is_true(
				quits == 1 and has_echo("autopilot: quitting (failed: buy_cosmetic needs stop_at=hub or hub_mission)"),
				"buy_cosmetic accepted outside the hub"
			)
		end
	end)

	-- select_archetype with stop_at=main_menu: reports the old position, selects the K-th operative of
	-- the archetype in the backend's order (b, c, a: veteran 2 is a, shown first), writes the selection
	-- and quits only once the write resolved.
	it("select_archetype selects the K-th operative of the archetype", function()
		load("stop_at=main_menu\nselect_archetype=veteran:2\ntimeout_s=1000")
		views.main_menu_view = true
		run(6)
		assert.is_true(
			has_echo("autopilot: main menu operative 1 of 3")
				and has_echo("autopilot: main menu operative archetype=veteran k=2"),
			"operative not reported or selected"
		)
		assert.is_true(
			#selections == 1 and selections[1] == 1 and #writes == 1 and writes[1] == "a",
			"wrong operative selected or written"
		)
		run(30)
		assert.is_true(quits == 0, "quit before the selection write resolved")
		selection_promise.on_done()
		run(1)
		assert.is_true(
			quits == 1
				and has_echo("autopilot: selection write succeeded")
				and has_echo("autopilot: quitting (reached main menu)"),
			"did not quit after the selection write"
		)
	end)

	-- K defaults to 1: the backend's first veteran, b, shown second.
	it("select_archetype defaults K to 1", function()
		load("stop_at=main_menu\nselect_archetype=veteran\ntimeout_s=1000")
		views.main_menu_view = true
		run(6)
		assert.is_true(
			selections[1] == 2 and writes[1] == "b" and has_echo("autopilot: main menu operative archetype=veteran k=1"),
			"first operative of the archetype not selected"
		)
		selection_promise.on_error()
		run(1)
		assert.is_true(
			quits == 1 and has_echo("autopilot: quitting (failed: selection write rejected)"),
			"rejected write not a failure"
		)
	end)

	-- select_archetype before a SoloPlay start: the continue waits MENU_RETRY_S after the selection and
	-- leaves the write to the game's continue.
	it("select_archetype before a SoloPlay start waits before the continue", function()
		load("select_archetype=zealot\ntimeout_s=1000")
		views.main_menu_view = true
		run(6)
		assert.is_true(
			selections[1] == 3 and #writes == 0 and solo_play_starts == 0,
			"selection wrong or SoloPlay started with it"
		)
		run(9)
		assert.is_true(solo_play_starts == 0, "SoloPlay started before MENU_RETRY_S after the selection")
		run(1)
		assert.is_true(
			solo_play_starts == 1 and menu_view._selected_character_list_index == 3,
			"SoloPlay not started after the selection"
		)
	end)

	-- No such operative, or no character list, fails the run before anything is selected.
	it("select_archetype fails without such an operative or a character list", function()
		for value, reason in pairs({
			["veteran:3"] = "no veteran operative 3 (backend lists 2)",
			psyker = "no psyker operative 1 (backend lists 0)",
			zealot = "characters fetch failed (503)",
		}) do
			load("select_archetype=" .. value .. "\ntimeout_s=1000")
			roster.error = value == "zealot" and { code = 503 } or nil
			views.main_menu_view = true
			run(7) -- the failure quits in the update after the selection started
			assert.is_true(
				quits == 1
					and #selections == 0
					and solo_play_starts == 0
					and has_echo("autopilot: quitting (failed: select archetype failed (" .. reason .. "))"),
				"missing operative not a failure: " .. value
			)
		end
	end)

	-- A rejected wallet read is reported and does not hold the run.
	it("reports a rejected wallet read without holding the run", function()
		load("stop_at=main_menu")
		wallet_error = { code = 503 }
		views.main_menu_view = true
		run(6)
		assert.is_true(
			has_echo("autopilot: wallet unavailable (503)") and has_echo("autopilot: quitting (reached main menu)"),
			"rejected wallet read not reported or held the run"
		)
	end)

	-- buy_offer=credits with stop_at=main_menu: buys the first active offer the credits cover, then quits
	-- once the purchase resolved and a second wallet echo shows the new balance.
	it("buy_offer=credits buys the first affordable active offer", function()
		load("stop_at=main_menu\nbuy_offer=credits\ntimeout_s=1000")
		assert.is_true(
			has_echo(
				"invulnerable=false, buy_offer=credits, equip_bought=false, buy_blessing=false, talents=false, "
					.. "claim_penances=false, contracts=false, missions=1, "
					.. "buy_cosmetic=false, board_mission=false, havoc_mission=false, "
					.. "board_circumstance=false, soloplay_mode=normal, kill_enemies=false, side_pickups=false, "
					.. "horde_mission=false, expedition_mission=false, havoc_reward=false, exchange_offers=false)"
			),
			"buy_offer not parsed"
		)
		offers = {
			credits_offer("completed", 10),
			credits_offer("active", 5000),
			credits_offer("active", 300),
			credits_offer("active", 200),
		}
		purchase_promise = pending()
		views.main_menu_view = true
		run(6)
		assert.is_true(#purchases == 1 and purchases[1] == offers[3], "bought an owned or unaffordable offer")
		run(30)
		assert.is_true(quits == 0, "quit before the purchase resolved")
		wallet_amounts.credits = 700
		purchase_promise.on_done({ items = { {}, {} } })
		run(2)
		local bought = echo_index("autopilot: bought offer 3 of 4 price=300 credits; items=2")
		local balance = echo_index("autopilot: wallet credits=700 marks=50 plasteel=7 diamantine=?")
		assert.is_true(bought and balance and bought < balance, "purchase or new balance not reported")
		assert.is_true(
			quits == 1 and has_echo("autopilot: quitting (reached main menu)"),
			"did not quit after the purchase"
		)

		load("stop_at=main_menu\nbuy_offer=credits\ntimeout_s=1000")
		purchase_promise = settled(false, { code = 403 })
		views.main_menu_view = true
		run(7)
		assert.is_true(
			has_echo("autopilot: purchase failed (403)")
				and has_echo("autopilot: quitting (failed: purchase failed (403))"),
			"rejected purchase not a failure"
		)

		load("stop_at=main_menu\nbuy_offer=credits\ntimeout_s=1000")
		offers = { credits_offer("active", 5000) }
		views.main_menu_view = true
		run(7)
		assert.is_true(
			#purchases == 0
				and has_echo("autopilot: quitting (failed: purchase failed (no affordable active offer of 1))"),
			"unaffordable store not a failure"
		)
	end)

	-- buy_kind: only offers whose description.type is the kind (offer.lua:39); none is a failure
	-- that names the kind.
	it("buy_kind buys only offers of that kind", function()
		local function typed(offer, kind)
			offer.description = { type = kind }
			return offer
		end
		load("stop_at=main_menu\nbuy_offer=credits\nbuy_kind=gadget\ntimeout_s=1000")
		assert.is_true(has_echo("buy_offer=credits, buy_kind=gadget, equip_bought=false"), "buy_kind not parsed")
		offers = {
			typed(credits_offer("active", 100), "weapon"),
			typed(credits_offer("active", 5000), "gadget"),
			typed(credits_offer("active", 300), "gadget"),
		}
		views.main_menu_view = true
		run(7)
		assert.is_true(#purchases == 1 and purchases[1] == offers[3], "bought an offer of another kind")
		load("stop_at=main_menu\nbuy_offer=credits\nbuy_kind=gadget\ntimeout_s=1000")
		offers = { typed(credits_offer("active", 100), "weapon"), typed(credits_offer("active", 5000), "gadget") }
		views.main_menu_view = true
		run(7)
		assert.is_true(
			#purchases == 0
				and has_echo("autopilot: quitting (failed: purchase failed (no affordable active gadget offer of 2))"),
			"store without an affordable gadget not a failure"
		)
		for plan, refusal in pairs({
			["buy_kind=weapon"] = "buy_kind needs buy_offer",
			["buy_kind=gadget\nbuy_offer=armoury"] = "buy_kind=gadget needs buy_offer credits or marks",
		}) do
			load(plan .. "\nstop_at=main_menu\ntimeout_s=1000")
			views.main_menu_view = true
			run(1)
			assert.is_true(
				quits == 1 and has_echo("autopilot: quitting (failed: " .. refusal .. ")"),
				"buy_kind plan not refused: " .. refusal
			)
		end
	end)

	-- Plan keys that change the account run only under FullSoloOffline. Without its marker the plan
	-- quits at the first update, before any purchase, contract fetch or new operative.
	it("runs account-changing plan keys only under FullSoloOffline", function()
		rawset(_G, "FULLSOLO_OFFLINE", nil)
		for _, plan in ipairs({
			"buy_offer=credits",
			"buy_blessing=true",
			"talents=true",
			"claim_penances=true",
			"contracts=true",
			"create_operative=veteran",
		}) do
			load(plan .. "\nstop_at=hub\ntimeout_s=1000")
			views.main_menu_view = true
			run(1)
			local key = plan:match("^[^=]+")
			assert.is_true(
				quits == 1
					and #purchases == 0
					and has_echo(
						"autopilot: quitting (failed: " .. key .. " needs FullSoloOffline (it changes the account))"
					),
				"account step not refused without FullSoloOffline: " .. key
			)
		end
		-- A SoloPlay run changes nothing on the account and runs without it.
		load("timeout_s=1000")
		views.main_menu_view = true
		run(6)
		assert.is_true(quits == 0 and solo_play_starts == 1, "SoloPlay run refused without FullSoloOffline")
		rawset(_G, "FULLSOLO_OFFLINE", true)
	end)

	-- buy_offer before a SoloPlay start: the continue waits for the purchase.
	it("buy_offer before a SoloPlay start waits for the purchase", function()
		load("buy_offer=credits\ntimeout_s=1000")
		purchase_promise = pending()
		views.main_menu_view = true
		run(30)
		assert.is_true(#purchases == 1 and solo_play_starts == 0, "SoloPlay started before the purchase resolved")
		purchase_promise.on_done({ items = { {} } })
		run(3)
		assert.is_true(solo_play_starts == 1, "SoloPlay not started after the purchase")
	end)

	-- buy_offer=armoury: of the offers the armoury view shows (weapons on the archetype's unlock list),
	-- in its order (highest unlock level first), buys the first one the operative's level unlocks, the
	-- credits cover and that is active.
	it("buy_offer=armoury buys the first offer the armoury view allows", function()
		load("stop_at=main_menu\nbuy_offer=armoury\ntimeout_s=1000")
		assert.is_true(
			has_echo(
				"invulnerable=false, buy_offer=armoury, equip_bought=false, buy_blessing=false, talents=false, "
					.. "claim_penances=false, contracts=false, missions=1, "
					.. "buy_cosmetic=false, board_mission=false, havoc_mission=false, "
					.. "board_circumstance=false, soloplay_mode=normal, kill_enemies=false, side_pickups=false, "
					.. "horde_mission=false, expedition_mission=false, havoc_reward=false, exchange_offers=false)"
			),
			"buy_offer=armoury not parsed"
		)
		armoury_offers = {
			armoury_offer("active", 100, "w1"),
			armoury_offer("active", 5000, "w4"),
			armoury_offer("active", 200, "w3"),
			armoury_offer("active", 10, "unknown"),
			armoury_offer("active", 10, "w20"),
			armoury_offer("active", 10, "w1", "currency"),
			armoury_offer("completed", 10, "w4"),
		}
		views.main_menu_view = true
		run(8)
		assert.is_true(
			#purchases == 1 and purchases[1] == armoury_offers[3],
			"bought an armoury offer the view would not allow first"
		)
		local armoury_bought = echo_index("autopilot: bought armoury offer 3 of 7 price=200 credits weapon=w3; items=1")
		local armoury_balance = echo_index("autopilot: wallet credits=800 marks=50 plasteel=7 diamantine=?")
		assert.is_true(
			armoury_bought and armoury_balance and armoury_bought < armoury_balance,
			"armoury purchase not reported"
		)
		assert.is_true(
			quits == 1 and has_echo("autopilot: quitting (reached main menu)"),
			"did not quit after the armoury purchase"
		)

		load("stop_at=main_menu\nbuy_offer=armoury\ntimeout_s=1000")
		armoury_offers = { armoury_offer("active", 10, "w20"), armoury_offer("active", 5000, "w1") }
		views.main_menu_view = true
		run(7)
		assert.is_true(
			#purchases == 0
				and has_echo(
					"autopilot: quitting (failed: purchase failed (no affordable active unlocked armoury offer of 2))"
				),
			"armoury without a buyable offer not a failure"
		)
	end)

	-- equip_bought needs buy_offer: without it the plan is refused before anything runs.
	it("refuses equip_bought without buy_offer", function()
		load("equip_bought=true\ntimeout_s=1000")
		assert.is_true(
			has_echo(
				"invulnerable=false, equip_bought=true, buy_blessing=false, talents=false, "
					.. "claim_penances=false, contracts=false, missions=1, "
					.. "buy_cosmetic=false, board_mission=false, havoc_mission=false, "
					.. "board_circumstance=false, soloplay_mode=normal, kill_enemies=false, side_pickups=false, "
					.. "horde_mission=false, expedition_mission=false, havoc_reward=false, exchange_offers=false)"
			),
			"equip_bought not parsed"
		)
		views.main_menu_view = true
		run(1)
		assert.is_true(
			quits == 1
				and has_echo("autopilot: quitting (failed: equip_bought needs buy_offer)")
				and #equipping.calls == 0
				and #purchases == 0,
			"equip_bought without buy_offer not refused"
		)
	end)

	-- equip_bought in the hub: after the purchase and the new balance, the first bought item goes into
	-- its first slot through the profiles service, the host syncs the changed profile, the hub checks
	-- go on, and the mission start reports that slot of the local player's loadout.
	local bought_item = {
		uuid = "gear-1",
		masterDataInstance = { id = "content/items/weapons/w3" },
		slots = { "slot_primary", "slot_secondary" },
	}
	it("equip_bought equips the bought item in the hub", function()
		load(
			"stop_at=hub_mission\nbuy_offer=credits\nequip_bought=true\nduration_s=30\nmission_end=complete\ntimeout_s=2000"
		)
		purchase_promise = settled(true, {
			items = {
				bought_item,
				{
					uuid = "gear-2",
					masterDataInstance = { id = "content/items/weapons/w4" },
					slots = { "slot_secondary" },
				},
			},
		})
		journey_ready, equipping.host = true, true
		blocked = {
			omnissiah = "loc_narrative_unknown_lock_reason",
			requisitorium = "loc_narrative_unknown_lock_reason",
			commissary = "loc_narrative_unknown_lock_reason",
		}
		views.main_menu_view = true
		run(6)
		assert.is_true(#equipping.calls == 0, "equipped at the main menu instead of the hub")
		views.main_menu_view, game_mode_name, player_unit, menu_view = false, "hub", {}, nil
		run(30)
		local equip = equipping.calls[1]
		local slot_count = 0
		for _ in pairs(equip and equip.gear_ids or {}) do
			slot_count = slot_count + 1
		end
		assert.is_true(
			#equipping.calls == 1
				and equip.character_id == "char-1"
				and slot_count == 1
				and equip.gear_ids.slot_primary == "gear-1"
				and next(equip.names) == nil,
			"bought item not equipped by gear id in its first slot"
		)
		local equipped = echo_index("autopilot: equipped content/items/weapons/w3 in slot_primary")
		assert.is_true(
			equipped
				and echo_index("autopilot: bought offer 1 of 1 price=300 credits; items=2") < equipped
				and equipped < echo_index("autopilot: hub view credits_vendor_background_view opened"),
			"equip not reported between the purchase and the vendor"
		)
		assert.is_true(
			#equipping.synced == 1 and equipping.synced[1] == "peer-1:1",
			"changed profile not synced by the host"
		)
		assert.is_true(solo_play_starts == 1 and quits == 0, "mission not started after the hub checks with the equip")
		equipping.loadout.slot_primary = { name = "content/items/weapons/w3", gear_id = "gear-1" }
		game_mode_name, player_unit = "coop_complete_objective", {}
		run(1)
		assert.is_true(
			echo_index("autopilot: mission loadout slot_primary=content/items/weapons/w3")
				== echo_index("autopilot: mission started") + 1,
			"mission loadout not reported at the mission start"
		)
	end)

	-- equip_bought before a SoloPlay start from the main menu: the start waits for the equip; the main
	-- menu is neither host nor client, so nothing is synced; a loadout without the equipped item is a
	-- mismatch.
	it("equip_bought before a SoloPlay start waits for the equip", function()
		load("buy_offer=credits\nequip_bought=true\ntimeout_s=1000")
		purchase_promise, equipping.promise = settled(true, { items = { bought_item } }), pending()
		views.main_menu_view = true
		run(30)
		assert.is_true(#equipping.calls == 1 and solo_play_starts == 0, "SoloPlay started before the equip resolved")
		equipping.promise.on_done()
		run(3)
		assert.is_true(
			solo_play_starts == 1
				and has_echo("autopilot: equipped content/items/weapons/w3 in slot_primary")
				and #equipping.synced == 0,
			"SoloPlay not started after the equip, or synced from the main menu"
		)
		equipping.loadout.slot_primary = { name = "content/items/weapons/w1", gear_id = "gear-0" }
		views.main_menu_view, game_mode_name, player_unit = false, "coop_complete_objective", {}
		run(1)
		assert.is_true(
			has_echo("autopilot: mission loadout slot_primary=content/items/weapons/w1 mismatch"),
			"loadout without the equipped item not a mismatch"
		)
	end)

	-- A rejected equip in the hub is reported, the hub checks go on, and the run fails with it.
	it("fails the run on a rejected equip in the hub", function()
		load("stop_at=hub\nbuy_offer=credits\nequip_bought=true\ntimeout_s=1000")
		purchase_promise, equipping.promise = settled(true, { items = { bought_item } }), settled(false, { code = 403 })
		journey_ready = true
		blocked = {
			omnissiah = "loc_narrative_unknown_lock_reason",
			requisitorium = "loc_narrative_unknown_lock_reason",
			commissary = "loc_narrative_unknown_lock_reason",
		}
		views.main_menu_view = true
		run(6)
		views.main_menu_view, game_mode_name, player_unit = false, "hub", {}
		run(30)
		assert.is_true(
			has_echo("autopilot: equip failed (403)")
				and #opened == 2
				and quits == 1
				and has_echo("autopilot: quitting (failed: equip failed (403))"),
			"rejected hub equip not a failure"
		)
	end)

	-- craft: the bought weapon as the crafting inventory lists it, and its states after each operation.
	local function crafted(rarity, level, expertise, perk, blessing)
		return {
			name = "content/items/weapons/w3",
			gear_id = "gear-1",
			item_type = "WEAPON_MELEE",
			rarity = rarity,
			itemLevel = level,
			expertise = expertise,
			parent_pattern = "w3_p1",
			trait_category = "bespoke_w3",
			perks = { perk },
			traits = { blessing },
		}
	end
	local perk_a, perk_b = { id = "perk_a", rarity = 1 }, { id = "perk_b", rarity = 2 }
	local bless_a, bless_z = { id = "bless_a", rarity = 1 }, { id = "bless_z", rarity = 1 }

	-- A call as text: method and arguments, tables as their array parts in braces.
	local function call_text(value)
		if type(value) ~= "table" then
			return tostring(value)
		end
		local parts = {}
		for i, entry in ipairs(value) do
			parts[i] = call_text(entry)
		end
		return "{" .. table.concat(parts, " ") .. "}"
	end
	local function forge_calls()
		local calls = {}
		for i, call in ipairs(forge.calls) do
			calls[i] = call_text(call)
		end
		return table.concat(calls, "\n")
	end

	-- Runs a hub visit (only the vendor unlocked) whose purchase buys bought_item.
	local function run_hub_purchase()
		purchase_promise = settled(true, { items = { bought_item } })
		journey_ready = true
		blocked = {
			omnissiah = "loc_narrative_unknown_lock_reason",
			requisitorium = "loc_narrative_unknown_lock_reason",
			commissary = "loc_narrative_unknown_lock_reason",
		}
		views.main_menu_view = true
		run(6)
		views.main_menu_view, game_mode_name, player_unit, menu_view = false, "hub", {}, nil
		run(40)
	end

	-- craft in the hub: after the purchase and its wallet echo, the operations run in the plan's
	-- order on the bought item as the crafting inventory lists it, each on the item the one before
	-- returned, with the choices their views start with; then the equip.
	local summary = "master=content/items/weapons/w3 rarity=%d level=%d perks=%s blessings=%s expertise=%d"
	it("craft runs the plan's operations in the hub as the views do", function()
		load(
			"stop_at=hub\nbuy_offer=credits\ncraft=upgrade_rarity,add_expertise,replace_perk,replace_blessing\n"
				.. "equip_bought=true\ntimeout_s=1000"
		)
		assert.is_true(
			has_echo(
				"buy_offer=credits, equip_bought=true, craft=upgrade_rarity,add_expertise,replace_perk,replace_blessing, "
					.. "buy_blessing=false, talents=false, "
					.. "claim_penances=false, contracts=false, missions=1, "
					.. "buy_cosmetic=false, board_mission=false, havoc_mission=false, "
					.. "board_circumstance=false, soloplay_mode=normal, kill_enemies=false, side_pickups=false, "
					.. "horde_mission=false, expedition_mission=false, havoc_reward=false, exchange_offers=false)"
			),
			"craft not parsed"
		)
		forge.inventory = { ["gear-1"] = crafted(1, 300, 10, perk_a, bless_a), ["gear-2"] = { name = "other" } }
		forge.results = {
			crafted(2, 320, 20, perk_a, bless_a),
			crafted(2, 330, 30, perk_a, bless_a),
			crafted(2, 335, 30, perk_b, bless_a),
			crafted(2, 335, 30, perk_b, bless_z),
		}
		forge.masteries.w3_p1 = { current_xp = 100, perk_rank = 2, expertise_cap = 40, max_expertise_cap = 60 }
		-- Rank 2 is the unlocked one; its first perk is wasteful, the second one goes in.
		forge.perks["content/items/weapons/w3"] = { { perks = { "perk_r1" } }, { perks = { "perk_a", "perk_b" } } }
		-- Rank 1 by name: bless_a is unseen, bless_c wasteful, bless_m invalid, bless_z goes in.
		forge.sticker_books.bespoke_w3 = {
			bless_z = { "seen", "seen" },
			bless_a = { "unseen", "seen" },
			bless_m = { "invalid", "seen" },
			bless_c = { "seen", "seen" },
		}
		forge.refuse = { perk_a = "loc_wasteful", bless_c = "loc_wasteful" }
		run_hub_purchase()
		assert.is_true(forge_calls() == table.concat({
			"{fetch_inventory char-1 {slot_primary slot_secondary slot_attachment_1 slot_attachment_2 slot_attachment_3} "
				.. "{WEAPON_MELEE WEAPON_RANGED GADGET}}",
			"{upgrade_weapon_rarity gear-1 {upgrade_item-costs}}",
			"{get_mastery_by_pattern w3_p1}",
			"{add_weapon_expertise gear-1 3 {upgrade_expertise-costs}}",
			"{get_item_crafting_metadata content/items/weapons/w3}",
			"{get_mastery_by_pattern w3_p1}",
			"{replace_perk_in_weapon gear-1 1 perk_b {replace_perk-costs} 2}",
			"{trait_sticker_book bespoke_w3}",
			"{replace_trait_in_weapon gear-1 1 bless_z 1 {replace_trait-costs}}",
		}, "\n"), "crafting service not called as the views do:\n" .. forge_calls())
		local expertise_check = forge.checks[2]
		local expertise_data = expertise_check and expertise_check.context.expertise_data
		assert.is_true(
			expertise_check.recipe == "upgrade_expertise"
				and expertise_data.start == 20
				and expertise_data.current == 30
				and expertise_data.max_available == 40
				and expertise_data.max == 60,
			"expertise not one level up within the cap"
		)
		local crafted_lines = {
			"autopilot: craft upgrade_rarity: "
				.. summary:format(1, 300, "perk_a:1", "bless_a:1", 10)
				.. " -> "
				.. summary:format(2, 320, "perk_a:1", "bless_a:1", 20),
			"autopilot: craft add_expertise level=3: "
				.. summary:format(2, 320, "perk_a:1", "bless_a:1", 20)
				.. " -> "
				.. summary:format(2, 330, "perk_a:1", "bless_a:1", 30),
			"autopilot: craft replace_perk perk 1=perk_b rank=2: "
				.. summary:format(2, 330, "perk_a:1", "bless_a:1", 30)
				.. " -> "
				.. summary:format(2, 335, "perk_b:2", "bless_a:1", 30),
			"autopilot: craft replace_blessing blessing 1=bless_z rank=1: "
				.. summary:format(2, 335, "perk_b:2", "bless_a:1", 30)
				.. " -> "
				.. summary:format(2, 335, "perk_b:2", "bless_z:1", 30),
		}
		local previous = echo_index("autopilot: bought offer 1 of 1 price=300 credits; items=1")
		for _, line in ipairs(crafted_lines) do
			local index = echo_index(line)
			assert.is_true(index and previous and index > previous, "craft line missing or out of order: " .. line)
			previous = index
		end
		local craft_equipped = echo_index("autopilot: equipped content/items/weapons/w3 in slot_primary")
		assert.is_true(craft_equipped and previous and craft_equipped > previous, "equip not after the crafting")
		assert.is_true(
			quits == 1 and has_echo("autopilot: quitting (hub checks done)"),
			"crafting hub run did not pass"
		)
	end)

	-- sacrifice feeds the item into its family's mastery track and logs the track's XP around it.
	it("craft=sacrifice feeds the item into its mastery track", function()
		load("stop_at=hub\nbuy_offer=credits\ncraft=sacrifice\ntimeout_s=1000")
		forge.inventory = { ["gear-1"] = crafted(2, 300, 10, perk_a, bless_a) }
		forge.masteries.w3_p1 = { current_xp = 100 }
		run_hub_purchase()
		assert.is_true(forge_calls():match("\n(.*)$") == table.concat({
			"{get_mastery_by_pattern w3_p1}",
			"{extract_weapon_mastery w3_p1 {gear-1}}",
			"{get_mastery_by_pattern w3_p1}",
		}, "\n"), "item not sacrificed into its family:\n" .. forge_calls())
		assert.is_true(
			has_echo(
				"autopilot: craft sacrifice track=w3_p1: "
					.. summary:format(2, 300, "perk_a:1", "bless_a:1", 10)
					.. " -> mastery_xp=100->250 amount=150"
			)
				and quits == 1
				and has_echo("autopilot: quitting (hub checks done)"),
			"sacrifice not reported"
		)
	end)

	-- The service swallows a rejected extraction; without the item's gear id back it is a failure.
	it("craft=sacrifice fails on a swallowed rejected extraction", function()
		load("stop_at=hub\nbuy_offer=credits\ncraft=sacrifice\ntimeout_s=1000")
		forge.inventory = { ["gear-1"] = crafted(2, 300, 10, perk_a, bless_a) }
		forge.masteries.w3_p1, forge.reject.extract_weapon_mastery = { current_xp = 100 }, true
		run_hub_purchase()
		assert.is_true(
			has_echo("autopilot: craft sacrifice failed (item not sacrificed)")
				and has_echo("autopilot: quitting (failed: craft sacrifice failed (item not sacrificed))"),
			"lost sacrifice not a failure"
		)
	end)

	-- A rejected operation ends the crafting: later operations and the equip do not run, the hub
	-- checks go on and the run fails with it.
	it("a rejected craft operation ends the crafting", function()
		load("stop_at=hub\nbuy_offer=credits\ncraft=upgrade_rarity,replace_perk\nequip_bought=true\ntimeout_s=1000")
		forge.inventory = { ["gear-1"] = crafted(1, 300, 10, perk_a, bless_a) }
		forge.reject.upgrade_weapon_rarity = { code = 500 }
		run_hub_purchase()
		assert.is_true(
			has_echo("autopilot: craft upgrade_rarity failed (500)")
				and not forge_calls():find("get_item_crafting_metadata")
				and #equipping.calls == 0
				and #opened == 2
				and has_echo("autopilot: quitting (failed: craft upgrade_rarity failed (500))"),
			"rejected craft not a failure, or the crafting and equip went on"
		)
	end)

	-- A gadget gets the gadget upgrade; a recipe refusal never reaches the service; an item missing
	-- from the crafting inventory fails the first operation.
	it("craft upgrades gadgets, honours recipe refusals and missing items", function()
		load("stop_at=hub\nbuy_offer=credits\ncraft=upgrade_rarity\ntimeout_s=1000")
		forge.inventory =
			{ ["gear-1"] = { name = "content/items/gadgets/g1", gear_id = "gear-1", item_type = "GADGET", rarity = 1 } }
		forge.results = { { name = "content/items/gadgets/g1", gear_id = "gear-1", item_type = "GADGET", rarity = 2 } }
		run_hub_purchase()
		assert.is_true(
			forge.calls[2]
				and call_text(forge.calls[2]) == "{upgrade_gadget_rarity gear-1 {upgrade_item-costs}}"
				and has_echo(
					"autopilot: craft upgrade_rarity: master=content/items/gadgets/g1 rarity=1 level=nil perks=none "
						.. "blessings=none -> master=content/items/gadgets/g1 rarity=2 level=nil perks=none blessings=none"
				),
			"gadget not upgraded as a gadget"
		)
	end)

	-- A gadget's perk replacement asks for the perks and the mastery of its (missing) pattern as the
	-- perk view does, and without mastery data opens on the top rank.
	it("craft replaces a gadget's perk as the perk view does", function()
		load("stop_at=hub\nbuy_offer=credits\ncraft=replace_perk\ntimeout_s=1000")
		local gadget_perk = { id = "gadget_perk_a", rarity = 1 }
		forge.inventory = {
			["gear-1"] = {
				name = "content/items/gadgets/g1",
				gear_id = "gear-1",
				item_type = "GADGET",
				rarity = 3,
				perks = { gadget_perk },
			},
		}
		forge.perks["content/items/gadgets/g1"] = { [4] = { perks = { "gadget_perk_b" } } }
		forge.results = {
			{
				name = "content/items/gadgets/g1",
				gear_id = "gear-1",
				item_type = "GADGET",
				rarity = 3,
				perks = { { id = "gadget_perk_b", rarity = 4 } },
			},
		}
		run_hub_purchase()
		assert.is_true(
			forge_calls():match("\n(.*)$")
					== table.concat({
						"{get_item_crafting_metadata content/items/gadgets/g1}",
						"{get_mastery_by_pattern}",
						"{replace_perk_in_weapon gear-1 1 gadget_perk_b {replace_perk-costs} 4}",
					}, "\n")
				and has_echo(
					"autopilot: craft replace_perk perk 1=gadget_perk_b rank=4: master=content/items/gadgets/g1 rarity=3 "
						.. "level=nil perks=gadget_perk_a:1 blessings=none -> master=content/items/gadgets/g1 rarity=3 level=nil "
						.. "perks=gadget_perk_b:4 blessings=none"
				),
			"gadget perk not replaced as the perk view does:\n" .. forge_calls()
		)
	end)

	-- The modify view offers no expertise or blessing recipe for a gadget, the barter view lists
	-- weapons only, and the perk option is disabled for a gadget without perks: each fails before
	-- any request.
	it("craft fails gadget operations the views do not offer", function()
		for op, reason in pairs({
			add_expertise = "not offered for GADGET",
			replace_blessing = "not offered for GADGET",
			sacrifice = "not offered for GADGET",
			replace_perk = "recipe refuses: loc_crafting_error_no_perks",
		}) do
			load("stop_at=hub\nbuy_offer=credits\ncraft=" .. op .. "\ntimeout_s=1000")
			forge.inventory = {
				["gear-1"] = {
					name = "content/items/gadgets/g1",
					gear_id = "gear-1",
					item_type = "GADGET",
					rarity = 2,
					perks = {},
				},
			}
			run_hub_purchase()
			assert.is_true(
				#forge.calls == 1
					and has_echo("autopilot: quitting (failed: craft " .. op .. " failed (" .. reason .. "))"),
				op .. " on a gadget not refused before any request:\n" .. forge_calls()
			)
		end
		load("stop_at=hub\nbuy_offer=credits\ncraft=upgrade_rarity\ntimeout_s=1000")
		forge.inventory = { ["gear-1"] = crafted(5, 380, 10, perk_a, bless_a) }
		forge.refuse.item = "loc_crafting_error_no_consecrate"
		run_hub_purchase()
		assert.is_true(
			#forge.calls == 1
				and has_echo(
					"autopilot: quitting (failed: craft upgrade_rarity failed (recipe refuses: "
						.. "loc_crafting_error_no_consecrate))"
				),
			"recipe refusal not a failure, or the service was called"
		)
		load("stop_at=hub\nbuy_offer=credits\ncraft=upgrade_rarity\ntimeout_s=1000")
		run_hub_purchase()
		assert.is_true(
			has_echo(
				"autopilot: quitting (failed: craft upgrade_rarity failed (bought item not in the crafting inventory))"
			),
			"bought item missing from the crafting inventory not a failure"
		)
	end)

	-- The mission start reports the local player's companion once one has spawned, or after 10 s
	-- without one; a player unit without a companion spawner gets no line.
	it("reports the local player's companion at the mission start", function()
		local function new_companion_spawner(should)
			return {
				units = {},
				should_have_companion = function()
					return should
				end,
				companion_units = function(self)
					return self.units
				end,
			}
		end
		local function start_mission(plan, companion_spawner)
			load(plan)
			views.main_menu_view = true
			run(6)
			views.main_menu_view, game_mode_name = false, "coop_complete_objective"
			player_unit = { companion_spawner = companion_spawner }
			run(1)
		end
		start_mission("duration_s=60\nmission_end=complete\ntimeout_s=2000")
		run(15)
		assert.is_true(
			has_echo("autopilot: mission started") and not has_echo("mission companion"),
			"companion reported without a spawner"
		)
		start_mission("duration_s=60\nmission_end=complete\ntimeout_s=2000", new_companion_spawner(true))
		run(3)
		assert.is_true(not has_echo("mission companion"), "companion reported before it spawned")
		player_unit.companion_spawner.units = { {} }
		run(5)
		local companion_line = echo_index("autopilot: mission companion should_have=true spawned=1")
		assert.is_true(
			companion_line and count(echoes, echoes[companion_line]) == 1,
			"spawned companion not reported once"
		)
		start_mission("duration_s=60\nmission_end=complete\ntimeout_s=2000", new_companion_spawner(false))
		run(9)
		assert.is_true(not has_echo("mission companion"), "missing companion reported before 10 s")
		run(2)
		assert.is_true(
			count(echoes, "autopilot: mission companion should_have=false spawned=0") == 1,
			"missing companion not reported after 10 s"
		)
	end)

	-- Plans the crafting cannot run are refused before anything runs.
	it("refuses plans the crafting cannot run", function()
		for plan, refusal in pairs({
			["craft=upgrade_rarity\nstop_at=hub"] = "craft needs buy_offer",
			["craft=upgrade_rarity\nbuy_offer=credits"] = "craft needs stop_at=hub or hub_mission",
			["craft=sacrifice,upgrade_rarity\nbuy_offer=credits\nstop_at=hub"] = "craft sacrifice must be the last operation",
			["craft=sacrifice\nbuy_offer=credits\nstop_at=hub\nequip_bought=true"] = "craft sacrifice"
				.. " destroys the item equip_bought equips",
			["craft=reroll_perk\nbuy_offer=credits\nstop_at=hub"] = "invalid craft 'reroll_perk'",
		}) do
			load(plan .. "\ntimeout_s=1000")
			views.main_menu_view = true
			run(1)
			assert.is_true(
				quits == 1 and has_echo("autopilot: quitting (failed: " .. refusal .. ")") and #purchases == 0,
				"craft plan not refused: " .. refusal
			)
		end
	end)

	-- buy_offer=marks buys the first offer of Melk's requisitions the marks cover, and logs it as a
	-- credits purchase; none affordable fails the run.
	it("buy_offer=marks buys the first offer the marks cover", function()
		local function marks_offer(state, amount)
			return { state = state, price = { amount = { type = "marks", amount = amount } } }
		end
		load("stop_at=main_menu\nbuy_offer=marks\ntimeout_s=1000")
		melk.marks_offers = {
			marks_offer("completed", 10),
			marks_offer("active", 80),
			credits_offer("active", 30),
			marks_offer("active", 40),
		}
		views.main_menu_view = true
		run(40)
		assert.is_true(
			#purchases == 1 and purchases[1] == melk.marks_offers[4],
			"bought an owned, unaffordable or credits offer for marks"
		)
		assert.is_true(
			has_echo("autopilot: bought offer 4 of 4 price=40 marks; items=1")
				and has_echo("autopilot: wallet credits=1000 marks=10 plasteel=7 diamantine=?")
				and has_echo("autopilot: quitting (reached main menu)"),
			"marks purchase not reported"
		)
		load("stop_at=main_menu\nbuy_offer=marks\ntimeout_s=1000")
		melk.marks_offers = { marks_offer("active", 80) }
		views.main_menu_view = true
		run(7)
		assert.is_true(
			#purchases == 0
				and has_echo("autopilot: buy marks failed (no affordable offer)")
				and has_echo("autopilot: quitting (failed: buy marks failed (no affordable offer))"),
			"unaffordable marks store not a failure"
		)
	end)

	-- contracts in the hub: after the wallet step Melk's facility opens as its hub interaction does,
	-- its contracts option is pressed, the tab's contract is logged without ids, then each reroll
	-- takes the first unfulfilled task with the reroll wallet's last transaction and the contract is
	-- logged again. The facility is not visited again among the other facilities.
	local function contract_task(task_type, target, value, reward, fulfilled, id)
		return {
			id = id,
			criteria = { taskType = task_type, count = target, value = value },
			reward = { type = "marks", amount = reward },
			fulfilled = fulfilled,
		}
	end
	local function new_contract(...)
		return {
			tasks = { ... },
			rerollCost = { type = "marks", amount = 20 },
			reward = { type = "marks", amount = 500 },
		}
	end
	local done_task = contract_task("KillMinions", 100, 100, 50, true, "t1")
	local boss_task = contract_task("KillBosses", 2, 0, 60, false, "t3")
	local function run_contracts(plan)
		load("stop_at=hub\ncontracts=true\n" .. plan .. "timeout_s=1000")
		melk.contract = new_contract(done_task, contract_task("CollectPickup", 5, 1, 40, false, "t2"), boss_task)
		melk.refreshed = {
			new_contract(done_task, contract_task("CompleteMissions", 3, 0, 70, false, "t4"), boss_task),
			new_contract(done_task, contract_task("BlockDamage", 500, 0, 30, false, "t5"), boss_task),
		}
		journey_ready = true
		blocked = { omnissiah = "loc_narrative_unknown_lock_reason", commissary = "loc_narrative_unknown_lock_reason" }
	end
	local function run_hub_visit()
		views.main_menu_view = true
		run(6)
		views.main_menu_view, game_mode_name, player_unit, menu_view = false, "hub", {}, nil
		run(40)
	end
	it("contracts logs and rerolls Melk's contract in the hub", function()
		run_contracts("contract_reroll=2\n")
		run_hub_visit()
		assert.is_true(
			has_echo(
				"contracts=true, contract_reroll=2, missions=1, buy_cosmetic=false, board_mission=false, havoc_mission=false, "
					.. "board_circumstance=false, soloplay_mode=normal, kill_enemies=false, side_pickups=false, "
					.. "horde_mission=false, expedition_mission=false, havoc_reward=false, exchange_offers=false)"
			),
			"contracts not parsed"
		)
		assert.is_true(
			opened[1]
				and opened[1].name == "contracts_background_view"
				and opened[1].context.hub_interaction
				and melk.pressed == 1
				and #opened == 3
				and opened[2].name == "credits_vendor_background_view"
				and closed[1] == "contracts_background_view",
			"contracts facility not visited once before the other views"
		)
		assert.is_true(
			table.concat(melk.rerolls, ",") == "char-1 t2 7 20,char-1 t4 7 20",
			"rerolls not of the first unfulfilled task"
		)
		local contract_lines = {
			"autopilot: contract tasks=3 fulfilled=1/3",
			"autopilot: contract task 1: type=KillMinions count=100 value=100 reward=50 marks fulfilled",
			"autopilot: contract task 2: type=CollectPickup count=5 value=1 reward=40 marks",
			"autopilot: contract task 3: type=KillBosses count=2 value=0 reward=60 marks",
			"autopilot: contract reroll 1: ok",
			"autopilot: contract reroll 2: ok",
			"autopilot: contract tasks=3 fulfilled=1/3",
			"autopilot: contract task 2: type=BlockDamage count=500 value=0 reward=30 marks",
		}
		local contract_at = echo_index("autopilot: wallet credits=1000 marks=50 plasteel=7 diamantine=?")
		for _, line in ipairs(contract_lines) do
			local index
			for i = (contract_at or #echoes) + 1, #echoes do
				if echoes[i] == line then
					index = i
					break
				end
			end
			assert.is_truthy(index, "contract line missing or out of order: " .. line)
			contract_at = index
		end
		assert.is_true(
			quits == 1 and has_echo("autopilot: quitting (hub checks done)"),
			"contracts hub run did not pass"
		)
	end)

	-- A reroll the marks do not cover never reaches the backend (the view's insufficient-funds popup);
	-- that and a rejected reroll fail the run after the hub checks, as does a fully fulfilled contract.
	it("fails unaffordable or rejected rerolls and a fulfilled contract", function()
		run_contracts("contract_reroll=1\n")
		wallet_amounts.marks = 10
		run_hub_visit()
		assert.is_true(
			#melk.rerolls == 0
				and has_echo("autopilot: contract reroll 1: failed (marks 10 below the cost 20)")
				and closed[1] == "contracts_background_view"
				and #opened == 3
				and has_echo("autopilot: quitting (failed: contract reroll 1 failed (marks 10 below the cost 20))"),
			"unaffordable reroll not refused"
		)
		run_contracts("contract_reroll=1\n")
		melk.reject = { code = 409 }
		run_hub_visit()
		assert.is_true(
			#melk.rerolls == 1 and has_echo("autopilot: quitting (failed: contract reroll 1 failed (409))"),
			"rejected reroll not a failure"
		)
		run_contracts("contract_reroll=1\n")
		melk.contract = new_contract(done_task)
		run_hub_visit()
		assert.is_true(
			has_echo("autopilot: contract tasks=1 fulfilled=1/1")
				and has_echo("autopilot: quitting (failed: contract reroll 1 failed (no unfulfilled task))"),
			"reroll without an unfulfilled task not a failure"
		)
	end)

	-- A contracts tab that never shows a contract, and a blocked facility, fail the run.
	it("fails without a contract or with a blocked facility", function()
		run_contracts("")
		melk.contract = nil
		run_hub_visit()
		assert.is_true(
			has_echo("autopilot: contract failed (no contract after 10 s)")
				and has_echo("autopilot: quitting (failed: contract failed (no contract after 10 s))"),
			"missing contract not a failure"
		)
		run_contracts("")
		blocked.requisitorium = "loc_narrative_unknown_lock_reason"
		run_hub_visit()
		assert.is_true(
			melk.pressed == 0
				and opened[1].name == "credits_vendor_background_view"
				and has_echo("autopilot: quitting (failed: contract failed (contracts_background_view blocked))"),
			"blocked contracts facility not a failure"
		)

		for plan, refusal in pairs({
			["contracts=true"] = "contracts needs stop_at=hub or hub_mission",
			["contract_reroll=1\nstop_at=hub"] = "contract_reroll needs contracts",
		}) do
			load(plan .. "\ntimeout_s=1000")
			views.main_menu_view = true
			run(1)
			assert.is_true(
				quits == 1 and has_echo("autopilot: quitting (failed: " .. refusal .. ")"),
				"contracts plan not refused: " .. refusal
			)
		end
	end)

	-- talents with stop_at=hub: after the purchase step the builder takes, in layout order, the first
	-- node it allows until no point is left or no node is allowed, never a start node, a node whose
	-- exclusive group is taken or one whose ability slot conflicts with a taken node; the save has to
	-- reach the profile.
	local function run_talents(points, nodes)
		load("stop_at=hub\ntalents=true\ntimeout_s=1000")
		sage.points, sage.nodes = points, nodes or {}
		journey_ready = true
	end
	it("talents takes the allowed nodes in layout order and saves them", function()
		run_talents(4)
		run_hub_visit()
		assert.is_true(
			table.concat(sage.pressed, ",") == "d,a,c",
			"talent nodes not taken in layout order within the rules"
		)
		local talent_save = sage.saves[1]
		assert.is_true(
			#sage.saves == 1
				and talent_save.info.layout == require(TALENT_TREE)
				and talent_save.specialization == nil
				and talent_save.info.node_tiers.d == 1
				and talent_save.info.node_tiers.a == 1
				and talent_save.info.node_tiers.c == 1
				and not talent_save.info.node_tiers.e
				and not talent_save.info.node_tiers.b,
			"talents not saved as chosen"
		)
		assert.is_true(
			echo_index("autopilot: talents before points=0/4 nodes=0")
				and echo_index("autopilot: talents saved points=3/4 nodes=3 added=3")
				and has_echo("autopilot: quitting (hub checks done)"),
			"talents hub run did not pass"
		)
		run_talents(2, { a = 1 })
		run_hub_visit()
		assert.is_true(
			table.concat(sage.pressed, ",") == "d"
				and has_echo("autopilot: talents before points=1/2 nodes=1")
				and has_echo("autopilot: talents saved points=2/2 nodes=2 added=1"),
			"talents not added to the profile's"
		)
	end)

	-- Nothing to spend, a refused press or selection, a rejected save and a save the profile never
	-- shows fail the run after the hub checks.
	it("fails talents that cannot be spent or saved", function()
		for _, case in ipairs({
			{ 1, { a = 1 }, nil, "no points left, spent 1 of 1" },
			{ 5, { d = 1, a = 1, c = 1 }, nil, "no node allowed with 2 points left" },
			{ 4, {}, "refuse", "view refused talent_d" },
			{ 4, {}, "invalid", "view refused the selection" },
			{ 4, {}, "save_error", "save failed (500)" },
			{ 4, {}, "no_sync", "profile shows nodes=0 after 10 s, saved nodes=3 points=3" },
		}) do
			run_talents(case[1], case[2])
			if case[3] then
				sage[case[3]] = case[3] == "save_error" and { code = 500 } or true
			end
			run_hub_visit()
			run(20) -- the profile wait takes 10 s before the facility views
			local saves = (case[3] == "save_error" or case[3] == "no_sync") and 1 or 0
			assert.is_true(
				#sage.saves == saves
					and has_echo("autopilot: talents failed (" .. case[4] .. ")")
					and has_echo("autopilot: quitting (failed: talents failed (" .. case[4] .. "))"),
				"talents not failed: " .. case[4]
			)
		end
		load("talents=true\ntimeout_s=1000")
		views.main_menu_view = true
		run(1)
		assert.is_true(
			quits == 1 and has_echo("autopilot: quitting (failed: talents needs stop_at=hub or hub_mission)"),
			"talents outside the hub not refused"
		)
	end)

	-- claim_penances with stop_at=hub: after the talents, every penance the backend lists a bundle for
	-- is claimed, its known item rewards become gear, then the track tiers past the last rewarded one
	-- that the experience reaches, in order (backend tier numbers from 0; tier 0 is claimed here).
	local function run_penances(plan)
		load("stop_at=hub\nclaim_penances=true\ntimeout_s=1000\n" .. (plan or ""))
		journey_ready = true
	end
	it("claim_penances claims bundles and reached track tiers", function()
		run_penances("talents=true")
		sage.points = 4
		penance.ids, penance.state = { "p1", "p_unknown" }, { xpTracked = 250, rewarded = 0 }
		run_hub_visit()
		assert.is_true(
			table.concat(penance.claims, ",") == "bundle_p1,bundle_p_unknown,tier 1"
				and table.concat(penance.gear, ",") == "item_p1=gear_p1,tier_item=gear_tier_1",
			"wrong penances claimed"
		)
		local penances_logged = echo_index("autopilot: penances claimable=2 track_tiers=1")
		assert.is_true(
			echo_index("autopilot: talents saved points=3/4 nodes=3 added=3") < penances_logged
				and penances_logged < echo_index("autopilot: penance claimed p1 items=1")
				and echo_index("autopilot: penance claimed p_unknown items=0") < echo_index(
					"autopilot: penance track tier 1 claimed items=tier_item"
				)
				and not has_echo("autopilot: penance track no tier reachable")
				and has_echo("autopilot: quitting (hub checks done)"),
			"penance claims not logged after the talents"
		)
	end)

	-- The view caps the track's points at 100 per tier: with two tiers 1000 experience shows as 200
	-- points, so the second tier's xpLimit of 350 is not reached. Without a state nothing is claimable.
	it("claim_penances caps track points per tier", function()
		run_penances()
		penance.limits, penance.state = { 100, 350 }, { xpTracked = 1000, rewarded = -1 }
		run_hub_visit()
		assert.is_true(
			table.concat(penance.claims, ",") == "tier 0" and has_echo("autopilot: penances claimable=0 track_tiers=1"),
			"track tiers not claimed as the view allows"
		)
		-- With nothing claimable the log says why: the next tier and the experience it needs, every tier
		-- claimed, or no state.
		for _, case in ipairs({
			{ { xpTracked = 99, rewarded = -1 }, "xp=99, tier 0 needs 100" },
			{ { xpTracked = 400, rewarded = 3 }, "xp=400, all 4 tiers claimed" },
			{ false, "no track state xp" },
		}) do
			run_penances()
			penance.state = case[1] or nil
			run_hub_visit()
			assert.is_true(
				#penance.claims == 0
					and has_echo("autopilot: penances claimable=0 track_tiers=0")
					and has_echo("autopilot: penance track no tier reachable (" .. case[2] .. ")")
					and has_echo("autopilot: quitting (hub checks done)"),
				"nothing to claim not a pass: " .. case[2]
			)
		end
	end)

	-- A failed fetch, a missing track state and a rejected or empty claim stop the claims and fail
	-- the run after the hub checks.
	it("claim_penances fails on failed fetches and claims", function()
		for _, case in ipairs({
			{ "fetch", "fetch failed (503)", "" },
			{ "state", "no penance track state", "" },
			{ "p1", "penance p1: 409", "bundle_p1" },
			{ "p1", "penance p1 returned no rewards", "bundle_p1", "empty" },
			{ 1, "track tier 1: 500", "bundle_p1,bundle_p2,tier 1" },
			{ 1, "track tier 1 returned no rewards", "bundle_p1,bundle_p2,tier 1", "empty" },
		}) do
			run_penances()
			penance.ids, penance.state = { "p1", "p2" }, { xpTracked = 400, rewarded = 0 }
			if case[1] == "state" then
				penance.state = "missing"
			else
				penance.fail[case[1]] = case[4] or "reject"
			end
			run_hub_visit()
			assert.is_true(
				table.concat(penance.claims, ",") == case[3]
					and has_echo("autopilot: penances claim failed (" .. case[2] .. ")")
					and has_echo("autopilot: quitting (failed: penances claim failed (" .. case[2] .. "))"),
				"penance claim failure not a failure: " .. case[2]
			)
		end
		load("claim_penances=true\ntimeout_s=1000")
		views.main_menu_view = true
		run(1)
		assert.is_true(
			quits == 1 and has_echo("autopilot: quitting (failed: claim_penances needs stop_at=hub or hub_mission)"),
			"claim_penances outside the hub not refused"
		)
	end)

	-- buy_blessing with stop_at=hub: after the wallet echo the masteries are claimed and read again;
	-- the first unlocked mastery by pattern id with points gets the blessing rank that costs the
	-- fewest points, of the blessings with a master item, past the highest bought rank.
	local LOCKED = "loc_narrative_unknown_lock_reason"
	local function run_blessing(masteries, claim, refuse)
		load("stop_at=hub\nbuy_blessing=true\ntimeout_s=1000")
		shop.masteries, shop.claim, shop.refuse = masteries, claim or {}, refuse
		journey_ready = true
		blocked = { omnissiah = LOCKED, requisitorium = LOCKED, commissary = LOCKED }
		run_hub_visit()
	end
	local function blessing_masteries()
		local traits = {
			{ trait_name = "unknown", trait_status = { "unseen", "unseen", "unseen", "unseen" } },
			{ trait_name = "bless_a", trait_status = { "seen", "unseen", "unseen", "unseen" } },
			{ trait_name = "bless_b", trait_status = { "invalid", "unseen", "unseen", "unseen" } },
			{ trait_name = "bless_c", trait_status = { "unseen", "unseen", "unseen", "unseen" } },
			{ trait_name = "bless_d", trait_status = { "invalid", "seen", "seen", "seen" } },
			unlocked_rank = 2,
		}
		return {
			w1_p1 = { points = 9, locked = true, traits = {} },
			w3_p1 = { points = 0, traits = traits },
			w4_p1 = { points = 5, traits = {} },
		}
	end
	it("buy_blessing buys the cheapest blessing rank", function()
		run_blessing(blessing_masteries(), { w3_p1 = 3 })
		assert.is_true(
			has_echo("buy_blessing=true, talents=false, " .. "claim_penances=false, contracts=false"),
			"buy_blessing not parsed"
		)
		assert.is_true(
			table.concat(shop.calls, ",")
				== "get_all_masteries_by_archetype veteran,check_and_claim_all_masteries_levels,"
					.. "get_all_masteries_by_archetype veteran,purchase_traits w3_p1 1 bless_c 1 4,get_mastery_by_pattern w3_p1",
			"blessing not bought as the mastery view does: " .. table.concat(shop.calls, ",")
		)
		local bought_at = echo_index("autopilot: blessing bought pattern=w3_p1 trait=bless_c rank=1 points=3->2")
		assert.is_true(
			bought_at
				and bought_at > echo_index("autopilot: wallet credits=1000 marks=50 plasteel=7 diamantine=?")
				and quits == 1
				and has_echo("autopilot: quitting (hub checks done)"),
			"blessing hub run did not pass"
		)
	end)

	-- Without points (after the claim), or with the purchase refused, the run fails.
	it("buy_blessing fails without points or on a refused purchase", function()
		run_blessing({ w1_p1 = { points = 9, locked = true, traits = {} }, w3_p1 = { points = 0, traits = {} } })
		assert.is_true(
			#shop.calls == 3
				and has_echo("autopilot: buy blessing failed (no mastery with available points)")
				and has_echo("autopilot: quitting (failed: buy blessing failed (no mastery with available points))"),
			"no mastery with points not a failure"
		)
		run_blessing(blessing_masteries(), { w3_p1 = 3 }, true)
		assert.is_true(
			has_echo("autopilot: quitting (failed: buy blessing failed (purchase of bless_c rank 1 refused))"),
			"refused blessing purchase not a failure"
		)

		for plan, refusal in pairs({
			["buy_blessing=true"] = "buy_blessing needs stop_at=hub or hub_mission",
			["buy_blessing=true\nstop_at=mission"] = "buy_blessing needs stop_at=hub or hub_mission",
		}) do
			load(plan .. "\ntimeout_s=1000")
			views.main_menu_view = true
			run(1)
			assert.is_true(
				quits == 1 and has_echo("autopilot: quitting (failed: " .. refusal .. ")"),
				"buy_blessing plan not refused: " .. refusal
			)
		end
	end)

	-- create_operative with stop_at=hub: after the main menu's state echo the creator opens like the
	-- create button; the archetype is set at the class selection, the name once the appearance view
	-- has randomized the operative, and the last continue skips the onboarding. Once the game leaves
	-- the main menu by itself, the hub run goes on as after the Play button.
	it("create_operative creates an operative and continues to the hub", function()
		load("stop_at=hub\ncreate_operative=zealot\ntimeout_s=1000")
		local creator = new_character_create()
		views.main_menu_view = true
		run(6)
		local creating = echo_index("autopilot: creating operative archetype=zealot")
		local state_echo = echo_index("autopilot: operative level=1 gear=2")
		assert.is_true(creating and state_echo and creating > state_echo, "creation not started after the state echo")
		assert.is_true(
			count(events, "event_create_new_character_start") == 1
				and count(events, "event_state_main_menu_continue") == 0,
			"creator not opened like the create button, or the main menu continued"
		)
		views.main_menu_view, views.class_selection_view, class_view = false, true, { _character_create = creator }
		run(2)
		assert.is_true(
			creator.archetype == "zealot"
				and events[#events] == "event_create_new_character_continue"
				and #event_args[#events] == 0,
			"archetype not set before the class selection's continue"
		)
		views.class_selection_view, views.character_appearance_view = false, true
		appearance_view = { _character_create_promise = {} }
		run(5)
		assert.is_true(
			creator.name == nil and count(events, "event_create_new_character_continue") == 1,
			"named or continued before the appearance view randomized the operative"
		)
		appearance_view = { _pages = {} }
		run(1)
		assert.is_true(creator.name == "Autopilot" and creator.companion_name == "Autopilot", "operative not named")
		assert.is_true(
			count(events, "event_create_new_character_continue") == 2 and event_args[#events][1] == true,
			"last continue did not skip the onboarding"
		)
		run(30)
		assert.is_true(not has_echo("created operative") and quits == 0, "reported before the upload result")
		creator.done = true
		run(1)
		assert.is_true(
			has_echo("autopilot: created operative archetype=zealot") and quits == 0,
			"created operative not reported"
		)
		mod.on_game_state_changed("exit", "StateMainMenu")
		for _, state in ipairs({ "StateLoading", "StateGameplay", "GameplayStateInit", "GameplayStateRun" }) do
			mod.on_game_state_changed("enter", state)
		end
		views.character_appearance_view, game_mode_name, player_unit, menu_view = false, "hub", {}, nil
		run(1)
		assert.is_true(
			has_echo("autopilot: continuing to the hub")
				and has_echo("autopilot: hub reached")
				and quits == 0
				and count(events, "event_state_main_menu_continue") == 0
				and solo_play_starts == 0,
			"hub not reached after the creation"
		)
	end)

	-- An archetype without the prologue skip (cryptic) finishes the creator with the prologue, as the
	-- final popup offers nothing else (character_appearance_view.lua:3028-3088).
	it("create_operative takes the prologue when the archetype has no skip", function()
		load("stop_at=hub\ncreate_operative=cryptic\ntimeout_s=1000")
		local creator = new_character_create()
		views.main_menu_view = true
		run(6)
		views.main_menu_view, views.class_selection_view, class_view = false, true, { _character_create = creator }
		run(2)
		views.class_selection_view, views.character_appearance_view = false, true
		appearance_view = { _pages = {} }
		run(1)
		assert.is_true(
			creator.archetype == "cryptic"
				and count(events, "event_create_new_character_continue") == 2
				and event_args[#events][1] == false
				and has_echo("autopilot: finishing the creator with the prologue"),
			"cryptic creation did not take the prologue"
		)
	end)

	-- stop_at=main_menu: the game can leave the main menu in the update that took the upload result;
	-- the creation is still reported and the run quits.
	it("create_operative reports the creation when the game leaves the main menu", function()
		load("stop_at=main_menu\ncreate_operative=ogryn\ntimeout_s=1000")
		local creator = new_character_create()
		views.main_menu_view = true
		run(6)
		views.main_menu_view, views.class_selection_view, class_view = false, true, { _character_create = creator }
		run(2)
		views.class_selection_view, views.character_appearance_view, appearance_view = false, true, { _pages = {} }
		run(1)
		creator.done = true
		mod.on_game_state_changed("exit", "StateMainMenu")
		assert.is_true(
			has_echo("autopilot: created operative archetype=ogryn")
				and quits == 1
				and has_echo("autopilot: quitting (operative created)"),
			"stop_at=main_menu did not quit after the creation"
		)
	end)

	-- A rejected upload fails the run.
	it("create_operative fails on a rejected upload", function()
		load("stop_at=hub\ncreate_operative=psyker\ntimeout_s=1000")
		local creator = new_character_create()
		views.main_menu_view = true
		run(6)
		views.main_menu_view, views.class_selection_view, class_view = false, true, { _character_create = creator }
		run(2)
		views.class_selection_view, views.character_appearance_view, appearance_view = false, true, { _pages = {} }
		run(1)
		creator.done, creator.fail = true, true
		run(1)
		assert.is_true(
			quits == 1
				and has_echo("autopilot: operative creation failed (upload rejected)")
				and has_echo("autopilot: quitting (failed: operative creation failed (upload rejected))"),
			"rejected upload not a failure"
		)
	end)

	-- A creator that never opens fails the run after CREATE_STEP_S.
	it("create_operative fails when the creator never opens", function()
		load("stop_at=hub\ncreate_operative=veteran\ntimeout_s=1000")
		views.main_menu_view = true
		run(6)
		views.main_menu_view = false
		run(59)
		assert.is_true(quits == 0, "creation given up before 60 s")
		run(1)
		assert.is_true(
			quits == 1
				and has_echo(
					"autopilot: quitting (failed: operative creation failed (class selection not open after 60 s))"
				),
			"creator that never opened not a failure"
		)
	end)

	-- Without any operative the game opens the creator by itself; the creation runs without the
	-- create button's event.
	it("create_operative runs in a creator the game opened itself", function()
		load("stop_at=hub\ncreate_operative=dauntless\ntimeout_s=1000")
		local creator = new_character_create()
		views.class_selection_view, class_view = true, { _character_create = creator }
		run(3)
		assert.is_true(
			has_echo("autopilot: creating operative archetype=dauntless")
				and creator.archetype == "dauntless"
				and count(events, "event_create_new_character_start") == 0,
			"creator the game opened not used"
		)
	end)

	-- An archetype the account does not own fails the creation before the archetype is set, where the
	-- class selection's continue would open the store; so does a rejected ownership check.
	it("create_operative fails for an archetype the account does not own", function()
		for _, case in ipairs({
			{ unowned = true, reason = "archetype dauntless not owned" },
			{ error = { code = 503 }, reason = "ownership check failed (503)" },
		}) do
			load("stop_at=hub\ncreate_operative=dauntless\ntimeout_s=1000")
			dlc.unowned.dauntless, dlc.error = case.unowned, case.error
			local creator = new_character_create()
			views.class_selection_view, class_view = true, { _character_create = creator }
			run(3)
			assert.is_true(
				quits == 1
					and has_echo("autopilot: quitting (failed: operative creation failed (" .. case.reason .. "))")
					and creator.archetype == nil
					and count(events, "event_create_new_character_continue") == 0,
				"unowned archetype not refused: " .. case.reason
			)
		end
	end)

	-- stop_at=mission cannot follow a creation: the run fails before creating.
	it("create_operative fails with stop_at=mission", function()
		load("create_operative=veteran\ntimeout_s=1000")
		views.main_menu_view = true
		run(6)
		assert.is_true(
			quits == 1
				and has_echo(
					"autopilot: quitting (failed: create_operative needs stop_at main_menu, hub or hub_mission)"
				)
				and #events == 0
				and solo_play_starts == 0,
			"create_operative with stop_at=mission not refused"
		)
	end)

	-- A completed mission from the main menu, through the end-of-round screen; the game stays in the
	-- finished mission (its game mode still set) unless the test moves it on.
	local function finish_mission(plan_text)
		load(plan_text)
		views.main_menu_view = true
		run(6)
		views.main_menu_view, game_mode_name, player_unit = false, "coop_complete_objective", {}
		run(51)
		mod.on_game_state_changed("exit", "GameplayStateRun")
		mod.on_game_state_changed("enter", "StateGameScore")
		views.end_view = true
		run(20)
		mod.on_game_state_changed("exit", "StateGameScore")
		views.end_view = false
	end

	-- after_end=hub, FullSolo's way back: the game stays in the finished mission, so the autopilot
	-- exits to the main menu once; there the game itself presses Play, and the run only waits until
	-- the hub is reached, echoes the wallet and level, and quits.
	it("after_end=hub exits to the main menu and waits for the hub", function()
		finish_mission("duration_s=30\nmission_end=complete\nafter_end=hub\ntimeout_s=2000")
		assert.is_true(has_echo("after_end=hub"), "after_end=hub not parsed")
		assert.is_true(completions == 1 and #leaves == 0 and quits == 0, "left or quit during the end-of-round screen")
		run(1)
		assert.is_true(count(leaves, "exit_to_main_menu") == 1, "finished mission not exited to the main menu")
		views.main_menu_view, game_mode_name, player_unit = true, nil, nil
		run(3)
		assert.is_true(
			has_echo("autopilot: reached the main menu; waiting for the hub") and quits == 0,
			"main menu ended the hub return"
		)
		views.main_menu_view = false
		run(30)
		assert.is_true(#leaves == 1 and quits == 0, "left again on the way from the main menu to the hub")
		game_mode_name, player_unit, menu_view = "hub", {}, nil
		run(2)
		local hub_back = echo_index("autopilot: hub reached")
		local hub_level = echo_index("autopilot: operative level=12 gear=2")
		assert.is_true(
			hub_back
				and hub_level
				and hub_back < hub_level
				and has_echo("autopilot: wallet credits=1000 marks=50 plasteel=7 diamantine=?"),
			"hub state not echoed"
		)
		assert.is_true(
			quits == 1 and has_echo("autopilot: quitting (returned to the hub)"),
			"did not quit back in the hub"
		)
	end)

	-- after_end=hub: a main menu that stays open fails the run.
	it("after_end=hub fails when the main menu stays open", function()
		finish_mission("duration_s=30\nmission_end=complete\nafter_end=hub\ntimeout_s=2000")
		run(1)
		views.main_menu_view, game_mode_name, player_unit = true, nil, nil
		run(60)
		assert.is_true(quits == 0, "main menu given up before 60 s")
		run(1)
		assert.is_true(
			quits == 1 and has_echo("autopilot: quitting (failed: main menu open for 60 s, hub not reached)"),
			"main menu that stayed not a failure"
		)
	end)

	-- after_end=hub: a game that moves on to the hub by itself is never left.
	it("after_end=hub never leaves a game that moves on to the hub", function()
		finish_mission("duration_s=30\nmission_end=complete\nafter_end=hub\ntimeout_s=2000")
		game_mode_name, player_unit = nil, nil
		run(30)
		game_mode_name, player_unit = "hub", {}
		run(2)
		assert.is_true(
			#leaves == 0 and quits == 1 and has_echo("autopilot: quitting (returned to the hub)"),
			"left a game on its way to the hub, or did not quit there"
		)
	end)

	-- after_end=main_menu: a main menu the game leaves again before it settles (FullSolo continuing
	-- to its hub) ends the run instead of leaving again.
	it("after_end=main_menu ends the run when the main menu is left before it settles", function()
		finish_mission("duration_s=30\nmission_end=complete\nafter_end=main_menu\ntimeout_s=2000")
		run(1)
		assert.is_true(count(leaves, "exit_to_main_menu") == 1, "no exit to the main menu")
		views.main_menu_view, game_mode_name, player_unit = true, nil, nil
		run(2)
		views.main_menu_view = false
		run(1)
		assert.is_true(
			quits == 1
				and #leaves == 1
				and has_echo("autopilot: reached the main menu (left again before it settled)")
				and has_echo("autopilot: quitting (returned to main menu)"),
			"main menu left before settling not the end of the run"
		)
	end)

	-- Timeout quits from any state.
	it("quits on timeout from any state", function()
		load("timeout_s=50")
		run(49)
		assert.is_true(quits == 0, "quit before timeout")
		run(1)
		assert.is_true(quits == 1 and has_echo("autopilot: quitting (timeout)"), "timeout did not quit")
	end)
end)
