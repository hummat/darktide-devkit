-- horde_first_wave and horde_waves: the Mortis Trial's waves.
--
-- A trial (GameModeSurvival) counts its waves from level flow events: hordes_mode_wave_start and
-- hordes_mode_wave_completed (flow_callbacks.lua:3612-3628) set the current wave and the completed
-- waves (game_mode_survival.lua:557-614,731-756). The first wave waits for the buff family choice
-- and the arena's start objective; later waves follow the timed pause objective
-- objective_psykhanium_void_inbetween_wave_<n> (psykhanium_objective_template.lua:195-210,
-- hordes_mode_settings.lua:37-50), so the autopilot sends no wave event. A completed wave gives the
-- human players a family boon outright after waves 1, 2, 4, 5, 7, 8 and 10 and a legendary boon
-- choice after 3, 6 and 9 (game_mode_survival.lua:693-729, hordes_mode_settings.lua:12-25,
-- mission_buffs_selector.lua:85-114,389-434), created in the same call that counts the wave.
local mod = get_mod("autopilot")

local M = {}
local S -- the run's shared state, set by M.init
-- Other modules' functions and constants, set by M.init.
local _game_mode_name, _local_player_unit, _log, _quit
local _run_extras

local walking, chose, entered, next_scan
-- horde_waves: the completed waves logged so far and the card chosen after each wave, by wave.
local waves_logged, chosen_after = 0, {}

function M.hook_horde_movement()
	mod:hook_require("scripts/extension_systems/input/human_unit_input", function(HumanUnitInput)
		mod:hook(HumanUnitInput, "get", function(original, self, action)
			if walking and not S.finished and action == "move" and self._player == Managers.player:local_player(1) then
				return Vector3(0, 1, 0)
			end
			return original(self, action)
		end)
	end)
end

-- The choice the card UI (ConstantElementMissionBuffs) shows the local player while its first card
-- can be pressed, or nil. The element's context has the cards as buffs ({ buff_name }), is_choice
-- for more than one card, is_buff_family for a family choice and wave_num, the completed wave
-- after which the game offered it (0 before the first wave) (constant_element_mission_buffs.lua:
-- 867-960, mission_buffs_ui_manager.lua:96-104,139-160). A choice left open runs out and the
-- element picks a random card (_force_choice_resolution :997-1003).
local function open_choice(cards)
	local context = cards and cards._context
	local widget = cards and cards._buff_widgets and cards._buff_widgets[1]
	if
		context
		and context.is_choice
		and not context.buff_chosen
		and cards:using_input()
		and widget
		and not widget.content.hotspot.disabled
	then
		return context
	end
end

-- The arena: walks the player from the trial's entry until the level reports the island entered,
-- then assists the waves with kill_enemies, uses the start objective before the first wave and,
-- with hold_zones, holds the player in an active capture zone.
local function play_arena(mode, wave, island, cards, hold_zones)
	if not island then
		if not (cards and cards:using_input()) and not Managers.state.cinematic:is_playing() then
			walking = true
		end
		return
	end
	if not entered then
		entered = true
		_log("horde: entered island " .. island)
	end
	local unit = _local_player_unit()
	if not unit then
		return
	end
	local system = Managers.state.extension:system("mission_objective_system")
	-- The void and rooftops zone objectives (objective_psykhanium_void_zone_0<n>,
	-- objective_psykhanium_rooftops_zone_0<n>, psykhanium_objective_template.lua:283-305) are zone
	-- objectives the level flow starts; their capture zone counts the players inside.
	if hold_zones then
		for objective in pairs(system:active_objectives()) do
			if _run_extras.hold_capture_zone(objective) then
				break
			end
		end
	end
	if mode:is_wave_in_progress() and (not next_scan or S.clock >= next_scan) then
		next_scan = S.clock + 1
		_run_extras.kill_enemies(unit, Unit.world_position(unit, 1))
	elseif wave == 0 then
		-- The arena shows a separate start objective after the portal. The flow may
		-- scope it to a level group, so look it up among the active objectives.
		for objective in pairs(system:active_objectives()) do
			if objective:name() == "objective_psykhanium_start_waves" then
				_run_extras.step(objective)
				break
			end
		end
	end
end

-- Choose through the real card UI and wait for the host to register that family.
-- Never send a ready/portal/wave event: the level owns the transition and wave count.
local function run_first_wave(elapsed, mode, wave, player, cards)
	local context = not chose and wave == 0 and open_choice(cards)
	if context and context.is_buff_family then
		chose = context.buffs[1].buff_name
		_log(string.format("horde: chose %s from %d buff families", chose, #context.buffs))
		cards:_handle_choice_resolution(1, false)
	end

	local family = chose and mode._mission_buffs_manager:get_buff_family_selected_by_player(player)
	local island = mode._current_island
	if family == chose and family and island and mode:get_total_waves_completed() >= 1 then
		_quit("Mortis Trial first wave completed")
	elseif elapsed and elapsed >= S.plan.duration_s then
		local missing = not family and "buff family not selected"
			or not island and "arena not entered"
			or wave == 0 and "first wave not started"
			or "first wave not completed"
		_quit("failed: horde_first_wave: " .. missing)
	else
		play_arena(mode, wave, island, cards, false)
	end
end

-- Presses the first card of every choice the game offers, as a click on it does
-- (_cb_on_buff_clicked constant_element_mission_buffs.lua:301-305, _handle_choice_resolution
-- :1018-1047). Its event_surival_mode_buff_choice makes the host resolve the player's current
-- choice and give the chosen boon or family (horde_mission_buffs_manager.lua:554-566,
-- mission_buffs_selector.lua:870-887). The only choices a trial offers after a wave are the
-- legendary ones (game_mode_survival.lua:693-711); a family choice is the first wave's.
local function run_waves(elapsed, mode, wave, player, cards)
	local target = S.plan.horde_waves
	local manager = mode._mission_buffs_manager
	-- MissionBuffsHandler: the player's boon counts and open choice (mission_buffs_handler.lua:
	-- 38-40,70-72; mission_buffs_persistent_data.lua:84-96,372-376).
	local handler = manager._mission_buffs_handler
	local context = open_choice(cards)
	if context then
		local buff, after = context.buffs[1].buff_name, context.wave_num or 0
		if after == 0 then
			chose = buff
			_log(string.format("horde: chose %s from %d buff families", buff, #context.buffs))
		else
			chosen_after[after] = buff
			local kind = context.is_buff_family and "buff families" or "legendary boons"
			_log(string.format("horde: chose %s from %d %s after wave %d", buff, #context.buffs, kind, after))
		end
		cards:_handle_choice_resolution(1, false)
	end

	local done = mode:get_total_waves_completed()
	while waves_logged < done do
		waves_logged = waves_logged + 1
		local family_boons, legendary_boons = handler:get_num_buffs_given_to_player(player)
		_log(
			string.format(
				"horde: wave %d completed (player boons family=%d legendary=%d)",
				waves_logged,
				family_boons,
				legendary_boons
			)
		)
	end

	-- The choice offered after the target wave is registered once the host has no open choice for
	-- the player and, if the autopilot chose, saved the chosen boon (mission_buffs_persistent_data.lua:
	-- 360-370).
	local chosen = chosen_after[target]
	local registered = not handler:get_current_choice_for_player(player)
		and (not chosen or manager:does_player_have_buff_saved(player, chosen))
	local island = mode._current_island
	if done >= target and registered then
		_quit(string.format("Mortis Trial wave %d completed", target))
	elseif elapsed and elapsed >= S.plan.duration_s then
		local missing = not manager:get_buff_family_selected_by_player(player) and "buff family not selected"
			or not island and "arena not entered"
			or done < target and string.format("%d of %d waves completed (current wave %d)", done, target, wave)
			or string.format("choice after wave %d not registered", target)
		_quit("failed: horde_waves: " .. missing)
	else
		play_arena(mode, wave, island, cards, true)
	end
end

function M.run(elapsed)
	walking = false
	local key = S.plan.horde_first_wave and "horde_first_wave" or "horde_waves"
	if _game_mode_name() ~= "survival" then
		_quit("failed: " .. key .. ": expected survival")
		return
	end
	local mode = Managers.state.game_mode:game_mode()
	local wave = mode:get_current_wave()
	local player = Managers.player:local_player(1)
	local elements = Managers.ui._ui_constant_elements
	local cards = elements and elements:element("ConstantElementMissionBuffs")
	if S.plan.horde_first_wave then
		run_first_wave(elapsed, mode, wave, player, cards)
	else
		run_waves(elapsed, mode, wave, player, cards)
	end
end

-- The mission ended (GameplayStateRun exited) before the run's proof.
function M.mission_ended()
	if S.plan.horde_first_wave then
		_quit("failed: horde_first_wave: mission ended before first-wave proof")
	else
		_quit(
			string.format("failed: horde_waves: mission ended after %d of %d waves", waves_logged, S.plan.horde_waves)
		)
	end
end

function M.init(run_state, modules)
	S = run_state
	_game_mode_name = modules.util.game_mode_name
	_local_player_unit = modules.util.local_player_unit
	_log = modules.util.log
	_quit = modules.util.quit
	_run_extras = modules.extras
end

return M
