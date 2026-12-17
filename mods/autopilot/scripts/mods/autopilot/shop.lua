-- Purchases and what follows them: buy_offer, equip_bought, craft and buy_blessing, at the main menu
-- or in the hub.

local M = {}
local S -- the run's shared state, set by M.init
-- Other modules' functions and constants, set by M.init.
local _log, _short_reason, _wallet_amount
local _start_state_report

-- craft: Hadron's operations, one per action its crafting UI offers: the modify view's recipes
-- (crafting_mechanicus_settings.lua:495-500: upgrade_item, upgrade_expertise, replace_perk,
-- replace_trait) and the barter view's sacrifice (crafting_mechanicus_barter_items_view.lua:1512-1529).
-- The plan lists them comma-separated, run in that order.
local CRAFT = {
	OP_NAMES = {
		upgrade_rarity = true,
		add_expertise = true,
		replace_perk = true,
		replace_blessing = true,
		sacrifice = true,
	},
	-- The modify view's recipe of each operation; it offers a recipe for the item only when the
	-- recipe's validation_function allows the item (view_element_crafting_recipe.lua:164-177).
	OP_RECIPES = {
		upgrade_rarity = "upgrade_item",
		add_expertise = "upgrade_expertise",
		replace_perk = "replace_perk",
		replace_blessing = "replace_trait",
	},
	-- The item types the barter view lists for a sacrifice (crafting_mechanicus_barter_items_view.lua:41-46).
	SACRIFICE_ITEM_TYPES = { WEAPON_MELEE = true, WEAPON_RANGED = true },
	-- The items the modify view lists (crafting_mechanicus_modify_view.lua:36-51).
	SLOTS = { "slot_primary", "slot_secondary", "slot_attachment_1", "slot_attachment_2", "slot_attachment_3" },
	ITEM_TYPES = { "WEAPON_MELEE", "WEAPON_RANGED", "GADGET" },
	RECIPES_PATH = "scripts/settings/item/crafting_mechanicus_settings",
}
local PROGRESSION_UNLOCKS_PATH = "scripts/settings/player/player_progression_unlocks"

-- The weapon unlock level of a weapon for an archetype, found as Brunt's armoury view finds it
-- (credits_goods_vendor_view.lua:214-230; WeaponUnlockSettings[archetype][level] is the list of
-- weapon names unlocked at that level, weapon_unlock_settings.lua:14-25). Nil when not on the list.
local function _weapon_unlock_level(unlocks, weapon_name)
	for level, weapon_names in ipairs(unlocks) do
		for _, name in ipairs(weapon_names) do
			if name == weapon_name then
				return level
			end
		end
	end
end

-- The armoury offers in the order the armoury view shows them (_convert_offers_to_layout_entries,
-- credits_goods_vendor_view.lua:187-253): item_instance offers whose weapon
-- (description.lootChoices[1], MasterItems.get_item master_items.lua:489) is on the archetype's
-- unlock list, each put first, then sorted by unlock level, highest first. The view's table.sort is
-- not stable; equal levels keep the inserted order here.
local function _armoury_entries(offers, archetype_name)
	local MasterItems = require("scripts/backend/master_items")
	local unlocks = require("scripts/settings/weapon_unlock/weapon_unlock_settings")[archetype_name] or {}
	local entries = {}
	for i, offer in ipairs(offers) do
		if offer.sku.category == "item_instance" then
			local master_item = MasterItems.get_item(offer.description.lootChoices[1])
			local level = master_item and _weapon_unlock_level(unlocks, master_item.name)
			if level then
				table.insert(entries, 1, { index = i, offer = offer, level = level, weapon = master_item.name })
			end
		end
	end
	for position, entry in ipairs(entries) do
		entry.position = position
	end
	table.sort(entries, function(a, b)
		if a.level ~= b.level then
			return a.level > b.level
		end
		return a.position < b.position
	end)
	return entries
end

-- Buys the first offer the vendor's purchase button allows (vendor_view_base.lua:100-118: price is
-- discounted_price or amount, the wallet of its currency covers it, state "active"); purchase_item
-- (store_service.lua:288-307: wallet by price type, then Offer.make_purchase, offer.lua:54-95).
-- buy_offer=credits takes the personal credits store (get_credits_store, store_service.lua:229-231)
-- in its order. buy_offer=marks takes Melk's requisitions as his marks vendor tab shows them
-- (MarksVendorView.show_items, marks_vendor_view.lua:20-41: get_marks_store_temporary, the
-- personal catalogue of marks_store_<archetype>, store_service.lua:249-251, store_names.lua:10)
-- in its order and pays with marks. buy_offer=armoury takes Brunt's armoury (get_credits_goods_store,
-- :233-235, the store the armoury view fetches, credits_goods_vendor_view.lua:149-153) in the view's order, and
-- only weapons the operative's level unlocks, as the view's purchase button
-- (credits_goods_vendor_view.lua:417-431, item_blueprints.lua:1462-1470: profile.current_level,
-- base_view.lua:294-300). All stores belong to the local player's archetype
-- (store_service.lua:178-186); the main menu sets the selected operative's profile on that player
-- (state_main_menu.lua:11-16,222-229), the hub's player is the operative. buy_kind keeps only the
-- credits or marks offers whose description.type is that kind; the armoury sells weapons only.
local function _start_purchase()
	local purchase = { state = "pending" }
	S.purchase = purchase
	local currency = S.plan.buy_offer == "marks" and "marks" or "credits"
	local balance = S.state_report.wallets and _wallet_amount(S.state_report.wallets, currency)
	if not balance then
		purchase.state, purchase.reason = "failed", currency .. " balance unknown"
		return
	end
	local armoury = S.plan.buy_offer == "armoury"
	local local_player = Managers.player:local_player(1)
	local profile = local_player and local_player:profile()
	if armoury and not (profile and profile.archetype and profile.current_level) then
		purchase.state, purchase.reason = "failed", "operative profile unknown"
		return
	end

	local function affordable(offer)
		local price = offer.price.amount
		local amount = price.discounted_price or price.amount
		return offer.state == "active" and price.type == currency and amount <= balance and amount
	end

	local store = Managers.data_service.store
	local catalogue_promise = armoury and store:get_credits_goods_store()
		or currency == "marks" and store:get_marks_store_temporary()
		or store:get_credits_store()
	catalogue_promise
		:next(function(catalogue)
			local offers = catalogue and catalogue.offers or {}
			local chosen, text
			if armoury then
				for _, entry in ipairs(_armoury_entries(offers, profile.archetype.name)) do
					local amount = entry.level <= profile.current_level and affordable(entry.offer)
					if amount then
						chosen = entry.offer
						text = string.format(
							"armoury offer %d of %d price=%d credits weapon=%s",
							entry.index,
							#offers,
							amount,
							entry.weapon
						)
						break
					end
				end
			else
				local kind = S.plan.buy_kind
				for i, offer in ipairs(offers) do
					local amount = (not kind or offer.description and offer.description.type == kind)
						and affordable(offer)
					if amount then
						chosen, text = offer, string.format("offer %d of %d price=%d %s", i, #offers, amount, currency)
						break
					end
				end
			end
			if not chosen then
				purchase.state = "failed"
				purchase.reason = currency == "marks" and not S.plan.buy_kind and "no affordable offer"
					or string.format(
						"no affordable active %s%soffer of %d",
						armoury and "unlocked armoury " or "",
						S.plan.buy_kind and S.plan.buy_kind .. " " or "",
						#offers
					)
				return
			end
			purchase.text = text
			return store:purchase_item(chosen):next(function(result)
				purchase.state, purchase.items, purchase.item = "bought", #result.items, result.items[1]
			end)
		end)
		:catch(function(error)
			purchase.state, purchase.reason = "failed", _short_reason(error)
		end)
end

-- A failed purchase's echo and quit reason; buy_offer=marks names its currency.
local function _purchase_failure()
	return (S.plan.buy_offer == "marks" and "buy marks failed (" or "purchase failed (") .. S.purchase.reason .. ")"
end

-- Echoes the purchase once it resolved; a bought offer starts a second wallet read for the new
-- balance. True once nothing is left to wait for.
local function _purchase_done()
	if not S.purchase or S.purchase.logged then
		return true
	elseif S.purchase.state == "pending" then
		return false
	end

	S.purchase.logged = true
	if S.purchase.state == "bought" then
		_log(string.format("bought %s; items=%d", S.purchase.text, S.purchase.items))
		_start_state_report()
		return false
	end
	_log(_purchase_failure())
	return true
end

-- equip_bought: equips the first bought item in its first slot as Items.equip_slot_items does
-- (items.lua:1245-1307): ProfilesService.equip_items_in_slots with the gear id by slot and no
-- names (profiles_service.lua:164-172; a PUT of instanceId and slotId, characters.lua:32-55), then
-- the profile refresh: a host refetches the operative's profile and syncs it
-- (ProfileSynchronizerHost.profile_changed profile_synchronizer_host.lua:232-268), a client asks the
-- server to; the main menu is neither (connection_manager.lua:245-251), the mission loads the
-- profile from the backend. The bought item is backend gear (offer.lua:85-93): uuid is its gear id
-- (store_service.lua:253-262), masterDataInstance.id its master item and slots its slots
-- (master_items.lua:54-58,126). The player's ids: human_player.lua:76-92.
local function _start_equip()
	local equip = { state = "pending" }
	S.equip = equip
	local item = S.purchase.item
	local slot = item and item.slots and item.slots[1]
	if not slot then
		equip.state, equip.reason = "failed", "bought item has no slot"
		return
	end
	-- A gadget slot opens at the operative level the inventory shows on it
	-- (inventory_background_view.lua:1133-1183: gadget_slot_<n> for slot_attachment_<n>), and the
	-- inventory keeps it locked below that level (inventory_view_content_blueprints.lua:1235-1249).
	local player = Managers.player:local_player(1)
	local gadget_slot = slot:match("^slot_attachment_(%d)$")
	local required_level = gadget_slot and require(PROGRESSION_UNLOCKS_PATH)["gadget_slot_" .. gadget_slot]
	local level = player:profile().current_level
	if required_level and not (level and level >= required_level) then
		equip.state, equip.reason =
			"failed",
			string.format("%s locked below level %d (operative level %s)", slot, required_level, tostring(level))
		return
	end

	equip.slot, equip.gear_id, equip.master_id = slot, item.uuid, item.masterDataInstance.id
	local peer_id, local_player_id = player:peer_id(), player:local_player_id()
	Managers.data_service.profiles
		:equip_items_in_slots(player:character_id(), { [slot] = item.uuid }, {})
		:next(function()
			local connection = Managers.connection
			if connection:is_host() then
				Managers.profile_synchronization:synchronizer_host():profile_changed(peer_id, local_player_id)
			elseif connection:is_client() then
				connection:send_rpc_server("rpc_notify_profile_changed", local_player_id)
			end
			equip.state = "equipped"
		end)
		:catch(function(error)
			equip.state, equip.reason = "failed", _short_reason(error)
		end)
end

-- craft: one line per item state: master id, rarity, item level, perks and blessings as
-- id:rarity, and the expertise the item cards show (Items.expertise_level items.lua:685-720; only
-- items with a base item level have one). The fields are the gear's master item with its overrides
-- (master_items.lua:164-215).
local function _item_summary(item)
	local function entries(list)
		local parts = {}
		for i, entry in ipairs(list or {}) do
			parts[i] = tostring(entry.id) .. ":" .. tostring(entry.rarity)
		end
		return #parts > 0 and table.concat(parts, ",") or "none"
	end
	local expertise, has_expertise = require("scripts/utilities/items").expertise_level(item, true)
	return string.format(
		"master=%s rarity=%s level=%s perks=%s blessings=%s%s",
		tostring(item.name),
		tostring(item.rarity),
		tostring(item.itemLevel),
		entries(item.perks),
		entries(item.traits),
		has_expertise and " expertise=" .. expertise or ""
	)
end

-- An operation the UI would not allow: its reason, and nil for the caller to return.
local function _refused(op, reason)
	op.reason = reason
end

-- A recipe's can_craft reason is a localized text, an empty string or nothing.
local function _recipe_refusal(reason)
	return type(reason) == "string" and reason ~= "" and "recipe refuses: " .. reason or "recipe refuses"
end

-- Each operation does what its view does with the item and the choices the view starts with, then
-- calls the crafting service as the recipe's craft does (crafting_view.lua:396-401 hands the view's
-- ingredients to it), with the recipe's own can_craft and get_costs. It returns the service's
-- promise (results.items[1] is the crafted item, crafting.lua:10-31), or nil after _refused. The
-- slot index is always the first perk or blessing. Indices are 1-based; crafting.lua subtracts 1.
local CRAFT_OPS = {}

-- The upgrade view crafts with the item alone (upgrade_item, crafting_mechanicus_settings.lua:66-130):
-- the gadget or the weapon rarity upgrade.
function CRAFT_OPS.upgrade_rarity(op, item, recipes)
	local recipe, ingredients = recipes.upgrade_item, { item = item }
	local allowed, reason = recipe.can_craft(ingredients)
	if not allowed then
		return _refused(op, _recipe_refusal(reason))
	end
	local crafting, costs = Managers.data_service.crafting, recipe.get_costs(ingredients)
	if item.item_type == "GADGET" then
		return crafting:upgrade_gadget_rarity(item.gear_id, costs)
	end
	return crafting:upgrade_weapon_rarity(item.gear_id, costs)
end

-- The expertise view reads the weapon family's mastery (upgrade_expertise_view.lua:54-60), starts
-- at the item's expertise with the caps of that mastery and preselects one level more when the
-- current cap allows it (:110-177). add_weapon_expertise takes the new level in levels, not in
-- the shown expertise (upgrade_expertise craft, crafting_mechanicus_settings.lua:293-298).
function CRAFT_OPS.add_expertise(op, item, recipes)
	local Items, Mastery = require("scripts/utilities/items"), require("scripts/utilities/mastery")
	return Managers.data_service.mastery:get_mastery_by_pattern(item.parent_pattern):next(function(mastery_data)
		local multiplier = Items.get_expertise_multiplier()
		local start = tonumber((Items.expertise_level(item, true)))
		local max_available = Mastery.get_current_expertise_cap(mastery_data)
		local max = Mastery.get_max_expertise_cap(mastery_data)
		max_available = max_available > 0 and max_available or start
		max = max > 0 and max or start
		local current = start + multiplier <= max_available and start + multiplier or start
		if start >= max_available then
			current = max_available
		end
		local recipe, ingredients = recipes.upgrade_expertise, { item = item }
		local additional_data =
			{ expertise_data = { start = start, current = current, max_available = max_available, max = max } }
		local allowed, reason = recipe.can_craft(ingredients, additional_data)
		if not allowed then
			return _refused(op, _recipe_refusal(reason))
		end
		local level = current / multiplier
		op.args = string.format(" level=%d", level)
		return Managers.data_service.crafting:add_weapon_expertise(
			item.gear_id,
			level,
			recipe.get_costs(ingredients, additional_data)
		)
	end)
end

-- The perk view lists the perks the item's crafting metadata offers per rank and opens on the
-- highest rank the family's mastery unlocked, or the top rank without mastery data
-- (view_element_perks_item.lua:250-300, _present :419-446). The first perk of that rank the recipe
-- allows replaces the first perk (replace_perk_view.lua:330-340 fills the ingredients from it).
-- replace_perk_in_weapon takes the costs before the tier (crafting_service.lua:141).
function CRAFT_OPS.replace_perk(op, item, recipes)
	-- The modify view disables the option for an item the recipe rejects, such as one without perks
	-- (view_element_crafting_recipe_blueprints.lua:139-152).
	local recipe = recipes.replace_perk
	local valid, reason = recipe.is_valid_item(item)
	if not valid then
		return _refused(op, _recipe_refusal(reason))
	end
	local crafting, perks_by_rank = Managers.data_service.crafting, nil
	return crafting
		:get_item_crafting_metadata(item.name)
		:next(function(data)
			perks_by_rank = data.perks
			return Managers.data_service.mastery:get_mastery_by_pattern(item.parent_pattern)
		end)
		:next(function(mastery_data)
			local rank = next(mastery_data)
					and require("scripts/utilities/mastery").get_max_perk_rarity_unlocked_level(mastery_data)
				or require("scripts/settings/item/rank_settings").max_perk_rank
			---@cast perks_by_rank table the metadata step above set it
			local rank_perks = perks_by_rank[rank] and perks_by_rank[rank].perks or {}
			for _, perk_name in ipairs(rank_perks) do
				local ingredients = {
					item = item,
					existing_perk_index = 1,
					perk_ids = { perk_name },
					perk_master_ids = { perk_name },
					tiers = { rank },
				}
				local context = { perk_items = { { name = perk_name, rarity = rank } }, max_rank = rank }
				if recipe.can_craft(ingredients, context) then
					op.args = string.format(" perk 1=%s rank=%d", perk_name, rank)
					return crafting:replace_perk_in_weapon(
						item.gear_id,
						1,
						perk_name,
						recipe.get_costs(ingredients),
						rank
					)
				end
			end
			return _refused(op, string.format("no allowed rank %d perk of %d", rank, #rank_perks))
		end)
end

-- The blessing view lists the family's trait sticker book (replace_trait_view.lua:55-58) by rank,
-- opening on rank 1 (view_element_trait_inventory.lua:299-304,444-486); a blessing is unlocked
-- when its rank's status is "seen" (crafting.lua:62-89; the recipe refuses unseen ones). The first
-- unlocked blessing the recipe allows, by rank from 1 and by name, replaces the first blessing. The
-- service's sticker book call fills the cache the view reads (crafting_service.lua:184-200).
function CRAFT_OPS.replace_blessing(op, item, recipes)
	local trait_category = require("scripts/utilities/items").trait_category(item)
	if not trait_category then
		return _refused(op, "item has no blessing family")
	end
	local crafting = Managers.data_service.crafting
	return crafting:trait_sticker_book(trait_category):next(function(sticker_book)
		local names = {}
		for name in pairs(sticker_book or {}) do
			names[#names + 1] = name
		end
		table.sort(names)
		local recipe = recipes.replace_trait
		for rank = 1, require("scripts/settings/item/rank_settings").max_trait_rank do
			for _, name in ipairs(names) do
				local ingredients = {
					item = item,
					existing_trait_index = 1,
					trait_ids = { name },
					trait_master_ids = { name },
					tiers = { rank },
				}
				if
					sticker_book[name][rank] == "seen"
					and recipe.can_craft(ingredients, { trait_items = { { name = name, rarity = rank } } })
				then
					op.args = string.format(" blessing 1=%s rank=%d", name, rank)
					return crafting:replace_trait_in_weapon(item.gear_id, 1, name, rank, recipe.get_costs(ingredients))
				end
			end
		end
		return _refused(op, string.format("no allowed unlocked blessing of %s", trait_category))
	end)
end

-- The barter view lists the weapons it can sacrifice (crafting_mechanicus_barter_items_view.lua:364-390:
-- craftable, with a family, the sacrifice settings' minimum rarity and expertise, not equipped) and
-- feeds the selection into the chosen family's mastery (:1512-1529). extract_weapon_mastery turns
-- the family into its track id from the mastery tracks, which get_mastery_by_pattern loads first
-- (mastery_service.lua:320-336,419-430,655-657), and swallows a rejected batch (crafting_service.lua:315-345),
-- so only the returned gear ids tell the sacrifice happened. The view then claims new mastery levels
-- (:1571); the autopilot does not.
function CRAFT_OPS.sacrifice(op, item)
	if not CRAFT.SACRIFICE_ITEM_TYPES[item.item_type] then
		return _refused(op, "not offered for " .. tostring(item.item_type))
	end
	local settings = Managers.data_service.crafting:get_sacrifice_mastery_costs() or {}
	local expertise_text, has_expertise = require("scripts/utilities/items").expertise_level(item, true)
	local min_rarity = settings.minimumRarity and settings.minimumRarity + 1 or 0
	if
		item.no_crafting
		or not item.parent_pattern
		or not item.rarity
		or min_rarity > item.rarity
		or not has_expertise
		or (tonumber(expertise_text) or 0) < (settings.minimumExpertiseLevel or 0)
	then
		return _refused(op, "not on the sacrifice list")
	end
	local pattern, mastery, xp_before = item.parent_pattern, Managers.data_service.mastery, nil
	op.args = " track=" .. pattern
	return mastery
		:get_mastery_by_pattern(pattern)
		:next(function(mastery_data)
			xp_before = mastery_data.current_xp
			return Managers.data_service.crafting:extract_weapon_mastery(pattern, { item.gear_id })
		end)
		:next(function(result)
			for _, gear_id in ipairs(result.gear_ids) do
				if gear_id == item.gear_id then
					op.amount = result.amount
					return mastery:get_mastery_by_pattern(pattern)
				end
			end
			return _refused(op, "item not sacrificed")
		end)
		:next(function(mastery_data)
			if not op.reason then
				op.after = string.format(
					"mastery_xp=%s->%s amount=%s",
					tostring(xp_before),
					tostring(mastery_data.current_xp),
					tostring(op.amount)
				)
			end
		end)
end

local function _start_craft_op(name, item)
	local op = { state = "pending", args = "", before = _item_summary(item) }
	local recipes = require(CRAFT.RECIPES_PATH).recipes
	local recipe = recipes[CRAFT.OP_RECIPES[name]]
	local promise
	if recipe and not recipe.validation_function(item) then
		_refused(op, "not offered for " .. tostring(item.item_type))
	else
		promise = CRAFT_OPS[name](op, item, recipes)
	end
	if not promise then
		op.state = "failed"
		return op
	end
	promise
		:next(function(results)
			local new_item = results and results.items and results.items[1]
			if op.reason then
				op.state = "failed"
			elseif not (op.after or new_item) then
				op.state, op.reason = "failed", "no item in the result"
			else
				op.after = op.after or _item_summary(new_item)
				op.state, op.item = "done", new_item
			end
		end)
		:catch(function(error)
			op.state, op.reason = "failed", _short_reason(error)
		end)
	return op
end

-- craft: the bought item as the modify view lists it, an item instance by gear id from
-- GearService.fetch_inventory with the view's filters (crafting_mechanicus_modify_view.lua:36-51,
-- gear_service.lua:250-306; it answers a failed read with nothing). The purchase's uuid is that
-- gear id (store_service.lua:253-262).
local function _start_craft()
	local craft = { index = 1 }
	S.craft = craft
	local gear_id = S.purchase.item and S.purchase.item.uuid
	Managers.data_service.gear
		:fetch_inventory(Managers.player:local_player(1):character_id(), CRAFT.SLOTS, CRAFT.ITEM_TYPES)
		:next(function(items)
			craft.item = items and gear_id and items[gear_id]
			if not craft.item then
				craft.op = { state = "failed", reason = "bought item not in the crafting inventory" }
			end
		end)
end

-- Runs the plan's operations on the bought item one at a time, each on the item the previous one
-- returned, and echoes each once it resolved; the first failure ends the crafting. True once
-- nothing is left to wait for.
local function _craft_done()
	if not (S.plan.craft and S.purchase and S.purchase.state == "bought") or (S.craft and S.craft.finished) then
		return true
	elseif not S.craft then
		_start_craft()
		return false
	end

	local craft = S.craft
	local name, op = S.plan.craft[craft.index], craft.op
	if not op then
		if craft.item then
			craft.op = _start_craft_op(name, craft.item)
		end
		return false
	elseif op.state == "pending" then
		return false
	elseif op.state == "failed" then
		craft.finished, craft.failure = true, string.format("craft %s failed (%s)", name, op.reason)
		_log(craft.failure)
		return true
	end

	_log(string.format("craft %s%s: %s -> %s", name, op.args, op.before, op.after))
	craft.item, craft.op, craft.index = op.item, nil, craft.index + 1
	craft.finished = S.plan.craft[craft.index] == nil
	return craft.finished
end

-- Echoes the equip once it resolved; with equip_bought a bought offer starts it first, after the
-- crafting, so the mission spawns the crafted item; a failed crafting skips it. True once nothing
-- is left to wait for.
local function _equip_done()
	if
		not (S.plan.equip_bought and S.purchase and S.purchase.state == "bought")
		or (S.craft and S.craft.failure)
		or (S.equip and S.equip.logged)
	then
		return true
	elseif not S.equip then
		_start_equip()
		return false
	elseif S.equip.state == "pending" then
		return false
	end

	S.equip.logged = true
	if S.equip.state == "equipped" then
		_log(string.format("equipped %s in %s", S.equip.master_id, S.equip.slot))
	else
		_log("equip failed (" .. S.equip.reason .. ")")
	end
	return true
end

-- buy_blessing: the blessing rank the mastery view lets the player buy that costs the fewest
-- points; the first in the view's order on equal cost. The view lists the mastery's traits (the
-- weapon family's sticker book sorted by name, mastery_service.lua:659-691) that have a master
-- item; per trait its ranks not "invalid", of which it offers the one after the highest "seen"
-- one at Mastery.get_trait_cost (mastery_view.lua:866-917). That rank can be bought when the cost
-- is within the available points, the rank within the rank the spent points unlocked and not
-- already bought (MasteryView._can_trait_be_acquired, mastery_view.lua:1132-1144).
local function _cheapest_blessing(Mastery, traits, points)
	local MasterItems = require("scripts/backend/master_items")
	local unlocked_rank = Mastery.get_max_blessing_rarity_unlocked_level_by_points_spent(traits)
	local best
	for index, trait in ipairs(traits) do
		local status = trait.trait_status
		if MasterItems.get_item(trait.trait_name) then
			local ranks, highest_seen = {}, 0
			for rank = 1, #status do
				if status[rank] ~= "invalid" then
					ranks[#ranks + 1] = rank
					highest_seen = status[rank] == "seen" and #ranks or highest_seen
				end
			end
			if #ranks > 0 then
				local current = highest_seen > 0 and ranks[highest_seen] or 0
				local next_rank = ranks[math.min(highest_seen + 1, #ranks)]
				local cost = Mastery.get_trait_cost(next_rank)
				if
					cost <= points
					and next_rank <= unlocked_rank
					and current ~= next_rank
					and not (best and best.cost <= cost)
				then
					best = { trait_name = trait.trait_name, rarity = next_rank, index = index, cost = cost }
				end
			end
		end
	end
	return best
end

-- buy_blessing: buys one blessing rank with mastery points as the mastery view does. First the
-- operative's masteries are claimed as the inventory claims them on open
-- (inventory_background_view.lua:3311-3321: get_all_masteries_by_archetype, then
-- MasteryService.check_and_claim_all_masteries_levels, mastery_service.lua:606-653), then read
-- again for the claimed points. The mastery is the first by pattern id that the overview lets the
-- player open (Mastery.is_mastery_unlocked, masteries_overview_view.lua:288,636) with available
-- points (Mastery.get_available_points, mastery.lua:636-643, as masteries_overview_view.lua:263)
-- and a rank to buy; the purchase is the view's on exit, MasteryService.purchase_traits with the
-- view's { trait_name, rarity, index } (mastery_view.lua:835-845,1198-1203), which resolves with the
-- traits the backend refused and reloads the sticker book (mastery_service.lua:443-509). The
-- mastery read afterwards (get_mastery_by_pattern, :419) shows the rank and the points left.
local function _start_blessing()
	local blessing = { state = "pending" }
	S.blessing = blessing
	local Mastery = require("scripts/utilities/mastery")
	local mastery_service = Managers.data_service.mastery
	local archetype_name = Managers.player:local_player(1):profile().archetype.name
	local function fail(reason)
		blessing.state, blessing.reason = "failed", reason
	end

	mastery_service
		:get_all_masteries_by_archetype(archetype_name)
		:next(function(masteries_data)
			return mastery_service:check_and_claim_all_masteries_levels(masteries_data)
		end)
		:next(function()
			return mastery_service:get_all_masteries_by_archetype(archetype_name)
		end)
		:next(function(masteries_data)
			local patterns = {}
			for pattern in pairs(masteries_data or {}) do
				patterns[#patterns + 1] = pattern
			end
			table.sort(patterns)
			local first_with_points, points, pattern, trait
			for _, candidate in ipairs(patterns) do
				local mastery_data = masteries_data[candidate]
				local available = Mastery.is_mastery_unlocked(mastery_data)
						and Mastery.get_available_points(mastery_data, mastery_data.traits)
					or 0
				if available > 0 then
					first_with_points = first_with_points or string.format("pattern=%s points=%d", candidate, available)
					trait = _cheapest_blessing(Mastery, mastery_data.traits or {}, available)
					if trait then
						pattern, points = candidate, available
						break
					end
				end
			end
			if not first_with_points then
				return fail("no mastery with available points")
			elseif not trait then
				return fail("no blessing rank within the available points, first " .. first_with_points)
			end

			local purchase = { { trait_name = trait.trait_name, rarity = trait.rarity, index = trait.index } }
			return mastery_service:purchase_traits(pattern, purchase):next(function(failed_traits)
				if #failed_traits > 0 then
					return fail(string.format("purchase of %s rank %d refused", trait.trait_name, trait.rarity))
				end
				return mastery_service:get_mastery_by_pattern(pattern):next(function(mastery_data)
					local bought
					for _, entry in ipairs(mastery_data.traits or {}) do
						bought = bought
							or entry.trait_name == trait.trait_name and entry.trait_status[trait.rarity] == "seen"
					end
					if not bought then
						return fail(
							string.format("%s rank %d not unlocked after the purchase", trait.trait_name, trait.rarity)
						)
					end
					blessing.state = "bought"
					blessing.text = string.format(
						"blessing bought pattern=%s trait=%s rank=%d points=%d->%d",
						pattern,
						trait.trait_name,
						trait.rarity,
						points,
						Mastery.get_available_points(mastery_data, mastery_data.traits)
					)
				end)
			end)
		end)
		:catch(function(error)
			fail(_short_reason(error))
		end)
end

-- Echoes the blessing purchase once it resolved; it starts after the purchase, crafting and
-- equip. True once nothing is left to wait for.
local function _blessing_done()
	if not S.plan.buy_blessing or (S.blessing and S.blessing.logged) then
		return true
	elseif not S.blessing then
		_start_blessing()
		return false
	elseif S.blessing.state == "pending" then
		return false
	end

	S.blessing.logged = true
	if S.blessing.state == "bought" then
		_log(S.blessing.text)
	else
		S.blessing.failure = "buy blessing failed (" .. S.blessing.reason .. ")"
		_log(S.blessing.failure)
	end
	return true
end

-- equip_bought: the equipped slot of the local player's profile in the mission. profile.loadout
-- holds by slot the item of the profile's loadout_item_ids entry (character.inventory, the gear id)
-- with its master item's fields, name included (profile_utils.lua:83-95,356-379,
-- master_items.lua:186-208).
local function _report_mission_loadout()
	if not (S.equip and S.equip.state == "equipped") then
		return
	end

	local profile = Managers.player:local_player(1):profile()
	local item = profile.loadout and profile.loadout[S.equip.slot]
	_log(
		string.format(
			"mission loadout %s=%s%s",
			S.equip.slot,
			tostring(item and item.name or "none"),
			item and item.gear_id == S.equip.gear_id and "" or " mismatch"
		)
	)
end

M.CRAFT = CRAFT
M.PROGRESSION_UNLOCKS_PATH = PROGRESSION_UNLOCKS_PATH
M.start_purchase = _start_purchase
M.purchase_failure = _purchase_failure
M.purchase_done = _purchase_done
M.craft_done = _craft_done
M.equip_done = _equip_done
M.blessing_done = _blessing_done
M.report_mission_loadout = _report_mission_loadout

function M.init(run_state, modules)
	S = run_state
	_log = modules.util.log
	_short_reason = modules.util.short_reason
	_wallet_amount = modules.util.wallet_amount
	_start_state_report = modules.menu.start_state_report
end

return M
