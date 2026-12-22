-- The plan file: its keys, defaults and choices, the parsing, and the refusals of plans the mod
-- cannot run.

local M = {}
local S -- the run's shared state, set by M.init
-- Other modules' functions and constants, set by M.init.
local _log
local CRAFT
local HUB
local _board

local PLAN_PATH = "./devkit_autopilot.txt"

local PLAN_KEYS = {
	"timeout_s",
	"stop_at",
	"duration_s",
	"mission_end",
	"after_end",
	"invulnerable",
	"select_archetype",
	"buy_offer",
	"buy_kind",
	"equip_bought",
	"craft",
	"buy_blessing",
	"talents",
	"claim_penances",
	"contracts",
	"contract_reroll",
	"create_operative",
	"missions",
	"hub_wait_s",
	"buy_cosmetic",
	"board_mission",
	"havoc_mission",
	"board_circumstance",
	"soloplay_mode",
	"board_page",
	"board_category",
	"board_campaign",
	"kill_enemies",
	"side_pickups",
	"horde_mission",
	"expedition_mission",
	"havoc_reward",
	"exchange_offers",
	"board_map",
	"horde_first_wave",
	"horde_waves",
	"import_choices",
	"expedition_loot",
}
-- Plan keys whose steps change the account: purchases, blessings, talents, penance claims, contract
-- fetches (contracts.lua:6-9 creates a missing contract), new operatives and the Havoc terminal's
-- weekly reward (havoc_background_view.lua:276-284 claims an ended week's reward through
-- havoc_service.lua:303-318); craft, equip_bought, buy_kind and contract_reroll need one of them.
-- They run only while FullSoloOffline serves the
-- backend: its descriptor sets FULLSOLO_OFFLINE once no request can reach the live account, so an
-- unattended run changes none of these on an online account. The check runs at every update; a load
-- order in which it runs before FullSoloOffline's descriptor can only make it refuse.
local ACCOUNT_KEYS = {
	"buy_offer",
	"buy_blessing",
	"talents",
	"claim_penances",
	"contracts",
	"create_operative",
	"buy_cosmetic",
	"havoc_reward",
	"import_choices",
}
-- Keys that take a whole number from 1; all but missions have no default and stay unset.
local PLAN_COUNTS = { contract_reroll = true, missions = true, horde_waves = true, hub_wait_s = true }
-- A Mortis Trial plays one island (game_mode_survival.lua:129) of 12 waves (hordes_mode_settings.lua:6).
local TRIAL_WAVES = 12
-- Archetype names (archetype_settings.lua:3-22; archetypes.lua:6-22 names each archetype after its
-- settings file); a backend character's archetype is one of them (profiles_service.lua:47-51).
local ARCHETYPE_NAMES = {
	veteran = true,
	zealot = true,
	psyker = true,
	ogryn = true,
	adamant = true,
	broker = true,
	cryptic = true,
	dauntless = true,
}
local PLAN_DEFAULTS = {
	missions = 1,
	timeout_s = 1200,
	stop_at = "mission",
	duration_s = 600,
	mission_end = "quit",
	after_end = "quit",
	invulnerable = false,
	equip_bought = false,
	buy_blessing = false,
	talents = false,
	claim_penances = false,
	contracts = false,
	buy_cosmetic = false,
	board_mission = false,
	havoc_mission = false,
	board_circumstance = false,
	soloplay_mode = "normal",
	kill_enemies = false,
	side_pickups = false,
	horde_mission = false,
	expedition_mission = false,
	havoc_reward = false,
	exchange_offers = false,
}
local PLAN_CHOICES = {
	stop_at = { main_menu = true, mission = true, hub = true, hub_mission = true },
	mission_end = { quit = true, complete = true, run_through = true, opening = true, lose = true },
	after_end = { quit = true, main_menu = true, hub = true },
	buy_offer = { credits = true, armoury = true, marks = true }, -- no default: unset buys nothing
	-- No default: unset takes any offer. An offer's description.type names what it sells
	-- (offer.lua:39; store_view.lua:1059 tells weapon item offers by it).
	buy_kind = { weapon = true, gadget = true },
	-- No default: unset creates nothing.
	create_operative = ARCHETYPE_NAMES,
	-- The SoloPlay launcher's mode (SoloPlay.lua:343-348); the hub and main menu starts pass it to
	-- start_game (:422-455), as its view's start buttons do (pages.lua:9-14,95-99).
	soloplay_mode = { normal = true, expedition = true },
	-- No default: unset keeps the page the board opens on. The board's pages are the danger levels
	-- by name (danger_settings.lua:11,28,45,62,79; mission_board_view_logic.lua:726-756); highest
	-- is the last page the operative's threat level unlocks (get_last_unlocked_page :244-258).
	board_page = { uprising = true, malice = true, heresy = true, damnation = true, auric = true, highest = true },
	-- No default: unset takes common missions. Every page lists common, event, maelstrom and story
	-- missions (mission_board_view_logic.lua:741-746).
	board_category = { common = true, maelstrom = true },
	-- No default: unset starts a board mission. The Special Assignments page's campaigns
	-- (campaign_settings.lua:5-14), the ids its panel buttons switch between
	-- (view_element_campaign_mission_list.lua:1183-1256).
	board_campaign = { ["player-journey"] = true, ["no-mans-land"] = true, spillway = true },
}

-- select_archetype: ARCHETYPE or ARCHETYPE:K with K from 1; the archetype and K, or nil.
local function _archetype_choice(text)
	local archetype, k = text:match("^(%a+)$"), "1"
	if not archetype then
		archetype, k = text:match("^(%a+):([1-9]%d*)$")
	end
	if archetype and ARCHETYPE_NAMES[archetype] then
		return archetype, tonumber(k)
	end
end

-- Returns the parsed value, or nil when the text is not valid for the key.
local function _parse_value(key, text)
	if key == "select_archetype" then
		return _archetype_choice(text) and text or nil
	elseif key == "craft" then
		local ops = {}
		for op in (text .. ","):gmatch("([^,]*),") do
			if not CRAFT.OP_NAMES[op] then
				return nil
			end
			ops[#ops + 1] = op
		end
		return ops
	end
	if key == "board_map" then
		return text:match("^[a-z0-9_]+$")
	elseif key == "horde_first_wave" or key == "expedition_loot" then
		if text == "true" or text == "false" then
			return text == "true"
		end
		return nil
	elseif key == "import_choices" then
		local choices = {}
		for choice in (text .. ","):gmatch("([^,]*),") do
			if choice ~= "import" and choice ~= "keep" then
				return nil
			end
			choices[#choices + 1] = choice
		end
		return choices
	end
	local default = PLAN_DEFAULTS[key]
	if PLAN_COUNTS[key] then
		local number = tonumber(text)
		return number and number >= 1 and number % 1 == 0 and number or nil
	elseif type(default) == "number" then
		local number = tonumber(text)
		return number and number >= 0 and number % 1 == 0 and number or nil
	elseif type(default) == "boolean" then
		if text == "true" then
			return true
		elseif text == "false" then
			return false
		end
		return nil
	end
	return PLAN_CHOICES[key][text] and text or nil
end

local function _parse_plan(text)
	local raw, plan = {}, {}
	for line in string.gmatch(text, "[^\r\n]+") do
		local key, value = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
		if key then
			raw[key] = value
		elseif line:match("%S") then
			_log("ignored plan line '" .. line .. "'")
		end
	end

	for _, key in ipairs(PLAN_KEYS) do
		local text_value = raw[key]
		---@type boolean|number|string|string[]|nil
		local value = text_value and _parse_value(key, text_value)
		if value == nil then
			value = PLAN_DEFAULTS[key]
			if text_value then
				_log(string.format("invalid %s '%s', using %s", key, text_value, tostring(value)))
			end
		end
		plan[key] = value
	end

	return raw, plan
end

-- DML keeps the io and os libraries in Mods.lua; the game removes the globals.
local function _read_plan()
	local mods_table = rawget(_G, "Mods")
	local lua_libs = mods_table and mods_table.lua
	local io_lib = lua_libs and lua_libs.io
	local file = io_lib and io_lib.open(PLAN_PATH, "r")
	if not file then
		return nil
	end

	local text = file:read("*a") or ""
	file:close()
	if lua_libs.os then
		lua_libs.os.remove(PLAN_PATH)
	end

	return _parse_plan(text)
end

-- Logs the loaded plan, then sets S.plan_refusal to the first refusal of a plan the mod cannot run
-- and S.account_key to the first plan key in ACCOUNT_KEYS the plan sets.
local function _check_plan()
	local parts = {}
	for _, key in ipairs(PLAN_KEYS) do
		local value = S.plan[key]
		if value ~= nil then
			parts[#parts + 1] = key .. "=" .. (type(value) == "table" and table.concat(value, ",") or tostring(value))
		end
	end
	_log("plan loaded (" .. table.concat(parts, ", ") .. ")")
	local craft = S.plan.craft or {}
	local sacrifice_at
	for i, op in ipairs(craft) do
		sacrifice_at = sacrifice_at or op == "sacrifice" and i or nil
	end
	for _, key in ipairs(ACCOUNT_KEYS) do
		S.account_key = S.account_key or S.plan[key] and key or nil
	end
	-- The plan's hub terminal starts, in _board.starts order.
	local starts = {}
	for _, start in ipairs(_board.starts) do
		starts[#starts + 1] = S.plan[start.key] and start.key or nil
	end
	-- Only hub_mission starts missions from the hub, only after_end=hub comes back there, and
	-- mission_end=quit quits the game inside the first mission; a lost mission ends a run of several
	-- in the hub (mission.lua _return_to_hub).
	if S.plan.missions > 1 and S.plan.mission_end == "lose" then
		S.plan_refusal = "missions above 1 need mission_end complete or run_through; a lost mission ends the run"
	elseif
		S.plan.missions > 1
		and not (
			S.plan.stop_at == "hub_mission"
			and S.plan.after_end == "hub"
			and (S.plan.mission_end == "complete" or S.plan.mission_end == "run_through")
		)
	then
		S.plan_refusal =
			"missions above 1 need stop_at=hub_mission, after_end=hub and mission_end complete or run_through"
	elseif S.plan.equip_bought and not S.plan.buy_offer then
		S.plan_refusal = "equip_bought needs buy_offer"
	elseif S.plan.buy_kind and not S.plan.buy_offer then
		S.plan_refusal = "buy_kind needs buy_offer"
	elseif S.plan.buy_kind == "gadget" and S.plan.buy_offer == "armoury" then
		S.plan_refusal = "buy_kind=gadget needs buy_offer credits or marks"
	elseif S.raw_plan.import_choices and not S.plan.import_choices then
		S.plan_refusal = "invalid import_choices (use import and keep)"
	elseif
		S.plan.import_choices
		and (S.plan.stop_at ~= "main_menu" or S.plan.create_operative or S.plan.buy_offer or S.plan.select_archetype)
	then
		S.plan_refusal = "import_choices needs stop_at=main_menu, without creating, buying or selecting an operative"
	elseif S.raw_plan.craft and not S.plan.craft then
		S.plan_refusal = "invalid craft '" .. S.raw_plan.craft .. "'"
	elseif S.plan.craft and not S.plan.buy_offer then
		S.plan_refusal = "craft needs buy_offer"
	-- Hadron is a hub facility; the crafting runs in the hub's purchase step.
	elseif S.plan.craft and not HUB.STOPS[S.plan.stop_at] then
		S.plan_refusal = "craft needs stop_at=hub or hub_mission"
	-- A sacrifice destroys the item, so nothing can craft or equip it afterwards.
	elseif sacrifice_at and sacrifice_at < #craft then
		S.plan_refusal = "craft sacrifice must be the last operation"
	elseif sacrifice_at and S.plan.equip_bought then
		S.plan_refusal = "craft sacrifice destroys the item equip_bought equips"
	elseif S.plan.contracts and not HUB.STOPS[S.plan.stop_at] then
		S.plan_refusal = "contracts needs stop_at=hub or hub_mission"
	elseif S.plan.contract_reroll and not S.plan.contracts then
		S.plan_refusal = "contract_reroll needs contracts"
	-- The mastery view opens from the inventory, which the hub's run reaches.
	elseif S.plan.buy_blessing and not HUB.STOPS[S.plan.stop_at] then
		S.plan_refusal = "buy_blessing needs stop_at=hub or hub_mission"
	-- The talent builder opens from the inventory, which the hub's run reaches.
	elseif S.plan.talents and not HUB.STOPS[S.plan.stop_at] then
		S.plan_refusal = "talents needs stop_at=hub or hub_mission"
	elseif S.plan.buy_cosmetic and not HUB.STOPS[S.plan.stop_at] then
		S.plan_refusal = "buy_cosmetic needs stop_at=hub or hub_mission"
	-- The claims run in the hub's run, after the talents.
	elseif S.plan.claim_penances and not HUB.STOPS[S.plan.stop_at] then
		S.plan_refusal = "claim_penances needs stop_at=hub or hub_mission"
	-- The Havoc terminal and the credits vendor are hub facilities; both steps run in the hub's checks.
	elseif S.plan.havoc_reward and not HUB.STOPS[S.plan.stop_at] then
		S.plan_refusal = "havoc_reward needs stop_at=hub or hub_mission"
	elseif S.plan.exchange_offers and not HUB.STOPS[S.plan.stop_at] then
		S.plan_refusal = "exchange_offers needs stop_at=hub or hub_mission"
	-- The board or a hub terminal starts the mission that stop_at=hub_mission starts from the hub.
	elseif starts[1] and S.plan.stop_at ~= "hub_mission" then
		S.plan_refusal = starts[1] .. " needs stop_at=hub_mission"
	elseif starts[2] then
		S.plan_refusal = starts[1] .. " and " .. starts[2] .. " both start the hub mission; pick one"
	elseif S.plan.mission_end == "opening" and not (S.plan.havoc_mission or S.plan.expedition_mission) then
		S.plan_refusal = "mission_end=opening needs havoc_mission or expedition_mission"
	elseif S.plan.mission_end == "opening" and S.plan.after_end ~= "quit" then
		S.plan_refusal = "mission_end=opening needs after_end=quit"
	-- The run-through walks one main path to the level flow's end. A Mortis Trial ends when its waves
	-- are done (game_mode_survival.lua:222-286); an expedition builds its levels at run time
	-- (expedition_generation_handler.lua:203).
	elseif S.raw_plan.horde_first_wave and S.plan.horde_first_wave == nil then
		S.plan_refusal = "invalid horde_first_wave (use true or false)"
	elseif S.plan.horde_first_wave and (not S.plan.horde_mission or S.plan.mission_end ~= "quit") then
		S.plan_refusal = "horde_first_wave needs horde_mission and mission_end=quit"
	elseif S.raw_plan.horde_waves and not (S.plan.horde_waves and S.plan.horde_waves <= TRIAL_WAVES) then
		S.plan_refusal = "invalid horde_waves (use a whole number from 1 to " .. TRIAL_WAVES .. ")"
	elseif S.plan.horde_waves and S.plan.horde_first_wave then
		S.plan_refusal = "horde_waves and horde_first_wave both play the Mortis Trial; pick one"
	elseif S.plan.horde_waves and (not S.plan.horde_mission or S.plan.mission_end ~= "quit") then
		S.plan_refusal = "horde_waves needs horde_mission and mission_end=quit"
	elseif (S.plan.horde_mission or S.plan.expedition_mission) and S.plan.mission_end == "run_through" then
		S.plan_refusal = starts[1] .. " needs mission_end quit or complete"
	-- The Special Assignments page lists story missions only (view_element_campaign_mission_list.lua:19-26).
	elseif S.raw_plan.board_map and not S.plan.board_map then
		S.plan_refusal = "invalid board_map (use a map ID)"
	elseif S.plan.board_map and not S.plan.board_campaign then
		S.plan_refusal = "board_map needs board_campaign"
	elseif S.plan.board_campaign and not S.plan.board_mission then
		S.plan_refusal = "board_campaign needs board_mission"
	elseif S.plan.board_campaign and (S.plan.board_category or S.plan.board_circumstance) then
		S.plan_refusal = "board_campaign picks a story mission; not with board_category or board_circumstance"
	elseif S.plan.board_circumstance and not S.plan.board_mission then
		S.plan_refusal = "board_circumstance needs board_mission"
	elseif S.plan.board_page and not S.plan.board_mission then
		S.plan_refusal = "board_page needs board_mission"
	elseif S.plan.board_category and not S.plan.board_mission then
		S.plan_refusal = "board_category needs board_mission"
	-- The kills and side pickups run beside the run-through's path.
	elseif S.plan.kill_enemies and S.plan.mission_end ~= "run_through" then
		S.plan_refusal = "kill_enemies needs mission_end=run_through"
	elseif S.plan.side_pickups and S.plan.mission_end ~= "run_through" then
		S.plan_refusal = "side_pickups needs mission_end=run_through"
	-- SoloPlay's launcher starts the expedition, at the main menu or from the hub.
	elseif S.plan.soloplay_mode == "expedition" and starts[1] then
		S.plan_refusal = "soloplay_mode=expedition starts through SoloPlay; not with " .. starts[1]
	elseif S.plan.soloplay_mode == "expedition" and S.plan.stop_at ~= "mission" and S.plan.stop_at ~= "hub_mission" then
		S.plan_refusal = "soloplay_mode=expedition needs stop_at=mission or hub_mission"
	-- An expedition builds its levels at run time (expedition_generation_handler.lua:203); the
	-- run-through follows one main path.
	elseif S.plan.soloplay_mode == "expedition" and S.plan.mission_end == "run_through" then
		S.plan_refusal = "soloplay_mode=expedition needs mission_end quit or complete"
	-- The loot is picked up in an expedition and leaves with its extraction.
	elseif S.raw_plan.expedition_loot and S.plan.expedition_loot == nil then
		S.plan_refusal = "invalid expedition_loot (use true or false)"
	elseif S.plan.expedition_loot and not (S.plan.expedition_mission or S.plan.soloplay_mode == "expedition") then
		S.plan_refusal = "expedition_loot needs expedition_mission or soloplay_mode=expedition"
	elseif S.plan.expedition_loot and S.plan.mission_end ~= "complete" then
		S.plan_refusal = "expedition_loot needs mission_end=complete"
	end
end

M.archetype_choice = _archetype_choice
M.read_plan = _read_plan
M.check_plan = _check_plan

function M.init(run_state, modules)
	S = run_state
	_log = modules.util.log
	CRAFT = modules.shop.CRAFT
	HUB = modules.hub.HUB
	_board = modules.board
end

return M
