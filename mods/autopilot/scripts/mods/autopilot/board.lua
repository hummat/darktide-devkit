-- The hub mission starts through a hub terminal: board_mission, havoc_mission, horde_mission and
-- expedition_mission.

local S -- the run's shared state, set by _board.init
-- Other modules' functions and constants, set by _board.init.
local _log, _quit, _view_active

-- board_mission: the hub's mission board view, how long each of its steps (shown with its missions,
-- a mission selected, Play enabled) may take before the run fails, and while the board starts the
-- mission step = "open"|"pick"|"ready"|"started", t and mission. havoc_mission uses the same steps
-- ("open"|"ready"|"started") on the Havoc terminal's view, horde_mission and expedition_mission
-- ("open"|"pick"|"ready"|"started") on the Psykhanium and expedition terminals. restore: undoes a
-- terminal's private-game switch once Play was pressed.
local _board = { view = "mission_board_view", havoc_view = "havoc_background_view", step_s = 30 }
-- The hub mission starts that open a hub terminal instead of SoloPlay's menu, in the order the plan
-- check names two of them: plan key, view, its name in the log, why it needs FullSoloOffline, and
-- its _board runner. Online the board's Play queues party matchmaking
-- (mission_board_view_logic.lua:515-521), the Havoc terminal's activates the account's Havoc order
-- (havoc_play_view.lua:495-523), and the Mortis Trials' and expedition terminal's Play ask the party
-- for the mission (horde_play_view.lua:228-250, expedition_view.lua:1020-1060), which online
-- matchmakes; only FullSoloOffline hosts the mission locally.
_board.starts = {
	{
		key = "havoc_mission",
		view = _board.havoc_view,
		name = "the havoc terminal",
		online = "online the terminal activates the account's order",
		run = "run_havoc",
	},
	{
		key = "board_mission",
		view = _board.view,
		name = "the mission board",
		online = "online the board matchmakes",
		run = "run",
	},
	{
		key = "horde_mission",
		view = "training_grounds_view",
		name = "the psykhanium terminal",
		online = "online its Play matchmakes",
		run = "run_horde",
	},
	{
		key = "expedition_mission",
		view = "expedition_view",
		name = "the expedition terminal",
		online = "online its Play matchmakes",
		run = "run_expedition",
	},
}

-- Gives the board logic back the operative's private-game toggle that the pick switched on. The
-- logic's destroy, run by close_view now or later, writes _is_private into the save and queues it
-- (mission_board_view_logic.lua:97-106), so both get it back.
_board.restore_private = function(logic)
	local private = _board.private
	if private == nil then
		return
	end
	_board.private = nil
	logic._is_private = private
	if logic._save_data then
		logic._save_data.private_match = private
	end
	Managers.save:queue_save()
end

-- Selects the picked board mission and readies Play. The board keeps the operative's private-game
-- toggle in his save (mission_board_view_logic.lua:58-61). Online it refuses a private game alone
-- (private_error, mission_board_view.lua:1080-1085); FullSoloOffline starts it offline (FullSolo
-- early.lua skip_private_start_check). A toggle that is off is switched on through the logic's
-- setter (:543-545) for this start only, so every board run proves that; without FullSoloOffline
-- Play stays disabled. The board save's default is off (save_data.lua:154-158).
_board.select = function(view, logic, mission)
	view:set_selected_mission(mission.id) -- mission_board_view.lua:1392-1394
	_board.step, _board.t, _board.mission = "ready", S.clock, mission
	_board.private = nil
	if not logic:is_private_match() then
		_board.private = false
		logic:set_private_matchmaking(true)
		_log("board: private game switched on for the start (the operative's setting is restored afterwards)")
	end
end

-- board_campaign: the board's Special Assignments page, opened as its button does
-- (_callback_open_replay_campaign_missions_view mission_board_view.lua:1806-1819). Its mission list
-- lists the story missions of the board page's danger for the campaign its panel shows
-- (refresh_mission_list view_element_campaign_mission_list.lua:1286-1358); another campaign is
-- switched to through its panel button (:1202-1236). The pick is the first mission in the campaign's
-- order (_get_campaign_missions :1276-1284, found by map as _get_mission_by_key :1012-1024 finds it)
-- that the board does not lock (is_mission_locked, as _update_info_state asks it,
-- mission_board_view.lua:1094-1101). With the list shown, Play starts the selected mission by id
-- among all board missions (:1862-1872, _mission :1291-1297). The mission, or nil while the page
-- is not ready.
_board.campaign_mission = function(view, logic)
	local campaign, list = S.plan.board_campaign, view:_element("mission_list")
	if not list or list:is_playing_transition_animation() then
		return nil
	elseif not list:visible() then
		if not _board.campaign_opened then
			_board.campaign_opened = true
			_log("board: opening Special Assignments")
		end
		view:_callback_open_replay_campaign_missions_view()
		return nil
	elseif list:selected_campaign_id() ~= campaign then
		for _, button in ipairs(list._panel_button_widgets or {}) do
			if button.content.id == campaign then
				_log("board: switching Special Assignments to campaign " .. campaign)
				button.content.panel_button_hotspot.pressed_callback()
				return nil
			end
		end
		_quit("failed: board_mission: campaign " .. campaign .. " is not on the Special Assignments page")
		return nil
	end
	for _, entry in ipairs(list:_get_campaign_missions(campaign)) do
		if not S.plan.board_map or entry.mission == S.plan.board_map then
			local mission = list:_get_mission_by_key(entry.mission)
			if mission and not logic:is_mission_locked(mission, mission.campaign) then
				return mission
			end
		end
	end
	return nil
end

-- board_mission: in the open mission board, select the first unlocked common mission of the page the
-- board shows (lowest displayIndex) and start it with the view's own Play callback
-- (mission_board_view.lua:1862-1892) once the view enables Play (_refresh_issue :863-889, issues
-- :1066-1102). The callback closes the view only when the start went through (:1882-1891); once it
-- closed, the mission is detected and run as with stop_at=mission. A view still open after step_s
-- fails the run. board_page first turns the board to that page, board_category takes its missions
-- of that category instead of common ones. board_circumstance prefers the first of those whose
-- circumstance the board marks (not "default", mission_board_view_blueprints.lua:1802-1805),
-- side_pickups one with a side mission (the board's test, view_element_mission_board_objectives_info.lua:
-- 131), each falling back to the first one. board_campaign takes a story mission from the Special
-- Assignments page instead (_board.campaign_mission).
_board.run = function()
	local view = _view_active(_board.view) and Managers.ui:view_instance(_board.view)
	if _board.step == "started" and not view then
		S.hub_phase, _board.step, _board.mission = nil, nil, nil
		return
	elseif S.clock - _board.t >= _board.step_s then
		local campaign = S.plan.board_campaign
		local what = _board.step == "open" and "the board showed no missions"
			or _board.step == "pick" and S.plan.board_map and "story mission " .. S.plan.board_map .. " missing or locked"
			or _board.step == "pick" and campaign and "no unlocked " .. campaign .. " story mission on the board page"
			or _board.step == "pick" and "no unlocked " .. (S.plan.board_category or "common") .. " mission on the board page"
			or _board.step == "started" and "the board stayed open after Play"
			or "Play stayed disabled (" .. tostring(view and view._current_issue_key) .. ")"
		if view then
			_board.restore_private(view._mission_board_logic)
		end
		_quit(string.format("failed: board_mission: %s after %d s", what, _board.step_s))
		return
	elseif not view or _board.step == "started" then
		return
	elseif _board.step == "open" then
		-- Set once the board fetch resolved (mission_board_view.lua:1232-1239).
		if view._has_synced_missions_data then
			_board.step, _board.t, _board.page_requested, _board.campaign_opened = "pick", S.clock, nil, nil
		end
		return
	elseif _board.step == "pick" then
		local logic, page = view._mission_board_logic, S.plan.board_page
		if page then
			local pages = logic:get_page_settings()
			local index = page == "highest" and logic:get_last_unlocked_page() or nil
			for i, setting in ipairs(pages) do
				index = setting.name == page and i or index
			end
			if view._page_index ~= index then
				-- Requested as the page indicator does (on_indicator_pressed mission_board_view_settings.lua:
				-- 424, _request_page_at mission_board_view.lua:238-240). The logic turns only to an
				-- unlocked page (mission_board_view_logic.lua:147-158,187-198); the view then opens it
				-- with that page's missions (mission_board_view.lua:1104-1126,317-355).
				if not (index and logic:page_is_unlocked(index)) then
					_quit("failed: board_mission: board page " .. page .. " is locked for the operative")
				elseif not _board.page_requested then
					_board.page_requested = true
					_log("board: turning to page " .. pages[index].name)
					view:_request_page_at(index)
				end
				return
			end
		end
		if S.plan.board_campaign then
			local mission = _board.campaign_mission(view, logic)
			if mission then
				_board.select(view, logic, mission)
			end
			return
		end
		-- The page's missions by id (mission_board_view.lua:1238,1291-1297); is_mission_locked as the
		-- view asks it (:1098). A mission without displayIndex comes last. Only a mission with its widget
		-- shown is taken: the view clears a selection without one (:771-777), and a turned-to page adds its
		-- widgets only once the old page's have left (:779-818; run 32a pressed Play on a cleared selection).
		local category, best, marked = S.plan.board_category or "common", nil, nil
		local function before(mission, other)
			return not other or (mission.displayIndex or math.huge) < (other.displayIndex or math.huge)
		end
		local function wanted(mission)
			return (not S.plan.board_circumstance or mission.circumstance ~= nil and mission.circumstance ~= "default")
				and (not S.plan.side_pickups or not not mission.sideMission)
		end
		for _, mission in pairs(view._filtered_missions or {}) do
			if
				mission.category == category
				and not logic:is_mission_locked(mission, mission.campaign)
				and view._widgets_by_name[mission.id]
			then
				best = before(mission, best) and mission or best
				marked = wanted(mission) and before(mission, marked) and mission or marked
			end
		end
		if best and (S.plan.board_circumstance or S.plan.side_pickups) then
			if marked then
				best = marked
			else
				local wants = S.plan.board_circumstance and S.plan.side_pickups and "a circumstance and a side mission"
					or S.plan.board_circumstance and "a circumstance"
					or "a side mission"
				_log(
					string.format(
						"board: no unlocked %s mission with %s on the board page; taking the first %s mission",
						category,
						wants,
						category
					)
				)
			end
		end
		if best then
			_board.select(view, logic, best)
		end
		return
	elseif not view.can_start_mission then
		return
	end

	local mission = _board.mission
	_log(
		string.format(
			"board mission started (map=%s category=%s challenge=%s resistance=%s circumstance=%s"
				.. " side_mission=%s credits=%s xp=%s)",
			mission.map,
			mission.category,
			tostring(mission.challenge),
			tostring(mission.resistance),
			tostring(mission.circumstance),
			tostring(mission.sideMission or "none"),
			tostring(mission.credits),
			tostring(mission.xp)
		)
	)
	_board.step, _board.t, _board.mission = "started", S.clock, nil
	local logic = view._mission_board_logic
	view:_callback_start_selected_mission()
	-- The callback read the toggle before starting (mission_board_view.lua:1869) and closes the view
	-- (:1891) when the start went through.
	_board.restore_private(logic)
end

-- havoc_mission: in the open Havoc terminal, once the view fetched the operative's order it is in
-- state "key" (havoc_background_view.lua:358-416; "no_key" or "off_cadence" have no mission to
-- start) and its key option opens HavocPlayView as the active tab view (:205-219, the option's tab
-- havoc_background_view_definitions.lua:206-275, set_active_view_instance
-- tabbed_menu_view_base.lua:132-133). Play is pressed through the play view's own callback once the
-- view enables its button (_update_can_play havoc_play_view.lua:795-871, the callback's checks
-- :495-498); a started mission closes the terminal (:511-523, on_back_pressed :644-664). The mission
-- is then detected as for board_mission. The order's rank and charges come from the order the view
-- shows (havoc_order.data.rank, havoc_order.charges; havoc_play_view.lua:123-142).
_board.run_havoc = function()
	local view = _view_active(_board.havoc_view) and Managers.ui:view_instance(_board.havoc_view)
	-- The havoc view's engine objects; the step checks below rule out nil before any field read.
	---@type any
	local play = view and view._active_view_instance
	---@type any
	local button = play and play._widgets_by_name and play._widgets_by_name.play_button
	if _board.step == "started" and not view then
		S.hub_phase, _board.step = nil, nil
		return
	elseif view and _board.step == "open" and view._current_state and view._current_state ~= "key" then
		_quit(
			string.format(
				"failed: havoc_mission: the havoc terminal has no order to play (state=%s)",
				view._current_state
			)
		)
		return
	elseif S.clock - _board.t >= _board.step_s then
		local info = play and play._widgets_by_name and play._widgets_by_name.play_button_disabled_info
		local what = _board.step == "open" and "the havoc terminal showed no order"
			or _board.step == "started" and "the havoc terminal stayed open after Play"
			or "Play stayed disabled (" .. tostring(info and info.content and info.content.text) .. ")"
		_quit(string.format("failed: havoc_mission: %s after %d s", what, _board.step_s))
		return
	elseif not view or _board.step == "started" then
		return
	elseif _board.step == "open" then
		if view._current_state == "key" and button then
			_board.step, _board.t = "ready", S.clock
		end
		return
	elseif not (play.can_start_mission and button.content.hotspot.disabled == false) then
		return
	end

	local order = view.havoc_order
	_log(
		string.format(
			"havoc mission started (rank=%s charges=%s)",
			tostring(order and order.data and order.data.rank),
			tostring(order and order.charges)
		)
	)
	_board.step, _board.t = "started", S.clock
	play:_cb_on_mission_start()
end

-- horde_mission: the Psykhanium terminal (TrainingGroundsView, a vendor interaction view) has the
-- Mortis Trials as its first option, whose press opens HordePlayView as its tab view
-- (training_grounds_view_definitions.lua:463-498). The option button gets its press only once the
-- onboarding chapter play_training is complete and the journey unlocked the hordes mode (:834-853);
-- the press is its hotspot callback, as for contracts. The play view keeps one horde mission per
-- danger from the board, sorted by danger, and disables the options of dangers the operative has
-- not unlocked (_fetch_success horde_play_view.lua:265-332); _initialized is set once it shows
-- missions. The highest enabled option is selected as its press does (_set_selected_option :343-366,
-- _cb_on_options_button_pressed :368-371) and Play goes through the view's callback once
-- _update_can_start_mission allows it (:529-574); the callback closes the terminal and asks the
-- party for the mission (:230-249). Online a private game alone locks Play (:550-555);
-- FullSoloOffline starts it offline (FullSolo early.lua skip_private_start_check). A private game
-- that is off is switched on through the view's toggle (:780-803), so every trial run proves that;
-- without FullSoloOffline Play stays locked. The board save gets the operative's setting back after
-- the start.
_board.run_horde = function()
	local terminal = _view_active("training_grounds_view") and Managers.ui:view_instance("training_grounds_view")
	-- The horde views' engine objects; the step checks below rule out nil before any field read.
	---@type any
	local play = terminal and _view_active("horde_play_view") and Managers.ui:view_instance("horde_play_view")
	if _board.step == "started" and not terminal then
		S.hub_phase, _board.step = nil, nil
		return
	elseif S.clock - _board.t >= _board.step_s then
		local what = _board.step == "open" and "the psykhanium terminal showed no Mortis Trials option"
			or _board.step == "pick" and "the Mortis Trials showed no trial"
			or _board.step == "started" and "the psykhanium terminal stayed open after Play"
			or "Play stayed locked (" .. tostring(play and play._info_text) .. ")"
		if _board.restore then
			_board.restore()
			_board.restore = nil
		end
		_quit(string.format("failed: horde_mission: %s after %d s", what, _board.step_s))
		return
	elseif not terminal or _board.step == "started" then
		return
	elseif _board.step == "open" then
		local button = terminal._button_widgets and terminal._button_widgets[1]
		if not button then
			return
		end
		local press = button.content.hotspot.pressed_callback
		if not press then
			local reason = button.content.level_requirement_met == false and "the player journey has not unlocked them"
				or "the onboarding training is not complete"
			_quit("failed: horde_mission: Mortis Trials are locked for the operative (" .. reason .. ")")
			return
		end
		_log("horde: opening the Mortis Trials")
		press()
		_board.step, _board.t = "pick", S.clock
		return
	elseif _board.step == "pick" then
		if not (play and play._initialized and play._option_widgets) then
			return
		end
		local index
		for i, widget in ipairs(play._option_widgets) do
			index = widget.content.hotspot.disabled and index or i
		end
		if not index then
			_quit("failed: horde_mission: no Mortis Trial danger is unlocked for the operative")
			return
		end
		play:_set_selected_option(index, true)
		_board.step, _board.t = "ready", S.clock
		_log(string.format("horde: selected trial %d of %d", index, #play._option_widgets))
		local save_data = play._mission_board_save_data
		if not play._private_match then
			local private = save_data and save_data.private_matchmaking
			play:_callback_toggle_private_matchmaking()
			_board.restore = function()
				if save_data then
					save_data.private_matchmaking = private
					Managers.save:queue_save()
				end
			end
			_log("horde: private game switched on for the start (the operative's setting is restored afterwards)")
		end
		return
	elseif not (play and play.can_start_mission) then
		return
	end

	local mission = play._selected_mission or {}
	_log(
		string.format(
			"horde mission started (map=%s challenge=%s resistance=%s circumstance=%s credits=%s xp=%s)",
			tostring(mission.map),
			tostring(mission.challenge),
			tostring(mission.resistance),
			tostring(mission.circumstance),
			tostring(mission.credits),
			tostring(mission.xp)
		)
	)
	_board.step, _board.t = "started", S.clock
	play:_cb_on_mission_start()
	if _board.restore then
		_board.restore()
		_board.restore = nil
	end
end

-- expedition_mission: the expedition terminal (ExpeditionView) fetches the expedition nodes and the
-- journey data and then sets _has_fetched (_fetch_data expedition_view.lua:65-142; a failed fetch
-- closes it). Once its nodes' enter animation finished it preselects the quickplay button
-- (:479-488, :523-530). The pick takes the highest danger page that is unlocked (pages: the dangers
-- above uprising, is_unlocked from the threat level, _create_page_settings :1100-1133) and has an
-- unlocked node with a mission of that danger: nodes in _selectables order, not the quickplay button
-- (:1204-1206), unlock_status unlocked (expedition_service.lua:13; the view's check :894-900), the
-- mission found as get_selected_mission_data finds it (:1434-1447, _find_mission_of_difficulty
-- :1006-1018). The page is turned to as request_page_at does (:1182-1190) and the node selected as
-- the quickplay preselect does (_set_hovered and _set_selection :523-530,1284-1358). Play goes
-- through the view's callback once _update_can_start_mission allows it (:823-903); the callback asks
-- the party for the node's mission and closes the view (:1020-1060). Online a private game alone
-- locks Play (:880-891); FullSoloOffline starts it offline (FullSolo early.lua
-- skip_private_start_check). A public game is switched to private through the view's toggle
-- (:955-976), so every expedition run proves that; without FullSoloOffline Play stays locked. The
-- expedition save gets the operative's setting back after the start (set_saved_match_visibility
-- :1425-1432).
_board.run_expedition = function()
	-- The expedition view's engine object; the step checks below rule out nil before any field read.
	---@type any
	local view = _view_active("expedition_view") and Managers.ui:view_instance("expedition_view")
	if _board.step == "started" and not view then
		S.hub_phase, _board.step = nil, nil
		return
	elseif S.clock - _board.t >= _board.step_s then
		-- The lock's reason as get_can_start_mission returns it (expedition_view.lua:1415-1423).
		local what = _board.step == "open" and "the expedition terminal showed no nodes"
			or _board.step == "started" and "the expedition terminal stayed open after Play"
			or "Play stayed locked (" .. tostring(view and view._info_text) .. ")"
		if _board.restore then
			_board.restore()
			_board.restore = nil
		end
		_quit(string.format("failed: expedition_mission: %s after %d s", what, _board.step_s))
		return
	elseif not view or _board.step == "started" then
		return
	elseif _board.step == "open" then
		if view:get_has_fetched() and view:node_enter_anim_finished() then
			_board.step, _board.t = "pick", S.clock
		end
		return
	elseif _board.step == "pick" then
		local pages, nodes = view._page_settings, view._selectables or {}
		local indices = {}
		for index in pairs(nodes) do
			indices[#indices + 1] = index
		end
		table.sort(indices)
		local page_index, node
		for i = #pages, 1, -1 do
			local filter = pages[i].filter
			for _, index in ipairs(pages[i].is_unlocked and not node and indices or {}) do
				local candidate = nodes[index]
				if
					not node
					and not view:_is_quickplay_button(candidate)
					and candidate.unlock_status == "unlocked"
					and view:_find_mission_of_difficulty(candidate.missions, filter.challenge, filter.resistance)
				then
					page_index, node = i, candidate
				end
			end
		end
		if not node then
			_quit("failed: expedition_mission: no unlocked expedition node has a mission at an unlocked danger")
			return
		end
		view:request_page_at(page_index)
		view:_set_hovered(node)
		view:_set_selection(node)
		_board.step, _board.t = "ready", S.clock
		_log(string.format("expedition: selected node %s on page %s", tostring(node.id), pages[page_index].name))
		local save_data = view.save_data
		if view._current_match_visibility == "public" then
			local private = save_data.private_match
			view:cb_toggle_private_match()
			_board.restore = function()
				save_data.private_match = private
				Managers.save:queue_save()
			end
			_log("expedition: private game switched on for the start (the operative's setting is restored afterwards)")
		end
		return
	elseif not view:get_can_start_mission() then
		return
	end

	local mission = view:get_selected_mission_data() or {}
	_log(
		string.format(
			"expedition mission started (node=%s map=%s challenge=%s resistance=%s credits=%s xp=%s)",
			tostring(view:get_selection().id),
			tostring(mission.map),
			tostring(mission.challenge),
			tostring(mission.resistance),
			tostring(mission.credits),
			tostring(mission.xp)
		)
	)
	_board.step, _board.t = "started", S.clock
	view:cb_start_selected_mission()
	if _board.restore then
		_board.restore()
		_board.restore = nil
	end
end

function _board.init(run_state, modules)
	S = run_state
	_log = modules.util.log
	_quit = modules.util.quit
	_view_active = modules.util.view_active
end

return _board
