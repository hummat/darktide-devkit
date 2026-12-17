-- Helpers every autopilot module uses: the log, the quit, views, the local player and the game mode.
local mod = get_mod("autopilot")

local M = {}
local S -- the run's shared state, set by M.init

local NON_MISSION_GAME_MODES = { hub = true, prologue_hub = true, shooting_range = true }

local function _log(message)
	mod:echo("autopilot: " .. message)
end

local function _quit(reason)
	S.finished = true
	_log("quitting (" .. reason .. ")")
	Application.quit()
end

local function _view_active(view_name)
	local ui_manager = Managers.ui
	return ui_manager ~= nil and ui_manager:view_active(view_name)
end

local function _local_player_unit()
	local player_manager = Managers.player
	local player = player_manager and player_manager:local_player(1)
	local unit = player and player.player_unit
	return unit and Unit.alive(unit) and unit or nil
end

local function _game_mode_name()
	local game_mode_manager = Managers.state and Managers.state.game_mode
	return game_mode_manager and game_mode_manager:game_mode_name()
end

local function _in_mission()
	local game_mode_name = _game_mode_name()

	return game_mode_name ~= nil and not NON_MISSION_GAME_MODES[game_mode_name] and _local_player_unit() ~= nil
end

local function _short_reason(error)
	if type(error) == "table" then
		return tostring(error.code or error.status or error.message or "error")
	end
	return tostring(error)
end

-- Wallets decorated by StoreService._decorate_wallets: by_type finds the wallet whose
-- balance.type matches (store_service.lua:339-364).
local function _wallet_amount(wallets, wallet_type)
	local wallet = wallets:by_type(wallet_type)
	return wallet and wallet.balance.amount
end

M.NON_MISSION_GAME_MODES = NON_MISSION_GAME_MODES
M.log = _log
M.quit = _quit
M.view_active = _view_active
M.local_player_unit = _local_player_unit
M.game_mode_name = _game_mode_name
M.in_mission = _in_mission
M.short_reason = _short_reason
M.wallet_amount = _wallet_amount

function M.init(run_state)
	S = run_state
end

return M
