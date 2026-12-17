-- horde_mission and horde_first_wave. The mocks are in autopilot_helper.lua.
-- luacheck: globals CLASS HEALTH_ALIVE Vector3 Vector3Box package
describe("autopilot", function()
	local ap = dofile("tests/autopilot_helper.lua")
	local has_echo, load, run, to_hub, into_mission = ap.has_echo, ap.load, ap.run, ap.to_hub, ap.into_mission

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
