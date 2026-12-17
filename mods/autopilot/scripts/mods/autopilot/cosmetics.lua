-- buy_cosmetic in the hub checks, and the equipped weapons' cosmetics echoed at every hub visit.

local S -- the run's shared state, set by M.init
-- Other modules' functions and constants, set by M.init.
local _log, _short_reason, _view_active, _wallet_amount

-- buy_cosmetic: opens the cosmetics vendor as its hub interaction does and presses its character
-- cosmetics option (the option button's hotspot callback, as for contracts), which opens the
-- operative's archetype tab (cosmetics_vendor_background_view_definitions.lua:519-545). The tab view
-- fetches the credits cosmetics store and marks an item offer owned when its gear id is in the
-- operative's gear (cosmetics_vendor_view.lua:681-743) before it sets _offers
-- (vendor_view_base.lua:256-266). The cheapest active item offer in credits within the credits
-- wallet (StoreService.combined_wallets, store_service.lua:366-382) is bought through the view's own
-- purchase (CosmeticsVendorView._purchase_item cosmetics_vendor_view.lua:745-790; the purchase button
-- requires active and affordable, vendor_view_base.lua:100-118), whose result items are gear
-- (offer.lua:85-93). The item is then equipped as _start_equip does. Before buying, the operative's
-- equipped cosmetics are echoed by master id (profile.loadout, master_items.lua:164-215), so a later
-- run shows that a bought cosmetic stayed equipped.
--
-- Then the weapon cosmetics: back to the vendor's options as the back input does
-- (VendorInteractionViewBase._handle_back_pressed vendor_interaction_view_base.lua:248-293 closes the
-- tab view), and its second option, weapon cosmetics, is pressed: the same tab view on the weapon
-- cosmetics store (cosmetics_vendor_background_view_definitions.lua:342-354,547-581). The cheapest
-- such offer whose skin fits an equipped ranged or melee weapon is bought the same way; a skin fits
-- when its master item's weapon_template_restriction holds the weapon's weapon_template, as the
-- inventory's weapon cosmetics view filters (inventory_weapon_cosmetics_view.lua:868-877). It is
-- applied as that view applies a skin on exit (Items.equip_weapon_skin items.lua:1180-1186 from
-- _equip_items_on_server inventory_weapon_cosmetics_view.lua:202-264, the skin an inventory item
-- instance, MasterItems.get_item_instance master_items.lua:306), then the profile refresh of
-- _start_equip. With a trinket in the operative's inventory (GearService.fetch_inventory
-- gear_service.lua:250-301, items in a slot_trinket* slot) the one with the lowest gear id goes
-- on the skinned weapon the same way (Items.equip_weapon_trinket items.lua:1199-1209, which finds the
-- attach point from the weapon and its skin) and is read back with Items.get_current_equipped_trinket
-- (items.lua:571-585). Which weapon and which trinket are the autopilot's own choice.
-- Every hub visit echoes the equipped weapons' skin override and trinket, so a later run shows that
-- they stayed.
local VIEW = "cosmetics_vendor_background_view"
local TAB_VIEW = "cosmetics_vendor_view"
local WAIT_S = 10 -- for each view, option and store to answer
-- The character cosmetic slots its items go to (master items' slots, items of type
-- GEAR_HEAD/UPPERBODY/LOWERBODY/EXTRA_COSMETIC), and the weapon slots skins go on.
local SLOTS = { "slot_gear_head", "slot_gear_upperbody", "slot_gear_lowerbody", "slot_gear_extra_cosmetic" }
local WEAPON_SLOTS = { "slot_primary", "slot_secondary" }
-- { step = "open"|"offers"|"buying"|"equipping"|"weapon_back"|"weapon_option"|"weapon_offers"|"weapon_buying"
-- |"close"|"done", t, text, master_id, slot, tab, failure }; tab is the character cosmetics tab view.
local state

local function failed(reason)
	state.failure, state.step = "buy_cosmetic failed (" .. reason .. ")", "close"
	_log(state.failure)
end

-- The profile refresh _start_equip sends after an equip.
local function profile_changed()
	local player = Managers.player:local_player(1)
	local connection = Managers.connection
	if connection:is_host() then
		Managers.profile_synchronization:synchronizer_host():profile_changed(player:peer_id(), player:local_player_id())
	elseif connection:is_client() then
		connection:send_rpc_server("rpc_notify_profile_changed", player:local_player_id())
	end
end

-- The weapon skin override of an inventory item instance (its gear's masterDataInstance.overrides,
-- master_items.lua:126-137) and its trinket.
local function weapon_cosmetics(Items, item)
	local gear = item.gear
	local overrides = gear and gear.masterDataInstance and gear.masterDataInstance.overrides
	return tostring(overrides and overrides.slot_weapon_skin or "none"),
		tostring(Items.get_current_equipped_trinket(item) or "none")
end

local function log_weapons()
	local Items = require("scripts/utilities/items")
	local profile = Managers.player:local_player(1):profile()
	local loadout = profile and profile.loadout or {}
	for _, slot in ipairs(WEAPON_SLOTS) do
		local item = loadout[slot]
		if item then
			local skin, trinket = weapon_cosmetics(Items, item)
			_log(string.format("weapon %s=%s skin=%s trinket=%s", slot, tostring(item.name), skin, trinket))
		end
	end
end

-- The cheapest active unowned item offer in credits within the balance that fits.
local function cheapest(tab, offers, balance, fits)
	local chosen, index
	for i, offer in ipairs(offers) do
		local price = offer.price.amount
		if
			offer.sku.category == "item_instance"
			and offer.state == "active"
			and price.type == "credits"
			and price.amount <= balance
			and not tab:is_item_owned(offer.description.gearId)
			and (not chosen or price.amount < chosen.price.amount.amount)
			and fits(offer)
		then
			chosen, index = offer, i
		end
	end
	return chosen, index
end

-- The tab's offers once its store answered; a failure after WAIT_S. The weapon tab is a new
-- instance of the same view, so the character tab's instance does not count.
local function offers_shown(what)
	local tab = _view_active(TAB_VIEW) and Managers.ui:view_instance(TAB_VIEW)
	local offers = tab and tab ~= state.tab and tab._offers
	if offers then
		local owned = 0
		for _, offer in ipairs(offers) do
			owned = offer.state == "owned" and owned + 1 or owned
		end
		_log(string.format("%s offers=%d owned=%d", what, #offers, owned))
		return tab, offers
	elseif S.clock - state.t >= WAIT_S then
		failed(string.format("no %s offers after %d s", what, WAIT_S))
	end
end

local function buy_character_cosmetic(tab, offers)
	state.step, state.tab = "buying", tab
	Managers.data_service.store
		:combined_wallets()
		:next(function(wallets)
			local balance = _wallet_amount(wallets, "credits") or 0
			local chosen, index = cheapest(tab, offers, balance, function()
				return true
			end)
			if not chosen then
				failed(string.format("no affordable unowned item offer of %d (credits=%d)", #offers, balance))
				return
			end
			state.text = string.format(
				"offer %d of %d price=%d credits=%d master=%s",
				index,
				#offers,
				chosen.price.amount.amount,
				balance,
				tostring(chosen.description.id)
			)
			tab:_purchase_item(chosen)
			return tab._purchase_promise:next(function(result)
				local item = result.items[1]
				local slot = item and item.slots and item.slots[1]
				_log(string.format("bought cosmetic %s; items=%d", state.text, #result.items))
				if not slot then
					failed("bought cosmetic has no slot")
					return
				end
				state.slot, state.master_id, state.step = slot, item.masterDataInstance.id, "equipping"
				local character_id = Managers.player:local_player(1):character_id()
				return Managers.data_service.profiles
					:equip_items_in_slots(character_id, { [slot] = item.uuid }, {})
					:next(function()
						profile_changed()
						_log(string.format("equipped cosmetic master=%s in %s", tostring(state.master_id), slot))
						state.step, state.t = "weapon_back", S.clock
					end)
			end)
		end)
		:catch(function(error)
			failed(_short_reason(error))
		end)
end

-- The trinket with the lowest gear id in the operative's inventory goes on the skinned weapon.
local function apply_trinket(MasterItems, Items, weapon)
	local character_id = Managers.player:local_player(1):character_id()
	return Managers.data_service.gear:fetch_inventory(character_id):next(function(items)
		local trinket
		for gear_id, item in pairs(items or {}) do
			local slot = item.slots and item.slots[1]
			if slot and slot:find("^slot_trinket") and (not trinket or gear_id < trinket.gear_id) then
				trinket = item
			end
		end
		if not trinket then
			_log("no trinket in the inventory; none applied")
			state.step = "close"
			return
		end
		return Items.equip_weapon_trinket(weapon, trinket):next(function(result)
			profile_changed()
			local applied = result and result.item and MasterItems.get_item_instance(result.item, weapon.gear_id)
			local _, equipped = weapon_cosmetics(Items, applied or weapon)
			_log(
				string.format(
					"applied trinket master=%s on %s (equipped trinket=%s)",
					tostring(trinket.name),
					tostring(weapon.name),
					equipped
				)
			)
			state.step = "close"
		end)
	end)
end

local function buy_weapon_skin(tab, offers)
	state.step = "weapon_buying"
	local MasterItems, Items = require("scripts/backend/master_items"), require("scripts/utilities/items")
	local profile = Managers.player:local_player(1):profile()
	local loadout = profile and profile.loadout or {}
	local weapons = {}
	for _, slot in ipairs(WEAPON_SLOTS) do
		weapons[#weapons + 1] = loadout[slot]
	end
	-- The equipped weapon the skin fits, if any.
	local function fitting_weapon(offer)
		local skin = MasterItems.get_item(offer.description.id)
		local restriction = skin and skin.weapon_template_restriction
		for _, weapon in ipairs(restriction and weapons or {}) do
			for _, template in ipairs(restriction) do
				if template == weapon.weapon_template then
					return weapon
				end
			end
		end
	end
	Managers.data_service.store
		:combined_wallets()
		:next(function(wallets)
			local balance = _wallet_amount(wallets, "credits") or 0
			local chosen, index = cheapest(tab, offers, balance, fitting_weapon)
			if not chosen then
				failed(
					string.format(
						"no affordable unowned weapon skin for the equipped weapons of %d (credits=%d)",
						#offers,
						balance
					)
				)
				return
			end
			local weapon = fitting_weapon(chosen)
			_log(
				string.format(
					"buying weapon skin offer %d of %d price=%d credits=%d master=%s for %s",
					index,
					#offers,
					chosen.price.amount.amount,
					balance,
					tostring(chosen.description.id),
					tostring(weapon.name)
				)
			)
			tab:_purchase_item(chosen)
			return tab._purchase_promise:next(function(result)
				local gear = result.items[1]
				if not gear then
					failed("bought weapon skin has no item")
					return
				end
				local skin = MasterItems.get_item_instance(gear, gear.uuid)
				return Items.equip_weapon_skin(weapon, skin):next(function(skin_result)
					profile_changed()
					_log(
						string.format(
							"applied weapon skin master=%s on %s",
							tostring(gear.masterDataInstance.id),
							tostring(weapon.name)
						)
					)
					local skinned = skin_result
						and skin_result.item
						and MasterItems.get_item_instance(skin_result.item, weapon.gear_id)
					return apply_trinket(MasterItems, Items, skinned or weapon)
				end)
			end)
		end)
		:catch(function(error)
			failed(_short_reason(error))
		end)
end

local function run()
	local ui_manager = Managers.ui
	if not state then
		state = { step = "open", t = S.clock }
		local profile = Managers.player:local_player(1):profile()
		local parts = {}
		for i, slot in ipairs(SLOTS) do
			local item = profile and profile.loadout and profile.loadout[slot]
			parts[i] = slot .. "=" .. tostring(item and item.name or "none")
		end
		_log("cosmetics equipped " .. table.concat(parts, " "))
		if not ui_manager:open_view(VIEW, nil, nil, nil, nil, { hub_interaction = true }) then
			failed("open_view refused")
		end
		return false
	end

	local view = _view_active(VIEW) and ui_manager:view_instance(VIEW)
	if state.step == "open" or state.step == "weapon_option" then
		-- The character cosmetics option first, the weapon cosmetics option once the first tab closed.
		local index = state.step == "open" and 1 or 2
		local button = view and view._button_widgets and view._button_widgets[index]
		if button and not (index == 2 and _view_active(TAB_VIEW)) then
			button.content.hotspot.pressed_callback()
			state.step, state.t = index == 1 and "offers" or "weapon_offers", S.clock
		elseif S.clock - state.t >= WAIT_S then
			failed(string.format("%s option %d not shown after %d s", VIEW, index, WAIT_S))
		end
	elseif state.step == "offers" then
		local tab, offers = offers_shown("cosmetics")
		if tab then
			buy_character_cosmetic(tab, offers)
		end
	elseif state.step == "weapon_back" then
		if not view then
			failed(VIEW .. " closed before the weapon cosmetics")
		else
			view:_handle_back_pressed()
			state.step, state.t = "weapon_option", S.clock
		end
	elseif state.step == "weapon_offers" then
		local tab, offers = offers_shown("weapon cosmetics")
		if tab then
			buy_weapon_skin(tab, offers)
		end
	elseif state.step == "close" then
		ui_manager:close_view(VIEW) -- ui_manager.lua:643-645
		state.step = "done"
	end
	return state.step == "done"
end

-- run is true once done; failure is the hub failure, if any.
local M = {
	run = run,
	done = function()
		return state ~= nil and state.step == "done"
	end,
	failure = function()
		return state and state.failure
	end,
	log_weapons = log_weapons,
}

function M.init(run_state, modules)
	S = run_state
	_log = modules.util.log
	_short_reason = modules.util.short_reason
	_view_active = modules.util.view_active
	_wallet_amount = modules.util.wallet_amount
end

return M
