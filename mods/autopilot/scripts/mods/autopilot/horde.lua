-- horde_first_wave: the Mortis Trial's first wave.
local mod = get_mod("autopilot")

local M = {}
local S -- the run's shared state, set by M.init
-- Other modules' functions and constants, set by M.init.
local _game_mode_name, _local_player_unit, _log, _quit
local _run_extras

local walking, chose, entered, next_scan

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

-- Choose through the real card UI and wait for the host to register that family.
-- Never send a ready/portal/wave event: the level owns the transition and wave count.
function M.run_first_wave(elapsed)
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
	elseif elapsed and elapsed >= S.plan.duration_s then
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
		if unit and mode:is_wave_in_progress() and (not next_scan or S.clock >= next_scan) then
			next_scan = S.clock + 1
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

function M.init(run_state, modules)
	S = run_state
	_game_mode_name = modules.util.game_mode_name
	_local_player_unit = modules.util.local_player_unit
	_log = modules.util.log
	_quit = modules.util.quit
	_run_extras = modules.extras
end

return M
