-- stop_at=hub|hub_mission: the hub checks, the mission start from the hub, havoc_reward and exchange_offers. The mocks
-- are in autopilot_helper.lua.
-- luacheck: globals CLASS HEALTH_ALIVE Vector3 Vector3Box package
describe("autopilot", function()
	local ap = dofile("tests/autopilot_helper.lua")
	local credits_offer, has_echo, count, echo_index, mod, load, run, to_hub =
		ap.credits_offer, ap.has_echo, ap.count, ap.echo_index, ap.mod, ap.load, ap.run, ap.to_hub

	-- stop_at=hub: the main menu continues like its Play button (the game then finds the session
	-- itself); in the hub the run waits for the journey data,
	-- reports the facilities, buys, opens the credits vendor for HUB_VIEW_SHOWN_S, then every other
	-- unlocked facility for HUB_FACILITY_SHOWN_S, then the inventory as its hotkey does for
	-- HUB_INVENTORY_SHOWN_S, and quits.
	it("stop_at=hub visits the hub's facilities and quits", function()
		load("stop_at=hub\nbuy_offer=credits\ntimeout_s=1000")
		ap.views.main_menu_view = true
		run(6)
		assert.is_true(
			has_echo("autopilot: continuing to the hub")
				and count(ap.events, "event_state_main_menu_continue") == 1
				and ap.solo_play_starts == 0
				and #ap.purchases == 0,
			"hub not continued from the main menu, or bought there"
		)
		assert.is_true(#ap.mechanism_calls == 0, "the hub was booted by the autopilot instead of the game")
		for _, state in ipairs({ "StateLoading", "StateGameplay", "GameplayStateInit", "GameplayStateRun" }) do
			mod.on_game_state_changed("enter", state)
		end
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit, ap.menu_view = false, "hub", {}, nil
		run(1)
		assert.is_true(has_echo("autopilot: hub reached") and ap.quits == 0, "hub not reached")
		run(5)
		assert.is_true(
			not has_echo("hub facility") and #ap.opened == 0,
			"facilities checked before the journey data loaded"
		)
		ap.journey_ready, ap.blocked = true, { omnissiah = "loc_narrative_unknown_lock_reason" }
		run(1)
		local facility_echoes = {
			"autopilot: hub facility credits_vendor_background_view unlocked",
			"autopilot: hub facility crafting_view blocked (loc_narrative_unknown_lock_reason)",
			"autopilot: hub facility contracts_background_view unlocked",
			"autopilot: hub facility cosmetics_vendor_background_view unlocked",
		}
		for i = 2, #facility_echoes do
			local before, after = echo_index(facility_echoes[i - 1]), echo_index(facility_echoes[i])
			assert.is_true(
				before and after and before < after,
				"facility echo missing or out of order: " .. facility_echoes[i]
			)
		end
		assert.is_true(
			table.concat(ap.block_queries, ",")
				== "hub_facility:armoury,hub_facility:omnissiah,hub_facility:requisitorium,"
					.. "hub_facility:commissary",
			"block reasons not asked as the view interaction does"
		)
		run(4)
		local hub_bought = echo_index("autopilot: bought offer 1 of 1 price=300 credits; items=1")
		local hub_balance = echo_index("autopilot: wallet credits=700 marks=50 plasteel=7 diamantine=?")
		assert.is_true(
			hub_bought and hub_balance and hub_bought < hub_balance and #ap.purchases == 1,
			"hub purchase not reported"
		)
		assert.is_true(has_echo("autopilot: operative level=12 gear=2"), "hub level not read from the local player")
		assert.is_true(
			#ap.opened == 1
				and ap.opened[1].name == "credits_vendor_background_view"
				and ap.opened[1].context.hub_interaction == true,
			"vendor not opened like the hub interaction"
		)
		run(1)
		assert.is_true(
			has_echo("autopilot: hub view credits_vendor_background_view opened"),
			"vendor open not reported"
		)
		run(4)
		assert.is_true(#ap.closed == 0 and ap.quits == 0, "vendor closed early")
		run(1)
		assert.is_true(#ap.closed == 1 and ap.closed[1] == "credits_vendor_background_view", "vendor not closed")
		-- crafting_view is blocked; contracts and cosmetics open in turn, each for 3 s.
		for _, view_name in ipairs({ "contracts_background_view", "cosmetics_vendor_background_view" }) do
			local opened_before = #ap.opened
			run(1)
			assert.is_true(
				#ap.opened == opened_before + 1
					and ap.opened[#ap.opened].name == view_name
					and ap.opened[#ap.opened].context.hub_interaction == true,
				view_name .. " not opened"
			)
			run(1)
			assert.is_true(
				has_echo("autopilot: hub view " .. view_name .. " opened"),
				view_name .. " open not reported"
			)
			run(2)
			assert.is_true(ap.closed[#ap.closed] ~= view_name, view_name .. " closed early")
			run(1)
			assert.is_true(ap.closed[#ap.closed] == view_name, view_name .. " not closed")
		end
		assert.is_true(#ap.opened == 3 and ap.quits == 0, "a blocked facility was opened, or quit early")
		run(1)
		assert.is_true(
			#ap.opened == 4 and ap.opened[4].name == "inventory_background_view" and ap.opened[4].context == nil,
			"inventory not opened like its hotkey"
		)
		run(1)
		assert.is_true(has_echo("autopilot: hub view inventory_background_view opened"), "inventory open not reported")
		run(4)
		assert.is_true(ap.closed[#ap.closed] ~= "inventory_background_view" and ap.quits == 0, "inventory closed early")
		run(1)
		assert.is_true(ap.closed[#ap.closed] == "inventory_background_view" and ap.quits == 0, "inventory not closed")
		run(1)
		assert.is_true(ap.quits == 1 and has_echo("autopilot: quitting (hub checks done)"), "hub checks did not quit")
	end)

	-- Missing journey data and a vendor that never opens are reported; the checks still finish and
	-- the run fails with the first failure.
	it("reports missing journey data and a vendor that never opens", function()
		load("stop_at=hub\ntimeout_s=1000")
		ap.vendor_activates = false
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = false, "hub", {}
		run(1)
		run(29)
		assert.is_true(not has_echo("hub journey data missing"), "journey data given up before 30 s")
		run(1)
		assert.is_true(
			has_echo("autopilot: hub journey data missing") and #ap.block_queries == 0,
			"missing journey data not reported"
		)
		run(2)
		assert.is_true(
			#ap.opened == 1 and #ap.purchases == 0 and ap.quits == 0,
			"vendor not opened, or bought without buy_offer"
		)
		run(10)
		assert.is_true(
			has_echo("autopilot: hub view credits_vendor_background_view failed (not active after 10 s)"),
			"vendor open failure not reported"
		)
		run(1)
		assert.is_true(
			#ap.opened == 2 and ap.opened[2].name == "inventory_background_view" and ap.quits == 0,
			"inventory not opened"
		)
		run(10)
		assert.is_true(
			has_echo("autopilot: hub view inventory_background_view failed (not active after 10 s)"),
			"inventory open failure not reported"
		)
		run(1)
		assert.is_true(
			ap.quits == 1 and has_echo("autopilot: quitting (failed: hub journey data missing)"),
			"hub run did not fail with the first failure"
		)
	end)

	-- A vendor view that never opens fails the run; blocked facilities and other facility views that
	-- do not open are only reported.
	it("fails on a vendor view that never opens, only reports other facilities", function()
		load("stop_at=hub\nafter_end=main_menu\ntimeout_s=1000")
		ap.vendor_activates, ap.journey_ready, ap.blocked =
			false, true, { omnissiah = "loc_narrative_unknown_lock_reason" }
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = false, "hub", {}
		run(4)
		assert.is_true(#ap.opened == 1 and ap.quits == 0, "vendor not opened")
		run(9)
		assert.is_true(not has_echo("hub view credits_vendor_background_view failed"), "vendor given up before 10 s")
		run(1)
		assert.is_true(
			has_echo("autopilot: hub view credits_vendor_background_view failed (not active after 10 s)")
				and ap.quits == 0,
			"vendor failure not reported"
		)
		run(1)
		assert.is_true(
			#ap.opened == 2 and ap.opened[2].name == "contracts_background_view",
			"next unlocked facility not opened"
		)
		run(10)
		assert.is_true(
			has_echo("autopilot: hub view contracts_background_view failed (not active after 10 s)") and ap.quits == 0,
			"facility view failure not reported"
		)
		run(11)
		assert.is_true(
			#ap.opened == 3
				and has_echo("autopilot: hub view cosmetics_vendor_background_view failed (not active after 10 s)")
				and ap.quits == 0,
			"last facility view not tried"
		)
		run(12)
		assert.is_true(
			#ap.opened == 4 and has_echo("autopilot: hub view inventory_background_view failed (not active after 10 s)"),
			"inventory not tried after the facilities"
		)
		assert.is_true(
			ap.quits == 1
				and has_echo(
					"autopilot: quitting (failed: hub view credits_vendor_background_view (not active "
						.. "after 10 s))"
				)
				and count(ap.leaves, "exit_to_main_menu") == 0,
			"vendor failure did not fail the run"
		)
	end)

	-- A failed hub purchase is reported, the vendor still opens, and the run fails with the purchase.
	it("reports a failed hub purchase and fails the run with it", function()
		load("stop_at=hub\nbuy_offer=credits\ntimeout_s=1000")
		ap.offers = { credits_offer("active", 5000) }
		ap.journey_ready = true
		ap.blocked = {
			omnissiah = "loc_narrative_unknown_lock_reason",
			requisitorium = "loc_narrative_unknown_lock_reason",
			commissary = "loc_narrative_unknown_lock_reason",
		}
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = false, "hub", {}
		run(5)
		assert.is_true(
			has_echo("autopilot: purchase failed (no affordable active offer of 1)")
				and #ap.opened == 1
				and ap.quits == 0,
			"failed hub purchase not reported, or the vendor skipped"
		)
		run(14)
		assert.is_true(
			ap.quits == 1
				and has_echo("autopilot: quitting (failed: purchase failed (no affordable active offer of 1))"),
			"failed hub purchase not a failure"
		)
	end)

	-- stop_at=hub ends the run on StateError instead of waiting for the timeout.
	it("stop_at=hub ends the run on StateError", function()
		load("stop_at=hub\ntimeout_s=1000")
		ap.views.main_menu_view = true
		run(6)
		mod.on_game_state_changed("enter", "StateError")
		assert.is_true(
			ap.quits == 1 and has_echo("autopilot: quitting (failed: hub run left the path (StateError))"),
			"StateError did not end the hub run"
		)
	end)

	-- stop_at=hub_mission: the hub checks pass, then a SoloPlay mission starts from the hub and runs
	-- as with stop_at=mission.
	it("stop_at=hub_mission starts a SoloPlay mission after the hub checks", function()
		load("stop_at=hub_mission\nduration_s=30\nmission_end=complete\ntimeout_s=2000")
		ap.journey_ready = true
		ap.blocked = {
			omnissiah = "loc_narrative_unknown_lock_reason",
			requisitorium = "loc_narrative_unknown_lock_reason",
			commissary = "loc_narrative_unknown_lock_reason",
		}
		ap.views.main_menu_view = true
		run(6)
		assert.is_true(
			has_echo("autopilot: continuing to the hub") and ap.solo_play_starts == 0,
			"hub_mission did not continue to the hub"
		)
		for _, state in ipairs({ "StateLoading", "StateGameplay", "GameplayStateInit", "GameplayStateRun" }) do
			mod.on_game_state_changed("enter", state)
		end
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = false, "hub", {}
		run(10)
		assert.is_true(
			has_echo("autopilot: hub view credits_vendor_background_view opened")
				and ap.solo_play_starts == 0
				and ap.quits == 0,
			"mission started before the hub checks finished"
		)
		run(7)
		assert.is_true(
			has_echo("autopilot: hub view inventory_background_view opened") and ap.solo_play_starts == 0,
			"mission started before the inventory closed"
		)
		run(1)
		assert.is_true(
			ap.solo_play_starts == 1
				and ap.scene.solo_modes[1] == "normal"
				and ap.quits == 0
				and has_echo("autopilot: starting the SoloPlay mission from the hub")
				and not has_echo("quitting (hub checks done)"),
			"SoloPlay mission not started from the hub"
		)
		mod.on_game_state_changed("exit", "GameplayStateRun")
		mod.on_game_state_changed("enter", "StateLoading")
		assert.is_true(ap.quits == 0, "leaving the hub ended the run")
		ap.game_mode_name, ap.player_unit = "coop_complete_objective", {}
		run(1)
		assert.is_true(has_echo("autopilot: mission started"), "mission from the hub not detected")
		run(49)
		assert.is_true(ap.completions == 0, "completed before duration_s")
		run(1)
		assert.is_true(
			ap.completions == 1 and has_echo("autopilot: completing the mission"),
			"mission from the hub not completed"
		)
		mod.on_game_state_changed("exit", "GameplayStateRun")
		assert.is_true(
			ap.quits == 1 and has_echo("autopilot: quitting (mission ended)"),
			"mission from the hub did not end the run"
		)
	end)

	-- soloplay_mode=expedition: SoloPlay's launcher starts its expedition at the main menu or from the
	-- hub, and the expedition game mode runs and completes as a mission.
	it("soloplay_mode=expedition starts and completes an expedition", function()
		load("soloplay_mode=expedition\nduration_s=30\nmission_end=complete\ntimeout_s=2000")
		ap.views.main_menu_view = true
		run(6)
		assert.is_true(
			ap.solo_play_starts == 1
				and ap.scene.solo_modes[1] == "expedition"
				and has_echo("autopilot: starting the SoloPlay expedition from the main menu"),
			"expedition not started at the main menu"
		)
		load("stop_at=hub_mission\nsoloplay_mode=expedition\nduration_s=30\nmission_end=complete\ntimeout_s=2000")
		ap.journey_ready = true
		ap.blocked = {
			omnissiah = "loc_narrative_unknown_lock_reason",
			requisitorium = "loc_narrative_unknown_lock_reason",
			commissary = "loc_narrative_unknown_lock_reason",
		}
		ap.views.main_menu_view = true
		run(6)
		for _, state in ipairs({ "StateLoading", "StateGameplay", "GameplayStateInit", "GameplayStateRun" }) do
			mod.on_game_state_changed("enter", state)
		end
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = false, "hub", {}
		run(18)
		assert.is_true(
			ap.solo_play_starts == 1
				and ap.scene.solo_modes[1] == "expedition"
				and has_echo("autopilot: starting the SoloPlay expedition from the hub"),
			"expedition not started from the hub"
		)
		mod.on_game_state_changed("exit", "GameplayStateRun")
		mod.on_game_state_changed("enter", "StateLoading")
		ap.game_mode_name, ap.player_unit = "expedition", {}
		run(51)
		assert.is_true(
			has_echo("autopilot: mission started")
				and ap.completions == 1
				and has_echo("autopilot: completing the mission as an extraction")
				and ap.scene.completion_reason == "extracted",
			"expedition not completed as an extraction"
		)
		-- Refusals: the board and the terminal start their own missions, only the main menu and the hub
		-- start one, and an expedition has no single main path to run through.
		for plan, refusal in pairs({
			["stop_at=hub_mission\nsoloplay_mode=expedition\nboard_mission=true"] = "soloplay_mode=expedition starts through "
				.. "SoloPlay; not with board_mission",
			["stop_at=hub_mission\nsoloplay_mode=expedition\nexpedition_mission=true"] = "soloplay_mode=expedition starts "
				.. "through SoloPlay; not with expedition_mission",
			["stop_at=hub\nsoloplay_mode=expedition"] = "soloplay_mode=expedition needs stop_at=mission or hub_mission",
			["soloplay_mode=expedition\nmission_end=run_through"] = "soloplay_mode=expedition"
				.. " needs mission_end quit or complete",
		}) do
			load(plan .. "\ntimeout_s=2000")
			ap.views.main_menu_view = true
			run(6)
			assert.is_true(
				ap.quits == 1
					and ap.solo_play_starts == 0
					and has_echo("autopilot: quitting (failed: " .. refusal .. ")"),
				"expedition plan not refused: " .. refusal
			)
		end
	end)

	-- missions=2 with after_end=hub: after the first mission the game returns to the hub by itself;
	-- the run reports the mission and the operative there and starts the next mission from the hub
	-- without the hub checks, and quits back in the hub after the second.
	it("missions=2 with after_end=hub runs a second mission from the hub after hub_wait_s", function()
		load(
			"stop_at=hub_mission\nafter_end=hub\nmissions=2\nhub_wait_s=10\nduration_s=30\nmission_end=complete\ntimeout_s=3000"
		)
		ap.journey_ready = true
		ap.blocked = {
			omnissiah = "loc_narrative_unknown_lock_reason",
			requisitorium = "loc_narrative_unknown_lock_reason",
			commissary = "loc_narrative_unknown_lock_reason",
		}
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit, ap.menu_view = false, "hub", {}, nil
		run(18)
		assert.is_true(ap.solo_play_starts == 1 and #ap.opened == 2, "first mission not started after the hub checks")
		local hub_queries = #ap.block_queries
		for mission = 1, 2 do
			mod.on_game_state_changed("exit", "GameplayStateRun")
			ap.game_mode_name, ap.player_unit, ap.end_conditions = "coop_complete_objective", {}, false
			run(1)
			assert.is_true(
				count(ap.echoes, "autopilot: mission started") == mission,
				"mission " .. mission .. " not detected"
			)
			run(50)
			assert.is_true(ap.completions == mission, "mission " .. mission .. " not completed")
			ap.end_conditions = true
			run(1)
			mod.on_game_state_changed("exit", "GameplayStateRun")
			ap.game_mode_name, ap.player_unit = nil, nil
			run(5)
			assert.is_true(ap.quits == 0 and #ap.leaves == 0, "left or quit while the game went back to the hub")
			ap.game_mode_name, ap.player_unit = "hub", {}
			run(2)
			assert.is_true(
				has_echo(string.format("autopilot: mission %d of 2 ended (won)", mission)),
				"mission " .. mission .. " not reported"
			)
			if mission == 1 then
				run(6)
				assert.is_true(ap.solo_play_starts == 1, "second mission started before hub_wait_s")
				run(5)
			end
		end
		assert.is_true(
			count(ap.echoes, "autopilot: operative level=12 gear=2") >= 3
				and ap.solo_play_starts == 2
				and #ap.opened == 2
				and #ap.block_queries == hub_queries,
			"second hub visit ran the hub checks, or the operative not reported"
		)
		assert.is_true(
			ap.quits == 1 and has_echo("autopilot: quitting (returned to the hub)"),
			"did not quit after the last mission"
		)
	end)

	-- stop_at=hub_mission: a failed hub check quits before any mission; SoloPlay refusing the hub
	-- start fails the run.
	it("stop_at=hub_mission quits on a failed hub check or a refused hub start", function()
		load("stop_at=hub_mission\ntimeout_s=2000")
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = false, "hub", {}
		run(55)
		assert.is_true(
			ap.quits == 1
				and has_echo("autopilot: quitting (failed: hub journey data missing)")
				and ap.solo_play_starts == 0,
			"failed hub check did not stop hub_mission before the mission"
		)
		load("stop_at=hub_mission\ntimeout_s=2000")
		ap.journey_ready, ap.solo_play_can_start = true, false
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = false, "hub", {}
		run(45)
		assert.is_true(
			ap.quits == 1
				and has_echo("autopilot: quitting (failed: SoloPlay cannot start a mission from this hub)")
				and ap.solo_play_starts == 0,
			"SoloPlay refusal not a failure"
		)
	end)

	-- havoc_reward: after the contracts the Havoc terminal opens; once it entered, an ended week's
	-- reward is logged by currency, its presentation shown and continued, and the terminal closed;
	-- without a reward that is logged. Below level 30 the step fails without opening the terminal.
	it("havoc_reward logs and continues the Havoc terminal's weekly reward", function()
		local function terminal(rewards)
			local view = {
				_entered = true,
				_current_state = "key",
				_rewards = rewards,
				entered = function(self)
					return self._entered
				end,
			}
			local presentation = {
				continues = 0,
				entered = function()
					return true
				end,
				-- The continue resets the terminal (havoc_background_view.lua:425-443).
				cb_on_continue_pressed = function(self)
					self.continues = self.continues + 1
					view._rewards = nil
					ap.views.havoc_reward_presentation_view = false
				end,
			}
			ap.scene.ui.havoc_background_view, ap.scene.ui.havoc_reward_presentation_view = view, presentation
			-- The terminal presents the reward on entering (on_enter :245-262).
			ap.views.havoc_reward_presentation_view = rewards ~= nil
			return view, presentation
		end

		local enter = to_hub("stop_at=hub\nhavoc_reward=true\ntimeout_s=2000", 30)
		local _, presentation =
			terminal({ type = "week", rewards = { marks = 500, credits = 2000 }, previous = { rank = 12 } })
		enter(60)
		assert.is_true(
			has_echo("autopilot: havoc reward: opening the havoc terminal")
				and has_echo("autopilot: havoc reward week rank=12 credits=2000 marks=500")
				and presentation.continues == 1
				and has_echo("autopilot: havoc reward: presentation closed")
				and count(ap.closed, "havoc_background_view") == 1
				and ap.quits == 1
				and has_echo("autopilot: quitting (hub checks done)"),
			"weekly Havoc reward not logged, continued and closed"
		)
		local havoc_opened = false
		for _, entry in ipairs(ap.opened) do
			havoc_opened = havoc_opened
				or entry.name == "havoc_background_view" and entry.context.hub_interaction == true
		end
		assert.is_true(havoc_opened, "Havoc terminal not opened as its hub interaction does")

		enter = to_hub("stop_at=hub\nhavoc_reward=true\ntimeout_s=2000", 30)
		terminal(nil)
		enter(60)
		assert.is_true(
			has_echo("autopilot: havoc reward: none offered (state=key)")
				and count(ap.closed, "havoc_background_view") == 1
				and has_echo("autopilot: quitting (hub checks done)"),
			"terminal without a reward not logged as none"
		)

		enter = to_hub("stop_at=hub\nhavoc_reward=true\ntimeout_s=2000", 29)
		terminal(nil)
		enter(60)
		local havoc_opened_low = false
		for _, entry in ipairs(ap.opened) do
			havoc_opened_low = havoc_opened_low or entry.name == "havoc_background_view"
		end
		assert.is_true(
			not havoc_opened_low
				and has_echo("autopilot: quitting (failed: havoc reward needs operative level 30 (level=29))"),
			"havoc_reward ran below level 30"
		)

		-- The terminal's reward sync claims the week's reward: an account step.
		rawset(_G, "FULLSOLO_OFFLINE", nil)
		load("stop_at=hub\nhavoc_reward=true\ntimeout_s=2000")
		run(1)
		rawset(_G, "FULLSOLO_OFFLINE", true)
		assert.is_true(
			ap.quits == 1
				and has_echo(
					"autopilot: quitting (failed: havoc_reward needs FullSoloOffline (it changes the account))"
				),
			"havoc_reward ran without FullSoloOffline"
		)
	end)

	-- exchange_offers: in the credits vendor's shown step its weapon option is pressed and the weapon
	-- tab's offers logged by state before the vendor closes; a tab without a store fails the hub checks.
	it("exchange_offers logs the Armoury Exchange weapon tab's offers", function()
		local function vendor(tab_offers)
			local vendor_view = { presses = 0 }
			vendor_view._button_widgets = {
				{
					content = {
						hotspot = {
							pressed_callback = function()
								vendor_view.presses = vendor_view.presses + 1
								ap.views.credits_vendor_view = true
							end,
						},
					},
				},
			}
			ap.scene.ui.credits_vendor_background_view = vendor_view
			ap.scene.ui.credits_vendor_view = { _offers = tab_offers }
			return vendor_view
		end

		local enter = to_hub("stop_at=hub\nexchange_offers=true\ntimeout_s=2000")
		local vendor_view =
			vendor({ { state = "active" }, { state = "owned" }, { state = "active" }, { state = "sold_out" } })
		enter(60)
		assert.is_true(
			vendor_view.presses == 1
				and has_echo("autopilot: exchange: opening the weapon tab")
				and has_echo("autopilot: exchange offers=4 active=2 owned=1")
				and count(ap.closed, "credits_vendor_background_view") == 1
				and has_echo("autopilot: quitting (hub checks done)"),
			"Exchange weapon offers not logged"
		)

		enter = to_hub("stop_at=hub\nexchange_offers=true\ntimeout_s=2000")
		vendor(nil)
		enter(60)
		assert.is_true(
			has_echo("autopilot: quitting (failed: exchange offers: the weapon tab fetched no store after 10 s)"),
			"weapon tab without a store not a failure"
		)
	end)
end)
