-- The mission: its end actions, the run-through and its work beside the path, and after_end. The mocks are in
-- autopilot_helper.lua.
-- luacheck: globals CLASS HEALTH_ALIVE Vector3 Vector3Box package
describe("autopilot", function()
	local ap = dofile("tests/autopilot_helper.lua")
	local new_interactee, new_pickup_system, new_bot, teleports_to, has_echo, count, echo_index, mod =
		ap.new_interactee,
		ap.new_pickup_system,
		ap.new_bot,
		ap.teleports_to,
		ap.has_echo,
		ap.count,
		ap.echo_index,
		ap.mod
	local load, run = ap.load, ap.run
	it("runs mission work only in the gameplay state's update", function()
		load("duration_s=30\nmission_end=run_through\ntimeout_s=2000")
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = false, "coop_complete_objective", {}
		run(1)
		for _ = 1, 60 do
			mod.update(1)
		end
		assert.is_true(#ap.teleports == 0 and ap.unkillable == nil, "mission work ran in DMF's update event")
		ap.gameplay_run.update({ _gameplay_timer_registered = false })
		assert.is_true(#ap.teleports == 0, "mission work ran before the gameplay timer was registered")
		run(1)
		assert.is_true(#ap.teleports == 1 and ap.unkillable == true, "mission work did not run in the gameplay update")
	end)

	-- mission_end=complete, after_end=main_menu.
	it("mission_end=complete with after_end=main_menu", function()
		load("duration_s=30\nmission_end=complete\nafter_end=main_menu\ntimeout_s=1000")
		ap.views.main_menu_view = true
		run(6)
		assert.is_true(
			ap.solo_play_starts == 1
				and ap.scene.solo_modes[1] == "normal"
				and has_echo("autopilot: starting the SoloPlay mission from the main menu"),
			"SoloPlay mission not started"
		)
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = false, "coop_complete_objective", {}
		run(1)
		assert.is_true(has_echo("autopilot: mission started"), "mission start not detected")
		run(25)
		assert.is_true(mod.mission_elapsed_s() == 5, "mission_elapsed_s not counted from settle")
		run(24)
		assert.is_true(ap.completions == 0, "completed before duration")
		run(1)
		assert.is_true(
			ap.completions == 1 and has_echo("autopilot: completing the mission"),
			"mission not completed at duration"
		)
		run(60)
		assert.is_true(ap.completions == 1 and ap.quits == 0, "completed twice or quit early")
		mod.on_game_state_changed("exit", "GameplayStateRun")
		assert.is_true(
			has_echo("autopilot: mission ended") and ap.quits == 0,
			"after_end=main_menu quit at mission end"
		)
		assert.is_true(mod.mission_elapsed_s() == nil, "elapsed reported after mission end")
		mod.on_game_state_changed("enter", "StateGameScore")
		ap.views.end_view, ap.game_mode_name, ap.player_unit = true, nil, nil
		run(60)
		assert.is_true(#ap.leaves == 0, "left during the end-of-round screen")
		mod.on_game_state_changed("exit", "StateGameScore")
		ap.views.end_view = false
		run(1)
		assert.is_true(count(ap.leaves, "exit_to_main_menu") == 1, "no exit to main menu after the score screen")
		run(9)
		assert.is_true(#ap.leaves == 1, "exit retried before MENU_RETRY_S")
		run(1)
		assert.is_true(#ap.leaves == 2, "exit not retried")
		ap.views.main_menu_view = true
		run(5)
		assert.is_true(ap.quits == 0, "quit before the main menu settled")
		run(1)
		assert.is_true(
			ap.quits == 1 and has_echo("autopilot: quitting (returned to main menu)"),
			"did not quit at the main menu"
		)
		assert.is_true(
			ap.solo_play_starts == 1 and #ap.leaves == 2,
			"restarted SoloPlay or left again at the main menu"
		)
	end)

	-- mission_end=run_through, the level flow ends the mission: teleports along the main path from
	-- duration_s on, logs objectives, never completes the mission itself.
	it("mission_end=run_through follows the main path until the level flow ends the mission", function()
		load("duration_s=30\nmission_end=run_through\ntimeout_s=2000")
		ap.objective_system.definitions = { goal_a = {} }
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = false, "coop_complete_objective", {}
		run(1)
		ap.objective_system:start_mission_objective("goal_a")
		assert.is_true(has_echo("autopilot: objective started goal_a"), "objective start not logged")
		ap.objective_system:end_mission_objective("goal_a", 0)
		assert.is_true(has_echo("autopilot: objective ended goal_a (flow)"), "flow objective end not logged")
		run(49)
		assert.is_true(#ap.teleports == 0 and ap.unkillable == nil, "ran through before duration")
		ap.bots[1] = new_bot()
		run(1)
		assert.is_true(
			ap.unkillable == true and has_echo("autopilot: player is invulnerable and unkillable"),
			"player not made unkillable"
		)
		assert.is_true(
			ap.protected[ap.bots[1].player_unit] == 1 and has_echo("autopilot: bot is invulnerable and unkillable"),
			"bot not made invulnerable and unkillable"
		)
		assert.is_true(#ap.teleports == 1 and ap.teleports[1] == 2, "first teleport not 2 units along the path")
		run(20)
		assert.is_true(#ap.teleports == 21 and ap.teleports[21] == 42, "path not advanced at 2 units per second")
		ap.bots[2] = new_bot()
		run(1)
		assert.is_true(
			ap.protected[ap.bots[2].player_unit] == 1
				and ap.protected[ap.bots[1].player_unit] == 1
				and ap.protected[ap.player_unit] == 1,
			"spawned bot not protected, or a unit protected twice"
		)
		assert.is_true(#ap.teleports == 22, "path not advanced")
		-- Pounced: the live pouncer is killed, the run holds and the bots come to the player once.
		local pouncer = {}
		HEALTH_ALIVE[pouncer] = true
		ap.char_states[ap.player_unit], ap.disabling[ap.player_unit] = "pounced", pouncer
		run(1)
		assert.is_true(
			#ap.kills == 1
				and ap.kills[1].unit == pouncer
				and ap.kills[1].profile == "default_profile"
				and ap.kills[1].kind == "instakill"
				and has_echo("autopilot: killing the enemy holding the player"),
			"disabling enemy not killed"
		)
		assert.is_true(
			has_echo("autopilot: player disabled (pounced)")
				and has_echo("autopilot: teleporting bots to the disabled player")
				and teleports_to(ap.player_unit) == 2,
			"bots not brought to the disabled player"
		)
		HEALTH_ALIVE[pouncer] = nil
		run(5)
		assert.is_true(
			#ap.teleports == 22
				and #ap.kills == 1
				and teleports_to(ap.player_unit) == 2
				and not ap.assisted[ap.player_unit]
				and count(ap.echoes, "autopilot: player disabled (pounced)") == 1,
			"advanced, forced a rescue or repeated during one disable"
		)
		ap.char_states[ap.player_unit], ap.disabling[ap.player_unit] = nil, nil
		run(1)
		assert.is_true(#ap.teleports == 23, "path not resumed after the disable")
		-- Netted: the rescue is forced once, the run holds, the player itself is never attacked.
		HEALTH_ALIVE[ap.player_unit] = true
		ap.char_states[ap.player_unit], ap.disabling[ap.player_unit] = "netted", ap.player_unit
		run(30)
		assert.is_true(
			#ap.teleports == 23
				and #ap.kills == 1
				and has_echo("autopilot: player disabled (netted)")
				and teleports_to(ap.player_unit) == 4,
			"netted player advanced, attacked or bots not sent"
		)
		assert.is_true(
			ap.assisted[ap.player_unit]
				and ap.assisted[ap.player_unit].force_assist == true
				and count(ap.echoes, "autopilot: forcing the rescue of player (netted)") == 1,
			"netted rescue not forced once"
		)
		-- A knocked-down bot is rescued too, while the run goes on.
		ap.char_states[ap.player_unit], ap.disabling[ap.player_unit] = nil, nil
		ap.char_states[ap.bots[1].player_unit] = "knocked_down"
		run(1)
		assert.is_true(
			#ap.teleports == 24
				and has_echo("autopilot: bot disabled (knocked_down)")
				and has_echo("autopilot: forcing the rescue of bot (knocked_down)")
				and ap.assisted[ap.bots[1].player_unit].force_assist == true,
			"bot rescue not forced or the run held"
		)
		ap.char_states[ap.bots[1].player_unit] = nil
		ap.end_conditions = true
		run(600)
		assert.is_true(
			#ap.teleports == 24 and ap.completions == 0,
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
			ap.quits == 1 and not has_echo("completing the mission") and not has_echo("quitting (failed:"),
			"after_end=quit did not quit, completed or failed"
		)
	end)

	-- mission_end=run_through, nothing advances: stalled main objectives are ended by the autopilot,
	-- side objectives left alone, and only then is the mission completed by force.
	it("mission_end=run_through ends stalled main objectives when nothing advances", function()
		load("duration_s=30\nmission_end=run_through\ntimeout_s=2000")
		ap.path_total = 100
		ap.objective_system.definitions = { side_c = { side = true }, goal_a = {}, event_b = { stages = 2 } }
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = false, "coop_complete_objective", {}
		run(1)
		ap.objective_system:start_mission_objective("side_c")
		ap.objective_system:start_mission_objective("goal_a")
		ap.objective_system:start_mission_objective("event_b")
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
			ap.completions == 0 and not has_echo("objective ended side_c"),
			"completed early or pushed a side objective"
		)
		run(10)
		local forced = echo_index("autopilot: completing the mission (forced, run_through stalled)")
		assert.is_truthy(ap.completions == 1 and forced, "stalled run-through not completed by force")
		assert.is_true(
			forced and forced > echo_index("autopilot: objective ended event_b (autopilot)"),
			"forced before objectives ended"
		)
		run(60)
		assert.is_true(ap.completions == 1, "forced completion repeated")
		ap.end_conditions = true
		run(1)
		assert.is_true(
			has_echo("autopilot: mission ended by the forced completion (won)") and ap.quits == 0,
			"forced win not reported"
		)
	end)

	-- mission_end=run_through, the mission is lost: the run fails.
	it("mission_end=run_through fails a lost mission", function()
		load("duration_s=30\nmission_end=run_through\ntimeout_s=2000")
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = false, "coop_complete_objective", {}
		run(51)
		assert.is_true(#ap.teleports == 1, "run-through not started")
		ap.end_conditions, ap.outcome = true, "lost"
		run(1)
		assert.is_true(
			has_echo("autopilot: mission ended by the level flow (lost)")
				and ap.quits == 1
				and has_echo("autopilot: quitting (failed: mission lost)"),
			"lost mission not a failure"
		)
	end)

	-- mission_end=lose: at duration_s the game mode fails as the level flow fails it, the mission ends
	-- lost through the end-of-round screen like a won one, and the hub return reports it lost.
	it("mission_end=lose loses the mission through the game mode", function()
		load("duration_s=30\nmission_end=lose\nafter_end=hub\ntimeout_s=2000")
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = false, "coop_complete_objective", {}
		run(50)
		assert.is_true(ap.failures == 0, "lost before duration")
		run(1)
		assert.is_true(
			ap.failures == 1
				and ap.completions == 0
				and ap.scene.failure_reason == nil
				and has_echo("autopilot: losing the mission"),
			"mission not failed through the game mode at duration"
		)
		run(5)
		ap.end_conditions, ap.outcome = true, "lost"
		run(1)
		assert.is_true(
			ap.failures == 1 and ap.quits == 0 and has_echo("autopilot: mission ended by the forced loss (lost)"),
			"forced loss not reported, failed twice or quit in the mission"
		)
		mod.on_game_state_changed("exit", "GameplayStateRun")
		mod.on_game_state_changed("enter", "StateGameScore")
		ap.views.end_view = true
		run(20)
		mod.on_game_state_changed("exit", "StateGameScore")
		ap.views.end_view = false
		run(1)
		assert.is_true(count(ap.leaves, "exit_to_main_menu") == 1, "lost mission not left to the main menu")
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = true, nil, nil
		run(3)
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit, ap.menu_view = false, "hub", {}, nil
		run(2)
		assert.is_true(
			has_echo("autopilot: mission 1 of 1 ended (lost)")
				and ap.quits == 1
				and has_echo("autopilot: quitting (returned to the hub)"),
			"lost mission not reported in the hub, or the expected loss failed the run"
		)
	end)

	-- mission_end=lose fails a Mortis Trial and an expedition the same way; the prologue only ever
	-- ends won, so there the run fails instead.
	it("mission_end=lose fails survival and expedition modes and refuses one without a loss", function()
		for _, mode in ipairs({ "survival", "expedition", "prologue" }) do
			load("duration_s=30\nmission_end=lose\ntimeout_s=2000")
			ap.views.main_menu_view = true
			run(6)
			ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = false, mode, {}
			run(51)
			if mode == "prologue" then
				assert.is_true(
					ap.failures == 0
						and ap.quits == 1
						and has_echo(
							"autopilot: quitting (failed: mission_end=lose: game mode prologue has no loss outcome)"
						),
					"lose in a mode without a loss outcome not refused"
				)
			else
				assert.is_true(
					ap.failures == 1 and ap.quits == 0 and has_echo("autopilot: losing the mission"),
					"lose did not fail the " .. mode .. " game mode"
				)
			end
		end
	end)

	-- expedition_loot: the player picks up a Tech Remnant through its interaction, the game counts it
	-- as the team's loot, and at duration_s the expedition is extracted; without loot the run fails.
	it("expedition_loot picks up loot before the extraction and fails without", function()
		local loot
		local plan =
			"soloplay_mode=expedition\nduration_s=30\nmission_end=complete\nexpedition_loot=true\ntimeout_s=2000"
		local function into_expedition()
			load(plan)
			loot = 0
			ap.scene.mode = {
				get_loot_handler = function()
					return {
						collected_team_loot_by_type = function(_, kind)
							return kind == "small" and loot or 0
						end,
					}
				end,
			}
			ap.views.main_menu_view = true
			run(6)
			ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = false, "expedition", {}
		end

		into_expedition()
		ap.pickup_system = new_pickup_system({ "small_clip", "expedition_loot_small_tier_1" })
		local remnant = ap.pickup_system._spawned_pickups[2]
		-- The pickup's on_pickup_func counts a tier 1 remnant's value for the team.
		remnant.interactee = new_interactee("expeditions_loot", function()
			loot = loot + 10
		end)
		run(23)
		assert.is_true(
			ap.scene.stopped_target == remnant
				and ap.completions == 0
				and has_echo("autopilot: picked up expedition_loot_small_tier_1 (team small loot 10)"),
			"Tech Remnant not picked up through its interaction, or extracted before duration"
		)
		run(28)
		local before = echo_index("autopilot: expedition loot before the extraction: pickups=1 team small loot=10")
		local extraction = echo_index("autopilot: completing the mission as an extraction")
		assert.is_true(
			ap.completions == 1
				and ap.scene.completion_reason == "extracted"
				and before
				and extraction
				and before < extraction,
			"expedition with loot not extracted at duration"
		)

		into_expedition()
		run(51)
		assert.is_true(
			ap.quits == 1
				and ap.completions == 0
				and has_echo("autopilot: quitting (failed: expedition_loot: no loot picked up within 30 s)"),
			"expedition without loot not a failure"
		)
	end)

	-- A lost run_through with after_end=main_menu leaves through the end-of-round screen and fails at
	-- the main menu instead of quitting inside the finished mission.
	it("a lost run_through with after_end=main_menu fails at the main menu", function()
		load("duration_s=30\nmission_end=run_through\nafter_end=main_menu\ntimeout_s=2000")
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = false, "coop_complete_objective", {}
		run(51)
		ap.end_conditions, ap.outcome = true, "lost"
		run(10)
		assert.is_true(
			has_echo("autopilot: mission ended by the level flow (lost)") and ap.quits == 0,
			"lost mission quit in the mission"
		)
		mod.on_game_state_changed("exit", "GameplayStateRun")
		mod.on_game_state_changed("enter", "StateGameScore")
		ap.views.end_view, ap.game_mode_name, ap.player_unit = true, nil, nil
		run(10)
		mod.on_game_state_changed("exit", "StateGameScore")
		ap.views.end_view = false
		run(1)
		assert.is_true(
			count(ap.leaves, "exit_to_main_menu") == 1 and ap.quits == 0,
			"lost mission did not exit to the main menu"
		)
		ap.views.main_menu_view = true
		run(6)
		assert.is_true(
			ap.quits == 1 and has_echo("autopilot: quitting (failed: mission lost)"),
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
			ap.objective_system:end_mission_objective("goal_a", 0)
		end)
		station.interactee, lever.interactee = new_interactee("health_station"), new_interactee("default")
		ap.scene.interactees =
			{ [panel] = panel.interactee, [station] = station.interactee, [lever] = lever.interactee }
		ap.objective_system.definitions = { goal_a = { units = { [panel] = true } } }
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit =
			false, "coop_complete_objective", { x = 0, y = 0, z = 0 }
		run(1)
		ap.objective_system:start_mission_objective("goal_a")
		run(50) -- the run-through starts on the last update
		assert.is_true(
			has_echo("autopilot: going to door_control_panel for goal_a")
				and #ap.teleports == 1
				and ap.teleports[1] == 500,
			"player not taken to the objective's interactable"
		)
		assert.is_true(#ap.scene.used == 0, "interactable used before INTERACT_DELAY_S")
		run(1)
		local interaction_steps = "start door_control_panel world true true,started,interaction_started,"
			.. "stop success,stopped success,interaction_success"
		assert.is_true(
			table.concat(ap.scene.used, ",") == interaction_steps
				and ap.scene.target == panel
				and ap.scene.stopped_target == panel,
			"interaction not run as the interactor runs it"
		)
		assert.is_true(
			has_echo("autopilot: objective ended goal_a (flow)")
				and has_echo("autopilot: used door_control_panel for goal_a")
				and #ap.teleports == 1,
			"flow end not logged, or the path advanced at the interactable"
		)
		run(1)
		assert.is_true(#ap.teleports == 2 and ap.teleports[2] == 2, "path not resumed after the objective")
		run(10)
		assert.is_true(
			#ap.scene.used == 6 and not has_echo("going to default") and not has_echo("going to health_station"),
			"far or non-objective interactable used"
		)
		ap.end_conditions = true
		run(1)
		assert.is_true(
			has_echo("autopilot: mission ended by the level flow (won)")
				and ap.completions == 0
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
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit =
			false, "coop_complete_objective", { x = 0, y = 0, z = 0 }
		run(51)
		assert.is_true(#ap.scene.heights == 1 and ap.scene.heights[1] == 0, "player lifted on level ground")
		ap.player_unit.z = 0.2
		run(1)
		assert.is_true(ap.scene.heights[2] == 0.2, "player not kept at his height above a lower point")
		ap.scene.path_z = 1
		run(1)
		assert.is_true(ap.scene.heights[3] == 1.5, "player not put onto a higher point")
		ap.scene.path_z = 1.2
		run(1)
		assert.is_true(ap.scene.heights[4] == 1.5, "player not kept at his height just above the point")
		ap.scene.path_z = -1
		run(1)
		assert.is_true(
			ap.scene.heights[5] == -0.5 and ap.teleports[5] == 10,
			"player not put onto a point on a lower floor"
		)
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
							tostring(player.player_unit == ap.player_unit),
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
				ap.scene.interactees = { [device] = device.interactee }
				return device
			end
			local function to_decoder(minigame_type, manual)
				load("duration_s=30\nmission_end=run_through\ntimeout_s=2000")
				local device = new_device(minigame_type, manual)
				ap.objective_system.definitions = { goal_a = {} }
				ap.views.main_menu_view = true
				run(6)
				ap.views.main_menu_view, ap.game_mode_name, ap.player_unit =
					false, "coop_complete_objective", { x = 0, y = 0, z = 0 }
				run(1)
				ap.objective_system:start_mission_objective("goal_a")
				run(50)
				return device
			end

			local device = to_decoder("decode_symbols", true)
			assert.is_true(
				has_echo("autopilot: going to decoding for goal_a") and #ap.teleports == 1 and ap.teleports[1] == 300,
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
				#device.calls == 2 and #ap.teleports == 1 and not has_echo("decode solved"),
				"minigame finished early, or the path went on while decoding"
			)
			run(1)
			assert.is_true(
				table.concat(device.calls, ",") == "set_up 15,start true true,state complete,stop true,on_stop"
					and has_echo("autopilot: decode solved decode_symbols for goal_a"),
				"minigame not completed as the skull's hack"
			)
			run(1)
			assert.is_true(#ap.teleports == 2, "path not resumed after the decode")
			run(5)
			assert.is_true(#device.calls == 5 and #ap.teleports == 7, "solved device decoded again")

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
			ap.scene.interactees = { [device] = device.interactee }
			ap.objective_system.definitions = { goal_a = { units = { [device] = true } } }
			ap.views.main_menu_view = true
			run(6)
			ap.views.main_menu_view, ap.game_mode_name, ap.player_unit =
				false, "coop_complete_objective", { x = 0, y = 0, z = 0 }
			run(1)
			ap.objective_system:start_mission_objective("goal_a")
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
		ap.pickup_system = new_pickup_system({ "small_metal", "small_clip", "large_platinum", "large_metal" })
		for i, position in ipairs({ { 10, 0 }, { 10, 0 }, { 59, 0 }, { 30, 50 } }) do
			local unit = ap.pickup_system._spawned_pickups[i]
			unit.x, unit.y, unit.z = position[1], position[2], 0
		end
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit =
			false, "coop_complete_objective", { x = 0, y = 0, z = 0 }
		run(50)
		assert.is_true(#ap.picked_by == 0, "collected before the run-through")
		run(1)
		assert.is_true(
			has_echo("autopilot: collected plasteel small at path 0")
				and #ap.picked_by == 1
				and ap.picked_by[1] == ap.player_unit,
			"near material not collected for the player"
		)
		run(19)
		assert.is_true(#ap.picked_by == 1, "material collected beyond 20 of the player")
		run(1)
		assert.is_true(
			has_echo("autopilot: collected diamantine large at path 40")
				and #ap.picked_by == 2
				and ap.picked_by[2] == ap.player_unit,
			"material not collected once the player came near"
		)
		run(30)
		assert.is_true(
			#ap.pickup_system.despawned == 2
				and #ap.pickup_system._spawned_pickups == 2
				and ap.pickup_system._spawned_pickups[1].pickup_type == "small_clip",
			"wrong pickups despawned"
		)
		ap.end_conditions = true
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
			ap.scene.enemies, ap.scene.tough[captain] = { cultist, renegade, beast, far, barrel, corpse, captain }, true
			for _, unit in ipairs({ cultist, renegade, beast, far, barrel, captain }) do
				HEALTH_ALIVE[unit] = true
			end
			ap.views.main_menu_view = true
			run(6)
			ap.views.main_menu_view, ap.game_mode_name, ap.player_unit =
				false, "coop_complete_objective", { x = 0, y = 0, z = 0 }
			run(50)
			assert.is_true(#ap.kills == 0, "enemies killed before the run-through")
			run(1)
			local function hit(i, unit, attack_type)
				local args = ap.kills[i] and ap.kills[i].args or {}
				return ap.kills[i]
					and ap.kills[i].unit == unit
					and args.attacking_unit == ap.player_unit
					and args.attack_type == attack_type
					and args.instakill == true
			end
			assert.is_true(
				#ap.kills == 4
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
			assert.is_true(
				HEALTH_ALIVE[far] and ap.kills[#ap.kills].unit == captain,
				"minion beyond 30 of the player killed"
			)
			run(2)
			assert.is_true(
				not HEALTH_ALIVE[far] and HEALTH_ALIVE[barrel],
				"minion not killed once the player came near, or a prop killed"
			)
			local missed = 0
			for _, attack in ipairs(ap.kills) do
				missed = missed + (attack.unit == captain and 1 or 0)
				assert.is_true(attack.unit ~= barrel and attack.unit ~= corpse, "prop or dead unit attacked")
			end
			ap.end_conditions = true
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
			ap.pickup_system = new_pickup_system({ "grimoire", "small_clip", "grimoire", "tome" })
			local spawned = ap.pickup_system._spawned_pickups
			local grimoire_a, clip, grimoire_b, tome = spawned[1], spawned[2], spawned[3], spawned[4]
			grimoire_a.x, grimoire_a.objective = 500, "side_mission_grimoire"
			grimoire_b.x, grimoire_b.objective = 900, "side_mission_grimoire"
			clip.x, tome.objective = 1, "side_mission_tome"
			ap.objective_system.definitions = { side_mission_grimoire = { side = true } }
			ap.views.main_menu_view = true
			run(6)
			ap.views.main_menu_view, ap.game_mode_name, ap.player_unit =
				false, "coop_complete_objective", { x = 0, y = 0, z = 0 }
			run(52)
			assert.is_true(
				#ap.scene.side_picked == 0 and #ap.picked_by == 0,
				"side pickup collected before its objective was active"
			)
			ap.objective_system:start_mission_objective("side_mission_grimoire")
			run(1)
			assert.is_true(
				#ap.scene.side_picked == 2
					and ap.scene.side_picked[1].unit == grimoire_a
					and ap.scene.side_picked[2].unit == grimoire_b
					and ap.scene.side_picked[1].by == ap.player_unit
					and ap.scene.side_picked[2].by == ap.player_unit
					and has_echo("autopilot: collected side mission grimoire at path"),
				"grimoires not collected for the player"
			)
			assert.is_true(
				#ap.pickup_system._spawned_pickups == 2
					and ap.pickup_system._spawned_pickups[1] == clip
					and ap.pickup_system._spawned_pickups[2] == tome
					and #ap.picked_by == 0,
				"wrong pickups collected or despawned"
			)
			ap.end_conditions = true
			run(1)
			assert.is_true(
				has_echo("autopilot: side mission pickups collected grimoire=2"),
				"side pickups not reported"
			)
		end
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
			ap.views.main_menu_view = true
			run(6)
			ap.views.main_menu_view, ap.game_mode_name = false, "coop_complete_objective"
			ap.player_unit = { companion_spawner = companion_spawner }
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
		ap.player_unit.companion_spawner.units = { {} }
		run(5)
		local companion_line = echo_index("autopilot: mission companion should_have=true spawned=1")
		assert.is_true(
			companion_line and count(ap.echoes, ap.echoes[companion_line]) == 1,
			"spawned companion not reported once"
		)
		start_mission("duration_s=60\nmission_end=complete\ntimeout_s=2000", new_companion_spawner(false))
		run(9)
		assert.is_true(not has_echo("mission companion"), "missing companion reported before 10 s")
		run(2)
		assert.is_true(
			count(ap.echoes, "autopilot: mission companion should_have=false spawned=0") == 1,
			"missing companion not reported after 10 s"
		)
	end)

	-- A completed mission from the main menu, through the end-of-round screen; the game stays in the
	-- finished mission (its game mode still set) unless the test moves it on.
	local function finish_mission(plan_text)
		load(plan_text)
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = false, "coop_complete_objective", {}
		run(51)
		mod.on_game_state_changed("exit", "GameplayStateRun")
		mod.on_game_state_changed("enter", "StateGameScore")
		ap.views.end_view = true
		run(20)
		mod.on_game_state_changed("exit", "StateGameScore")
		ap.views.end_view = false
	end

	-- after_end=hub, FullSolo's way back: the game stays in the finished mission, so the autopilot
	-- exits to the main menu once; there the game itself presses Play, and the run only waits until
	-- the hub is reached, echoes the wallet and level, and quits.
	it("after_end=hub exits to the main menu and waits for the hub", function()
		finish_mission("duration_s=30\nmission_end=complete\nafter_end=hub\ntimeout_s=2000")
		assert.is_true(has_echo("after_end=hub"), "after_end=hub not parsed")
		assert.is_true(
			ap.completions == 1 and #ap.leaves == 0 and ap.quits == 0,
			"left or quit during the end-of-round screen"
		)
		run(1)
		assert.is_true(count(ap.leaves, "exit_to_main_menu") == 1, "finished mission not exited to the main menu")
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = true, nil, nil
		run(3)
		assert.is_true(
			has_echo("autopilot: reached the main menu; waiting for the hub") and ap.quits == 0,
			"main menu ended the hub return"
		)
		ap.views.main_menu_view = false
		run(30)
		assert.is_true(#ap.leaves == 1 and ap.quits == 0, "left again on the way from the main menu to the hub")
		ap.game_mode_name, ap.player_unit, ap.menu_view = "hub", {}, nil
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
			ap.quits == 1 and has_echo("autopilot: quitting (returned to the hub)"),
			"did not quit back in the hub"
		)
	end)

	-- after_end=hub: a main menu that stays open fails the run.
	it("after_end=hub fails when the main menu stays open", function()
		finish_mission("duration_s=30\nmission_end=complete\nafter_end=hub\ntimeout_s=2000")
		run(1)
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = true, nil, nil
		run(60)
		assert.is_true(ap.quits == 0, "main menu given up before 60 s")
		run(1)
		assert.is_true(
			ap.quits == 1 and has_echo("autopilot: quitting (failed: main menu open for 60 s, hub not reached)"),
			"main menu that stayed not a failure"
		)
	end)

	-- after_end=hub: a game that moves on to the hub by itself is never left.
	it("after_end=hub never leaves a game that moves on to the hub", function()
		finish_mission("duration_s=30\nmission_end=complete\nafter_end=hub\ntimeout_s=2000")
		ap.game_mode_name, ap.player_unit = nil, nil
		run(30)
		ap.game_mode_name, ap.player_unit = "hub", {}
		run(2)
		assert.is_true(
			#ap.leaves == 0 and ap.quits == 1 and has_echo("autopilot: quitting (returned to the hub)"),
			"left a game on its way to the hub, or did not quit there"
		)
	end)

	-- after_end=main_menu: a main menu the game leaves again before it settles (FullSolo continuing
	-- to its hub) ends the run instead of leaving again.
	it("after_end=main_menu ends the run when the main menu is left before it settles", function()
		finish_mission("duration_s=30\nmission_end=complete\nafter_end=main_menu\ntimeout_s=2000")
		run(1)
		assert.is_true(count(ap.leaves, "exit_to_main_menu") == 1, "no exit to the main menu")
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = true, nil, nil
		run(2)
		ap.views.main_menu_view = false
		run(1)
		assert.is_true(
			ap.quits == 1
				and #ap.leaves == 1
				and has_echo("autopilot: reached the main menu (left again before it settled)")
				and has_echo("autopilot: quitting (returned to main menu)"),
			"main menu left before settling not the end of the run"
		)
	end)
end)
