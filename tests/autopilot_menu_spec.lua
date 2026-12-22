-- The title screen, the main menu, select_archetype, the wallet echo and create_operative. The mocks are in
-- autopilot_helper.lua.
-- luacheck: globals CLASS HEALTH_ALIVE Vector3 Vector3Box package
describe("autopilot", function()
	local ap = dofile("tests/autopilot_helper.lua")
	local new_character_create, has_echo, count, echo_index, mod, load, run =
		ap.new_character_create, ap.has_echo, ap.count, ap.echo_index, ap.mod, ap.load, ap.run

	-- Title: continue only while StateTitle is idle, never after StateTitle exited.
	it("continues the title only while StateTitle is idle", function()
		load("timeout_s=1000")
		ap.views.title_view, ap.title_state = true, "signing_in"
		run(30)
		assert.is_true(#ap.events == 0, "continued while signing in")
		ap.title_state = "idle"
		run(1)
		assert.is_true(count(ap.events, "event_state_title_continue") == 1, "no continue from idle title")
		run(9)
		assert.is_true(#ap.events == 1, "continue retried before MENU_RETRY_S")
		mod.on_game_state_changed("exit", "StateTitle")
		run(30)
		assert.is_true(#ap.events == 1, "read the destroyed StateTitle")
	end)

	-- Title: the game's EULA popup during legal_verification is accepted through its accept option and
	-- closed as a press on it does; the decline and the EULA link are never pressed, nothing happens
	-- without the popup, and a closing popup is not pressed again.
	it("accepts the title's EULA popup through its accept option", function()
		load("timeout_s=1000")
		ap.views.title_view, ap.title_state = true, "legal_verification"
		run(3)
		assert.is_true(#ap.events == 0 and not has_echo("EULA accepted"), "acted at the title without an EULA popup")
		local eula = { accepted = 0, declined = 0, read = 0 }
		ap.scene.popups[1] = {
			id = 7,
			data = {
				title_text = "loc_eula_title",
				options = {
					{
						template_type = "url_button",
						text = "loc_privacy_policy_read_eula",
						callback = function()
							eula.read = eula.read + 1
						end,
					},
					{
						close_on_pressed = true,
						text = "loc_privacy_policy_accept_eula_button_label",
						callback = function()
							eula.accepted = eula.accepted + 1
						end,
					},
					{
						close_on_pressed = true,
						hotkey = "back",
						text = "loc_privacy_policy_decline_button_label",
						callback = function()
							eula.declined = eula.declined + 1
						end,
					},
				},
			},
		}
		run(1)
		assert.is_true(
			eula.accepted == 1 and eula.declined == 0 and eula.read == 0 and has_echo("autopilot: EULA accepted"),
			"EULA not accepted through its accept option"
		)
		assert.is_true(
			count(ap.events, "event_remove_ui_popup") == 1
				and ap.event_args[1][1] == 7
				and ap.scene.popups[1].closing == true,
			"accepted EULA popup not closed"
		)
		run(5)
		assert.is_true(
			eula.accepted == 1 and count(ap.events, "event_state_title_continue") == 0,
			"EULA accepted twice or continued"
		)
	end)

	it("answers only the shown offline import popups in order", function()
		local plan = "stop_at=main_menu\nimport_choices=import,import,keep"
		rawset(_G, "FULLSOLO_OFFLINE", nil)
		load(plan)
		ap.views.main_menu_view = true
		run(1)
		rawset(_G, "FULLSOLO_OFFLINE", true)
		assert.is_true(
			has_echo("autopilot: quitting (failed: import_choices needs FullSoloOffline (it changes the account))")
		)

		load(plan)
		ap.views.main_menu_view = true
		local answers = {}
		local function button(answer)
			return {
				content = {
					hotspot = {},
					callback = function()
						answers[#answers + 1] = answer
					end,
				},
			}
		end
		local popup = {
			data = {
				title_text_unlocalized = "Other warning",
				options = { { text = "Import" }, { text = "Keep offline" } },
			},
		}
		ap.scene.ConstantElementPopupHandler = {
			_content_widgets = { button("import"), button("keep") },
			active_popup = function()
				return popup
			end,
			trigger_widget_callback = function(_, widget)
				widget.content.callback()
				popup.closing = true
			end,
		}
		run(8)
		assert.is_true(#answers == 0 and ap.quits == 0, "unrelated warning consumed a choice or the run quit")
		popup.data.title_text_unlocalized = "Import Test's online progress?"
		run(3)
		assert.is_true(table.concat(answers, ",") == "import" and ap.quits == 0, "operative popup answered twice")
		popup.closing = false
		popup.data.title_text_unlocalized = "Import Test's online look and loadout?"
		run(2)
		assert.is_true(table.concat(answers, ",") == "import,import" and ap.quits == 0, "build popup not answered once")
		popup.closing = false
		popup.data.title_text_unlocalized = "Import your account's online changes?"
		run(2)
		assert.is_true(
			table.concat(answers, ",") == "import,import,keep"
				and has_echo("autopilot: quitting (offline import choices answered)"),
			"account popup not declined after the operative was accepted"
		)
	end)

	-- stop_at=main_menu: quit after the main menu settles, never start SoloPlay.
	it("stop_at=main_menu quits after the main menu settles", function()
		load("stop_at=main_menu")
		ap.views.main_menu_view = true
		run(5)
		assert.is_true(ap.quits == 0, "quit before the main menu settled")
		run(1)
		assert.is_true(ap.quits == 1 and ap.solo_play_starts == 0, "stop_at=main_menu did not quit cleanly")
		assert.is_true(has_echo("autopilot: quitting (reached main menu)") and not mod.is_active(), "wrong quit reason")
		assert.is_true(
			has_echo("autopilot: main menu operative 1 of 3") and #ap.selections == 0 and #ap.writes == 0,
			"operative position not reported or selected without select_archetype"
		)
		assert.is_true(
			has_echo("autopilot: wallet credits=1000 marks=50 plasteel=7 diamantine=?")
				and has_echo("autopilot: operative level=1 gear=2")
				and #ap.purchases == 0,
			"main menu state not reported"
		)
		run(100)
		assert.is_true(ap.quits == 1, "quit twice")
	end)

	-- Missing SoloPlay ends the run instead of waiting for the timeout.
	it("ends the run when SoloPlay is missing", function()
		load("timeout_s=1000")
		ap.solo_play_loaded, ap.views.main_menu_view = false, true
		run(6)
		assert.is_true(
			ap.quits == 1 and has_echo("autopilot: quitting (failed: SoloPlay is not loaded)"),
			"missing SoloPlay not reported"
		)
	end)

	-- select_archetype with stop_at=main_menu: reports the old position, selects the K-th operative of
	-- the archetype in the backend's order (b, c, a: veteran 2 is a, shown first), writes the selection
	-- and quits only once the write resolved.
	it("select_archetype selects the K-th operative of the archetype", function()
		load("stop_at=main_menu\nselect_archetype=veteran:2\ntimeout_s=1000")
		ap.views.main_menu_view = true
		run(6)
		assert.is_true(
			has_echo("autopilot: main menu operative 1 of 3")
				and has_echo("autopilot: main menu operative archetype=veteran k=2"),
			"operative not reported or selected"
		)
		assert.is_true(
			#ap.selections == 1 and ap.selections[1] == 1 and #ap.writes == 1 and ap.writes[1] == "a",
			"wrong operative selected or written"
		)
		run(30)
		assert.is_true(ap.quits == 0, "quit before the selection write resolved")
		ap.selection_promise.on_done()
		run(1)
		assert.is_true(
			ap.quits == 1
				and has_echo("autopilot: selection write succeeded")
				and has_echo("autopilot: quitting (reached main menu)"),
			"did not quit after the selection write"
		)
	end)

	-- K defaults to 1: the backend's first veteran, b, shown second.
	it("select_archetype defaults K to 1", function()
		load("stop_at=main_menu\nselect_archetype=veteran\ntimeout_s=1000")
		ap.views.main_menu_view = true
		run(6)
		assert.is_true(
			ap.selections[1] == 2
				and ap.writes[1] == "b"
				and has_echo("autopilot: main menu operative archetype=veteran k=1"),
			"first operative of the archetype not selected"
		)
		ap.selection_promise.on_error()
		run(1)
		assert.is_true(
			ap.quits == 1 and has_echo("autopilot: quitting (failed: selection write rejected)"),
			"rejected write not a failure"
		)
	end)

	-- select_archetype before a SoloPlay start: the continue waits MENU_RETRY_S after the selection and
	-- leaves the write to the game's continue.
	it("select_archetype before a SoloPlay start waits before the continue", function()
		load("select_archetype=zealot\ntimeout_s=1000")
		ap.views.main_menu_view = true
		run(6)
		assert.is_true(
			ap.selections[1] == 3 and #ap.writes == 0 and ap.solo_play_starts == 0,
			"selection wrong or SoloPlay started with it"
		)
		run(9)
		assert.is_true(ap.solo_play_starts == 0, "SoloPlay started before MENU_RETRY_S after the selection")
		run(1)
		assert.is_true(
			ap.solo_play_starts == 1 and ap.menu_view._selected_character_list_index == 3,
			"SoloPlay not started after the selection"
		)
	end)

	-- No such operative, or no character list, fails the run before anything is selected.
	it("select_archetype fails without such an operative or a character list", function()
		for value, reason in pairs({
			["veteran:3"] = "no veteran operative 3 (backend lists 2)",
			psyker = "no psyker operative 1 (backend lists 0)",
			zealot = "characters fetch failed (503)",
		}) do
			load("select_archetype=" .. value .. "\ntimeout_s=1000")
			ap.roster.error = value == "zealot" and { code = 503 } or nil
			ap.views.main_menu_view = true
			run(7) -- the failure quits in the update after the selection started
			assert.is_true(
				ap.quits == 1
					and #ap.selections == 0
					and ap.solo_play_starts == 0
					and has_echo("autopilot: quitting (failed: select archetype failed (" .. reason .. "))"),
				"missing operative not a failure: " .. value
			)
		end
	end)

	-- A rejected wallet read is reported and does not hold the run.
	it("reports a rejected wallet read without holding the run", function()
		load("stop_at=main_menu")
		ap.wallet_error = { code = 503 }
		ap.views.main_menu_view = true
		run(6)
		assert.is_true(
			has_echo("autopilot: wallet unavailable (503)") and has_echo("autopilot: quitting (reached main menu)"),
			"rejected wallet read not reported or held the run"
		)
	end)

	-- create_operative with stop_at=hub: after the main menu's state echo the creator opens like the
	-- create button; the archetype is set at the class selection, the name once the appearance view
	-- has randomized the operative, and the last continue skips the onboarding. Once the game leaves
	-- the main menu by itself, the hub run goes on as after the Play button.
	it("create_operative creates an operative and continues to the hub", function()
		load("stop_at=hub\ncreate_operative=zealot\ntimeout_s=1000")
		local creator = new_character_create()
		ap.views.main_menu_view = true
		run(6)
		local creating = echo_index("autopilot: creating operative archetype=zealot")
		local state_echo = echo_index("autopilot: operative level=1 gear=2")
		assert.is_true(creating and state_echo and creating > state_echo, "creation not started after the state echo")
		assert.is_true(
			count(ap.events, "event_create_new_character_start") == 1
				and count(ap.events, "event_state_main_menu_continue") == 0,
			"creator not opened like the create button, or the main menu continued"
		)
		ap.views.main_menu_view, ap.views.class_selection_view, ap.class_view =
			false, true, { _character_create = creator }
		run(2)
		assert.is_true(
			creator.archetype == "zealot"
				and ap.events[#ap.events] == "event_create_new_character_continue"
				and #ap.event_args[#ap.events] == 0,
			"archetype not set before the class selection's continue"
		)
		ap.views.class_selection_view, ap.views.character_appearance_view = false, true
		ap.appearance_view = { _character_create_promise = {} }
		run(5)
		assert.is_true(
			creator.name == nil and count(ap.events, "event_create_new_character_continue") == 1,
			"named or continued before the appearance view randomized the operative"
		)
		ap.appearance_view = { _pages = {} }
		run(1)
		assert.is_true(creator.name == "Autopilot" and creator.companion_name == "Autopilot", "operative not named")
		assert.is_true(
			count(ap.events, "event_create_new_character_continue") == 2 and ap.event_args[#ap.events][1] == true,
			"last continue did not skip the onboarding"
		)
		run(30)
		assert.is_true(not has_echo("created operative") and ap.quits == 0, "reported before the upload result")
		creator.done = true
		run(1)
		assert.is_true(
			has_echo("autopilot: created operative archetype=zealot") and ap.quits == 0,
			"created operative not reported"
		)
		mod.on_game_state_changed("exit", "StateMainMenu")
		for _, state in ipairs({ "StateLoading", "StateGameplay", "GameplayStateInit", "GameplayStateRun" }) do
			mod.on_game_state_changed("enter", state)
		end
		ap.views.character_appearance_view, ap.game_mode_name, ap.player_unit, ap.menu_view = false, "hub", {}, nil
		run(1)
		assert.is_true(
			has_echo("autopilot: continuing to the hub")
				and has_echo("autopilot: hub reached")
				and ap.quits == 0
				and count(ap.events, "event_state_main_menu_continue") == 0
				and ap.solo_play_starts == 0,
			"hub not reached after the creation"
		)
	end)

	-- An archetype without the prologue skip (cryptic) finishes the creator with the prologue, as the
	-- final popup offers nothing else (character_appearance_view.lua:3028-3088).
	it("create_operative takes the prologue when the archetype has no skip", function()
		load("stop_at=hub\ncreate_operative=cryptic\ntimeout_s=1000")
		local creator = new_character_create()
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view, ap.views.class_selection_view, ap.class_view =
			false, true, { _character_create = creator }
		run(2)
		ap.views.class_selection_view, ap.views.character_appearance_view = false, true
		ap.appearance_view = { _pages = {} }
		run(1)
		assert.is_true(
			creator.archetype == "cryptic"
				and count(ap.events, "event_create_new_character_continue") == 2
				and ap.event_args[#ap.events][1] == false
				and has_echo("autopilot: finishing the creator with the prologue"),
			"cryptic creation did not take the prologue"
		)
	end)

	-- stop_at=main_menu: the game can leave the main menu in the update that took the upload result;
	-- the creation is still reported and the run quits.
	it("create_operative reports the creation when the game leaves the main menu", function()
		load("stop_at=main_menu\ncreate_operative=ogryn\ntimeout_s=1000")
		local creator = new_character_create()
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view, ap.views.class_selection_view, ap.class_view =
			false, true, { _character_create = creator }
		run(2)
		ap.views.class_selection_view, ap.views.character_appearance_view, ap.appearance_view =
			false, true, { _pages = {} }
		run(1)
		creator.done = true
		mod.on_game_state_changed("exit", "StateMainMenu")
		assert.is_true(
			has_echo("autopilot: created operative archetype=ogryn")
				and ap.quits == 1
				and has_echo("autopilot: quitting (operative created)"),
			"stop_at=main_menu did not quit after the creation"
		)
	end)

	-- A rejected upload fails the run.
	it("create_operative fails on a rejected upload", function()
		load("stop_at=hub\ncreate_operative=psyker\ntimeout_s=1000")
		local creator = new_character_create()
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view, ap.views.class_selection_view, ap.class_view =
			false, true, { _character_create = creator }
		run(2)
		ap.views.class_selection_view, ap.views.character_appearance_view, ap.appearance_view =
			false, true, { _pages = {} }
		run(1)
		creator.done, creator.fail = true, true
		run(1)
		assert.is_true(
			ap.quits == 1
				and has_echo("autopilot: operative creation failed (upload rejected)")
				and has_echo("autopilot: quitting (failed: operative creation failed (upload rejected))"),
			"rejected upload not a failure"
		)
	end)

	-- A creator that never opens fails the run after CREATE_STEP_S.
	it("create_operative fails when the creator never opens", function()
		load("stop_at=hub\ncreate_operative=veteran\ntimeout_s=1000")
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view = false
		run(59)
		assert.is_true(ap.quits == 0, "creation given up before 60 s")
		run(1)
		assert.is_true(
			ap.quits == 1
				and has_echo(
					"autopilot: quitting (failed: operative creation failed (class selection not open after 60 s))"
				),
			"creator that never opened not a failure"
		)
	end)

	-- Without any operative the game opens the creator by itself; the creation runs without the
	-- create button's event.
	it("create_operative runs in a creator the game opened itself", function()
		load("stop_at=hub\ncreate_operative=dauntless\ntimeout_s=1000")
		local creator = new_character_create()
		ap.views.class_selection_view, ap.class_view = true, { _character_create = creator }
		run(3)
		assert.is_true(
			has_echo("autopilot: creating operative archetype=dauntless")
				and creator.archetype == "dauntless"
				and count(ap.events, "event_create_new_character_start") == 0,
			"creator the game opened not used"
		)
	end)

	-- An archetype the account does not own fails the creation before the archetype is set, where the
	-- class selection's continue would open the store; so does a rejected ownership check.
	it("create_operative fails for an archetype the account does not own", function()
		for _, case in ipairs({
			{ unowned = true, reason = "archetype dauntless not owned" },
			{ error = { code = 503 }, reason = "ownership check failed (503)" },
		}) do
			load("stop_at=hub\ncreate_operative=dauntless\ntimeout_s=1000")
			ap.dlc.unowned.dauntless, ap.dlc.error = case.unowned, case.error
			local creator = new_character_create()
			ap.views.class_selection_view, ap.class_view = true, { _character_create = creator }
			run(3)
			assert.is_true(
				ap.quits == 1
					and has_echo("autopilot: quitting (failed: operative creation failed (" .. case.reason .. "))")
					and creator.archetype == nil
					and count(ap.events, "event_create_new_character_continue") == 0,
				"unowned archetype not refused: " .. case.reason
			)
		end
	end)

	-- stop_at=mission cannot follow a creation: the run fails before creating.
	it("create_operative fails with stop_at=mission", function()
		load("create_operative=veteran\ntimeout_s=1000")
		ap.views.main_menu_view = true
		run(6)
		assert.is_true(
			ap.quits == 1
				and has_echo(
					"autopilot: quitting (failed: create_operative needs stop_at main_menu, hub or hub_mission)"
				)
				and #ap.events == 0
				and ap.solo_play_starts == 0,
			"create_operative with stop_at=mission not refused"
		)
	end)
end)
