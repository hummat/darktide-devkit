-- claim_penances in the hub checks.

local M = {}
-- Other modules' functions and constants, set by M.init.
local _log, _short_reason

-- claim_penances: claims what the penance overview view lets a player claim, through the calls its
-- claims make. The view loads the penances that have a reward bundle to claim
-- (PlayerRewards.get_penance_rewards_by_source player_rewards.lua:6-15; penance_overview_view.lua:
-- 141-149,178-186), the penance track (PenanceTrackService.get_track penance_track_service.lua:11-25)
-- and the account's state in it (penance_overview_view.lua:198-216, Tracks.get_track_state
-- tracks.lua:18-44). A penance is claimable exactly when it has a bundle
-- (_can_claim_achievement_by_id :2346-2350, the claim animation aside); the view claims it with
-- PlayerRewards.claim_bundle_reward (:2308-2316,3296-3350; player_rewards.lua:25-46). Track tiers:
-- claimable_track_tiers below, claimed with Tracks.claim_track_tier (tracks.lua:54-64). The view
-- opens without a track state as an error (:203-208) and shows no penance rewards when their fetch
-- fails (:188-192); the run fails on either.
-- M.run returns true once every claim ran or one failed, and the failure, if any.

-- The penance track, as the penance overview view names it (penance_overview_view.lua:51).
local PENANCE_TRACK_ID = "dec942ce-b6ba-439c-95e2-022c5d71394d"
-- The penance view's track shows 100 points per tier (penance_overview_view.lua:1677).
local POINTS_PER_TIER = 100
-- { step = "fetch"|"claim"|"done", bundles, track, tiers, failure }; bundles are the penance
-- reward bundles still to claim, tiers the track tiers still to claim (backend numbers).
local penances

local function failed(reason)
	penances.step, penances.failure = "done", "penances claim failed (" .. reason .. ")"
	_log(penances.failure)
end

-- The penance track tiers the penance view lets a player claim, as backend tier numbers in claim
-- order. The view's track shows the account state's xpTracked as points, capped at 100 per tier
-- (penance_overview_view.lua:1604-1621,1675-1692; view_element_wintrack.lua:183,986-1025), and
-- marks its first state.rewarded + 1 tiers claimed (penance_overview_view.lua:1618-1620,1874-1884).
-- It offers the first unclaimed tier whose 100 points per tier the points reach
-- (view_element_wintrack.lua:458-488,1069), claims it as backend tier index - 1 when the points
-- also reach the tier's xpLimit (penance_overview_view.lua:1950-1987, xpLimit :1641,1667) and
-- then offers the next. Without a state the view adds no points, so nothing is claimable.
-- Returns the claimable tiers and, when there is none, why: the next tier's backend number and the
-- experience it needs by both rules, or that every tier is claimed.
local function claimable_track_tiers(track, track_state)
	local tiers, claimable = track and track.tiers or {}, {}
	local state = track_state.state
	if not state then
		return claimable, "no track state xp"
	end
	local points = math.min(state.xpTracked or 0, POINTS_PER_TIER * #tiers)
	local next_index = state.rewarded + 2
	for index = next_index, #tiers do
		if POINTS_PER_TIER * index > points or tiers[index].xpLimit > points then
			break
		end
		claimable[#claimable + 1] = index - 1
	end
	if #claimable > 0 then
		return claimable
	end
	if next_index > #tiers then
		return claimable, string.format("xp=%d, all %d tiers claimed", state.xpTracked or 0, #tiers)
	end
	return claimable,
		string.format(
			"xp=%d, tier %d needs %d",
			state.xpTracked or 0,
			next_index - 1,
			math.max(POINTS_PER_TIER * next_index, tiers[next_index].xpLimit)
		)
end

-- Claims the next penance bundle, then the next track tier, one at a time as the view's claims
-- run; done when none is left.
local function claim_next()
	local bundle = table.remove(penances.bundles, 1)
	if bundle then
		local penance_id = bundle.sourceInfo.sourceIdentifier
		-- One bundle's claim answers its rewards in body.rewards, otherwise the view takes the claim
		-- as an issue (penance_overview_view.lua:3375-3389). Item rewards the master items know
		-- become gear as the view adds them (:3417-3450, _static_add_new_item :3526-3536, the same
		-- steps as Items.register_reward items.lua:1975-1998).
		Managers.backend.interfaces.player_rewards
			:claim_bundle_reward(bundle.id)
			:next(function(data)
				local rewards = data and data.body and data.body.rewards
				if not rewards then
					return failed("penance " .. penance_id .. " returned no rewards")
				end
				local MasterItems, Items = require("scripts/backend/master_items"), require("scripts/utilities/items")
				local items = 0
				for _, reward in pairs(rewards) do
					if reward.type == "item" and MasterItems.item_exists(reward.id) then
						Items.register_reward(reward.id, reward.gearId, false)
						items = items + 1
					end
				end
				_log(string.format("penance claimed %s items=%d", penance_id, items))
				claim_next()
			end)
			:catch(function(error)
				failed("penance " .. penance_id .. ": " .. _short_reason(error))
			end)
		return
	end

	local tier = table.remove(penances.tiers, 1)
	if tier then
		-- A tier's claim answers its rewards in body.rewards, otherwise the view takes it as
		-- failed; the item rewards are registered as gear (penance_overview_view.lua:3559-3574,
		-- Items.register_track_reward items.lua).
		Managers.backend.interfaces.tracks
			:claim_track_tier(PENANCE_TRACK_ID, tier)
			:next(function(data)
				local rewards = data and data.body and data.body.rewards
				if not rewards then
					return failed(string.format("track tier %d returned no rewards", tier))
				end
				local Items = require("scripts/utilities/items")
				local names = {}
				for _, reward in pairs(rewards) do
					if reward.type == "item" then
						Items.register_track_reward(reward, true)
						names[#names + 1] = tostring(reward.id)
					end
				end
				table.sort(names)
				_log(
					string.format(
						"penance track tier %d claimed items=%s",
						tier,
						#names > 0 and table.concat(names, ",") or "none"
					)
				)
				claim_next()
			end)
			:catch(function(error)
				failed(string.format("track tier %d: %s", tier, _short_reason(error)))
			end)
		return
	end
	penances.step = "done"
end

local function start()
	penances = { step = "fetch", bundles = {} }
	local interfaces = Managers.backend.interfaces
	interfaces.player_rewards
		:get_penance_rewards_by_source()
		:next(function(rewards)
			for i, reward in ipairs(rewards) do
				penances.bundles[i] = reward.reward_bundle
			end
			return Managers.data_service.penance_track:get_track(PENANCE_TRACK_ID)
		end)
		:next(function(track)
			penances.track = track
			return interfaces.tracks:get_track_state(PENANCE_TRACK_ID)
		end)
		:next(function(track_state)
			if not track_state then
				return failed("no penance track state")
			end
			local why
			penances.tiers, why = claimable_track_tiers(penances.track, track_state)
			_log(string.format("penances claimable=%d track_tiers=%d", #penances.bundles, #penances.tiers))
			if why then
				_log("penance track no tier reachable (" .. why .. ")")
			end
			penances.step = "claim"
			claim_next()
		end)
		:catch(function(error)
			failed("fetch failed (" .. _short_reason(error) .. ")")
		end)
end

function M.run()
	if not penances then
		start()
	end
	return penances.step == "done", penances.failure
end

function M.init(_, modules)
	_log = modules.util.log
	_short_reason = modules.util.short_reason
end

return M
