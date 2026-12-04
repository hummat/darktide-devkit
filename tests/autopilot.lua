-- Run from the repository root: luajit tests/autopilot.lua.
-- Mocks only the engine, manager and DMF members the mod calls; each was checked against the
-- decompiled game source (UIManager.view_active/view_instance ui_manager.lua:651,679,
-- StateTitle.state state_title.lua:121, GameModeManager.complete_game_mode game_mode_manager.lua:425,
-- MultiplayerSessionManager.leave multiplayer_session_manager.lua:98).
local SCRIPT = "mods/autopilot/scripts/mods/autopilot/autopilot.lua"
local PLAN_PATH = "./devkit_autopilot.txt"
local failures = 0
local function check(condition, message)
	if not condition then failures = failures + 1; io.stderr:write("FAIL ", message, "\n") end
end

local files, echoes, quits, events, leaves, views
local title_state, game_mode_name, player_unit, completions, solo_play_starts, solo_play_loaded

local function has_echo(text)
	for _, line in ipairs(echoes) do
		if line:find(text, 1, true) then return true end
	end
	return false
end

local function count(list, value)
	local n = 0
	for _, entry in ipairs(list) do
		if entry == value then n = n + 1 end
	end
	return n
end

local mod = { echo = function(_, message) echoes[#echoes + 1] = message end }
local solo_play = { start_game = function() solo_play_starts = solo_play_starts + 1 end }
get_mod = function(name)
	if name == "autopilot" then return mod end
	return name == "SoloPlay" and solo_play_loaded and solo_play or nil
end
Mods = { lua = {
	io = { open = function(path)
		local text = files[path]
		return text and { read = function() return text end, close = function() end }
	end },
	os = { remove = function(path) files[path] = nil end },
} }
Application = { quit = function() quits = quits + 1 end }
Unit = { alive = function(unit) return unit ~= nil end }
ScriptUnit = { has_extension = function() return { set_invulnerable = function() end } end }
Managers = {
	ui = {
		view_active = function(_, name) return views[name] == true end,
		view_instance = function(_, name)
			return name == "title_view" and { _parent = { state = function() return title_state end } } or nil
		end,
	},
	event = { trigger = function(_, name) events[#events + 1] = name end },
	player = { local_player = function() return { player_unit = player_unit } end },
	state = { game_mode = {
		game_mode_name = function() return game_mode_name end,
		complete_game_mode = function() completions = completions + 1 end,
	} },
	multiplayer_session = { leave = function(_, reason) leaves[#leaves + 1] = reason end },
}

local function load(plan_text)
	files = { [PLAN_PATH] = plan_text }
	echoes, quits, events, leaves, views = {}, 0, {}, {}, {}
	title_state, game_mode_name, player_unit = nil, nil, nil
	completions, solo_play_starts, solo_play_loaded = 0, 0, true
	for key in pairs(mod) do
		if key ~= "echo" then mod[key] = nil end
	end
	dofile(SCRIPT)
end

local function run(seconds)
	for _ = 1, seconds do mod.update(1) end
end

-- No plan: inert.
load(nil)
run(2000)
check(quits == 0 and #echoes == 0 and #events == 0, "acted without a plan")
check(not mod.is_active() and mod.plan_value("timeout_s") == nil, "active without a plan")

-- Plan parsing: defaults, invalid values fall back, unknown keys kept raw, file deleted.
load("timeout_s=abc\nstop_at=nowhere\nmission_end=complete\nscenarios=a,b\n")
check(files[PLAN_PATH] == nil, "plan file not deleted")
check(has_echo("autopilot: invalid timeout_s 'abc', using 1200"), "invalid number not reported")
check(has_echo("autopilot: invalid stop_at 'nowhere', using mission"), "invalid choice not reported")
check(has_echo("autopilot: plan loaded (timeout_s=1200, stop_at=mission, duration_s=600, "
	.. "mission_end=complete, after_end=quit, invulnerable=false)"), "plan loaded line wrong")
check(mod.is_active() and mod.plan_value("scenarios") == "a,b", "unknown key not preserved")
check(mod.plan_value("timeout_s") == "abc" and mod.mission_elapsed_s() == nil, "raw value or elapsed wrong")

-- Title: continue only while StateTitle is idle, never after StateTitle exited.
load("timeout_s=1000")
views.title_view, title_state = true, "signing_in"
run(30)
check(#events == 0, "continued while signing in")
title_state = "idle"
run(1)
check(count(events, "event_state_title_continue") == 1, "no continue from idle title")
run(9)
check(#events == 1, "continue retried before MENU_RETRY_S")
mod.on_game_state_changed("exit", "StateTitle")
run(30)
check(#events == 1, "read the destroyed StateTitle")

-- stop_at=main_menu: quit after the main menu settles, never start SoloPlay.
load("stop_at=main_menu")
views.main_menu_view = true
run(5)
check(quits == 0, "quit before the main menu settled")
run(1)
check(quits == 1 and solo_play_starts == 0, "stop_at=main_menu did not quit cleanly")
check(has_echo("autopilot: quitting (reached main menu)") and not mod.is_active(), "wrong quit reason")
run(100)
check(quits == 1, "quit twice")

-- Missing SoloPlay ends the run instead of waiting for the timeout.
load("timeout_s=1000")
solo_play_loaded, views.main_menu_view = false, true
run(6)
check(quits == 1 and has_echo("autopilot: quitting (SoloPlay is not loaded)"), "missing SoloPlay not reported")

-- mission_end=complete, after_end=main_menu.
load("duration_s=30\nmission_end=complete\nafter_end=main_menu\ntimeout_s=1000")
views.main_menu_view = true
run(6)
check(solo_play_starts == 1, "SoloPlay mission not started")
views.main_menu_view, game_mode_name, player_unit = false, "coop_complete_objective", {}
run(1)
check(has_echo("autopilot: mission started"), "mission start not detected")
run(25)
check(mod.mission_elapsed_s() == 5, "mission_elapsed_s not counted from settle")
run(24)
check(completions == 0, "completed before duration")
run(1)
check(completions == 1 and has_echo("autopilot: completing the mission"), "mission not completed at duration")
run(60)
check(completions == 1 and quits == 0, "completed twice or quit early")
mod.on_game_state_changed("exit", "GameplayStateRun")
check(has_echo("autopilot: mission ended") and quits == 0, "after_end=main_menu quit at mission end")
check(mod.mission_elapsed_s() == nil, "elapsed reported after mission end")
mod.on_game_state_changed("enter", "StateGameScore")
views.end_view, game_mode_name, player_unit = true, nil, nil
run(60)
check(#leaves == 0, "left during the end-of-round screen")
mod.on_game_state_changed("exit", "StateGameScore")
views.end_view = false
run(1)
check(count(leaves, "exit_to_main_menu") == 1, "no exit to main menu after the score screen")
run(9)
check(#leaves == 1, "exit retried before MENU_RETRY_S")
run(1)
check(#leaves == 2, "exit not retried")
views.main_menu_view = true
run(5)
check(quits == 0, "quit before the main menu settled")
run(1)
check(quits == 1 and has_echo("autopilot: quitting (returned to main menu)"), "did not quit at the main menu")
check(solo_play_starts == 1 and #leaves == 2, "restarted SoloPlay or left again at the main menu")

-- Timeout quits from any state.
load("timeout_s=50")
run(49)
check(quits == 0, "quit before timeout")
run(1)
check(quits == 1 and has_echo("autopilot: quitting (timeout)"), "timeout did not quit")

if failures > 0 then os.exit(1) end
print("autopilot: ok")
