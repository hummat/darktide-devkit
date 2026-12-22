-- The title screen, the main menu (operative report and selection, the wallet and gear echo),
-- create_operative and import_choices.

local M = {}
local S -- the run's shared state, set by M.init
-- Other modules' functions and constants, set by M.init.
local _log, _quit, _short_reason, _view_active, _wallet_amount
local _archetype_choice
local _equip_done, _purchase_done, _purchase_failure, _start_purchase
local HUB

-- select_archetype runs once per run.
local _operative_selected
-- select_archetype: { state = "pending"|"selected"|"failed", reason }
local _selection
local _selection_write -- stop_at=main_menu: nil, "pending", "ok", "failed"
local _create_step_t
local _character_create -- the creator's CharacterCreate, read for the upload result
-- create_operative: the archetype's ownership check, { state = "pending"|"owned"|"not_owned"|"failed",
-- archetype, reason }
local _ownership

-- Main menu and operative creation.
local MENU = {
	RETRY_S = 10, -- between menu actions that did not move the game on
	MAIN_MENU_SETTLE_S = 5, -- the selected character loads after main_menu_view opens
	-- create_operative: the name the creator gets; within every archetype's name_input.max_length (18)
	-- and adamant's companion_name_input.max_length (15) (settings/archetype/archetypes/*_archetype.lua).
	OPERATIVE_NAME = "Autopilot",
	CREATE_STEP_S = 60, -- for each step of the operative creation to answer
}

-- Wallet currencies in the echo (wallet_settings.lua:5-70; credits and marks in purchase_item).
local WALLET_TYPES = { "credits", "marks", "plasteel", "diamantine" }

-- The title view stays open while sign-in runs (about 12 s), so the view alone cannot tell
-- whether a continue is still needed. StateTitle is "idle" before the first continue and
-- again after a failed sign-in resets it. The view also outlives StateTitle by a few frames,
-- and reading the destroyed state raises "Cannot access property ... on destroyed object".
local function _title_state()
	if S.state_title_exited then
		return nil
	end

	local title_view = Managers.ui:view_instance("title_view")
	local state_title = title_view and title_view._parent
	return state_title and state_title:state()
end

-- True once main_menu_view has been open for MENU.MAIN_MENU_SETTLE_S.
local function _main_menu_settled()
	if not _view_active("main_menu_view") then
		S.main_menu_since_t = nil
		S.operative_reported = nil
		return false
	end

	S.main_menu_since_t = S.main_menu_since_t or S.clock
	return S.clock - S.main_menu_since_t >= MENU.MAIN_MENU_SETTLE_S
end

local function _menu_action_due()
	return not S.last_menu_action_t or S.clock - S.last_menu_action_t >= MENU.RETRY_S
end

-- MainMenuView keeps one widget per operative in the shown list order and the selected widget's
-- position (main_menu_view.lua:427-449 sorts, :893-983 builds _character_list_widgets and
-- _selected_character_list_index). Only positions are logged, never ids or names.
local function _report_operative()
	S.operative_reported = true
	local view = Managers.ui:view_instance("main_menu_view")
	local widgets = view and view._character_list_widgets
	if widgets then
		_log(string.format("main menu operative %s of %d", tostring(view._selected_character_list_index), #widgets))
	end
end

-- select_archetype: the K-th operative of the archetype in the order the backend lists the
-- characters. The main menu shows them in an order kept in the local account save, which appends
-- operatives it has not seen in pairs order (main_menu_view.lua:115-165, sorted in place :427-447),
-- so the shown position differs between machines and saves. The backend's list is the characters
-- endpoint's (Characters.fetch characters.lua:153-160), the list the profiles service turns into
-- profiles in that order (profiles_service.lua:27-55). The operative is then selected like a click on
-- its entry: _on_character_widget_selected (main_menu_view.lua:495-517) triggers
-- event_request_select_new_profile, which StateMainMenu turns into _set_selected_profile
-- (state_main_menu.lua:111-113, :219-245). The continue then writes the selection through
-- AccountService.set_selected_character_id (state_main_menu.lua:176-197). stop_at=main_menu never
-- continues, so it makes that same call itself (account_service.lua:218-226).
local function _select_operative()
	_operative_selected = true
	local selection = { state = "pending" }
	_selection = selection
	local archetype, k = _archetype_choice(S.plan.select_archetype)
	local function fail(reason)
		selection.state, selection.reason = "failed", reason
	end
	Managers.backend.interfaces.characters
		:fetch()
		:next(function(characters)
			local character_id, count = nil, 0
			for _, character in ipairs(characters or {}) do
				if character.archetype == archetype then
					count = count + 1
					if count == k then
						character_id = character.id
						break
					end
				end
			end
			if not character_id then
				return fail(string.format("no %s operative %d (backend lists %d)", archetype, k, count))
			end
			local view = Managers.ui:view_instance("main_menu_view")
			local index
			for i, widget in ipairs(view and view._character_list_widgets or {}) do
				local profile = widget.content.profile
				if profile and profile.character_id == character_id then
					index = i
					break
				end
			end
			if not index then
				return fail(string.format("main menu does not list %s operative %d", archetype, k))
			end

			view:_on_character_widget_selected(index, true)
			selection.state = "selected"
			_log(string.format("main menu operative archetype=%s k=%d", archetype, k))
			if S.plan.stop_at == "main_menu" then
				_selection_write = "pending"
				Managers.data_service.account
					:set_selected_character_id(character_id)
					:next(function()
						_selection_write = "ok"
					end)
					:catch(function()
						_selection_write = "failed"
					end)
			end
		end)
		:catch(function(error)
			fail("characters fetch failed (" .. _short_reason(error) .. ")")
		end)
end

local function _selected_profile()
	local view = Managers.ui:view_instance("main_menu_view")
	local index = view and view._selected_character_list_index
	local widget = index and view._character_list_widgets[index]
	return widget and widget.content.profile
end

-- Reads the wallets the store buys with (StoreService.combined_wallets, store_service.lua:366-382:
-- account wallets, then the character's) and the gear list (GearService.fetch_gear,
-- gear_service.lua:57-73, served from its cache once loaded). Both run in the background;
-- _state_report_done echoes them.
local function _start_state_report()
	local report = { started_t = S.clock }
	S.state_report = report
	Managers.data_service.store
		:combined_wallets()
		:next(function(wallets)
			report.wallets = wallets
		end)
		:catch(function(error)
			report.wallets, report.wallet_error = false, _short_reason(error)
		end)
	Managers.data_service.gear
		:fetch_gear()
		:next(function(gear)
			local count = 0
			for _ in pairs(gear or {}) do
				count = count + 1
			end
			report.gear = count
		end)
		:catch(function()
			report.gear = false
		end)
end

-- True once the report has been echoed. A read that has not answered after MENU.RETRY_S is
-- reported as unavailable, so the run never waits on it longer. The operative's level comes from
-- the main menu profile (main_menu_view.lua:1090); the profile carries no XP.
local function _state_report_done()
	local report = S.state_report
	if report.logged then
		return true
	end
	if (report.wallets == nil or report.gear == nil) and S.clock - report.started_t < MENU.RETRY_S then
		return false
	end

	report.logged = true
	if report.wallets then
		local parts = {}
		for i, wallet_type in ipairs(WALLET_TYPES) do
			parts[i] = wallet_type .. "=" .. tostring(_wallet_amount(report.wallets, wallet_type) or "?")
		end
		_log("wallet " .. table.concat(parts, " "))
	else
		_log("wallet unavailable (" .. (report.wallet_error or "timeout") .. ")")
	end
	-- Outside the main menu (the hub), the local player's profile as the hub's view interaction
	-- reads it (view_interaction.lua:78-83; PlayerManager.local_player player_manager.lua:490,
	-- HumanPlayer.profile human_player.lua:127).
	local local_player = Managers.player:local_player(1)
	local profile = _selected_profile() or (local_player and local_player:profile())
	_log(
		string.format(
			"operative level=%s gear=%s",
			tostring(profile and profile.current_level or "?"),
			tostring(report.gear or "?")
		)
	)
	return true
end

local function _create_failed(reason)
	_log("operative creation failed (" .. reason .. ")")
	_quit("failed: operative creation failed (" .. reason .. ")")
end

local function _next_create_step(step)
	S.create_step, _create_step_t = step, S.clock
end

-- The current creation step has not moved on: after MENU.CREATE_STEP_S the creation fails.
local function _create_step_waiting(what)
	if S.clock - _create_step_t >= MENU.CREATE_STEP_S then
		_create_failed(string.format("%s after %d s", what, MENU.CREATE_STEP_S))
	end
end

-- Opens the operative creator like the main menu's create button (main_menu_view.lua:789-796):
-- event_create_new_character_start makes StateMainMenu create its CharacterCreate and open the
-- first of _character_create_state_views, class_selection_view (state_main_menu.lua:144-146,
-- :249-266). Without any operative StateMainMenu opens it by itself (:43-51), so open_creator is false.
local function _start_create(open_creator)
	-- After the creation the game leaves the main menu by itself; it cannot start SoloPlay there.
	if S.plan.stop_at == "mission" then
		_quit("failed: create_operative needs stop_at main_menu, hub or hub_mission")
		return
	end

	_log("creating operative archetype=" .. S.plan.create_operative)
	_next_create_step("class_selection")
	if open_creator then
		Managers.event:trigger("event_create_new_character_start")
	end
end

-- Walks the creator's views as their continue buttons do, setting the CharacterCreate state each
-- view sets:
-- class_selection: picks the archetype as ClassSelectionView._on_archetype_pressed does
--   (class_selection_view.lua:588-598, CharacterCreate.archetype_options character_create.lua:1084;
--   the view's CharacterCreate is its context's, :28) and starts the view's ownership check,
--   DLCUtils.is_archetype_available (:648, dlc_utils.lua:50-75). On Steam that asks Steam.is_subscribed
--   for the archetype's DLC (dlc_manager.lua:82-118, account_manager_steam.lua:71-75).
-- ownership: an archetype the account does not own fails the creation where the view's continue would
--   open the store instead (:657-691). Otherwise the archetype is set (set_archetype character_create.lua:915)
--   and event_create_new_character_continue opens character_appearance_view (state_main_menu.lua:148-150,
--   :321-323, :400-427). The DLC reconciliation of the view's continue (:216-259) is skipped.
-- appearance: the view randomizes appearance preset and personality and resets the backstory as it
--   enters (character_appearance_view.lua:81-213; _pages and the cleared _character_create_promise
--   mark that done, :110,171). The name is set as the name input does (character_create.lua:1271-1283,
--   companion name only for an archetype with a companion). The final popup (character_appearance_view.lua:
--   3028-3088 at 7c172513) always offers the prologue and offers the skip only when the account completed
--   onboarding and the archetype allows it (no disable_prologue_skip, cryptic_archetype.lua:34). The
--   autopilot takes the skip when offered, else the prologue; both upload (state_main_menu.lua:321-331,
--   CharacterCreate.upload_profile character_create.lua:1502-1569).
-- upload: StateMainMenu.update hands the result to _on_profile_create_completed (state_main_menu.lua:537-546),
--   read here through completed/failed (character_create.lua:1494-1500). That selects the new operative,
--   skips the onboarding story if asked and starts the game or the onboarding's next chapter
--   (:333-386, _start_game_or_onboarding :156-174).
-- leaving: on_game_state_changed takes over once StateMainMenu exits.
local function _run_create()
	if S.create_step == "class_selection" then
		local view = _view_active("class_selection_view") and Managers.ui:view_instance("class_selection_view")
		if not view then
			_create_step_waiting("class selection not open")
			return
		end

		local character_create = view._character_create
		local archetype
		for _, option in ipairs(character_create:archetype_options()) do
			if option.name == S.plan.create_operative then
				archetype = option
			end
		end
		if not archetype then
			_create_failed("archetype " .. S.plan.create_operative .. " not offered")
			return
		end

		local ownership = { state = "pending", archetype = archetype }
		_ownership, _character_create = ownership, character_create
		require("scripts/utilities/dlc_utils")
			.is_archetype_available(archetype)
			:next(function(result)
				ownership.state = result.available and "owned" or "not_owned"
			end)
			:catch(function(rejection)
				ownership.state, ownership.reason = "failed", _short_reason(rejection.error)
			end)
		_next_create_step("ownership")
	elseif S.create_step == "ownership" then
		if _ownership.state == "pending" then
			_create_step_waiting("no ownership result")
			return
		elseif _ownership.state == "failed" then
			_create_failed("ownership check failed (" .. _ownership.reason .. ")")
			return
		elseif _ownership.state == "not_owned" then
			_create_failed("archetype " .. S.plan.create_operative .. " not owned")
			return
		end

		_character_create:set_archetype(_ownership.archetype)
		_next_create_step("appearance")
		Managers.event:trigger("event_create_new_character_continue")
	elseif S.create_step == "appearance" then
		local view = _view_active("character_appearance_view")
			and Managers.ui:view_instance("character_appearance_view")
		if not (view and view._pages and not view._character_create_promise) then
			_create_step_waiting("appearance not ready")
			return
		end

		_character_create:set_name(MENU.OPERATIVE_NAME)
		_character_create:set_companion_name(MENU.OPERATIVE_NAME)
		local skip = Managers.data_service.account:has_completed_onboarding()
			and not _ownership.archetype.disable_prologue_skip
		_log("finishing the creator with " .. (skip and "the prologue skipped" or "the prologue"))
		_next_create_step("upload")
		Managers.event:trigger("event_create_new_character_continue", skip == true)
	elseif S.create_step == "upload" then
		if not _character_create:completed() then
			_create_step_waiting("no upload result")
			return
		elseif _character_create:failed() then
			_create_failed("upload rejected")
			return
		end

		_log("created operative archetype=" .. S.plan.create_operative)
		_next_create_step("leaving")
	elseif S.create_step == "leaving" then
		_create_step_waiting("main menu not left")
	end
end

-- Use the shown popup's button callback, which also closes it. Match both FullSolo
-- import labels and the title so unrelated warnings never consume the script's choices.
local _import_index = 1 -- the next of the plan's import_choices to answer
local function _answer_import()
	local elements = Managers.ui._ui_constant_elements
	local handler = elements and elements:element("ConstantElementPopupHandler")
	local popup = handler and handler:active_popup()
	if not popup or popup.closing then
		return
	end

	local data = popup.data
	local title, options = data.title_text_unlocalized, data.options
	local offered = title and title:match("^Import .+'s online (.+)%?$")
	if
		not (offered == "changes" or offered == "progress" or offered == "look and loadout")
		or not options
		or #options ~= 2
		or options[1].text ~= "Import"
		or options[2].text ~= "Keep offline"
	then
		return
	end

	local choice = S.plan.import_choices[_import_index]
	local widget = handler._content_widgets[choice == "import" and 1 or 2]
	if not widget or widget.content.hotspot.disabled then
		return
	end

	_log(string.format("offline import choice %d: %s", _import_index, choice))
	_import_index = _import_index + 1
	handler:trigger_widget_callback(widget)
	if _import_index > #S.plan.import_choices then
		_quit("offline import choices answered")
	end
end

local function _drive_menus()
	if _view_active("title_view") then
		-- A save without an accepted EULA gets the game's EULA popup during StateTitle's
		-- legal_verification when Steam is not connected (state_title.lua:171-176,270-328). The
		-- autopilot accepts it as a press on its accept button does (ConstantElementPopupHandler.
		-- _cb_on_button_pressed constant_element_popup_handler.lua:362-376 with no input widgets:
		-- the option's callback, then, as it closes on press, closing and event_remove_ui_popup;
		-- the popups are UIManager.active_popups, { id, data } ui_manager.lua:1468-1503). The
		-- callback saves the acceptance and verifies again (state_title.lua:293-304). Never declines.
		if _title_state() == "legal_verification" then
			for _, popup in ipairs(Managers.ui:active_popups()) do
				if popup.data.title_text == "loc_eula_title" and not popup.closing then
					for _, option in ipairs(popup.data.options) do
						if option.text == "loc_privacy_policy_accept_eula_button_label" then
							_log("EULA accepted")
							option.callback()
							popup.closing = true
							Managers.event:trigger("event_remove_ui_popup", popup.id)
							break
						end
					end
				end
			end
			return
		elseif not _menu_action_due() or _title_state() ~= "idle" then
			return
		end

		S.last_menu_action_t = S.clock
		_log("continuing past the title screen")
		Managers.event:trigger("event_state_title_continue")
	elseif S.plan.import_choices then
		if _view_active("main_menu_view") then
			_answer_import()
		end
	elseif S.plan.create_operative and not S.create_step and _view_active("class_selection_view") then
		_start_create(false)
	elseif _main_menu_settled() then
		if not S.operative_reported then
			_report_operative()
			_start_state_report()
		end
		if not _state_report_done() then
			return
		end
		if S.plan.create_operative and not S.create_step then
			_start_create(true)
			return
		end
		if S.plan.select_archetype and not _operative_selected then
			-- The continue waits MENU.RETRY_S, so the new operative's narrative loads first.
			S.last_menu_action_t = S.clock
			_select_operative()
			return
		elseif _selection and _selection.state == "pending" then
			return
		elseif _selection and _selection.state == "failed" then
			_quit("failed: select archetype failed (" .. _selection.reason .. ")")
			return
		end
		-- stop_at=hub|hub_mission buys in the hub instead (_run_hub).
		if S.plan.buy_offer and not S.purchase and not HUB.STOPS[S.plan.stop_at] then
			_start_purchase()
			return
		end
		if not _purchase_done() or not _equip_done() then
			return
		end
		if S.plan.stop_at == "main_menu" then
			if _selection_write == "pending" then
				return
			elseif _selection_write then
				_log("selection write " .. (_selection_write == "ok" and "succeeded" or "failed"))
			end
			_log("reached the main menu")
			if S.purchase and S.purchase.state == "failed" then
				_quit("failed: " .. _purchase_failure())
			elseif S.equip and S.equip.state == "failed" then
				_quit("failed: equip failed (" .. S.equip.reason .. ")")
			elseif _selection_write == "failed" then
				_quit("failed: selection write rejected")
			else
				_quit("reached main menu")
			end
			return
		end
		if not _menu_action_due() then
			return
		end

		S.last_menu_action_t = S.clock
		if HUB.STOPS[S.plan.stop_at] then
			-- Continue like the main menu's Play button: with no session, StateMainMenu.update then
			-- calls find_available_session (state_main_menu.lua:565-580).
			S.hub_phase = "launching"
			_log("continuing to the hub")
			Managers.event:trigger("event_state_main_menu_continue")
			return
		end

		local solo_play = get_mod("SoloPlay")
		if not (solo_play and solo_play.start_game) then
			_quit("failed: SoloPlay is not loaded")
			return
		end

		-- SoloPlay's StateMainMenu hook boots the mode's session once the menu continues (SoloPlay.lua:359-393).
		_log(
			string.format(
				"starting the SoloPlay %s from the main menu",
				S.plan.soloplay_mode == "expedition" and "expedition" or "mission"
			)
		)
		solo_play.start_game(S.plan.soloplay_mode)
	end
end

M.main_menu_settled = _main_menu_settled
M.menu_action_due = _menu_action_due
M.report_operative = _report_operative
M.state_report_done = _state_report_done
M.start_state_report = _start_state_report
M.run_create = _run_create
M.drive_menus = _drive_menus

function M.init(run_state, modules)
	S = run_state
	_log = modules.util.log
	_quit = modules.util.quit
	_short_reason = modules.util.short_reason
	_view_active = modules.util.view_active
	_wallet_amount = modules.util.wallet_amount
	_archetype_choice = modules.plan.archetype_choice
	_equip_done = modules.shop.equip_done
	_purchase_done = modules.shop.purchase_done
	_purchase_failure = modules.shop.purchase_failure
	_start_purchase = modules.shop.start_purchase
	HUB = modules.hub.HUB
end

return M
