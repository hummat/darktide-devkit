-- stop_at=hub|hub_mission: the hub checks (journey, facilities, inventory), talents, contracts,
-- havoc_reward and exchange_offers, and the mission start from the hub.

local M = {}
local S -- the run's shared state, set by M.init
-- Other modules' functions and constants, set by M.init.
local _game_mode_name, _local_player_unit, _log, _quit, _short_reason, _view_active
local _start_state_report, _state_report_done
local PROGRESSION_UNLOCKS_PATH, _blessing_done, _craft_done, _equip_done, _purchase_done
local _purchase_failure, _start_purchase
local _cosmetic
local _run_penances
local _board ---@type table<string, any>

-- contracts: { step = "open"|"fetch"|"reroll"|"close"|"done", t, data, rerolls, reroll, failure };
-- data is the contract as the view or the last reroll returned it, reroll the running reroll
-- { state = "pending"|"ok"|"failed", data, reason }.
local _contract
-- talents: { step = "save"|"sync"|"done", t, layout, tiers, max_points, added, saved, failure }; tiers
-- are the class tree's nodes by widget name with their tier, as the talent builder keeps them.
local _talents
local _hub_reached_t
-- stop_at=hub checks once the hub is reached: "journey", "wallet", "talents", "contracts", "next_view",
-- "open", "shown"; with buy_cosmetic the first "next_view" runs the cosmetic purchase
local _hub_step
local _hub_step_t
local _hub_failure -- the first failed hub check, the run's quit reason after "failed: "
local _hub_views -- views the hub checks open in turn, the credits vendor first
local _hub_view_index -- position in _hub_views of the view being opened or shown
local _contracts_blocked -- contracts: the facility's block reason from the journey check
-- havoc_reward and exchange_offers: hub check steps beside the facility views, each { step, t, failure }
-- with failure the hub failure, if any.
local _havoc_reward
local _exchange

-- stop_at=hub|hub_mission.
local HUB = {
	PATH_STATES = { StateLoading = true, StateGameplay = true },
	-- stop_at values that go to the hub and run the hub checks there.
	STOPS = { hub = true, hub_mission = true },
	-- Hub facilities and their PlayerProgressionUnlocks keys (view_interaction.lua:13-18).
	FACILITIES = {
		"credits_vendor_background_view",
		"crafting_view",
		"contracts_background_view",
		"cosmetics_vendor_background_view",
	},
	FACILITY_UNLOCKS = {
		credits_vendor_background_view = "credits_vendor",
		crafting_view = "crafting",
		contracts_background_view = "contracts",
		cosmetics_vendor_background_view = "cosmetics_vendor",
	},
	VENDOR_VIEW = "credits_vendor_background_view",
	JOURNEY_WAIT_S = 30, -- for the journey data once the player stands in the hub
	VIEW_WAIT_S = 10, -- for a facility view to become active
	VIEW_SHOWN_S = 5, -- the credits vendor view stays open this long
	FACILITY_SHOWN_S = 3, -- every other unlocked facility view stays open this long
	-- The inventory, opened after the facilities as its hotkey (hotkey_inventory,
	-- game_mode_settings_hub.lua:56; UIManager._update_view_hotkeys ui_manager.lua:579-583) and the
	-- system menu (system_view_content_list.lua:256-259) open it: open_view without a context, so it
	-- shows the local player. Its init fetches the gear and masteries
	-- (inventory_background_view.lua:74-99,3297-3345); it stays open this long for that.
	INVENTORY_VIEW = "inventory_background_view",
	INVENTORY_SHOWN_S = 5,
	-- after_end=hub: the main menu may stay open this long on the way back before the run fails; the
	-- game itself (FullSolo's Play press) has to go on to the hub from there.
	RETURN_MENU_S = 60,
}

-- contracts: Melk's facility view, the tab view its first intro option opens
-- (contracts_background_view_definitions.lua:15-32), and how long each of them gets to answer.
local CONTRACTS = { VIEW = "contracts_background_view", TAB_VIEW = "contracts_view", WAIT_S = 10 }
-- talents: the talent builder view, its layout parser and the profile presets it starts from, and
-- how long the operative's profile gets to show the saved talents.
local TALENTS = {
	BUILDER_VIEW_PATH = "scripts/ui/views/talent_builder_view/talent_builder_view",
	LAYOUT_PARSER_PATH = "scripts/ui/views/talent_builder_view/utilities/talent_layout_parser",
	PROFILE_UTILS_PATH = "scripts/utilities/profile_utils",
	SYNC_WAIT_S = 10,
}

local function _count_keys(map)
	local n = 0
	for _ in pairs(map) do
		n = n + 1
	end
	return n
end

-- A node's selection is a { tier, choice } table, in the builder's tiers
-- (node_builder_view_base.lua:1095-1100) and in profile.selected_nodes (talent_layout_parser.lua:89-92),
-- so selections compare by those two values; an unselected node is nil.
local function _same_selection(a, b)
	return a == b or (a and b and a.tier == b.tier and (a.choice or 0) == (b.choice or 0)) or false
end

local function _same_tiers(a, b)
	for name, selection in pairs(a) do
		if not _same_selection(b[name], selection) then
			return false
		end
	end
	return _count_keys(a) == _count_keys(b)
end

-- The nodes whose selection differs between saved and shown, in layout order, as
-- name:saved->shown (the tier, 0 when not selected; tier/c<choice> when only the choices differ),
-- the first TALENT_DIFF_SHOWN and the count of the rest.
local TALENT_DIFF_SHOWN = 8
local function _tier_diff(layout, saved, shown)
	local parts, n = {}, 0
	for _, node in ipairs(layout.nodes) do
		local name = node.widget_name
		local a, b = saved[name], shown[name]
		if not _same_selection(a, b) then
			n = n + 1
			if n <= TALENT_DIFF_SHOWN then
				local choices = a and b and a.tier == b.tier
				local function side(selection)
					local tier = selection and selection.tier or 0
					return choices and string.format("%d/c%d", tier, selection.choice or 0) or tostring(tier)
				end
				parts[#parts + 1] = string.format("%s:%s->%s", name, side(a), side(b))
			end
		end
	end
	if n > TALENT_DIFF_SHOWN then
		parts[#parts + 1] = string.format("%d more", n - TALENT_DIFF_SHOWN)
	end
	return table.concat(parts, ", ")
end

-- The class tree's nodes of a profile as the talent builder reads them without a preset
-- (talent_builder_view.lua:113-124: profile.selected_nodes by layout node; filled from the
-- character's vocation.talents, profile_utils.lua:36-48,651-710).
local function _profile_tiers(profile)
	return require(TALENTS.LAYOUT_PARSER_PATH).filter_layout_talents(
		profile,
		"talent_layout_file_path",
		profile.selected_nodes or {}
	)
end

-- talents: the class tree's nodes of the local player's profile in the mission, as the talent
-- builder reads them, against the saved ones.
local function _report_mission_talents()
	if not (_talents and _talents.saved) then
		return
	end

	local profile = Managers.player:local_player(1):profile()
	local shown = _profile_tiers(profile)
	_log(
		string.format(
			"mission talents points=%d/%s nodes=%d%s",
			require(TALENTS.LAYOUT_PARSER_PATH).node_points_spent(_talents.layout, shown),
			tostring(profile.talent_points),
			_count_keys(shown),
			_same_tiers(shown, _talents.tiers) and "" or " mismatch"
		)
	)
end

-- stop_at=hub_mission: once the hub checks passed, start a SoloPlay mission from the hub.
-- SoloPlay allows that unless a player hosts the session (SoloPlay.lua:410-420), and start_game
-- then hosts the mission locally (:422-455); the mission is then detected and run as with
-- stop_at=mission. soloplay_mode=expedition starts an expedition with SoloPlay's current expedition
-- settings (gen_expedition_mission_context :144-148, expedition_config.lua:128-231), as the view's
-- exp_start button does (pages.lua:9-14,95-99). With board_mission the mission board starts it
-- instead (_board.run), with havoc_mission the Havoc terminal (_board.run_havoc), with
-- horde_mission the Psykhanium terminal's Mortis Trials (_board.run_horde), with expedition_mission
-- the expedition terminal (_board.run_expedition).
local function _start_mission_from_hub()
	_board.active = nil
	for _, start in ipairs(_board.starts) do
		_board.active = _board.active or (S.plan[start.key] and start or nil)
	end
	local start = _board.active
	if start then
		if not rawget(_G, "FULLSOLO_OFFLINE") then
			_quit(string.format("failed: %s needs FullSoloOffline (%s)", start.key, start.online))
			return
		end
		if start.key == "havoc_mission" then
			-- Havoc unlocks at level 30 (player_progression_unlocks.lua:13).
			local level = Managers.player:local_player(1):profile().current_level or 0
			local needed = require(PROGRESSION_UNLOCKS_PATH).havoc_missions
			if level < needed then
				_quit(string.format("failed: havoc_mission needs operative level %d (level=%d)", needed, level))
				return
			end
		end
		-- Opened as the hub's board or terminal interaction opens it (view_interaction.lua:133-153).
		S.hub_phase, _board.step, _board.t, _board.restore = "board", "open", S.clock, nil
		_log("opening " .. start.name)
		if not Managers.ui:open_view(start.view, nil, nil, nil, nil, { hub_interaction = true }) then
			_quit(string.format("failed: %s: %s did not open", start.key, start.name))
		end
		return
	end
	local solo_play = get_mod("SoloPlay")
	if not (solo_play and solo_play.start_game and solo_play.can_start_game) then
		_quit("failed: SoloPlay is not loaded")
		return
	elseif not solo_play.can_start_game() then
		_quit("failed: SoloPlay cannot start a mission from this hub")
		return
	end

	S.hub_phase = nil
	_log(
		string.format(
			"starting the SoloPlay %s from the hub",
			S.plan.soloplay_mode == "expedition" and "expedition" or "mission"
		)
	)
	solo_play.start_game(S.plan.soloplay_mode)
end

-- A view that did not open is reported; only the credits vendor and the inventory fail the run.
local function _hub_view_failed(view_name, reason)
	_log(string.format("hub view %s failed (%s)", view_name, reason))
	if view_name == HUB.VENDOR_VIEW or view_name == HUB.INVENTORY_VIEW then
		_hub_failure = _hub_failure or string.format("hub view %s (%s)", view_name, reason)
	end
	_hub_step = "next_view"
end

local function _contract_failed(failure)
	_log(failure)
	_contract.failure, _contract.step = failure, "close"
end

-- The contract as the contracts view lists it (contracts_view.lua:335-427): per task its backend
-- criteria (taskType; count the target, value the progress: contract_criteria_parser.lua:25-29),
-- its reward and whether it is fulfilled.
local function _log_contract(contract)
	local tasks = contract.tasks or {}
	local fulfilled = 0
	for _, task in ipairs(tasks) do
		fulfilled = task.fulfilled and fulfilled + 1 or fulfilled
	end
	_log(string.format("contract tasks=%d fulfilled=%d/%d", #tasks, fulfilled, #tasks))
	for i, task in ipairs(tasks) do
		local criteria, reward = task.criteria or {}, task.reward or {}
		_log(
			string.format(
				"contract task %d: type=%s count=%s value=%s reward=%s %s%s",
				i,
				tostring(criteria.taskType),
				tostring(criteria.count),
				tostring(criteria.value),
				tostring(reward.amount),
				tostring(reward.type),
				task.fulfilled and " fulfilled" or ""
			)
		)
	end
end

-- contract_reroll: rerolls the contract's first unfulfilled task as the view's reroll button does
-- (contracts_view.lua:133-160,480-552): the wallet of the contract's rerollCost type from the
-- combined wallets, the confirmation only when its balance covers the cost (otherwise the view's
-- insufficient-funds popup ends it), then ContractsService.reroll_task with the wallet's
-- lastTransactionId (contracts_service.lua:10-20), which answers with the refreshed contract
-- (contracts.lua:28-34) and charges the cached wallet (store_service.lua:503-510).
local function _start_contract_reroll()
	local reroll = { state = "pending" }
	_contract.reroll = reroll
	local task
	for _, candidate in ipairs(_contract.data.tasks or {}) do
		if not candidate.fulfilled then
			task = candidate
			break
		end
	end
	if not task then
		reroll.state, reroll.reason = "failed", "no unfulfilled task"
		return
	end

	local cost = _contract.data.rerollCost
	Managers.data_service.store
		:combined_wallets()
		:next(function(wallets)
			local wallet = wallets:by_type(cost.type)
			local balance = wallet and wallet.balance.amount or 0
			if cost.amount > balance then
				reroll.state, reroll.reason =
					"failed", string.format("%s %d below the cost %d", cost.type, balance, cost.amount)
				return
			end
			local character_id = Managers.player:local_player(1):character_id()
			return Managers.data_service.contracts
				:reroll_task(character_id, task.id, wallet.lastTransactionId, cost)
				:next(function(refreshed)
					if refreshed then
						reroll.state, reroll.data = "ok", refreshed
					else
						reroll.state, reroll.reason = "failed", "no contract in the result"
					end
				end)
		end)
		:catch(function(error)
			reroll.state, reroll.reason = "failed", _short_reason(error)
		end)
end

-- contracts: opens Melk's facility as its hub interaction does and presses its contracts option as
-- the player does. ContractsBackgroundView.on_enter completes the narrative event
-- level_unlock_contract_store_visited on the first visit (contracts_background_view.lua:23-31; the
-- hub asks the backend for a contract only once it is complete, mechanism_hub.lua:76-89); the
-- option's tab view asks for the current contract with createIfMissing
-- (ContractsView._fetch_task_list contracts_view.lua:309-321, contracts.lua:6-12). The option
-- button's hotspot callback is the press (vendor_interaction_view_base.lua:76-86,384,414-418).
-- True once done; _contract.failure is the hub failure, if any.
local function _run_contracts()
	local contract = _contract
	if not contract then
		contract = { step = "open", t = S.clock, rerolls = 0 }
		_contract = contract
		if _contracts_blocked then
			_contract_failed("contract failed (" .. CONTRACTS.VIEW .. " blocked)")
		elseif not Managers.ui:open_view(CONTRACTS.VIEW, nil, nil, nil, nil, { hub_interaction = true }) then
			_contract_failed("contract failed (open_view refused)")
		end
		return false
	end

	local ui_manager = Managers.ui
	if contract.step == "open" then
		local view = _view_active(CONTRACTS.VIEW) and ui_manager:view_instance(CONTRACTS.VIEW)
		local button = view and view._button_widgets and view._button_widgets[1]
		if button then
			button.content.hotspot.pressed_callback()
			contract.step, contract.t = "fetch", S.clock
		elseif S.clock - contract.t >= CONTRACTS.WAIT_S then
			_contract_failed(
				string.format("contract failed (%s not active after %d s)", CONTRACTS.VIEW, CONTRACTS.WAIT_S)
			)
		end
	elseif contract.step == "fetch" then
		local tab = ui_manager:view_instance(CONTRACTS.TAB_VIEW)
		local data = tab and tab._contract_data
		if data then
			contract.data, contract.step = data, "reroll"
			_log_contract(data)
		elseif S.clock - contract.t >= CONTRACTS.WAIT_S then
			_contract_failed(string.format("contract failed (no contract after %d s)", CONTRACTS.WAIT_S))
		end
	elseif contract.step == "reroll" then
		local reroll = contract.reroll
		if reroll and reroll.state == "pending" then
			return false
		elseif reroll then
			contract.reroll = nil
			local index = contract.rerolls + 1
			if reroll.state == "failed" then
				_log(string.format("contract reroll %d: failed (%s)", index, reroll.reason))
				contract.failure = string.format("contract reroll %d failed (%s)", index, reroll.reason)
				contract.step = "close"
				return false
			end
			_log(string.format("contract reroll %d: ok", index))
			contract.rerolls, contract.data = index, reroll.data
		end
		if contract.rerolls < (S.plan.contract_reroll or 0) then
			_start_contract_reroll()
		else
			if contract.rerolls > 0 then
				_log_contract(contract.data)
			end
			contract.step = "close"
		end
	elseif contract.step == "close" then
		ui_manager:close_view(CONTRACTS.VIEW) -- ui_manager.lua:643-645
		contract.step = "done"
	end
	return contract.step == "done"
end

local function _talents_failed(reason)
	_talents.step, _talents.failure = "done", "talents failed (" .. reason .. ")"
	_log(_talents.failure)
end

-- The talent builder on the operative's class tree, without its widgets: an instance of the view
-- class (class.lua:58-108 copies the node builder base's functions into it) with the fields its node
-- rules read: the layout (get_active_layout node_builder_view_base.lua:603-605), the tiers and the
-- incompatible talents (:17-46; _refresh_all_nodes collects those, :536-550) and the player whose
-- profile.talent_points are the points in player mode (talent_builder_view.lua:1378-1387). Its
-- presentation (tooltips, render order, sounds, the base talent panel) is left out.
local function _talent_builder(player, layout, tiers)
	local widgets, widgets_by_name, incompatible = {}, {}, {}
	for i, node in ipairs(layout.nodes) do
		local widget = { name = node.widget_name, content = { node_data = node } }
		widgets[i], widgets_by_name[node.widget_name] = widget, widget
		local incompatible_talent = node.requirements and node.requirements.incompatible_talent
		if incompatible_talent and incompatible_talent ~= "" then
			incompatible[incompatible_talent] = true
		end
	end
	local function skip() end
	return setmetatable({
		_active_layout = layout,
		_node_widget_tiers = tiers,
		_incompatible_talents = incompatible,
		_player_mode = true,
		_preview_player = player,
		_is_own_player = true,
		_node_widgets = widgets,
		_widgets_by_name = widgets_by_name,
		_setup_tooltip_info = skip,
		_increase_render_priority_of_node = skip,
		_play_sound = skip,
		_update_base_talent_loadout_presentation = skip,
	}, require(TALENTS.BUILDER_VIEW_PATH))
end

-- The first node in layout order that a left press takes: never a start node
-- (talent_builder_view.lua:1340-1357), below its tier cap and available
-- (node_builder_view_base.lua:187-202; _node_availability_status :899-1011 checks the points left,
-- exclusive groups, incompatible talents, parents and points spent). A node whose ability conflicts
-- with a chosen one is left out: the view's press would remove the chosen one
-- (talent_builder_view.lua:333-345,1495-1519), and no press here undoes an earlier one.
local function _next_talent_widget(view)
	local available = view.NODE_STATUS.available
	for _, widget in ipairs(view._node_widgets) do
		local node = widget.content.node_data
		local tiers, max_tiers = view:_node_tiers_by_widget(widget)
		if node.type ~= "start" and tiers < max_tiers and view:_node_availability_status(node) == available then
			local conflict = false
			for name in pairs(view._node_widget_tiers) do
				conflict = conflict or view:_has_conflicting_abilities(widget, view._widgets_by_name[name])
			end
			if not conflict then
				return widget
			end
		end
	end
end

-- talents: spends the operative's talent points in the talent builder, as the inventory's talents
-- tab shows it for the own operative, and saves them as the inventory does when it closes. The
-- builder starts from the active profile preset's talents or the profile's
-- (talent_builder_view.lua:94-140, validated by validate_talent_layouts). Presses go to the first
-- node the builder allows until no point is left or no node allowed. The inventory saves only a
-- valid selection (inventory_background_view.lua:781-800, is_talent_selection_valid) through
-- TalentsService.set_talents_v2 with the operative's id (:2731-2758; talents_service.lua:36-56 packs
-- the tiers, saves them with Characters.set_talents_v2 characters.lua:171-176 and has the profile
-- synced), with the preset's specialization talents when a preset is active (:2178-2209), and
-- writes the active preset (:2620-2676).
local function _start_talents()
	local talents = { step = "save", t = S.clock }
	_talents = talents
	local player = Managers.player:local_player(1)
	local profile = player:profile()
	local archetype = profile.archetype
	local layout_path = archetype.talent_layout_file_path
	if not layout_path then
		return _talents_failed("no talent layout for " .. tostring(archetype.name))
	end
	local TalentLayoutParser = require(TALENTS.LAYOUT_PARSER_PATH)
	local ProfileUtils = require(TALENTS.PROFILE_UTILS_PATH)
	local layout = require(layout_path)
	local preset_id = ProfileUtils.get_active_profile_preset_id()
	local preset = preset_id and ProfileUtils.get_profile_preset(preset_id)
	local tiers = preset
			and TalentLayoutParser.filter_layout_talents(profile, "talent_layout_file_path", preset.talents or {})
		or _profile_tiers(profile)
	TalentLayoutParser.validate_talent_layouts(tiers, { layout }, true)
	local view = _talent_builder(player, layout, tiers)
	local max_points = view:_max_layout_points()
	talents.layout, talents.tiers, talents.max_points = layout, tiers, max_points
	_log(
		string.format("talents before points=%d/%d nodes=%d", view:_node_points_spent(), max_points, _count_keys(tiers))
	)

	local added = 0
	while view:_points_available() > 0 do
		local widget = _next_talent_widget(view)
		if not widget then
			break
		end
		-- The press raises the selection's tier in place (node_builder_view_base.lua:1095-1100).
		local tier = view:_node_tiers_by_widget(widget)
		view:_on_node_widget_left_pressed(widget)
		if view:_node_tiers_by_widget(widget) == tier then
			return _talents_failed("view refused " .. tostring(widget.content.node_data.talent))
		end
		added = added + 1
	end
	talents.added = added
	if added == 0 then
		local left = view:_points_available()
		return _talents_failed(
			left > 0 and string.format("no node allowed with %d points left", left)
				or string.format("no points left, spent %d of %d", view:_node_points_spent(), max_points)
		)
	elseif not TalentLayoutParser.is_talent_selection_valid(profile, "talent_layout_file_path", tiers) then
		return _talents_failed("view refused the selection")
	end

	local specialization
	local specialization_path = preset and archetype.specialization_talent_layout_file_path
	if specialization_path then
		local specialization_layout = require(specialization_path)
		local specialization_tiers = TalentLayoutParser.filter_layout_talents(
			profile,
			"specialization_talent_layout_file_path",
			preset.talents or {}
		)
		TalentLayoutParser.validate_talent_layouts(specialization_tiers, { specialization_layout }, true)
		specialization = { layout = specialization_layout, node_tiers = specialization_tiers }
	end
	Managers.data_service.talents
		:set_talents_v2(player, player:character_id(), { layout = layout, node_tiers = tiers }, specialization)
		:next(function()
			if preset then
				local all = TalentLayoutParser.filter_layout_talents(
					profile,
					"specialization_talent_layout_file_path",
					preset.talents or {}
				)
				TalentLayoutParser.filter_layout_talents(profile, "talent_layout_file_path", tiers, all)
				ProfileUtils.save_talent_nodes_for_profile_preset(
					preset_id,
					all,
					TalentLayoutParser.talents_version(profile)
				)
			end
			talents.step, talents.t = "sync", S.clock
		end)
		:catch(function(error)
			_talents_failed("save failed (" .. _short_reason(error) .. ")")
		end)
end

-- After the save the profile has to show the saved talents, read as the builder reads them; the
-- mission loads the operative's profile from the same character data. True once done;
-- _talents.failure is the hub failure, if any.
local function _run_talents()
	local talents = _talents
	if not talents then
		_start_talents()
		return false
	elseif talents.step == "sync" then
		local profile = Managers.player:local_player(1):profile()
		local shown = _profile_tiers(profile)
		local points = require(TALENTS.LAYOUT_PARSER_PATH).node_points_spent(talents.layout, talents.tiers)
		if _same_tiers(shown, talents.tiers) then
			talents.step, talents.saved = "done", true
			_log(
				string.format(
					"talents saved points=%d/%d nodes=%d added=%d",
					points,
					talents.max_points,
					_count_keys(talents.tiers),
					talents.added
				)
			)
		elseif S.clock - talents.t >= TALENTS.SYNC_WAIT_S then
			_talents_failed(
				string.format(
					"profile shows nodes=%d after %d s, saved nodes=%d points=%d; saved->shown %s",
					_count_keys(shown),
					TALENTS.SYNC_WAIT_S,
					_count_keys(talents.tiers),
					points,
					_tier_diff(talents.layout, talents.tiers, shown)
				)
			)
		end
	end
	return talents.step == "done"
end

-- havoc_reward: after the contracts, opens the Havoc terminal as its hub interaction does. Before it
-- enters, the terminal asks for the latest Havoc week; an ended week without its reward syncs the
-- account's Havoc state, which claims the reward, and keeps it as _rewards of type "week" with the
-- amount per currency (_initialize_havoc_state havoc_background_view.lua:264-303,
-- havoc_service.lua:303-318). A rank or charge change since the last visit is a "promotion" reward
-- (:26-42). The view enters once that fetch completed (is_view_requirements_complete :445-450,
-- base_view.lua:254-269) and then presents _rewards through its rewarding option, which opens
-- HavocRewardPresentationView as its tab view (on_enter havoc_background_view.lua:245-262,
-- _setup_rewarding_ui :232-243). The presentation shows FACILITY_SHOWN_S, then its continue
-- (havoc_reward_presentation_view.lua:135-138) resets the terminal to its order (:425-443), and the
-- terminal closes. Havoc unlocks at level 30 (player_progression_unlocks.lua:13). True once done.
local function _run_havoc_reward()
	local reward = _havoc_reward
	local function finish(failure)
		reward.failure, reward.step = failure, "done"
		if failure then
			_log(failure)
		end
		if _view_active(_board.havoc_view) then
			Managers.ui:close_view(_board.havoc_view)
		end
	end
	if not reward then
		reward = { step = "open", t = S.clock }
		_havoc_reward = reward
		local level = Managers.player:local_player(1):profile().current_level or 0
		local needed = require(PROGRESSION_UNLOCKS_PATH).havoc_missions
		if level < needed then
			finish(string.format("havoc reward needs operative level %d (level=%d)", needed, level))
		elseif not Managers.ui:open_view(_board.havoc_view, nil, nil, nil, nil, { hub_interaction = true }) then
			finish("havoc reward: the havoc terminal did not open")
		else
			_log("havoc reward: opening the havoc terminal")
		end
		return reward.step == "done"
	end

	-- The havoc views' engine objects; the step checks below rule out nil before any field read.
	---@type any
	local view = _view_active(_board.havoc_view) and Managers.ui:view_instance(_board.havoc_view)
	---@type any
	local presentation = view
		and _view_active("havoc_reward_presentation_view")
		and Managers.ui:view_instance("havoc_reward_presentation_view")
	if S.clock - reward.t >= _board.step_s then
		local what = reward.step == "open" and "the havoc terminal did not enter"
			or reward.step == "present" and "the reward presentation did not show"
			or "the havoc terminal kept the reward after its continue"
		finish(string.format("havoc reward: %s after %d s", what, _board.step_s))
	elseif not (view and view:entered()) then
		return false
	elseif reward.step == "open" then
		local rewards = view._rewards
		if not rewards then
			_log("havoc reward: none offered (state=" .. tostring(view._current_state) .. ")")
			finish(nil)
		elseif rewards.type == "week" then
			local amounts = {}
			for currency, amount in pairs(rewards.rewards or {}) do
				amounts[#amounts + 1] = currency .. "=" .. tostring(amount)
			end
			table.sort(amounts)
			_log(
				string.format(
					"havoc reward week rank=%s %s",
					tostring(rewards.previous and rewards.previous.rank),
					#amounts > 0 and table.concat(amounts, " ") or "none"
				)
			)
			reward.step, reward.t = "present", S.clock
		else
			local previous, current = rewards.previous or {}, rewards.current or {}
			_log(
				string.format(
					"havoc reward %s rank=%s->%s charges=%s->%s",
					tostring(rewards.type),
					tostring(previous.rank),
					tostring(current.rank),
					tostring(previous.charges),
					tostring(current.charges)
				)
			)
			reward.step, reward.t = "present", S.clock
		end
	elseif reward.step == "present" then
		if presentation and presentation:entered() then
			reward.step, reward.t = "shown", S.clock
		end
	elseif reward.step == "shown" then
		if S.clock - reward.t >= HUB.FACILITY_SHOWN_S then
			presentation:cb_on_continue_pressed()
			reward.step, reward.t = "continue", S.clock
		end
	elseif not view._rewards then
		_log("havoc reward: presentation closed")
		finish(nil)
	end
	return reward.step == "done"
end

-- exchange_offers: in the credits vendor's shown step, presses its first option, the Armoury
-- Exchange's weapons (credits_vendor_background_view_definitions.lua:99-160; the press as for
-- contracts, vendor_interaction_view_base.lua:339-418). Its tab view CreditsVendorView fetches the
-- personal credits store and marks the offers the inventory holds as owned
-- (credits_vendor_view.lua:42-83); the store's offers become _offers (vendor_view_base.lua:231-262).
-- The background view's close closes the tab (tabbed_menu_view_base.lua:42-52,499-510). True once
-- done.
local function _run_exchange()
	local exchange = _exchange
	if not exchange then
		exchange = { step = "press", t = S.clock }
		_exchange = exchange
	end
	if exchange.step == "press" then
		local view = Managers.ui:view_instance(HUB.VENDOR_VIEW)
		local button = view and view._button_widgets and view._button_widgets[1]
		local press = button and button.content.hotspot.pressed_callback
		if press then
			_log("exchange: opening the weapon tab")
			press()
			exchange.step, exchange.t = "fetch", S.clock
		end
	else
		local tab = _view_active("credits_vendor_view") and Managers.ui:view_instance("credits_vendor_view")
		local offers = tab and tab._offers
		if offers then
			local active, owned = 0, 0
			for _, offer in ipairs(offers) do
				active = offer.state == "active" and active + 1 or active
				owned = offer.state == "owned" and owned + 1 or owned
			end
			_log(string.format("exchange offers=%d active=%d owned=%d", #offers, active, owned))
			exchange.step = "done"
		end
	end
	if exchange.step ~= "done" and S.clock - exchange.t >= HUB.VIEW_WAIT_S then
		exchange.failure = string.format(
			"exchange offers: %s after %d s",
			exchange.step == "press" and "the credits vendor showed no weapon option"
				or "the weapon tab fetched no store",
			HUB.VIEW_WAIT_S
		)
		_log(exchange.failure)
		exchange.step = "done"
	end
	return exchange.step == "done"
end

local function _run_hub()
	if S.hub_phase == "board" then
		_board[_board.active.run]()
		return
	end
	if S.hub_phase == "launching" then
		if _game_mode_name() == "hub" and _local_player_unit() then
			S.hub_phase, _hub_reached_t, _hub_step = "in_hub", S.clock, "journey"
			_hub_views, _hub_view_index = { HUB.VENDOR_VIEW }, 0
			_log("hub reached")
			_cosmetic.log_weapons()
		end
		return
	end

	local mission_board = Managers.data_service.mission_board
	if _hub_step == "journey" then
		-- The mission board's own readiness check (mission_board_view_logic.lua:975,
		-- mission_board_service.lua:178-180); get_block_reason as ViewInteraction._is_blocked
		-- asks it for each facility (view_interaction.lua:97-104).
		if mission_board:has_cached_progression_data() then
			local PlayerProgressionUnlocks = require("scripts/settings/player/player_progression_unlocks")
			_hub_views = { HUB.VENDOR_VIEW }
			for _, view_name in ipairs(HUB.FACILITIES) do
				local block_reason = mission_board:get_block_reason(
					"hub_facility",
					PlayerProgressionUnlocks[HUB.FACILITY_UNLOCKS[view_name]]
				)
				if block_reason then
					_log(string.format("hub facility %s blocked (%s)", view_name, block_reason))
				else
					_log(string.format("hub facility %s unlocked", view_name))
				end
				if view_name == CONTRACTS.VIEW and S.plan.contracts then
					-- The contracts step opens it.
					_contracts_blocked = block_reason
				elseif view_name ~= HUB.VENDOR_VIEW and not block_reason then
					_hub_views[#_hub_views + 1] = view_name
				end
			end
		elseif S.clock - _hub_reached_t < HUB.JOURNEY_WAIT_S then
			return
		else
			_log("hub journey data missing")
			_hub_failure = _hub_failure or "hub journey data missing"
		end
		_hub_views[#_hub_views + 1] = HUB.INVENTORY_VIEW
		_hub_step = "wallet"
		_start_state_report()
		return
	elseif _hub_step == "wallet" then
		-- The main menu's wallet echo, purchase and equip, in the hub; the crafting runs between
		-- the purchase and the equip, the blessing purchase after them. Then the contracts, before
		-- the facility views.
		if not _state_report_done() then
			return
		elseif S.plan.buy_offer and not S.purchase then
			_start_purchase()
			return
		elseif not _purchase_done() or not _craft_done() or not _equip_done() or not _blessing_done() then
			return
		end
		if S.purchase and S.purchase.state == "failed" then
			_hub_failure = _hub_failure or _purchase_failure()
		elseif S.craft and S.craft.failure then
			_hub_failure = _hub_failure or S.craft.failure
		elseif S.equip and S.equip.state == "failed" then
			_hub_failure = _hub_failure or ("equip failed (" .. S.equip.reason .. ")")
		elseif S.blessing and S.blessing.failure then
			_hub_failure = _hub_failure or S.blessing.failure
		end

		_hub_step = S.plan.talents and "talents"
			or S.plan.claim_penances and "penances"
			or S.plan.contracts and "contracts"
			or S.plan.havoc_reward and "havoc_reward"
			or "next_view"
		return
	elseif _hub_step == "talents" then
		if _run_talents() then
			_hub_failure = _hub_failure or _talents.failure
			_hub_step = S.plan.claim_penances and "penances"
				or S.plan.contracts and "contracts"
				or S.plan.havoc_reward and "havoc_reward"
				or "next_view"
		end
		return
	elseif _hub_step == "penances" then
		local done, failure = _run_penances()
		if done then
			_hub_failure = _hub_failure or failure
			_hub_step = S.plan.contracts and "contracts" or S.plan.havoc_reward and "havoc_reward" or "next_view"
		end
		return
	elseif _hub_step == "contracts" then
		if _run_contracts() then
			_hub_failure = _hub_failure or _contract.failure
			_hub_step = S.plan.havoc_reward and "havoc_reward" or "next_view"
		end
		return
	elseif _hub_step == "havoc_reward" then
		if _run_havoc_reward() then
			_hub_failure = _hub_failure or _havoc_reward.failure
			_hub_step = "next_view"
		end
		return
	elseif _hub_step == "next_view" and S.plan.buy_cosmetic and not _cosmetic.done() then
		if _cosmetic.run() then
			_hub_failure = _hub_failure or _cosmetic.failure()
		end
		return
	elseif _hub_step == "next_view" then
		-- Opens each view as ViewInteraction._start does without its first-visit video
		-- (view_interaction.lua:133-153; UIManager.open_view ui_manager.lua:591-621 returns false
		-- when the view is unavailable or fails its validation): the credits vendor, then every
		-- other facility reported unlocked, then the inventory as its hotkey does (no context).
		_hub_view_index = _hub_view_index + 1
		local view_name = _hub_views[_hub_view_index]
		if view_name then
			_hub_step, _hub_step_t = "open", S.clock
			local context = view_name ~= HUB.INVENTORY_VIEW and { hub_interaction = true } or nil
			if not Managers.ui:open_view(view_name, nil, nil, nil, nil, context) then
				_hub_view_failed(view_name, "open_view refused")
			end
			return
		end
	elseif _hub_step == "open" then
		-- UIManager.view_active (ui_manager.lua:651-653).
		local view_name = _hub_views[_hub_view_index]
		if _view_active(view_name) then
			_log(string.format("hub view %s opened", view_name))
			_hub_step, _hub_step_t = "shown", S.clock
		elseif S.clock - _hub_step_t >= HUB.VIEW_WAIT_S then
			_hub_view_failed(view_name, string.format("not active after %d s", HUB.VIEW_WAIT_S))
		end
		return
	elseif _hub_step == "shown" then
		local view_name = _hub_views[_hub_view_index]
		local exchange = _exchange
		if view_name == HUB.VENDOR_VIEW and S.plan.exchange_offers and not (exchange and exchange.step == "done") then
			if _run_exchange() then
				_hub_failure = _hub_failure or _exchange.failure
			end
			return
		end
		local shown_s = view_name == HUB.VENDOR_VIEW and HUB.VIEW_SHOWN_S
			or view_name == HUB.INVENTORY_VIEW and HUB.INVENTORY_SHOWN_S
			or HUB.FACILITY_SHOWN_S
		if S.clock - _hub_step_t >= shown_s then
			Managers.ui:close_view(view_name) -- ui_manager.lua:643-645
			_hub_step = "next_view"
		end
		return
	end

	_log("hub checks done")
	-- The first failed check fails the run; blocked facilities are only reported.
	if _hub_failure then
		_quit("failed: " .. _hub_failure)
		return
	elseif S.plan.stop_at == "hub_mission" then
		_start_mission_from_hub()
		return
	elseif S.plan.after_end ~= "main_menu" then
		_quit("hub checks done")
		return
	end
	S.hub_phase = "leaving"
	S.main_menu_since_t, S.last_menu_action_t = nil, nil
end

M.HUB = HUB
M.report_mission_talents = _report_mission_talents
M.start_mission_from_hub = _start_mission_from_hub
M.run_hub = _run_hub

function M.init(run_state, modules)
	S = run_state
	_game_mode_name = modules.util.game_mode_name
	_local_player_unit = modules.util.local_player_unit
	_log = modules.util.log
	_quit = modules.util.quit
	_short_reason = modules.util.short_reason
	_view_active = modules.util.view_active
	_start_state_report = modules.menu.start_state_report
	_state_report_done = modules.menu.state_report_done
	PROGRESSION_UNLOCKS_PATH = modules.shop.PROGRESSION_UNLOCKS_PATH
	_blessing_done = modules.shop.blessing_done
	_craft_done = modules.shop.craft_done
	_equip_done = modules.shop.equip_done
	_purchase_done = modules.shop.purchase_done
	_purchase_failure = modules.shop.purchase_failure
	_start_purchase = modules.shop.start_purchase
	_cosmetic = modules.cosmetics
	_run_penances = modules.penances.run
	_board = modules.board
end

return M
