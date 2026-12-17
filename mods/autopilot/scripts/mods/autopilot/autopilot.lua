-- Unattended run driven by a plan file. tools/autopilot.sh writes the plan into the game's
-- working directory and launches the game. Without that file this mod does nothing. The plan is
-- deleted as soon as it is read, so a later manual launch never repeats the run.
local mod = get_mod("autopilot")

-- The feature modules next to this file, loaded and then wired in this order. DMF's io_dofile runs a
-- file in a pcall and returns its result, or reports the error with mod:error and returns false
-- (dmf/scripts/mods/dmf/modules/core/io.lua, handle_io).
local MODULES =
	{ "util", "plan", "menu", "shop", "hub", "cosmetics", "penances", "board", "mission", "extras", "horde" }

-- The run's state that several modules read and write, as S.<name> at call time. State only one
-- module uses stays in that module.
local S = {
	-- Both stay nil without a plan file; no step runs then, so the steps read them as tables.
	---@type table
	raw_plan = nil,
	---@type table
	plan = nil,
	clock = 0,
	last_menu_action_t = nil,
	main_menu_since_t = nil,
	mission_start_t = nil,
	mission_ended = nil,
	in_game_score = nil,
	finished = nil,
	state_title_exited = nil,
	-- Main menu operative: reported once per settled main menu.
	operative_reported = nil,
	-- Wallet and gear read at each settled main menu: { started_t, wallets, wallet_error, gear, logged }
	state_report = nil,
	-- buy_offer: { state = "pending"|"bought"|"failed", text, items, item, reason, logged }
	purchase = nil,
	-- equip_bought: { state = "pending"|"equipped"|"failed", slot, gear_id, master_id, reason, logged }
	equip = nil,
	-- craft: { index, item, op = { state = "pending"|"done"|"failed", args, before, after, item, reason },
	-- failure, finished }; index is the plan's current operation, item the bought item as it is now.
	craft = nil,
	-- buy_blessing: { state = "pending"|"bought"|"failed", text, reason, failure, logged }
	blessing = nil,
	objectives = {}, -- { objective, system, started_t, pushed_t, finish_sent }, oldest first
	companion_reported = nil, -- the mission's companion line was echoed, or the player has no companion spawner
	missions_ended = 0, -- missions that ended this run (missions=N plays N from the hub)
	plan_refusal = nil, -- a plan the mod cannot run; the first update quits with it
	account_key = nil, -- the first plan key in ACCOUNT_KEYS the plan sets
	path_distance = nil, -- mission_end=run_through: how far along the main path the player was moved
	-- stop_at=hub|hub_mission: nil, "launching", "in_hub", "leaving", "board"; hub_mission clears it
	-- once the SoloPlay mission is started from the hub.
	hub_phase = nil,
	-- create_operative: nil, then "class_selection", "ownership", "appearance", "upload", "leaving", "done"
	create_step = nil,
}

local modules = {}
for _, name in ipairs(MODULES) do
	modules[name] = mod:io_dofile("autopilot/scripts/mods/autopilot/" .. name)
		or error("autopilot: module " .. name .. " did not load")
end
for _, name in ipairs(MODULES) do
	modules[name].init(S, modules)
end

local _log, _quit, _in_mission = modules.util.log, modules.util.quit, modules.util.in_mission
local _drive_menus, _run_create = modules.menu.drive_menus, modules.menu.run_create
local _report_mission_loadout = modules.shop.report_mission_loadout
local HUB, _run_hub, _report_mission_talents = modules.hub.HUB, modules.hub.run_hub, modules.hub.report_mission_talents
local mission = modules.mission
local MISSION, _mission_elapsed_s, _report_mission_companion =
	mission.MISSION, mission.mission_elapsed_s, mission.report_mission_companion
local _return_to_main_menu, _return_to_hub = mission.return_to_main_menu, mission.return_to_hub

function mod.is_active()
	return S.plan ~= nil and not S.finished
end

function mod.plan_value(key)
	return S.raw_plan and S.raw_plan[key]
end

function mod.mission_elapsed_s()
	return _mission_elapsed_s()
end

function mod.update(dt)
	if not S.plan or S.finished then
		return
	end

	S.clock = S.clock + dt
	if S.clock >= S.plan.timeout_s then
		_quit("timeout")
	elseif S.plan_refusal then
		_quit("failed: " .. S.plan_refusal)
	elseif S.account_key and not rawget(_G, "FULLSOLO_OFFLINE") then
		_quit("failed: " .. S.account_key .. " needs FullSoloOffline (it changes the account)")
	elseif S.mission_ended and S.plan.after_end == "hub" then
		_return_to_hub()
	elseif S.mission_ended or S.hub_phase == "leaving" then
		_return_to_main_menu()
	elseif S.hub_phase then
		_run_hub()
	elseif S.create_step and S.create_step ~= "done" then
		_run_create()
	elseif S.mission_start_t then
		if not S.companion_reported then
			_report_mission_companion()
		end
		-- the mission runs in the GameplayStateRun.update hook
	elseif _in_mission() then
		S.mission_start_t = S.clock
		_log("mission started")
		_report_mission_loadout()
		_report_mission_talents()
	else
		_drive_menus()
	end
end

function mod.on_game_state_changed(status, state)
	if state == "StateTitle" then
		S.state_title_exited = status == "exit"
	elseif state == "StateGameScore" then
		S.in_game_score = status == "enter"
	end

	-- The created operative is selected and the game leaves the main menu by itself, to the hub
	-- through find_available_session (state_main_menu.lua:493-498, :567-580): stop_at=main_menu ends
	-- here, hub and hub_mission run the hub checks as after the Play button. With backend answers
	-- that resolve at once StateMainMenu can leave in the update that took the upload result
	-- (:537-580), before _run_create saw it, so the upload step is read here first.
	if
		S.plan
		and not S.finished
		and status == "exit"
		and state == "StateMainMenu"
		and (S.create_step == "upload" or S.create_step == "leaving")
	then
		if S.create_step == "upload" then
			_run_create()
		end
		if S.create_step ~= "leaving" then
			return
		end

		S.create_step = "done"
		if S.plan.stop_at == "main_menu" then
			_quit("operative created")
		else
			S.hub_phase = "launching"
			_log("continuing to the hub")
		end
		return
	end

	-- Between the main menu and the end of the hub checks only loading and gameplay states belong
	-- to the run; anything else (StateError, a fall back to StateMainMenu) ends it.
	if S.plan and not S.finished and (S.hub_phase == "launching" or S.hub_phase == "in_hub") then
		if status == "enter" and not HUB.PATH_STATES[state] and not state:find("^Gameplay") then
			_log("hub run entered " .. state)
			_quit("failed: hub run left the path (" .. state .. ")")
		end
		return
	end

	if not S.plan or S.finished or S.mission_ended or not S.mission_start_t then
		return
	end

	if status == "exit" and state == "GameplayStateRun" then
		if S.plan.horde_first_wave or S.plan.horde_waves then
			modules.horde.mission_ended()
			return
		elseif S.plan.mission_end == "opening" then
			_quit("failed: opening: mission ended before the checkpoint")
			return
		end
		S.mission_ended = true
		S.missions_ended = S.missions_ended + 1
		_log("mission ended")
		if S.plan.after_end == "quit" then
			_quit("mission ended")
		else
			-- Give the game MENU.RETRY_S to enter StateGameScore before the first leave.
			S.last_menu_action_t = S.clock
			S.main_menu_since_t = nil
		end
	end
end

S.raw_plan, S.plan = modules.plan.read_plan()
if S.plan then
	modules.plan.check_plan()
	if S.plan.stop_at == "mission" or S.plan.stop_at == "hub_mission" then
		mod:hook_require(MISSION.GAMEPLAY_STATE_RUN_PATH, mission.hook_gameplay_run)
		if S.plan.horde_first_wave or S.plan.horde_waves then
			modules.horde.hook_horde_movement()
		elseif S.plan.mission_end == "run_through" or (S.plan.mission_end == "opening" and S.plan.havoc_mission) then
			mod:hook_require(MISSION.OBJECTIVE_SYSTEM_PATH, mission.hook_objectives)
		end
	end
end
