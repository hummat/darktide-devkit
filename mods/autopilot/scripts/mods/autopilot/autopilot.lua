-- Unattended run driven by a plan file. tools/autopilot.sh writes the plan into the game's
-- working directory and launches the game. Without that file this mod does nothing. The plan is
-- deleted as soon as it is read, so a later manual launch never repeats the run.
local mod = get_mod("autopilot")

local PLAN_PATH = "./devkit_autopilot.txt"
local MENU_RETRY_S = 10 -- between menu actions that did not move the game on
local MAIN_MENU_SETTLE_S = 5 -- the selected character loads after main_menu_view opens
local MISSION_SETTLE_S = 20 -- bots spawn and the level streams in after the player unit
local NON_MISSION_GAME_MODES = { hub = true, prologue_hub = true, shooting_range = true }
local PLAN_KEYS = { "timeout_s", "stop_at", "duration_s", "mission_end", "after_end", "invulnerable" }
local PLAN_DEFAULTS = {
	timeout_s = 1200,
	stop_at = "mission",
	duration_s = 600,
	mission_end = "quit",
	after_end = "quit",
	invulnerable = false,
}
local PLAN_CHOICES = {
	stop_at = { main_menu = true, mission = true },
	mission_end = { quit = true, complete = true },
	after_end = { quit = true, main_menu = true },
}

local _raw_plan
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

local function _log(message)
	mod:echo("autopilot: " .. message)
end

-- Returns the parsed value, or nil when the text is not valid for the key.
local function _parse_value(key, text)
	local default = PLAN_DEFAULTS[key]
	if type(default) == "number" then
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

local function _in_mission()
	local game_mode_manager = Managers.state and Managers.state.game_mode
	local game_mode_name = game_mode_manager and game_mode_manager:game_mode_name()

	return game_mode_name ~= nil and not NON_MISSION_GAME_MODES[game_mode_name] and _local_player_unit() ~= nil
end

-- True once main_menu_view has been open for MAIN_MENU_SETTLE_S.
local function _main_menu_settled()
	if not _view_active("main_menu_view") then
		_main_menu_since_t = nil
		return false
	end

	_main_menu_since_t = _main_menu_since_t or _clock
	return _clock - _main_menu_since_t >= MAIN_MENU_SETTLE_S
end

local function _menu_action_due()
	return not _last_menu_action_t or _clock - _last_menu_action_t >= MENU_RETRY_S
end

local function _drive_menus()
	if _view_active("title_view") then
		if not _menu_action_due() or _title_state() ~= "idle" then
			return
		end

		_last_menu_action_t = _clock
		_log("continuing past the title screen")
		Managers.event:trigger("event_state_title_continue")
	elseif _main_menu_settled() then
		if _plan.stop_at == "main_menu" then
			_log("reached the main menu")
			_quit("reached main menu")
			return
		end
		if not _menu_action_due() then
			return
		end

		_last_menu_action_t = _clock
		local solo_play = get_mod("SoloPlay")
		if not (solo_play and solo_play.start_game) then
			_quit("SoloPlay is not loaded")
			return
		end

		_log("starting the SoloPlay mission from the main menu")
		solo_play.start_game("normal")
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

local function _mission_elapsed_s()
	if not _mission_start_t or _mission_ended then
		return nil
	end

	local elapsed = _clock - _mission_start_t - MISSION_SETTLE_S
	return elapsed >= 0 and elapsed or nil
end

local function _run_mission()
	local elapsed = _mission_elapsed_s()
	if not elapsed then
		return
	end

	if _plan.invulnerable and not _invulnerable_applied then
		_make_player_invulnerable()
	end

	if elapsed < _plan.duration_s or _completion_requested then
		return
	end

	if _plan.mission_end == "quit" then
		_quit("mission duration reached")
		return
	end

	-- Win the mission the way the level flow does (scripts/script_flow_nodes/flow_callbacks.lua:1570).
	-- GameModeCoopCompleteObjective.complete only sets _completed (game_mode_coop_complete_objective.lua:272-275);
	-- the next evaluate_end_conditions turns that into _gamemode_complete("won") (:106-107). The reason is
	-- only logged, so nil matches the game's own callers (game_mode_manager_testify.lua:5). The manager
	-- ignores the call off the server (game_mode_manager.lua:425-428); SoloPlay hosts the mission locally.
	_completion_requested = true
	_log("completing the mission")
	Managers.state.game_mode:complete_game_mode()
end

local function _return_to_main_menu()
	if _main_menu_settled() then
		_log("reached the main menu")
		_quit("returned to main menu")
		return
	end

	-- Leave only once the end-of-round screen is done; StateGameScore then moves on by itself
	-- (state_game_score.lua:84-103, mechanism_adventure.lua:348-362).
	if _in_game_score or _view_active("end_view") or _view_active("main_menu_view") or not _menu_action_due() then
		return
	end

	-- Same call as the system menu's "Exit to main menu" (system_view_content_list.lua:410).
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
	elseif _mission_ended then
		_return_to_main_menu()
	elseif _mission_start_t then
		_run_mission()
	elseif _in_mission() then
		_mission_start_t = _clock
		_log("mission started")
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

	if not _plan or _finished or _mission_ended or not _mission_start_t then
		return
	end

	if status == "exit" and state == "GameplayStateRun" then
		_mission_ended = true
		_log("mission ended")
		if _plan.after_end == "quit" then
			_quit("mission ended")
		else
			-- Give the game MENU_RETRY_S to enter StateGameScore before the first leave.
			_last_menu_action_t = _clock
			_main_menu_since_t = nil
		end
	end
end

_raw_plan, _plan = _read_plan()
if _plan then
	local parts = {}
	for i, key in ipairs(PLAN_KEYS) do
		parts[i] = key .. "=" .. tostring(_plan[key])
	end
	_log("plan loaded (" .. table.concat(parts, ", ") .. ")")
end
