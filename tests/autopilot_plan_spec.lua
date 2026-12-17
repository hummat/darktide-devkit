-- Plan parsing and the refusals of plans the mod cannot run. The mocks are in autopilot_helper.lua.
-- luacheck: globals CLASS HEALTH_ALIVE Vector3 Vector3Box package
describe("autopilot", function()
	local ap = dofile("tests/autopilot_helper.lua")
	local PLAN_PATH, has_echo, mod, load, run, refused = ap.PLAN_PATH, ap.has_echo, ap.mod, ap.load, ap.run, ap.refused

	-- No plan: inert.
	it("stays inert without a plan", function()
		load(nil)
		run(2000)
		assert.is_true(ap.quits == 0 and #ap.echoes == 0 and #ap.events == 0, "acted without a plan")
		assert.is_true(not mod.is_active() and mod.plan_value("timeout_s") == nil, "active without a plan")
	end)

	-- Plan parsing: defaults, invalid values fall back, unknown keys kept raw, file deleted.
	it("parses the plan: defaults, invalid values, unknown keys, file deletion", function()
		load("timeout_s=abc\nstop_at=nowhere\nmission_end=complete\nscenarios=a,b\n")
		assert.is_true(ap.files[PLAN_PATH] == nil, "plan file not deleted")
		assert.is_true(has_echo("autopilot: invalid timeout_s 'abc', using 1200"), "invalid number not reported")
		assert.is_true(has_echo("autopilot: invalid stop_at 'nowhere', using mission"), "invalid choice not reported")
		assert.is_true(
			has_echo(
				"autopilot: plan loaded (timeout_s=1200, stop_at=mission, duration_s=600, "
					.. "mission_end=complete, after_end=quit, invulnerable=false, "
					.. "equip_bought=false, buy_blessing=false, talents=false, "
					.. "claim_penances=false, contracts=false, missions=1, "
					.. "buy_cosmetic=false, board_mission=false, havoc_mission=false, "
					.. "board_circumstance=false, soloplay_mode=normal, kill_enemies=false, side_pickups=false, "
					.. "horde_mission=false, expedition_mission=false, havoc_reward=false, exchange_offers=false)"
			),
			"plan loaded line wrong"
		)
		assert.is_true(mod.is_active() and mod.plan_value("scenarios") == "a,b", "unknown key not preserved")
		assert.is_true(
			mod.plan_value("timeout_s") == "abc" and mod.mission_elapsed_s() == nil,
			"raw value or elapsed wrong"
		)
		load("stop_at=hub\nmission_end=run_through\n")
		assert.is_true(
			has_echo(
				"autopilot: plan loaded (timeout_s=1200, stop_at=hub, duration_s=600, "
					.. "mission_end=run_through, after_end=quit, invulnerable=false, "
					.. "equip_bought=false, buy_blessing=false, talents=false, "
					.. "claim_penances=false, contracts=false, missions=1, "
					.. "buy_cosmetic=false, board_mission=false, havoc_mission=false, "
					.. "board_circumstance=false, soloplay_mode=normal, kill_enemies=false, side_pickups=false, "
					.. "horde_mission=false, expedition_mission=false, havoc_reward=false, exchange_offers=false)"
			),
			"hub or run_through not parsed"
		)
		load("mission_end=run\n")
		assert.is_true(has_echo("autopilot: invalid mission_end 'run', using quit"), "invalid mission_end not reported")
		load("select_archetype=veteran:2\n")
		assert.is_true(
			has_echo(
				"invulnerable=false, select_archetype=veteran:2, equip_bought=false, buy_blessing=false, talents=false, "
					.. "claim_penances=false, contracts=false, missions=1, "
					.. "buy_cosmetic=false, board_mission=false, havoc_mission=false, "
					.. "board_circumstance=false, soloplay_mode=normal, kill_enemies=false, side_pickups=false, "
					.. "horde_mission=false, expedition_mission=false, havoc_reward=false, exchange_offers=false)"
			),
			"select_archetype not parsed"
		)
		for _, value in ipairs({ "veteran:0", "veteran:", "space_marine", "2" }) do
			load("select_archetype=" .. value .. "\n")
			assert.is_true(
				has_echo("autopilot: invalid select_archetype '" .. value .. "', using nil"),
				"invalid select_archetype not reported: " .. value
			)
		end
		load("create_operative=ogryn\n")
		assert.is_true(
			has_echo(
				"invulnerable=false, equip_bought=false, buy_blessing=false, talents=false, "
					.. "claim_penances=false, contracts=false, create_operative=ogryn, missions=1, "
					.. "buy_cosmetic=false, board_mission=false, havoc_mission=false, "
					.. "board_circumstance=false, soloplay_mode=normal, kill_enemies=false, side_pickups=false, "
					.. "horde_mission=false, expedition_mission=false, havoc_reward=false, exchange_offers=false)"
			),
			"create_operative not parsed"
		)
		load("missions=0\n")
		assert.is_true(has_echo("autopilot: invalid missions '0', using 1"), "invalid missions not reported")
		load("missions=3\nstop_at=hub_mission\nafter_end=main_menu\nmission_end=complete\n")
		run(1)
		assert.is_true(
			ap.quits == 1
				and has_echo(
					"autopilot: quitting (failed: missions above 1 need stop_at=hub_mission, after_end=hub "
						.. "and mission_end complete or run_through)"
				)
				and ap.solo_play_starts == 0,
			"missions=3 without after_end=hub not refused"
		)
		load("create_operative=space_marine\n")
		assert.is_true(
			has_echo("autopilot: invalid create_operative 'space_marine', using nil"),
			"invalid archetype not reported"
		)
	end)

	-- The new hub keys' plan checks.
	it("refuses hub terminal and hub check plans it cannot run", function()
		for plan, refusal in pairs({
			["stop_at=mission\nhorde_mission=true"] = "horde_mission needs stop_at=hub_mission",
			["stop_at=hub\nexpedition_mission=true"] = "expedition_mission needs stop_at=hub_mission",
			["stop_at=hub_mission\nexpedition_mission=true\nmission_end=run_through"] = "expedition_mission needs "
				.. "mission_end quit or complete",
			["stop_at=hub_mission\nhorde_mission=true\nmission_end=run_through"] = "horde_mission needs mission_end "
				.. "quit or complete",
			["stop_at=hub_mission\nhorde_mission=true\nexpedition_mission=true"] = "horde_mission and "
				.. "expedition_mission both start the hub mission; pick one",
			["stop_at=hub_mission\nboard_mission=true\nhorde_mission=true"] = "board_mission and horde_mission both "
				.. "start the hub mission; pick one",
			["stop_at=hub_mission\nboard_campaign=spillway"] = "board_campaign needs board_mission",
			["stop_at=hub_mission\nboard_mission=true\nboard_campaign=spillway\nboard_category=maelstrom"] = "board_campaign "
				.. "picks a story mission; not with board_category or board_circumstance",
			["stop_at=hub_mission\nboard_mission=true\nboard_campaign=spillway\nboard_circumstance=true"] = "board_campaign "
				.. "picks a story mission; not with board_category or board_circumstance",
			["stop_at=mission\nhavoc_reward=true"] = "havoc_reward needs stop_at=hub or hub_mission",
			["stop_at=mission\nexchange_offers=true"] = "exchange_offers needs stop_at=hub or hub_mission",
		}) do
			assert.is_true(refused(plan, refusal), "not refused: " .. refusal)
		end
		load("board_campaign=tertium\n")
		assert.is_true(
			has_echo("autopilot: invalid board_campaign 'tertium', using nil"),
			"invalid board_campaign not reported"
		)
	end)

	-- Plan keys that change the account run only under FullSoloOffline. Without its marker the plan
	-- quits at the first update, before any purchase, contract fetch or new operative.
	it("runs account-changing plan keys only under FullSoloOffline", function()
		rawset(_G, "FULLSOLO_OFFLINE", nil)
		for _, plan in ipairs({
			"buy_offer=credits",
			"buy_blessing=true",
			"talents=true",
			"claim_penances=true",
			"contracts=true",
			"create_operative=veteran",
		}) do
			load(plan .. "\nstop_at=hub\ntimeout_s=1000")
			ap.views.main_menu_view = true
			run(1)
			local key = plan:match("^[^=]+")
			assert.is_true(
				ap.quits == 1
					and #ap.purchases == 0
					and has_echo(
						"autopilot: quitting (failed: " .. key .. " needs FullSoloOffline (it changes the account))"
					),
				"account step not refused without FullSoloOffline: " .. key
			)
		end
		-- A SoloPlay run changes nothing on the account and runs without it.
		load("timeout_s=1000")
		ap.views.main_menu_view = true
		run(6)
		assert.is_true(ap.quits == 0 and ap.solo_play_starts == 1, "SoloPlay run refused without FullSoloOffline")
		rawset(_G, "FULLSOLO_OFFLINE", true)
	end)

	-- Plans the crafting cannot run are refused before anything runs.
	it("refuses plans the crafting cannot run", function()
		for plan, refusal in pairs({
			["craft=upgrade_rarity\nstop_at=hub"] = "craft needs buy_offer",
			["craft=upgrade_rarity\nbuy_offer=credits"] = "craft needs stop_at=hub or hub_mission",
			["craft=sacrifice,upgrade_rarity\nbuy_offer=credits\nstop_at=hub"] = "craft sacrifice must be the last operation",
			["craft=sacrifice\nbuy_offer=credits\nstop_at=hub\nequip_bought=true"] = "craft sacrifice"
				.. " destroys the item equip_bought equips",
			["craft=reroll_perk\nbuy_offer=credits\nstop_at=hub"] = "invalid craft 'reroll_perk'",
		}) do
			load(plan .. "\ntimeout_s=1000")
			ap.views.main_menu_view = true
			run(1)
			assert.is_true(
				ap.quits == 1 and has_echo("autopilot: quitting (failed: " .. refusal .. ")") and #ap.purchases == 0,
				"craft plan not refused: " .. refusal
			)
		end
	end)

	-- mission_end=lose parses and plays a single mission: a lost mission ends a run of several.
	it("refuses mission_end=lose with missions above 1", function()
		load("mission_end=lose\n")
		assert.is_true(has_echo("mission_end=lose, after_end=quit"), "mission_end=lose not parsed")
		assert.is_true(
			refused(
				"missions=2\nstop_at=hub_mission\nafter_end=hub\nmission_end=lose",
				"missions above 1 need mission_end complete or run_through; a lost mission ends the run"
			),
			"mission_end=lose with missions=2 not refused"
		)
	end)

	-- expedition_loot needs an expedition and its extraction.
	it("refuses expedition_loot plans it cannot run", function()
		for plan, refusal in pairs({
			["expedition_loot=true\nmission_end=complete"] = "expedition_loot needs expedition_mission or "
				.. "soloplay_mode=expedition",
			["soloplay_mode=expedition\nexpedition_loot=true"] = "expedition_loot needs mission_end=complete",
			["soloplay_mode=expedition\nmission_end=complete\nexpedition_loot=yes"] = "invalid expedition_loot "
				.. "(use true or false)",
		}) do
			assert.is_true(refused(plan, refusal), "not refused: " .. refusal)
		end
	end)

	-- Timeout quits from any state.
	it("quits on timeout from any state", function()
		load("timeout_s=50")
		run(49)
		assert.is_true(ap.quits == 0, "quit before timeout")
		run(1)
		assert.is_true(ap.quits == 1 and has_echo("autopilot: quitting (timeout)"), "timeout did not quit")
	end)
end)
