-- The mission: its start reports, invulnerable, mission_end (quit, complete, lose, run_through, opening)
-- and after_end's return to the main menu or the hub.
local mod = get_mod("autopilot")

local M = {}
local S -- the run's shared state, set by M.init
-- Other modules' functions and constants, set by M.init.
local NON_MISSION_GAME_MODES, _game_mode_name, _local_player_unit, _log, _quit, _view_active
local _main_menu_settled, _menu_action_due, _report_operative, _start_state_report
local _state_report_done
local HUB, _start_mission_from_hub
local _cosmetic
local _run_extras
local _run_horde

local _completion_requested
local _invulnerable_applied
-- mission_end=run_through
local MainPathQueries
local PlayerMovement
local Attack
local DamageProfileTemplates
local PlayerUnitStatus
local _bots_stuck = {}
local _protected_units = {} -- player and bot units made invulnerable and unkillable
local _disables = {} -- per disabled player or bot unit: { state, forced, bots_sent }
local _mission_lost -- a lost run_through with after_end=main_menu|hub fails at the main menu or hub
local _mission_outcome -- the game mode's outcome once its end conditions were met
-- after_end=main_menu: the main menu was open during the return (it may close again by itself).
local _main_menu_arrived
-- after_end=hub: the main menu was seen on the way back, so the autopilot leaves no more.
local _hub_return_menu_seen
local _hub_return_t -- S.clock at the return to the hub; the next mission starts hub_wait_s later
local _hub_return_reached -- after_end=hub: back in the hub; the state echo runs, then the quit
local _run_through_t
local _path_total
local _path_end_t
local _flow_end_logged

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

-- The local player's companion once per mission: CompanionSpawnerExtension.should_have_companion
-- and companion_units (companion_spawner_extension.lua:295-333). The companion can spawn a few
-- frames after the player, so the line waits until one has spawned or MISSION.COMPANION_WAIT_S passed. A
-- player unit without the extension gets no line.
local function _report_mission_companion()
	local unit = _local_player_unit()
	local spawner = unit and ScriptUnit.has_extension(unit, "companion_spawner_system")
	if not spawner then
		S.companion_reported = true
		return
	end
	local spawned = #spawner:companion_units()
	if spawned > 0 or S.clock - S.mission_start_t >= MISSION.COMPANION_WAIT_S then
		S.companion_reported = true
		_log(
			string.format(
				"mission companion should_have=%s spawned=%d",
				tostring(spawner:should_have_companion()),
				spawned
			)
		)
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
	if not S.mission_start_t or S.mission_ended then
		return nil
	end

	local elapsed = S.clock - S.mission_start_t - MISSION.SETTLE_S
	return elapsed >= 0 and elapsed or nil
end

-- Objective log for mission_end=run_through. start_mission_objective returns the objective only
-- when it really starts (mission_objective_system.lua:199-248); end_mission_objective ignores names
-- that are not active (:332-341), so the hook asks active_objective (:523) first.
local function _hook_objectives(MissionObjectiveSystem)
	mod:hook(MissionObjectiveSystem, "start_mission_objective", function(func, self, objective_name, ...)
		local objective = func(self, objective_name, ...)
		if objective and not S.finished then
			S.objectives[#S.objectives + 1] = { objective = objective, system = self, started_t = S.clock }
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
			and S.plan.mission_end == "opening"
			and not objective:is_side_mission()
			and objective:use_hud()
		func(self, objective_name, group_id)
		if not objective or S.finished then
			return
		end

		local pushed = false
		for i, record in ipairs(S.objectives) do
			if record.objective == objective then
				pushed = record.pushed_t ~= nil
				table.remove(S.objectives, i)
				break
			end
		end
		_log(string.format("objective ended %s (%s)", objective_name, pushed and "autopilot" or "flow"))
		_run_extras.objective_ended(objective_name, pushed, main_opening)
	end)
end

local function _has_open_objective()
	for _, record in ipairs(S.objectives) do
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
	for _, record in ipairs(S.objectives) do
		local objective = record.objective
		local since = math.max(record.pushed_t or record.started_t, _run_through_t, record.progress_t or 0)
		if not objective:is_side_mission() and S.clock - since >= MISSION.OBJECTIVE_STALL_S then
			record.pushed_t = S.clock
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
	_run_through_t = S.clock
	S.path_distance = 0
	_path_total = MainPathQueries.is_main_path_registered() and MainPathQueries.total_path_distance() or 0
	_protect_players()
	_log(string.format("running through the mission (main path %d)", math.floor(_path_total)))
	if _path_total <= 0 then
		_path_end_t = S.clock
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

	S.path_distance = math.min(S.path_distance + dt * (speed or MISSION.RUN_THROUGH_SPEED), _path_total)
	local position = MainPathQueries.position_from_distance(S.path_distance)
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
	if S.path_distance >= _path_total then
		_path_end_t = S.clock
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
				_bots_stuck[player] = { position = Vector3Box(position), t = S.clock }
			elseif S.clock - stuck.t > MISSION.BOT_BLOCKED_S then
				stuck.t = S.clock
				local target = MainPathQueries.position_from_distance(S.path_distance)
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
				if S.plan.after_end == "quit" then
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

	if _path_end_t and S.clock - _path_end_t >= MISSION.RUN_THROUGH_END_GRACE_S and not _has_open_objective() then
		_completion_requested = true
		_log("completing the mission (forced, run_through stalled)")
		game_mode:complete_game_mode()
	end
end

-- The opening's walk to its checkpoint: in an expedition the player picks up the nearest small Tech
-- Remnant first (extras.expedition_pickup); otherwise the protected players follow the main path,
-- in Havoc doing the objective work beside it. hold keeps the players where they are instead.
local function _walk_to_checkpoint(dt, unit, expedition, hold)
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
	if not _free_disabled_players() and not hold and (expedition or not _run_extras.step()) then
		_advance_path(dt, not expedition and MISSION.HAVOC_OPENING_SPEED)
		_teleport_blocked_bots()
	end
end

-- Opening smoke tests quit at a gameplay checkpoint. Nothing in this path pushes stalled
-- objectives, completes the game mode or writes a reward.
local function _run_opening(dt, elapsed)
	local manager = Managers.state.game_mode
	local expedition = S.plan.expedition_mission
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

	if manager:end_conditions_met() or elapsed >= S.plan.duration_s then
		if not expedition and S.path_distance then
			_log(string.format("Havoc path distance %.0f of %.0f", S.path_distance, _path_total))
		end
		local missing = expedition and "no Expedition loot collected" or "no Havoc objective cleared"
		_quit("failed: opening: " .. missing)
		return
	end
	if unit then
		_walk_to_checkpoint(dt, unit, expedition)
	end
end

-- expedition_loot: until duration_s the player picks up Tech Remnants as the opening does, walking
-- the main path only until the expedition counts the first (the team's small loot,
-- expedition_loot_handler.lua:356-408,480-482); then mission_end=complete extracts. Small loot is
-- stashed at once (base_expedition_template.lua:460-467), so the extraction's report carries it
-- (game_mode_expedition.lua:704-718). True while the loot phase holds the end back.
local function _run_expedition_loot(dt, elapsed)
	if _game_mode_name() ~= "expedition" then
		_quit("failed: expedition_loot: expected expedition")
		return true
	end
	local manager = Managers.state.game_mode
	if manager:end_conditions_met() then
		_quit("failed: expedition_loot: the mission ended before the extraction (" .. _mission_outcome .. ")")
		return true
	end
	local loot = manager:game_mode():get_loot_handler():collected_team_loot_by_type("small")
	if elapsed >= S.plan.duration_s then
		if loot == 0 then
			_quit(string.format("failed: expedition_loot: no loot picked up within %d s", S.plan.duration_s))
			return true
		end
		_log(
			string.format(
				"expedition loot before the extraction: pickups=%d team small loot=%d",
				_run_extras.loot_pickups(),
				loot
			)
		)
		return false
	end
	local unit = _local_player_unit()
	if unit then
		_walk_to_checkpoint(dt, unit, true, loot > 0)
	end
	return true
end

-- Game modes whose end conditions report a loss: GameModeCoopCompleteObjective (board, Havoc and
-- SoloPlay missions), GameModeSurvival (Mortis Trials) and GameModeExpedition. The prologue and the
-- training grounds only ever end as won (game_mode_prologue.lua:42-56,
-- game_mode_training_grounds.lua:57-86).
local LOSS_GAME_MODES = { coop_complete_objective = true, survival = true, expedition = true }

-- Lose the mission the way the level flow does (flow_callbacks.lua:1595-1597; the expedition fails
-- itself the same way, game_mode_expedition.lua:906,1560). The manager passes it on only on the
-- server (game_mode_manager.lua:420-424), and the mode's fail sets _failed
-- (game_mode_coop_complete_objective.lua:286-289, game_mode_survival.lua:428-431,
-- game_mode_expedition.lua:2035-2040). Its failure check returns _failed
-- (game_mode_coop_complete_objective.lua:230-262, game_mode_survival.lua:372-395,
-- game_mode_expedition.lua:812-835), so the running state ends as after a wipe:
-- about_to_fail_dead without a grace time (no player dead or disabled), then
-- _gamemode_complete("lost") with the fail outro and the outcome "lost"
-- (game_mode_coop_complete_objective.lua:97-148, game_mode_survival.lua:232-283,
-- game_mode_expedition.lua:633-689), which the manager hands to the mechanism and the session report
-- (game_mode_manager.lua:368-410). The reason stays nil, as in a wipe.
local function _lose_mission()
	local name = _game_mode_name()
	if not LOSS_GAME_MODES[name] then
		_quit("failed: mission_end=lose: game mode " .. tostring(name) .. " has no loss outcome")
		return
	end
	_completion_requested = true
	_log("losing the mission")
	Managers.state.game_mode:fail_game_mode()
end

local function _run_mission(dt)
	local elapsed = _mission_elapsed_s()
	if elapsed and S.plan.invulnerable and not _invulnerable_applied then
		_make_player_invulnerable()
	end
	if S.plan.horde_first_wave or S.plan.horde_waves then
		_run_horde(elapsed)
		return
	elseif not elapsed then
		return
	elseif S.plan.mission_end == "opening" then
		_run_opening(dt, elapsed)
		return
	end
	-- The outcome for the missions=N log, once evaluate_end_conditions set it
	-- (game_mode_manager.lua:385-390,437-443).
	local game_mode = Managers.state.game_mode
	if not _mission_outcome and game_mode:end_conditions_met() then
		_mission_outcome = tostring(game_mode:end_conditions_met_outcome())
		if _completion_requested and S.plan.mission_end == "lose" then
			_log("mission ended by the forced loss (" .. _mission_outcome .. ")")
		end
	end

	if S.plan.expedition_loot and not _completion_requested and _run_expedition_loot(dt, elapsed) then
		return
	elseif elapsed < S.plan.duration_s then
		return
	elseif S.plan.mission_end == "run_through" then
		-- Runs on after a forced completion to report its outcome.
		_run_through(dt)
		return
	elseif _completion_requested then
		return
	elseif S.plan.mission_end == "quit" then
		_quit("mission duration reached")
		return
	elseif S.plan.mission_end == "lose" then
		_lose_mission()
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
			S.plan
			and not S.finished
			and S.mission_start_t
			and not S.mission_ended
			and not S.hub_phase
			and self._gameplay_timer_registered
		then
			_run_mission(Managers.time:delta_time("gameplay"))
		end
	end)
end

-- missions=N: back in the hub after mission k < N, forgets the finished mission and starts the
-- next one from the hub as stop_at=hub_mission does; the hub checks ran on the first visit only.
local function _start_next_mission()
	S.mission_start_t, S.mission_ended, _completion_requested, _invulnerable_applied = nil, nil, nil, nil
	S.companion_reported = nil
	_mission_outcome, _flow_end_logged = nil, nil
	_run_extras.reset()
	S.objectives, _bots_stuck, _protected_units, _disables = {}, {}, {}, {}
	_run_through_t, S.path_distance, _path_total, _path_end_t = nil, nil, nil, nil
	_hub_return_menu_seen, _hub_return_reached, S.main_menu_since_t, S.last_menu_action_t = nil, nil, nil, nil
	_start_mission_from_hub()
end

local function _return_to_main_menu()
	if _main_menu_settled() then
		if not S.operative_reported then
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
	if S.in_game_score or _view_active("end_view") or not _menu_action_due() then
		return
	end

	-- Same call as the system menu's "Exit to main menu" (system_view_content_list.lua:410).
	S.last_menu_action_t = S.clock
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
		elseif S.missions_ended < S.plan.missions then
			if S.clock - _hub_return_t >= (S.plan.hub_wait_s or 0) then
				_start_next_mission()
			end
		else
			_quit("returned to the hub")
		end
		return
	elseif _game_mode_name() == "hub" and _local_player_unit() then
		_hub_return_reached, _hub_return_t = true, S.clock
		_log("hub reached")
		_cosmetic.log_weapons()
		_log(
			string.format(
				"mission %d of %d ended (%s)",
				S.missions_ended,
				S.plan.missions,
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
		S.main_menu_since_t = S.main_menu_since_t or S.clock
		if S.clock - S.main_menu_since_t >= HUB.RETURN_MENU_S then
			_quit(string.format("failed: main menu open for %d s, hub not reached", HUB.RETURN_MENU_S))
		end
		return
	end

	S.main_menu_since_t = nil
	-- Leave only from the finished mission itself, once the end-of-round screen is done: not while
	-- the game loads on (no game mode) or once it is on its way from the main menu to the hub.
	local game_mode_name = _game_mode_name()
	if
		_hub_return_menu_seen
		or game_mode_name == nil
		or NON_MISSION_GAME_MODES[game_mode_name]
		or S.in_game_score
		or _view_active("end_view")
		or not _menu_action_due()
	then
		return
	end

	S.last_menu_action_t = S.clock
	_log("exiting to the main menu")
	Managers.multiplayer_session:leave("exit_to_main_menu")
end

M.MISSION = MISSION
M.report_mission_companion = _report_mission_companion
M.mission_elapsed_s = _mission_elapsed_s
M.hook_objectives = _hook_objectives
M.hook_gameplay_run = _hook_gameplay_run
M.return_to_main_menu = _return_to_main_menu
M.return_to_hub = _return_to_hub

function M.init(run_state, modules)
	S = run_state
	NON_MISSION_GAME_MODES = modules.util.NON_MISSION_GAME_MODES
	_game_mode_name = modules.util.game_mode_name
	_local_player_unit = modules.util.local_player_unit
	_log = modules.util.log
	_quit = modules.util.quit
	_view_active = modules.util.view_active
	_main_menu_settled = modules.menu.main_menu_settled
	_menu_action_due = modules.menu.menu_action_due
	_report_operative = modules.menu.report_operative
	_start_state_report = modules.menu.start_state_report
	_state_report_done = modules.menu.state_report_done
	HUB = modules.hub.HUB
	_start_mission_from_hub = modules.hub.start_mission_from_hub
	_cosmetic = modules.cosmetics
	_run_extras = modules.extras
	_run_horde = modules.horde.run
end

return M
