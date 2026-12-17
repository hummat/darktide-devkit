-- mission_end=run_through work beside the main path, also used by the opening and the Mortis Trial
-- first wave.

local S -- the run's shared state, set by M.init
-- Other modules' functions and constants, set by M.init.
local _local_player_unit, _log
local MISSION

-- mission_end=run_through work beside the path: objective interactions, objective zones, material
-- pickups near the player, with kill_enemies and side_pickups the player's kills and the side
-- mission's pickups, and the run's summary. _run_extras.step() returns true while the player
-- is held at an objective, so the path waits; horde_waves holds the player in a Mortis Trial's
-- capture zones with hold_capture_zone.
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
local Attack, DamageProfileTemplates, PlayerMovement
-- flow and autopilot: objective names in the order they ended; materials: pickups by
-- "<type> <size>"; used: units the autopilot went to, with the interaction type it went for (true
-- for a visit); pending: { unit, extension,
-- interaction_type, objective, t } the player stands at; zone: the capture zone held in;
-- scan_t, zone_t, holding: the last look, the last zone teleport and whether it held the player;
-- decode: the minigame being solved, { unit, minigame, minigame_type, objective, done_t };
-- side: side mission pickups collected by name; kills: kills by attack type, the bosses killed
-- and the attacks that left their target alive; loot_pickups: the Tech Remnants picked up.
local state

local function reset()
	state = {
		flow = {},
		autopilot = {},
		materials = {},
		used = {},
		side = {},
		kills = { melee = 0, ranged = 0, bosses = {}, missed = 0 },
		loot_pickups = 0,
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
		_log(string.format("collected %s at path %d", key, math.floor(S.path_distance)))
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
		_log(string.format("collected side mission %s at path %d", pickup_name, math.floor(S.path_distance)))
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
	NavQueries = NavQueries or require("scripts/utilities/nav_queries")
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
		done_t = S.clock + duration,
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
	local due = S.clock >= decode.done_t
	if due and minigame:automatic_minigame_complete_manually() then
		minigame:set_state(MinigameSettings.game_states.complete)
	end
	local solved = minigame:is_completed()
	if not solved and not (due and S.clock - decode.done_t >= MISSION.OBJECTIVE_STALL_S) then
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
		record.progress_t = S.clock
	end
end

-- Holds the player in the objective's active capture zone, if it has one (MissionObjectiveZoneSystem.
-- current_active_zone mission_objective_zone_system.lua:227-239). A capture zone counts the human
-- players inside its volume (mission_objective_zone_capture_extension.lua:344-386), so the player
-- stands in it, at the zone unit, until the zone ends; the objective's progression is its timer.
-- Returns whether it holds the player, and the objective's active zone.
local function hold_capture_zone(objective)
	local zone_system = Managers.state.extension:system("mission_objective_zone_system")
	local zone = zone_system:current_active_zone(objective:name(), objective:group_id())
	if not (zone and zone:is_capture_zone()) then
		return false, zone
	end
	if state.zone ~= zone or S.clock - state.zone_t >= ZONE_TELEPORT_S then
		if state.zone ~= zone then
			_log("entering the capture zone of " .. objective:name())
		end
		state.zone, state.zone_t = zone, S.clock
		teleport_to(zone:unit())
	end
	return true, zone
end

local function step(only_objective)
	local player_unit = _local_player_unit()
	if not player_unit then
		return false
	end

	-- Game modules; DMF mods share the game's require.
	Component = Component or require("scripts/utilities/component")
	Pickups = Pickups or require("scripts/settings/pickup/pickups")
	Breed = Breed or require("scripts/utilities/breed")
	local records = {}
	if only_objective then
		records[1] = { objective = only_objective }
	end
	for _, record in ipairs(S.objectives) do
		local objective = record.objective
		if not only_objective and not objective:is_side_mission() then
			records[#records + 1] = record
			-- Stage and progression (mission_objective_base.lua:478,490): a capture zone's timer,
			-- a timed objective's clock and banked scans all move them.
			local progress = objective:stage() + objective:progression()
			if progress ~= record.progress then
				record.progress, record.progress_t = progress, S.clock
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
		if S.clock - pending.t < INTERACT_DELAY_S then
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
	if state.scan_t and S.clock - state.scan_t < SCAN_INTERVAL_S then
		return state.holding
	end

	state.scan_t, state.holding = S.clock, false
	if only_objective and state.horde_target then
		return true
	end
	local position = Unit.world_position(player_unit, 1)
	if not only_objective then
		collect_materials(player_unit, position)
		if S.plan.side_pickups then
			collect_side_pickups(player_unit)
		end
		if S.plan.kill_enemies then
			kill_enemies(player_unit, position)
		end
	end
	if #records == 0 then
		return false
	end

	for _, record in ipairs(records) do
		local objective = record.objective
		local held, zone = hold_capture_zone(objective)
		if held then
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
		t = S.clock,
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
-- spawned remnant and wait a tick at it, then use it like any other mission interactable. The
-- pickup's on_pickup_func triggers event_expedition_loot_collected
-- (expedition_loot_small_tier_1.lua:12-18), which the loot handler adds to the team's loot at once
-- (expedition_loot_handler.lua:356-408), so the line after a pickup shows the game's own count.
local function expedition_pickup(player_unit)
	local pending = state.pending
	if pending then
		if S.clock - pending.t < INTERACT_DELAY_S then
			return true
		end
		state.pending = nil
		local extension = Unit.alive(pending.unit) and ScriptUnit.has_extension(pending.unit, "interactee_system")
		if extension and interact(player_unit, pending.unit, extension) then
			state.loot_pickups = state.loot_pickups + 1
			local loot_handler = Managers.state.game_mode:game_mode():get_loot_handler()
			_log(
				string.format(
					"picked up %s (team small loot %d)",
					pending.name,
					loot_handler:collected_team_loot_by_type("small")
				)
			)
		end
		return true
	elseif state.scan_t and S.clock - state.scan_t < SCAN_INTERVAL_S then
		return false
	end

	state.scan_t = S.clock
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
	state.pending = { unit = target, t = S.clock, name = Unit.get_data(target, "pickup_type") }
	Component = Component or require("scripts/utilities/component")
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
	if S.plan.kill_enemies then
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
	if S.plan.side_pickups then
		local side = {}
		for name, n in pairs(state.side) do
			side[#side + 1] = name .. "=" .. n
		end
		table.sort(side)
		_log("side mission pickups collected " .. (#side > 0 and table.concat(side, " ") or "none"))
	end
end

local M = {
	step = step,
	objective_ended = objective_ended,
	summary = summary,
	reset = reset,
	kill_enemies = kill_enemies,
	hold_capture_zone = hold_capture_zone,
	expedition_pickup = expedition_pickup,
	loot_pickups = function()
		return state.loot_pickups
	end,
	opening_objective = function()
		return state.opening_objective
	end,
}

function M.init(run_state, modules)
	S = run_state
	_local_player_unit = modules.util.local_player_unit
	_log = modules.util.log
	MISSION = modules.mission.MISSION
end

return M
