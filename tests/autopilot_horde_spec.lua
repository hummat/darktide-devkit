-- horde_mission, horde_first_wave and horde_waves. The mocks are in autopilot_helper.lua.
-- luacheck: globals CLASS HEALTH_ALIVE Vector3 Vector3Box package
describe("autopilot", function()
	local ap = dofile("tests/autopilot_helper.lua")
	local has_echo, load, run, to_hub, into_mission = ap.has_echo, ap.load, ap.run, ap.to_hub, ap.into_mission
	local echo_index, refused = ap.echo_index, ap.refused

	-- A Mortis Trial in survival mode for horde_waves, as GameModeSurvival and its HordeMissionBuffsManager
	-- answer (game_mode_survival.lua:823-841, horde_mission_buffs_manager.lua:202-220,
	-- mission_buffs_handler.lua:38-40,70-72): trial.completed/current/in_progress drive the wave count,
	-- trial.choice is the host's open choice for the player. trial.show(buffs, wave, family) puts a card
	-- context into the card UI as ConstantElementMissionBuffs._update_presentation does (is_choice for
	-- more than one card); pressing a card resolves the host's choice as event_surival_mode_buff_choice
	-- does (mission_buffs_selector.lua:870-887): it sets the family, or saves the boon and counts it.
	local function new_trial(plan)
		local trial = { completed = 0, current = 0, in_progress = false, boons = { family = 0, legendary = 0 } }
		trial.saved, trial.presses = {}, 0
		load(plan)
		local cards = {
			_context = {},
			_buff_widgets = { { content = { hotspot = {} } } },
			using_input = function(self)
				return self._context.is_choice and not self._context.buff_chosen
			end,
			_handle_choice_resolution = function(self, index)
				local context = self._context
				context.buff_chosen = index
				trial.presses = trial.presses + 1
				local buff = context.buffs[index].buff_name
				if context.is_buff_family then
					trial.family = buff
				else
					trial.saved[buff], trial.choice = true, nil
					trial.boons.legendary = trial.boons.legendary + 1
				end
			end,
		}
		function trial.show(buffs, wave, family)
			local list = {}
			for i, name in ipairs(buffs) do
				list[i] = { buff_name = name }
			end
			cards._context = { buffs = list, is_choice = #list > 1, is_buff_family = family, wave_num = wave }
		end
		-- The level flow's wave events (game_mode_survival.lua:557-614): a completed wave after 1 and 2
		-- gives a family boon, after 3 opens the legendary choice (:693-729).
		function trial.complete(wave)
			trial.completed, trial.in_progress = wave, false
			if wave == 3 then
				trial.choice = {}
			else
				trial.boons.family = trial.boons.family + 1
			end
		end
		ap.scene.ConstantElementMissionBuffs = cards
		ap.scene.mode = {
			_mission_buffs_manager = {
				get_buff_family_selected_by_player = function()
					return trial.family
				end,
				does_player_have_buff_saved = function(_, _, buff)
					return trial.saved[buff] == true
				end,
				_mission_buffs_handler = {
					get_num_buffs_given_to_player = function()
						return trial.boons.family, trial.boons.legendary
					end,
					get_current_choice_for_player = function()
						return trial.choice
					end,
				},
			},
			is_wave_in_progress = function()
				return trial.in_progress
			end,
			get_total_waves_completed = function()
				return trial.completed
			end,
			get_current_wave = function()
				return trial.current
			end,
		}
		ap.game_mode_name, ap.player_unit = "survival", {}
		return trial
	end

	-- horde_waves=3: the first family card before the first wave, the granted family boons after waves 1
	-- and 2 counted but not pressed, the first legendary card after wave 3, and the quit only once the
	-- host registered that choice.
	it("horde_waves plays a Mortis Trial to wave N through its card choices", function()
		local game = new_trial("stop_at=hub_mission\nhorde_mission=true\nhorde_waves=3\nduration_s=600")
		game.show({ "family_a", "family_b", "family_c" }, 0, true)
		run(1)
		assert.is_true(
			game.family == "family_a" and has_echo("autopilot: horde: chose family_a from 3 buff families"),
			"first buff family not chosen"
		)
		ap.scene.mode._current_island = "island_void"
		game.current, game.in_progress = 1, true
		run(1)
		game.complete(1)
		game.show({ "family_boon_1" }, 1)
		run(1)
		game.current, game.in_progress = 2, true
		run(1)
		game.complete(2)
		game.show({ "family_boon_2" }, 2)
		run(1)
		assert.is_true(
			has_echo("autopilot: horde: entered island island_void")
				and has_echo("autopilot: horde: wave 1 completed (player boons family=1 legendary=0)")
				and has_echo("autopilot: horde: wave 2 completed (player boons family=2 legendary=0)")
				and game.presses == 1
				and ap.quits == 0,
			"waves 1 and 2 not logged, a granted boon pressed or an early quit"
		)
		game.current, game.in_progress = 3, true
		run(1)
		game.complete(3)
		run(2)
		assert.is_true(
			ap.quits == 0 and has_echo("autopilot: horde: wave 3 completed (player boons family=2 legendary=0)"),
			"quit while the legendary choice after wave 3 was open"
		)
		game.show({ "legendary_a", "legendary_b", "legendary_c" }, 3, false)
		run(1)
		local chose = echo_index("autopilot: horde: chose legendary_a from 3 legendary boons after wave 3")
		local quit = echo_index("autopilot: quitting (Mortis Trial wave 3 completed)")
		assert.is_true(
			game.saved.legendary_a and chose and quit and chose < quit and ap.quits == 1 and ap.completions == 0,
			"the first legendary card not chosen before the quit"
		)
	end)

	-- Between waves the level flow starts a zone objective; the player is put into its capture zone.
	it("horde_waves holds the player in an active capture zone", function()
		local game = new_trial("stop_at=hub_mission\nhorde_mission=true\nhorde_waves=3\nduration_s=600")
		game.family, ap.scene.mode._current_island = "family_a", "island_void"
		game.complete(1)
		run(1)
		assert.is_true(#ap.teleports == 0, "teleported without a zone objective")
		ap.objective_system.definitions.objective_psykhanium_void_zone_01 = {}
		ap.objective_system:start_mission_objective("objective_psykhanium_void_zone_01")
		-- A capture zone: is_capture_zone/is_scanning_zone and the zone unit
		-- (mission_objective_zone_base_extension.lua:199-205,248).
		ap.scene.zone = {
			is_capture_zone = function()
				return true
			end,
			is_scanning_zone = function()
				return false
			end,
			unit = function()
				return { x = 50, y = 0, z = 0 }
			end,
		}
		run(1)
		assert.is_true(
			has_echo("autopilot: entering the capture zone of objective_psykhanium_void_zone_01")
				and ap.teleports[#ap.teleports] == 50
				and ap.quits == 0,
			"player not put into the capture zone"
		)
	end)

	it("horde_waves fails with the waves it reached", function()
		local game = new_trial("stop_at=hub_mission\nhorde_mission=true\nhorde_waves=3\nduration_s=30")
		game.family, ap.scene.mode._current_island = "family_a", "island_void"
		game.complete(1)
		game.current, game.in_progress = 2, true
		run(60)
		assert.is_true(
			ap.quits == 1
				and has_echo("autopilot: quitting (failed: horde_waves: 1 of 3 waves completed (current wave 2))"),
			"duration reached without a failure naming the wave"
		)
		game = new_trial("stop_at=hub_mission\nhorde_mission=true\nhorde_waves=3\nduration_s=600")
		game.family, ap.scene.mode._current_island = "family_a", "island_void"
		game.complete(1)
		run(1)
		ap.mod.on_game_state_changed("exit", "GameplayStateRun")
		assert.is_true(
			ap.quits == 1 and has_echo("autopilot: quitting (failed: horde_waves: mission ended after 1 of 3 waves)"),
			"mission end before wave 3 not a failure"
		)
	end)

	it("refuses horde_waves plans it cannot run", function()
		local horde = "stop_at=hub_mission\nhorde_mission=true\n"
		for plan, refusal in pairs({
			["stop_at=hub_mission\nhorde_waves=3"] = "horde_waves needs horde_mission and mission_end=quit",
			[horde .. "horde_waves=3\nmission_end=complete"] = "horde_waves needs horde_mission and mission_end=quit",
			[horde .. "horde_waves=3\nhorde_first_wave=true"] = "horde_waves and horde_first_wave both play the "
				.. "Mortis Trial; pick one",
			[horde .. "horde_waves=0"] = "invalid horde_waves (use a whole number from 1 to 12)",
			[horde .. "horde_waves=13"] = "invalid horde_waves (use a whole number from 1 to 12)",
		}) do
			assert.is_true(refused(plan, refusal), "not refused: " .. refusal)
		end
	end)

	it("does not pass the Mortis smoke on a card press or portal entry alone", function()
		local family, waves
		local context = {
			is_choice = true,
			is_buff_family = true,
			buffs = { { buff_name = "family_a" }, { buff_name = "family_b" }, { buff_name = "family_c" } },
		}
		load("stop_at=hub_mission\nhorde_mission=true\nhorde_first_wave=true\nduration_s=30")
		ap.scene.ConstantElementMissionBuffs = {
			_context = context,
			_buff_widgets = { { content = { hotspot = {} } } },
			using_input = function()
				return not context.buff_chosen
			end,
			_handle_choice_resolution = function(_, index)
				context.buff_chosen = index
			end,
		}
		ap.scene.mode = {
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
		ap.game_mode_name, ap.player_unit = "survival", {}
		run(2)
		assert.is_true(context.buff_chosen == 1 and ap.quits == 0)
		family, ap.scene.mode._current_island = "family_a", "island"
		run(2)
		assert.is_true(ap.quits == 0 and ap.completions == 0, "entering the island passed or forced the wave")
		waves = 1
		run(1)
		assert.is_true(
			has_echo("autopilot: quitting (Mortis Trial first wave completed)") and ap.completions == 0,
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
					ap.views.training_grounds_view, ap.views.horde_play_view = false, false
				end,
			}
			-- The option button: a press only while unlocked (training_grounds_view_definitions.lua:834-853).
			local content = { hotspot = {}, level_requirement_met = not locked }
			if not locked then
				content.hotspot.pressed_callback = function()
					ap.views.horde_play_view = true
				end
			end
			ap.scene.ui.training_grounds_view = { _button_widgets = { { content = content } } }
			ap.scene.ui.horde_play_view = play
			return play
		end

		local enter =
			to_hub("stop_at=hub_mission\nhorde_mission=true\nduration_s=30\nmission_end=complete\ntimeout_s=2000")
		local play = horde(false)
		enter(18)
		run(2)
		assert.is_true(
			has_echo("autopilot: opening the psykhanium terminal")
				and ap.opened[#ap.opened].name == "training_grounds_view"
				and ap.opened[#ap.opened].context.hub_interaction == true
				and has_echo("autopilot: horde: opening the Mortis Trials")
				and ap.solo_play_starts == 0
				and ap.quits == 0,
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
				and ap.completions == 1
				and ap.scene.completion_reason == nil
				and not has_echo("as an extraction")
				and ap.solo_play_starts == 0,
			"Mortis Trial not completed as a mission"
		)

		-- A locked option fails at once; Play kept locked fails with the view's reason after 30 s.
		enter = to_hub("stop_at=hub_mission\nhorde_mission=true\ntimeout_s=2000")
		horde(true)
		enter(18)
		run(2)
		assert.is_true(
			ap.quits == 1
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
			ap.quits == 1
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
			ap.quits == 1
				and has_echo(
					"autopilot: quitting (failed: horde_mission needs FullSoloOffline (online its Play matchmakes))"
				)
				and ap.opened[#ap.opened].name ~= "training_grounds_view",
			"horde_mission ran without FullSoloOffline"
		)
	end)
end)
