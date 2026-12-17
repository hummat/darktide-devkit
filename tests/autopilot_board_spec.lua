-- Hub mission starts from the mission board, the expedition terminal and Special Assignments. The mocks are in
-- autopilot_helper.lua.
-- luacheck: globals CLASS HEALTH_ALIVE Vector3 Vector3Box package
describe("autopilot", function()
	local ap = dofile("tests/autopilot_helper.lua")
	local new_interactee, new_pickup_system, has_echo, mod, load, run, to_hub, into_mission =
		ap.new_interactee, ap.new_pickup_system, ap.has_echo, ap.mod, ap.load, ap.run, ap.to_hub, ap.into_mission

	-- board_mission: after the hub checks the mission board opens as its hub interaction does; once the
	-- board synced its missions the unlocked common mission with the lowest displayIndex is selected
	-- (a locked one, a story one and one without displayIndex are passed over), Play is pressed only
	-- once the view enables it, and the run goes on with the mission once the board closed.
	it("board_mission starts a mission from the mission board", function()
		do
			local function board()
				local view = {
					_has_synced_missions_data = false,
					_page_index = 1,
					_filtered_missions = {
						m1 = { id = "m1", category = "common", displayIndex = 3, map = "dm_a" },
						m2 = { id = "m2", category = "common", displayIndex = 1, map = "dm_b", locked = true },
						m3 = { id = "m3", category = "story", displayIndex = 0, map = "dm_c" },
						m4 = {
							id = "m4",
							category = "common",
							displayIndex = 2,
							map = "dm_d",
							challenge = 3,
							resistance = 2,
							credits = 500,
							xp = 900,
						},
						m5 = { id = "m5", category = "common", map = "dm_e" },
					},
					-- The private-game toggle as the logic loads it from the operative's save
					-- (mission_board_view_logic.lua:58-61,543-548). The pages: uprising to heresy unlocked
					-- (mission_board_view_logic.lua:726-756).
					_mission_board_logic = {
						is_mission_locked = function(_, mission)
							return mission.locked == true
						end,
						_is_private = false,
						_save_data = { private_match = false },
						is_private_match = function(self)
							return self._is_private
						end,
						set_private_matchmaking = function(self, value)
							self._is_private = value
						end,
						_page_settings = {
							{ name = "uprising", is_unlocked = true },
							{ name = "malice", is_unlocked = true },
							{ name = "heresy", is_unlocked = true },
							{ name = "damnation" },
							{ name = "auric" },
						},
						get_page_settings = function(self)
							return self._page_settings
						end,
						page_is_unlocked = function(self, index)
							return self._page_settings[index] ~= nil and self._page_settings[index].is_unlocked == true
						end,
						get_last_unlocked_page = function()
							return 3
						end,
					},
					_current_issue_key = "loc_mission_board_view_issue_unknown",
					can_start_mission = false,
					selected = {},
					starts = 0,
					-- Pages turned to, and each page's missions (the first page's are _filtered_missions).
					requested = {},
					pages = {},
					set_selected_mission = function(self, id)
						self.selected[#self.selected + 1] = id
					end,
					-- The page indicator's request; the view then opens the page with its missions
					-- (mission_board_view.lua:1104-1126,317-355), but adds their widgets only once the old
					-- page's widgets have left (`turning`, :766-818).
					_request_page_at = function(self, index)
						self.requested[#self.requested + 1] = index
						self._page_index, self._filtered_missions, self.turning = index, self.pages[index] or {}, true
					end,
					-- The Play callback reads the toggle (mission_board_view.lua:1869) and closes the board only
					-- when the start went through (:1882-1891); the close destroys the logic, which writes the
					-- toggle into the save (mission_board_view_logic.lua:97-106).
					_callback_start_selected_mission = function(self)
						self.starts = self.starts + 1
						self.started_private = self._mission_board_logic:is_private_match()
						if self.closes then
							ap.views.mission_board_view = false
							self._mission_board_logic._save_data.private_match = self._mission_board_logic._is_private
						end
					end,
				}
				-- The view's mission widgets by mission id: one for each mission of the shown page (mission_board_view.lua:
				-- 810-818), none yet while a turned-to page's widgets wait for the old ones to leave.
				view._widgets_by_name = setmetatable({}, {
					__index = function(_, id)
						return not view.turning and view._filtered_missions[id] and {} or nil
					end,
				})
				return view
			end
			-- The Havoc terminal: no state until the order fetch resolved; its play view, Play disabled with
			-- the reason the view shows, closes the terminal on a started mission.
			local function havoc()
				local play = {
					can_start_mission = true,
					starts = 0,
					_widgets_by_name = {
						play_button = { content = { hotspot = { disabled = true } } },
						play_button_disabled_info = { content = { text = "loc_havoc_play_party_prohibited" } },
					},
					_cb_on_mission_start = function(self)
						self.starts = self.starts + 1
						if self.closes then
							ap.views.havoc_background_view = false
						end
					end,
				}
				return { havoc_order = { data = { rank = 7 }, charges = 2 }, play = play }
			end
			local function to_board(plan, level)
				load(plan)
				ap.journey_ready = true
				ap.blocked = {
					omnissiah = "loc_narrative_unknown_lock_reason",
					requisitorium = "loc_narrative_unknown_lock_reason",
					commissary = "loc_narrative_unknown_lock_reason",
				}
				ap.scene.board, ap.scene.havoc, ap.scene.level = board(), havoc(), level
				ap.views.main_menu_view = true
				run(6)
				for _, state in ipairs({ "StateLoading", "StateGameplay", "GameplayStateInit", "GameplayStateRun" }) do
					mod.on_game_state_changed("enter", state)
				end
				ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = false, "hub", {}
				run(18)
			end

			to_board("stop_at=hub_mission\nboard_mission=true\nduration_s=30\nmission_end=complete\ntimeout_s=2000")
			local board_view = ap.scene.board
			assert.is_true(
				has_echo("autopilot: opening the mission board")
					and ap.opened[#ap.opened].name == "mission_board_view"
					and ap.opened[#ap.opened].context.hub_interaction == true
					and ap.solo_play_starts == 0
					and ap.quits == 0,
				"board_mission did not open the mission board after the hub checks"
			)
			run(3)
			assert.is_true(#board_view.selected == 0, "mission selected before the board synced its missions")
			board_view._has_synced_missions_data = true
			run(2)
			assert.is_true(
				#board_view.selected == 1 and board_view.selected[1] == "m4" and board_view.starts == 0,
				"board_mission did not select the first unlocked common mission"
			)
			run(3)
			assert.is_true(board_view.starts == 0, "Play pressed while the board kept it disabled")
			board_view.can_start_mission, board_view.closes = true, true
			run(1)
			assert.is_true(
				board_view.starts == 1
					and has_echo(
						"autopilot: board mission started (map=dm_d category=common challenge=3 "
							.. "resistance=2 circumstance=nil side_mission=none credits=500 xp=900)"
					),
				"board mission not started"
			)
			mod.on_game_state_changed("exit", "GameplayStateRun")
			mod.on_game_state_changed("enter", "StateLoading")
			ap.game_mode_name, ap.player_unit = "coop_complete_objective", {}
			run(2)
			assert.is_true(
				has_echo("autopilot: mission started") and ap.quits == 0 and ap.solo_play_starts == 0,
				"mission from the board not detected, or SoloPlay started it"
			)

			-- Play stays disabled: the run fails with the board's issue instead of waiting forever.
			to_board("stop_at=hub_mission\nboard_mission=true\ntimeout_s=2000")
			ap.scene.board._has_synced_missions_data = true
			run(40)
			assert.is_true(
				ap.quits == 1
					and has_echo(
						"autopilot: quitting (failed: board_mission: Play stayed disabled "
							.. "(loc_mission_board_view_issue_unknown) after 30 s)"
					)
					and ap.scene.board.starts == 0,
				"disabled Play not a failure"
			)

			-- Play pressed but the board stays open (the start did not go through): a failure, not a hang.
			to_board("stop_at=hub_mission\nboard_mission=true\ntimeout_s=2000")
			ap.scene.board._has_synced_missions_data, ap.scene.board.can_start_mission = true, true
			run(40)
			assert.is_true(
				ap.quits == 1
					and ap.scene.board.starts == 1
					and has_echo(
						"autopilot: quitting (failed: board_mission: the board stayed open after Play after 30 s)"
					),
				"board left open after Play not a failure"
			)

			-- Refusals: online the board matchmakes, and only stop_at=hub_mission starts a mission from the hub.
			rawset(_G, "FULLSOLO_OFFLINE", nil)
			to_board("stop_at=hub_mission\nboard_mission=true\ntimeout_s=2000")
			rawset(_G, "FULLSOLO_OFFLINE", true)
			assert.is_true(
				ap.quits == 1
					and has_echo(
						"autopilot: quitting (failed: board_mission needs FullSoloOffline (online the board "
							.. "matchmakes))"
					)
					and ap.opened[#ap.opened].name ~= "mission_board_view",
				"board_mission ran without FullSoloOffline"
			)
			load("stop_at=hub\nboard_mission=true\ntimeout_s=2000")
			run(1)
			assert.is_true(
				ap.quits == 1 and has_echo("autopilot: quitting (failed: board_mission needs stop_at=hub_mission)"),
				"board_mission accepted without stop_at=hub_mission"
			)

			-- board_circumstance: the first unlocked common mission whose circumstance the board marks (not
			-- "default"); locked and story missions with one are passed over. None marked: the first common
			-- mission, with a line saying so.
			to_board(
				"stop_at=hub_mission\nboard_mission=true\nboard_circumstance=true\nduration_s=30\nmission_end=complete"
					.. "\ntimeout_s=2000"
			)
			local missions = ap.scene.board._filtered_missions
			missions.m1.circumstance, missions.m2.circumstance = "hunting_grounds_01", "darkness_01"
			missions.m3.circumstance, missions.m4.circumstance, missions.m5.circumstance =
				"ventilation_purge_01", "default", "gas_01"
			missions.m6 = { id = "m6", category = "common", displayIndex = 4, map = "dm_f", circumstance = "heat_01" }
			ap.scene.board._has_synced_missions_data, ap.scene.board.can_start_mission, ap.scene.board.closes =
				true, true, true
			run(3)
			assert.is_true(
				table.concat(ap.scene.board.selected, ",") == "m1"
					and has_echo(
						"autopilot: board mission started (map=dm_a "
							.. "category=common challenge=nil resistance=nil circumstance=hunting_grounds_01 side_mission=none credits=nil "
							.. "xp=nil)"
					)
					and not has_echo("board: no"),
				"board_circumstance did not take the first marked mission"
			)
			to_board("stop_at=hub_mission\nboard_mission=true\nboard_circumstance=true\ntimeout_s=2000")
			ap.scene.board._filtered_missions.m4.circumstance = "default"
			ap.scene.board._has_synced_missions_data, ap.scene.board.can_start_mission, ap.scene.board.closes =
				true, true, true
			run(3)
			assert.is_true(
				table.concat(ap.scene.board.selected, ",") == "m4"
					and has_echo(
						"autopilot: board: no unlocked "
							.. "common mission with a circumstance on the board page; taking the first common mission"
					),
				"board_circumstance did not fall back to the first common mission"
			)
			load("stop_at=hub_mission\nboard_circumstance=true\ntimeout_s=2000")
			run(1)
			assert.is_true(
				ap.quits == 1 and has_echo("autopilot: quitting (failed: board_circumstance needs board_mission)"),
				"board_circumstance accepted without board_mission"
			)

			-- side_pickups prefers the first unlocked common mission with a side mission, with board_circumstance
			-- one that also has a circumstance.
			for _, case in ipairs({ { "", "m1" }, { "\nboard_circumstance=true", "m6" } }) do
				to_board(
					"stop_at=hub_mission\nboard_mission=true\nmission_end=run_through\nside_pickups=true"
						.. case[1]
						.. "\ntimeout_s=2000"
				)
				local board_missions = ap.scene.board._filtered_missions
				board_missions.m1.sideMission, board_missions.m2.sideMission =
					"side_mission_grimoire", "side_mission_tome"
				board_missions.m6 = {
					id = "m6",
					category = "common",
					displayIndex = 4,
					map = "dm_f",
					circumstance = "heat_01",
					sideMission = "side_mission_tome",
				}
				ap.scene.board._has_synced_missions_data = true
				run(2)
				assert.is_true(
					table.concat(ap.scene.board.selected, ",") == case[2] and not has_echo("board: no"),
					"side_pickups did not prefer a mission with a side mission" .. case[1]
				)
			end

			-- board_page and board_category: the board turns to the named page as its page indicator does,
			-- then, once the page's mission widgets are shown (a selection without one is cleared,
			-- mission_board_view.lua:771-777; run 32a), takes the first unlocked mission of the category there
			-- (a locked one and a common one are passed over); highest is the last unlocked page; a locked page
			-- fails at once, a page without the category after step_s.
			local function heresy()
				return {
					m7 = {
						id = "m7",
						category = "maelstrom",
						displayIndex = 2,
						map = "dm_g",
						challenge = 4,
						resistance = 4,
						circumstance = "flash_01",
					},
					m8 = { id = "m8", category = "common", displayIndex = 0, map = "dm_h" },
					m9 = { id = "m9", category = "maelstrom", displayIndex = 1, map = "dm_i", locked = true },
				}
			end
			to_board(
				"stop_at=hub_mission\nboard_mission=true\nboard_page=heresy\nboard_category=maelstrom\nduration_s=30"
					.. "\nmission_end=complete\ntimeout_s=2000"
			)
			ap.scene.board.pages[3] = heresy()
			ap.scene.board._has_synced_missions_data, ap.scene.board.can_start_mission, ap.scene.board.closes =
				true, true, true
			run(4)
			assert.is_true(
				#ap.scene.board.selected == 0,
				"mission selected on a turned-to page before its widgets were shown"
			)
			ap.scene.board.turning = false
			run(2)
			assert.is_true(
				table.concat(ap.scene.board.requested, ",") == "3"
					and has_echo("autopilot: board: turning to page heresy")
					and table.concat(ap.scene.board.selected, ",") == "m7"
					and has_echo(
						"autopilot: board mission started (map=dm_g "
							.. "category=maelstrom challenge=4 resistance=4 circumstance=flash_01 side_mission=none credits=nil xp=nil)"
					),
				"board_page and board_category did not start the page's Maelstrom mission"
			)
			to_board("stop_at=hub_mission\nboard_mission=true\nboard_page=highest\ntimeout_s=2000")
			ap.scene.board.pages[3] = heresy()
			ap.scene.board._has_synced_missions_data = true
			run(3)
			ap.scene.board.turning = false
			run(1)
			assert.is_true(
				table.concat(ap.scene.board.requested, ",") == "3"
					and table.concat(ap.scene.board.selected, ",") == "m8",
				"board_page=highest did not turn to the last unlocked page"
			)
			to_board("stop_at=hub_mission\nboard_mission=true\nboard_page=damnation\ntimeout_s=2000")
			ap.scene.board._has_synced_missions_data = true
			run(2)
			assert.is_true(
				ap.quits == 1
					and #ap.scene.board.requested == 0
					and #ap.scene.board.selected == 0
					and has_echo(
						"autopilot: quitting (failed: board_mission: board page damnation is locked for the operative)"
					),
				"locked board page not a failure"
			)
			to_board("stop_at=hub_mission\nboard_mission=true\nboard_category=maelstrom\ntimeout_s=2000")
			ap.scene.board._has_synced_missions_data = true
			run(40)
			assert.is_true(
				ap.quits == 1
					and #ap.scene.board.selected == 0
					and has_echo(
						"autopilot: quitting (failed: board_mission: no unlocked "
							.. "maelstrom mission on the board page after 30 s)"
					),
				"missing Maelstrom mission not a failure"
			)
			for plan, refusal in pairs({
				["stop_at=hub_mission\nboard_page=heresy"] = "board_page needs board_mission",
				["stop_at=mission\nmission_end=complete\nkill_enemies=true"] = "kill_enemies needs mission_end=run_through",
			}) do
				load(plan .. "\ntimeout_s=2000")
				run(1)
				assert.is_true(
					ap.quits == 1 and has_echo("autopilot: quitting (failed: " .. refusal .. ")"),
					"not refused: " .. refusal
				)
			end

			-- The operative's saved private-game toggle is off: the start runs as a private game, which
			-- FullSoloOffline starts alone, and the save has it off again afterwards.
			to_board("stop_at=hub_mission\nboard_mission=true\ntimeout_s=2000")
			local logic = ap.scene.board._mission_board_logic
			ap.scene.board._has_synced_missions_data, ap.scene.board.can_start_mission, ap.scene.board.closes =
				true, true, true
			run(3)
			assert.is_true(
				ap.scene.board.starts == 1
					and ap.scene.board.started_private == true
					and logic._is_private == false
					and logic._save_data.private_match == false
					and (ap.scene.saves or 0) >= 1
					and has_echo(
						"autopilot: board: private game switched on for the start (the operative's setting is restored "
							.. "afterwards)"
					),
				"private game not switched on for the start, or the operative's setting not restored"
			)

			-- havoc_mission: at level 30 the Havoc terminal opens as its hub interaction does; once its order
			-- fetch put it in state "key" with the play view active, Play is pressed only when the view enables
			-- it, and the run goes on with the mission once the terminal closed.
			to_board("stop_at=hub_mission\nhavoc_mission=true\nduration_s=90\nmission_end=opening\ntimeout_s=2000", 30)
			local terminal = ap.scene.havoc
			local play = terminal.play
			assert.is_true(
				has_echo("autopilot: opening the havoc terminal")
					and ap.opened[#ap.opened].name == "havoc_background_view"
					and ap.opened[#ap.opened].context.hub_interaction == true
					and ap.solo_play_starts == 0
					and ap.quits == 0,
				"havoc_mission did not open the Havoc terminal after the hub checks"
			)
			run(3)
			terminal._current_state, terminal._active_view_instance = "key", play
			run(4)
			assert.is_true(play.starts == 0 and ap.quits == 0, "Play pressed while the terminal kept it disabled")
			play._widgets_by_name.play_button.content.hotspot.disabled, play.closes = false, true
			run(1)
			assert.is_true(
				play.starts == 1 and has_echo("autopilot: havoc mission started (rank=7 charges=2)"),
				"havoc mission not started"
			)
			mod.on_game_state_changed("exit", "GameplayStateRun")
			mod.on_game_state_changed("enter", "StateLoading")
			ap.game_mode_name, ap.player_unit = "coop_complete_objective", {}
			run(2)
			assert.is_true(
				has_echo("autopilot: mission started")
					and ap.quits == 0
					and ap.solo_play_starts == 0
					and #ap.scene.board.selected == 0,
				"mission from the Havoc terminal not detected, or another start path ran"
			)
			ap.objective_system.definitions = { bonus = { side = true }, penance = { hidden = true }, main = {} }
			ap.objective_system:start_mission_objective("bonus")
			ap.objective_system:start_mission_objective("penance")
			ap.objective_system:start_mission_objective("main")
			run(21)
			ap.objective_system:end_mission_objective("bonus", 0)
			ap.objective_system:end_mission_objective("penance", 0)
			run(35)
			assert.is_true(
				ap.quits == 0 and ap.objective_system:active_objective("main") ~= nil,
				"a side or hidden objective passed the smoke test, or a stalled objective was pushed"
			)
			ap.objective_system:end_mission_objective("main", 0)
			run(1)
			assert.is_true(
				ap.quits == 1
					and ap.completions == 0
					and has_echo("autopilot: quitting (Havoc main objective completed (main))"),
				"Havoc did not wait for the game's own main objective completion"
			)

			-- A terminal without an order (no_key, off_cadence) fails at once; Play kept disabled fails with
			-- the view's reason after 30 s; below level 30 the terminal is not opened.
			to_board("stop_at=hub_mission\nhavoc_mission=true\ntimeout_s=2000", 30)
			ap.scene.havoc._current_state = "no_key"
			run(1)
			assert.is_true(
				ap.quits == 1
					and has_echo(
						"autopilot: quitting (failed: havoc_mission: the havoc terminal has no order to play "
							.. "(state=no_key))"
					),
				"terminal without an order not a failure"
			)
			to_board("stop_at=hub_mission\nhavoc_mission=true\ntimeout_s=2000", 30)
			ap.scene.havoc._current_state, ap.scene.havoc._active_view_instance = "key", ap.scene.havoc.play
			run(40)
			assert.is_true(
				ap.quits == 1
					and ap.scene.havoc.play.starts == 0
					and has_echo(
						"autopilot: quitting (failed: havoc_mission: Play stayed "
							.. "disabled (loc_havoc_play_party_prohibited) after 30 s)"
					),
				"disabled havoc Play not a failure"
			)
			to_board("stop_at=hub_mission\nhavoc_mission=true\ntimeout_s=2000", 29)
			assert.is_true(
				ap.quits == 1
					and has_echo("autopilot: quitting (failed: havoc_mission needs operative level 30 (level=29))")
					and ap.opened[#ap.opened].name ~= "havoc_background_view",
				"havoc_mission ran below level 30"
			)

			-- Refusals: offline only, stop_at=hub_mission only, and not together with board_mission.
			rawset(_G, "FULLSOLO_OFFLINE", nil)
			to_board("stop_at=hub_mission\nhavoc_mission=true\ntimeout_s=2000", 30)
			rawset(_G, "FULLSOLO_OFFLINE", true)
			assert.is_true(
				ap.quits == 1
					and has_echo(
						"autopilot: quitting (failed: havoc_mission needs FullSoloOffline (online the terminal "
							.. "activates the account's order))"
					)
					and ap.opened[#ap.opened].name ~= "havoc_background_view",
				"havoc_mission ran without FullSoloOffline"
			)
			load("stop_at=hub\nhavoc_mission=true\ntimeout_s=2000")
			run(1)
			assert.is_true(
				ap.quits == 1 and has_echo("autopilot: quitting (failed: havoc_mission needs stop_at=hub_mission)"),
				"havoc_mission accepted without stop_at=hub_mission"
			)
			load("stop_at=hub_mission\nhavoc_mission=true\nboard_mission=true\ntimeout_s=2000")
			run(1)
			assert.is_true(
				ap.quits == 1
					and has_echo(
						"autopilot: quitting (failed: havoc_mission and board_mission both start the hub "
							.. "mission; pick one)"
					),
				"havoc_mission accepted together with board_mission"
			)
		end
	end)

	-- expedition_mission: the expedition terminal opens; once it fetched its nodes and their enter
	-- animation finished, the highest unlocked danger page with an unlocked node that has a mission of
	-- that danger is turned to (a locked node and the quickplay button are passed over), the node
	-- selected, the private game switched on and restored in the save, Play pressed once allowed, and
	-- the expedition completes as an extraction.
	it("expedition_mission starts a node mission from the expedition terminal", function()
		local function expedition()
			-- The test opens Play (can) for a private game alone, as FullSoloOffline does; left closed, the
			-- view shows the online refusal.
			local view = {
				fetched = false,
				anim = false,
				can = false,
				starts = 0,
				_page_index = 1,
				_current_match_visibility = "public",
				_info_text = "loc_mission_board_cannot_private_match",
				save_data = { private_match = false },
				_page_settings = {
					{ name = "malice", is_unlocked = true, filter = { challenge = 2, resistance = 2 } },
					{ name = "heresy", is_unlocked = true, filter = { challenge = 3, resistance = 3 } },
					{ name = "damnation", is_unlocked = false, filter = { challenge = 4, resistance = 4 } },
				},
				_selectables = {
					{
						id = "n1",
						unlock_status = "locked",
						missions = { { id = "e0", challenge = 3, resistance = 3 } },
					},
					{
						id = "n2",
						unlock_status = "unlocked",
						missions = { { id = "e1", map = "exp_a", challenge = 2, resistance = 2 } },
					},
					{
						id = "n3",
						unlock_status = "unlocked",
						missions = {
							{ id = "e2", map = "exp_b", challenge = 3, resistance = 3, credits = 700, xp = 1200 },
							{ id = "e3", map = "exp_b", challenge = 4, resistance = 4 },
						},
					},
					{ id = "quickplay_button", unlock_status = "unlocked" },
				},
				get_has_fetched = function(self)
					return self.fetched
				end,
				node_enter_anim_finished = function(self)
					return self.anim
				end,
				_is_quickplay_button = function(_, node)
					return node ~= nil and node.id == "quickplay_button"
				end,
				_find_mission_of_difficulty = function(_, missions, challenge, resistance)
					for _, mission in ipairs(missions or {}) do
						if mission.challenge == challenge and mission.resistance == resistance then
							return mission
						end
					end
					return nil
				end,
				-- request_page_at turns only to an unlocked page (expedition_view.lua:1182-1190).
				request_page_at = function(self, index)
					if self._page_settings[index].is_unlocked then
						self._page_index = index
					end
				end,
				_set_hovered = function(self, node)
					self.hovered = node
				end,
				_set_selection = function(self, node)
					self.selection = node
				end,
				get_selection = function(self)
					return self.selection
				end,
				get_selected_mission_data = function(self)
					local filter = self._page_settings[self._page_index].filter
					return self:_find_mission_of_difficulty(
						self.selection and self.selection.missions,
						filter.challenge,
						filter.resistance
					)
				end,
				get_can_start_mission = function(self)
					return self.can, "warning", self._info_text
				end,
				cb_toggle_private_match = function(self)
					self._current_match_visibility = "private"
					self.save_data.private_match = true
				end,
				cb_start_selected_mission = function(self)
					self.starts = self.starts + 1
					self.started_private = self._current_match_visibility == "private"
					self.started_mission = self:get_selected_mission_data()
					ap.views.expedition_view = false
				end,
			}
			ap.scene.ui.expedition_view = view
			return view
		end

		local enter =
			to_hub("stop_at=hub_mission\nexpedition_mission=true\nduration_s=30\nmission_end=complete\ntimeout_s=2000")
		local view = expedition()
		enter(18)
		assert.is_true(
			has_echo("autopilot: opening the expedition terminal")
				and ap.opened[#ap.opened].name == "expedition_view"
				and ap.opened[#ap.opened].context.hub_interaction == true
				and ap.solo_play_starts == 0
				and ap.quits == 0,
			"expedition_mission did not open the expedition terminal after the hub checks"
		)
		view.fetched = true
		run(2)
		assert.is_true(view.selection == nil, "node selected before the nodes' enter animation finished")
		view.anim = true
		run(2)
		assert.is_true(
			view.selection == view._selectables[3]
				and view.hovered == view._selectables[3]
				and view._page_index == 2
				and view._current_match_visibility == "private"
				and has_echo("autopilot: expedition: selected node n3 on page heresy")
				and has_echo(
					"autopilot: expedition: private game switched on for the start (the operative's setting is "
						.. "restored afterwards)"
				),
			"expedition_mission did not select the highest unlocked danger's node with the private game on"
		)
		run(2)
		assert.is_true(view.starts == 0, "Play pressed while the terminal kept it locked")
		view.can = true
		run(1)
		assert.is_true(
			view.starts == 1
				and view.started_private == true
				and view.started_mission.id == "e2"
				and view.save_data.private_match == false
				and has_echo(
					"autopilot: expedition mission started (node=n3 map=exp_b challenge=3 resistance=3 "
						.. "credits=700 xp=1200)"
				),
			"expedition node mission not started, or the private-game setting not restored"
		)
		into_mission("expedition")
		assert.is_true(
			has_echo("autopilot: mission started")
				and ap.completions == 1
				and ap.scene.completion_reason == "extracted"
				and has_echo("autopilot: completing the mission as an extraction"),
			"expedition from the terminal not completed as an extraction"
		)

		enter =
			to_hub("stop_at=hub_mission\nexpedition_mission=true\nduration_s=30\nmission_end=opening\ntimeout_s=2000")
		view = expedition()
		view.fetched, view.anim, view.can = true, true, true
		local loot = 0
		ap.scene.mode = {
			get_loot_handler = function()
				return {
					collected_team_loot_by_type = function(_, kind)
						return kind == "small" and loot or 0
					end,
				}
			end,
		}
		ap.pickup_system = new_pickup_system({ "small_clip", "expedition_loot_small_tier_1" })
		local remnant = ap.pickup_system._spawned_pickups[2]
		remnant.interactee = new_interactee("expeditions_loot")
		enter(18)
		run(3)
		into_mission("expedition", 26)
		assert.is_true(
			ap.scene.stopped_target == remnant and ap.quits == 0,
			"pickup input alone passed the Expedition check"
		)
		loot = 5
		run(1)
		assert.is_true(
			ap.quits == 1
				and ap.completions == 0
				and has_echo("autopilot: quitting (Expedition Tech Remnants collected (5))"),
			"Expedition did not wait for the game's own loot total"
		)

		-- No unlocked node with a mission at an unlocked danger: a failure at once.
		enter = to_hub("stop_at=hub_mission\nexpedition_mission=true\ntimeout_s=2000")
		view = expedition()
		view.fetched, view.anim = true, true
		view._selectables[2].unlock_status, view._selectables[3].unlock_status = "unlockable", "locked"
		enter(18)
		run(2)
		assert.is_true(
			ap.quits == 1
				and view.selection == nil
				and has_echo(
					"autopilot: quitting (failed: expedition_mission: no unlocked expedition node has a mission "
						.. "at an unlocked danger)"
				),
			"expedition terminal without a playable node not a failure"
		)
	end)

	-- board_campaign: the board opens its Special Assignments page, switches to the campaign's panel and
	-- selects the first mission in the campaign's order that the page lists and the board does not
	-- lock (a mission of another danger and a locked one are passed over); a campaign missing from the
	-- panel fails at once, a campaign without an unlocked mission after 30 s.
	it("board_campaign starts a story mission from the Special Assignments page", function()
		local function campaign_board()
			local list = {
				shown = false,
				opens = 0,
				campaign = "player-journey",
				orders = {
					["player-journey"] = { { mission = "km_a" }, { mission = "km_b" } },
					["no-mans-land"] = { { mission = "nml_a" }, { mission = "nml_b" }, { mission = "nml_c" } },
				},
				-- The page danger's story missions by map (refresh_mission_list
				-- view_element_campaign_mission_list.lua:1286-1315); nml_a has none at this danger.
				page = {
					km_a = { id = "s1", map = "km_a", category = "story", campaign = "player-journey", locked = true },
					km_b = { id = "s2", map = "km_b", category = "story", campaign = "player-journey", locked = true },
					nml_b = {
						id = "s5",
						map = "nml_b",
						category = "story",
						campaign = "no-mans-land",
						challenge = 3,
						resistance = 2,
						credits = 300,
						xp = 500,
					},
					nml_c = { id = "s6", map = "nml_c", category = "story", campaign = "no-mans-land" },
				},
				visible = function(self)
					return self.shown
				end,
				is_playing_transition_animation = function()
					return false
				end,
				selected_campaign_id = function(self)
					return self.campaign
				end,
				_get_campaign_missions = function(self, campaign)
					return self.orders[campaign] or {}
				end,
				_get_mission_by_key = function(self, map)
					return self.page[map]
				end,
			}
			local function panel(id)
				return {
					content = {
						id = id,
						panel_button_hotspot = {
							pressed_callback = function()
								list.campaign = id
							end,
						},
					},
				}
			end
			list._panel_button_widgets = { panel("player-journey"), panel("no-mans-land") }
			local board = {
				_has_synced_missions_data = false,
				_page_index = 1,
				_filtered_missions = { m1 = { id = "m1", category = "common", displayIndex = 1, map = "dm_a" } },
				_widgets_by_name = { m1 = {} },
				_mission_board_logic = {
					is_mission_locked = function(_, mission)
						return mission.locked == true
					end,
					_is_private = false,
					is_private_match = function(self)
						return self._is_private
					end,
					set_private_matchmaking = function(self, value)
						self._is_private = value
					end,
				},
				_current_issue_key = "loc_mission_board_view_issue_unknown",
				can_start_mission = false,
				selected = {},
				starts = 0,
				list = list,
				_element = function(_, name)
					return name == "mission_list" and list or nil
				end,
				_callback_open_replay_campaign_missions_view = function()
					list.opens, list.shown = list.opens + 1, true
				end,
				set_selected_mission = function(self, id)
					self.selected[#self.selected + 1] = id
				end,
				_callback_start_selected_mission = function(self)
					self.starts = self.starts + 1
					ap.views.mission_board_view = false
				end,
			}
			ap.scene.board = board
			return board
		end

		local enter = to_hub(
			"stop_at=hub_mission\nboard_mission=true\nboard_campaign=no-mans-land\nduration_s=30\nmission_end=complete"
				.. "\ntimeout_s=2000"
		)
		local board = campaign_board()
		enter(18)
		assert.is_true(
			has_echo("soloplay_mode=normal, board_campaign=no-mans-land, kill_enemies=false")
				and has_echo("autopilot: opening the mission board"),
			"board_campaign not parsed, or the board not opened"
		)
		board._has_synced_missions_data = true
		run(5)
		assert.is_true(
			board.list.opens == 1
				and has_echo("autopilot: board: opening Special Assignments")
				and has_echo("autopilot: board: switching Special Assignments to campaign no-mans-land")
				and table.concat(board.selected, ",") == "s5",
			"board_campaign did not select the campaign's first unlocked story mission"
		)
		board.can_start_mission = true
		run(1)
		assert.is_true(
			board.starts == 1
				and has_echo(
					"autopilot: board mission started (map=nml_b category=story challenge=3 resistance=2 "
						.. "circumstance=nil side_mission=none credits=300 xp=500)"
				),
			"Special Assignments mission not started"
		)

		enter = to_hub("stop_at=hub_mission\nboard_mission=true\nboard_campaign=spillway\ntimeout_s=2000")
		board = campaign_board()
		board._has_synced_missions_data = true
		enter(18)
		run(3)
		assert.is_true(
			ap.quits == 1
				and #board.selected == 0
				and has_echo(
					"autopilot: quitting (failed: board_mission: campaign spillway is not on the Special Assignments page)"
				),
			"campaign missing from the panel not a failure"
		)
		enter = to_hub("stop_at=hub_mission\nboard_mission=true\nboard_campaign=player-journey\ntimeout_s=2000")
		board = campaign_board()
		board._has_synced_missions_data = true
		enter(18)
		run(40)
		assert.is_true(
			ap.quits == 1
				and #board.selected == 0
				and has_echo(
					"autopilot: quitting (failed: board_mission: no unlocked player-journey story mission "
						.. "on the board page after 30 s)"
				),
			"campaign without an unlocked mission not a failure"
		)

		local plan =
			"stop_at=hub_mission\nboard_mission=true\nboard_campaign=no-mans-land\nboard_map=nml_c\nhorde_first_wave=false"
		enter = to_hub(plan)
		board = campaign_board()
		board._has_synced_missions_data = true
		enter(18)
		run(5)
		assert.same({ "s6" }, board.selected, "first eligible mission took precedence over the requested map")

		enter = to_hub(plan)
		board = campaign_board()
		board._has_synced_missions_data, board.list.page.nml_c.locked = true, true
		enter(18)
		run(40)
		assert.same({}, board.selected, "the locked requested map fell back to an earlier mission")
		assert.is_true(
			has_echo("autopilot: quitting (failed: board_mission: story mission nml_c missing or locked after 30 s)")
		)
	end)
end)
