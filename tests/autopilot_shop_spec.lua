-- buy_offer, buy_kind, equip_bought and craft. The mocks are in autopilot_helper.lua.
-- luacheck: globals CLASS HEALTH_ALIVE Vector3 Vector3Box package
describe("autopilot", function()
	local ap = dofile("tests/autopilot_helper.lua")
	local settled, pending, credits_offer, armoury_offer, has_echo, echo_index, load, run =
		ap.settled, ap.pending, ap.credits_offer, ap.armoury_offer, ap.has_echo, ap.echo_index, ap.load, ap.run

	-- buy_offer=credits with stop_at=main_menu: buys the first active offer the credits cover, then quits
	-- once the purchase resolved and a second wallet echo shows the new balance.
	it("buy_offer=credits buys the first affordable active offer", function()
		load("stop_at=main_menu\nbuy_offer=credits\ntimeout_s=1000")
		assert.is_true(
			has_echo(
				"invulnerable=false, buy_offer=credits, equip_bought=false, buy_blessing=false, talents=false, "
					.. "claim_penances=false, contracts=false, missions=1, "
					.. "buy_cosmetic=false, board_mission=false, havoc_mission=false, "
					.. "board_circumstance=false, soloplay_mode=normal, kill_enemies=false, side_pickups=false, "
					.. "horde_mission=false, expedition_mission=false, havoc_reward=false, exchange_offers=false)"
			),
			"buy_offer not parsed"
		)
		ap.offers = {
			credits_offer("completed", 10),
			credits_offer("active", 5000),
			credits_offer("active", 300),
			credits_offer("active", 200),
		}
		ap.purchase_promise = pending()
		ap.views.main_menu_view = true
		run(6)
		assert.is_true(#ap.purchases == 1 and ap.purchases[1] == ap.offers[3], "bought an owned or unaffordable offer")
		run(30)
		assert.is_true(ap.quits == 0, "quit before the purchase resolved")
		ap.wallet_amounts.credits = 700
		ap.purchase_promise.on_done({ items = { {}, {} } })
		run(2)
		local bought = echo_index("autopilot: bought offer 3 of 4 price=300 credits; items=2")
		local balance = echo_index("autopilot: wallet credits=700 marks=50 plasteel=7 diamantine=?")
		assert.is_true(bought and balance and bought < balance, "purchase or new balance not reported")
		assert.is_true(
			ap.quits == 1 and has_echo("autopilot: quitting (reached main menu)"),
			"did not quit after the purchase"
		)

		load("stop_at=main_menu\nbuy_offer=credits\ntimeout_s=1000")
		ap.purchase_promise = settled(false, { code = 403 })
		ap.views.main_menu_view = true
		run(7)
		assert.is_true(
			has_echo("autopilot: purchase failed (403)")
				and has_echo("autopilot: quitting (failed: purchase failed (403))"),
			"rejected purchase not a failure"
		)

		load("stop_at=main_menu\nbuy_offer=credits\ntimeout_s=1000")
		ap.offers = { credits_offer("active", 5000) }
		ap.views.main_menu_view = true
		run(7)
		assert.is_true(
			#ap.purchases == 0
				and has_echo("autopilot: quitting (failed: purchase failed (no affordable active offer of 1))"),
			"unaffordable store not a failure"
		)
	end)

	-- buy_kind: only offers whose description.type is the kind (offer.lua:39); none is a failure
	-- that names the kind.
	it("buy_kind buys only offers of that kind", function()
		local function typed(offer, kind)
			offer.description = { type = kind }
			return offer
		end
		load("stop_at=main_menu\nbuy_offer=credits\nbuy_kind=gadget\ntimeout_s=1000")
		assert.is_true(has_echo("buy_offer=credits, buy_kind=gadget, equip_bought=false"), "buy_kind not parsed")
		ap.offers = {
			typed(credits_offer("active", 100), "weapon"),
			typed(credits_offer("active", 5000), "gadget"),
			typed(credits_offer("active", 300), "gadget"),
		}
		ap.views.main_menu_view = true
		run(7)
		assert.is_true(#ap.purchases == 1 and ap.purchases[1] == ap.offers[3], "bought an offer of another kind")
		load("stop_at=main_menu\nbuy_offer=credits\nbuy_kind=gadget\ntimeout_s=1000")
		ap.offers = { typed(credits_offer("active", 100), "weapon"), typed(credits_offer("active", 5000), "gadget") }
		ap.views.main_menu_view = true
		run(7)
		assert.is_true(
			#ap.purchases == 0
				and has_echo("autopilot: quitting (failed: purchase failed (no affordable active gadget offer of 2))"),
			"store without an affordable gadget not a failure"
		)
		for plan, refusal in pairs({
			["buy_kind=weapon"] = "buy_kind needs buy_offer",
			["buy_kind=gadget\nbuy_offer=armoury"] = "buy_kind=gadget needs buy_offer credits or marks",
		}) do
			load(plan .. "\nstop_at=main_menu\ntimeout_s=1000")
			ap.views.main_menu_view = true
			run(1)
			assert.is_true(
				ap.quits == 1 and has_echo("autopilot: quitting (failed: " .. refusal .. ")"),
				"buy_kind plan not refused: " .. refusal
			)
		end
	end)

	-- buy_offer before a SoloPlay start: the continue waits for the purchase.
	it("buy_offer before a SoloPlay start waits for the purchase", function()
		load("buy_offer=credits\ntimeout_s=1000")
		ap.purchase_promise = pending()
		ap.views.main_menu_view = true
		run(30)
		assert.is_true(#ap.purchases == 1 and ap.solo_play_starts == 0, "SoloPlay started before the purchase resolved")
		ap.purchase_promise.on_done({ items = { {} } })
		run(3)
		assert.is_true(ap.solo_play_starts == 1, "SoloPlay not started after the purchase")
	end)

	-- buy_offer=armoury: of the offers the armoury view shows (weapons on the archetype's unlock list),
	-- in its order (highest unlock level first), buys the first one the operative's level unlocks, the
	-- credits cover and that is active.
	it("buy_offer=armoury buys the first offer the armoury view allows", function()
		load("stop_at=main_menu\nbuy_offer=armoury\ntimeout_s=1000")
		assert.is_true(
			has_echo(
				"invulnerable=false, buy_offer=armoury, equip_bought=false, buy_blessing=false, talents=false, "
					.. "claim_penances=false, contracts=false, missions=1, "
					.. "buy_cosmetic=false, board_mission=false, havoc_mission=false, "
					.. "board_circumstance=false, soloplay_mode=normal, kill_enemies=false, side_pickups=false, "
					.. "horde_mission=false, expedition_mission=false, havoc_reward=false, exchange_offers=false)"
			),
			"buy_offer=armoury not parsed"
		)
		ap.armoury_offers = {
			armoury_offer("active", 100, "w1"),
			armoury_offer("active", 5000, "w4"),
			armoury_offer("active", 200, "w3"),
			armoury_offer("active", 10, "unknown"),
			armoury_offer("active", 10, "w20"),
			armoury_offer("active", 10, "w1", "currency"),
			armoury_offer("completed", 10, "w4"),
		}
		ap.views.main_menu_view = true
		run(8)
		assert.is_true(
			#ap.purchases == 1 and ap.purchases[1] == ap.armoury_offers[3],
			"bought an armoury offer the view would not allow first"
		)
		local armoury_bought = echo_index("autopilot: bought armoury offer 3 of 7 price=200 credits weapon=w3; items=1")
		local armoury_balance = echo_index("autopilot: wallet credits=800 marks=50 plasteel=7 diamantine=?")
		assert.is_true(
			armoury_bought and armoury_balance and armoury_bought < armoury_balance,
			"armoury purchase not reported"
		)
		assert.is_true(
			ap.quits == 1 and has_echo("autopilot: quitting (reached main menu)"),
			"did not quit after the armoury purchase"
		)

		load("stop_at=main_menu\nbuy_offer=armoury\ntimeout_s=1000")
		ap.armoury_offers = { armoury_offer("active", 10, "w20"), armoury_offer("active", 5000, "w1") }
		ap.views.main_menu_view = true
		run(7)
		assert.is_true(
			#ap.purchases == 0
				and has_echo(
					"autopilot: quitting (failed: purchase failed (no affordable active unlocked armoury offer of 2))"
				),
			"armoury without a buyable offer not a failure"
		)
	end)

	-- equip_bought needs buy_offer: without it the plan is refused before anything runs.
	it("refuses equip_bought without buy_offer", function()
		load("equip_bought=true\ntimeout_s=1000")
		assert.is_true(
			has_echo(
				"invulnerable=false, equip_bought=true, buy_blessing=false, talents=false, "
					.. "claim_penances=false, contracts=false, missions=1, "
					.. "buy_cosmetic=false, board_mission=false, havoc_mission=false, "
					.. "board_circumstance=false, soloplay_mode=normal, kill_enemies=false, side_pickups=false, "
					.. "horde_mission=false, expedition_mission=false, havoc_reward=false, exchange_offers=false)"
			),
			"equip_bought not parsed"
		)
		ap.views.main_menu_view = true
		run(1)
		assert.is_true(
			ap.quits == 1
				and has_echo("autopilot: quitting (failed: equip_bought needs buy_offer)")
				and #ap.equipping.calls == 0
				and #ap.purchases == 0,
			"equip_bought without buy_offer not refused"
		)
	end)

	-- equip_bought in the hub: after the purchase and the new balance, the first bought item goes into
	-- its first slot through the profiles service, the host syncs the changed profile, the hub checks
	-- go on, and the mission start reports that slot of the local player's loadout.
	local bought_item = {
		uuid = "gear-1",
		masterDataInstance = { id = "content/items/weapons/w3" },
		slots = { "slot_primary", "slot_secondary" },
	}
	it("equip_bought equips the bought item in the hub", function()
		load(
			"stop_at=hub_mission\nbuy_offer=credits\nequip_bought=true\nduration_s=30\nmission_end=complete\ntimeout_s=2000"
		)
		ap.purchase_promise = settled(true, {
			items = {
				bought_item,
				{
					uuid = "gear-2",
					masterDataInstance = { id = "content/items/weapons/w4" },
					slots = { "slot_secondary" },
				},
			},
		})
		ap.journey_ready, ap.equipping.host = true, true
		ap.blocked = {
			omnissiah = "loc_narrative_unknown_lock_reason",
			requisitorium = "loc_narrative_unknown_lock_reason",
			commissary = "loc_narrative_unknown_lock_reason",
		}
		ap.views.main_menu_view = true
		run(6)
		assert.is_true(#ap.equipping.calls == 0, "equipped at the main menu instead of the hub")
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit, ap.menu_view = false, "hub", {}, nil
		run(30)
		local equip = ap.equipping.calls[1]
		local slot_count = 0
		for _ in pairs(equip and equip.gear_ids or {}) do
			slot_count = slot_count + 1
		end
		assert.is_true(
			#ap.equipping.calls == 1
				and equip.character_id == "char-1"
				and slot_count == 1
				and equip.gear_ids.slot_primary == "gear-1"
				and next(equip.names) == nil,
			"bought item not equipped by gear id in its first slot"
		)
		local equipped = echo_index("autopilot: equipped content/items/weapons/w3 in slot_primary")
		assert.is_true(
			equipped
				and echo_index("autopilot: bought offer 1 of 1 price=300 credits; items=2") < equipped
				and equipped < echo_index("autopilot: hub view credits_vendor_background_view opened"),
			"equip not reported between the purchase and the vendor"
		)
		assert.is_true(
			#ap.equipping.synced == 1 and ap.equipping.synced[1] == "peer-1:1",
			"changed profile not synced by the host"
		)
		assert.is_true(
			ap.solo_play_starts == 1 and ap.quits == 0,
			"mission not started after the hub checks with the equip"
		)
		ap.equipping.loadout.slot_primary = { name = "content/items/weapons/w3", gear_id = "gear-1" }
		ap.game_mode_name, ap.player_unit = "coop_complete_objective", {}
		run(1)
		assert.is_true(
			echo_index("autopilot: mission loadout slot_primary=content/items/weapons/w3")
				== echo_index("autopilot: mission started") + 1,
			"mission loadout not reported at the mission start"
		)
	end)

	-- equip_bought before a SoloPlay start from the main menu: the start waits for the equip; the main
	-- menu is neither host nor client, so nothing is synced; a loadout without the equipped item is a
	-- mismatch.
	it("equip_bought before a SoloPlay start waits for the equip", function()
		load("buy_offer=credits\nequip_bought=true\ntimeout_s=1000")
		ap.purchase_promise, ap.equipping.promise = settled(true, { items = { bought_item } }), pending()
		ap.views.main_menu_view = true
		run(30)
		assert.is_true(
			#ap.equipping.calls == 1 and ap.solo_play_starts == 0,
			"SoloPlay started before the equip resolved"
		)
		ap.equipping.promise.on_done()
		run(3)
		assert.is_true(
			ap.solo_play_starts == 1
				and has_echo("autopilot: equipped content/items/weapons/w3 in slot_primary")
				and #ap.equipping.synced == 0,
			"SoloPlay not started after the equip, or synced from the main menu"
		)
		ap.equipping.loadout.slot_primary = { name = "content/items/weapons/w1", gear_id = "gear-0" }
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = false, "coop_complete_objective", {}
		run(1)
		assert.is_true(
			has_echo("autopilot: mission loadout slot_primary=content/items/weapons/w1 mismatch"),
			"loadout without the equipped item not a mismatch"
		)
	end)

	-- A rejected equip in the hub is reported, the hub checks go on, and the run fails with it.
	it("fails the run on a rejected equip in the hub", function()
		load("stop_at=hub\nbuy_offer=credits\nequip_bought=true\ntimeout_s=1000")
		ap.purchase_promise, ap.equipping.promise =
			settled(true, { items = { bought_item } }), settled(false, { code = 403 })
		ap.journey_ready = true
		ap.blocked = {
			omnissiah = "loc_narrative_unknown_lock_reason",
			requisitorium = "loc_narrative_unknown_lock_reason",
			commissary = "loc_narrative_unknown_lock_reason",
		}
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = false, "hub", {}
		run(30)
		assert.is_true(
			has_echo("autopilot: equip failed (403)")
				and #ap.opened == 2
				and ap.quits == 1
				and has_echo("autopilot: quitting (failed: equip failed (403))"),
			"rejected hub equip not a failure"
		)
	end)

	-- craft: the bought weapon as the crafting inventory lists it, and its states after each operation.
	local function crafted(rarity, level, expertise, perk, blessing)
		return {
			name = "content/items/weapons/w3",
			gear_id = "gear-1",
			item_type = "WEAPON_MELEE",
			rarity = rarity,
			itemLevel = level,
			expertise = expertise,
			parent_pattern = "w3_p1",
			trait_category = "bespoke_w3",
			perks = { perk },
			traits = { blessing },
		}
	end
	local perk_a, perk_b = { id = "perk_a", rarity = 1 }, { id = "perk_b", rarity = 2 }
	local bless_a, bless_z = { id = "bless_a", rarity = 1 }, { id = "bless_z", rarity = 1 }

	-- A call as text: method and arguments, tables as their array parts in braces.
	local function call_text(value)
		if type(value) ~= "table" then
			return tostring(value)
		end
		local parts = {}
		for i, entry in ipairs(value) do
			parts[i] = call_text(entry)
		end
		return "{" .. table.concat(parts, " ") .. "}"
	end
	local function forge_calls()
		local calls = {}
		for i, call in ipairs(ap.forge.calls) do
			calls[i] = call_text(call)
		end
		return table.concat(calls, "\n")
	end

	-- Runs a hub visit (only the vendor unlocked) whose purchase buys bought_item.
	local function run_hub_purchase()
		ap.purchase_promise = settled(true, { items = { bought_item } })
		ap.journey_ready = true
		ap.blocked = {
			omnissiah = "loc_narrative_unknown_lock_reason",
			requisitorium = "loc_narrative_unknown_lock_reason",
			commissary = "loc_narrative_unknown_lock_reason",
		}
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit, ap.menu_view = false, "hub", {}, nil
		run(40)
	end

	-- craft in the hub: after the purchase and its wallet echo, the operations run in the plan's
	-- order on the bought item as the crafting inventory lists it, each on the item the one before
	-- returned, with the choices their views start with; then the equip.
	local summary = "master=content/items/weapons/w3 rarity=%d level=%d perks=%s blessings=%s expertise=%d"
	it("craft runs the plan's operations in the hub as the views do", function()
		load(
			"stop_at=hub\nbuy_offer=credits\ncraft=upgrade_rarity,add_expertise,replace_perk,replace_blessing\n"
				.. "equip_bought=true\ntimeout_s=1000"
		)
		assert.is_true(
			has_echo(
				"buy_offer=credits, equip_bought=true, craft=upgrade_rarity,add_expertise,replace_perk,replace_blessing, "
					.. "buy_blessing=false, talents=false, "
					.. "claim_penances=false, contracts=false, missions=1, "
					.. "buy_cosmetic=false, board_mission=false, havoc_mission=false, "
					.. "board_circumstance=false, soloplay_mode=normal, kill_enemies=false, side_pickups=false, "
					.. "horde_mission=false, expedition_mission=false, havoc_reward=false, exchange_offers=false)"
			),
			"craft not parsed"
		)
		ap.forge.inventory = { ["gear-1"] = crafted(1, 300, 10, perk_a, bless_a), ["gear-2"] = { name = "other" } }
		ap.forge.results = {
			crafted(2, 320, 20, perk_a, bless_a),
			crafted(2, 330, 30, perk_a, bless_a),
			crafted(2, 335, 30, perk_b, bless_a),
			crafted(2, 335, 30, perk_b, bless_z),
		}
		ap.forge.masteries.w3_p1 = { current_xp = 100, perk_rank = 2, expertise_cap = 40, max_expertise_cap = 60 }
		-- Rank 2 is the unlocked one; its first perk is wasteful, the second one goes in.
		ap.forge.perks["content/items/weapons/w3"] = { { perks = { "perk_r1" } }, { perks = { "perk_a", "perk_b" } } }
		-- Rank 1 by name: bless_a is unseen, bless_c wasteful, bless_m invalid, bless_z goes in.
		ap.forge.sticker_books.bespoke_w3 = {
			bless_z = { "seen", "seen" },
			bless_a = { "unseen", "seen" },
			bless_m = { "invalid", "seen" },
			bless_c = { "seen", "seen" },
		}
		ap.forge.refuse = { perk_a = "loc_wasteful", bless_c = "loc_wasteful" }
		run_hub_purchase()
		assert.is_true(forge_calls() == table.concat({
			"{fetch_inventory char-1 {slot_primary slot_secondary slot_attachment_1 slot_attachment_2 slot_attachment_3} "
				.. "{WEAPON_MELEE WEAPON_RANGED GADGET}}",
			"{upgrade_weapon_rarity gear-1 {upgrade_item-costs}}",
			"{get_mastery_by_pattern w3_p1}",
			"{add_weapon_expertise gear-1 3 {upgrade_expertise-costs}}",
			"{get_item_crafting_metadata content/items/weapons/w3}",
			"{get_mastery_by_pattern w3_p1}",
			"{replace_perk_in_weapon gear-1 1 perk_b {replace_perk-costs} 2}",
			"{trait_sticker_book bespoke_w3}",
			"{replace_trait_in_weapon gear-1 1 bless_z 1 {replace_trait-costs}}",
		}, "\n"), "crafting service not called as the views do:\n" .. forge_calls())
		local expertise_check = ap.forge.checks[2]
		local expertise_data = expertise_check and expertise_check.context.expertise_data
		assert.is_true(
			expertise_check.recipe == "upgrade_expertise"
				and expertise_data.start == 20
				and expertise_data.current == 30
				and expertise_data.max_available == 40
				and expertise_data.max == 60,
			"expertise not one level up within the cap"
		)
		local crafted_lines = {
			"autopilot: craft upgrade_rarity: "
				.. summary:format(1, 300, "perk_a:1", "bless_a:1", 10)
				.. " -> "
				.. summary:format(2, 320, "perk_a:1", "bless_a:1", 20),
			"autopilot: craft add_expertise level=3: "
				.. summary:format(2, 320, "perk_a:1", "bless_a:1", 20)
				.. " -> "
				.. summary:format(2, 330, "perk_a:1", "bless_a:1", 30),
			"autopilot: craft replace_perk perk 1=perk_b rank=2: "
				.. summary:format(2, 330, "perk_a:1", "bless_a:1", 30)
				.. " -> "
				.. summary:format(2, 335, "perk_b:2", "bless_a:1", 30),
			"autopilot: craft replace_blessing blessing 1=bless_z rank=1: "
				.. summary:format(2, 335, "perk_b:2", "bless_a:1", 30)
				.. " -> "
				.. summary:format(2, 335, "perk_b:2", "bless_z:1", 30),
		}
		local previous = echo_index("autopilot: bought offer 1 of 1 price=300 credits; items=1")
		for _, line in ipairs(crafted_lines) do
			local index = echo_index(line)
			assert.is_true(index and previous and index > previous, "craft line missing or out of order: " .. line)
			previous = index
		end
		local craft_equipped = echo_index("autopilot: equipped content/items/weapons/w3 in slot_primary")
		assert.is_true(craft_equipped and previous and craft_equipped > previous, "equip not after the crafting")
		assert.is_true(
			ap.quits == 1 and has_echo("autopilot: quitting (hub checks done)"),
			"crafting hub run did not pass"
		)
	end)

	-- sacrifice feeds the item into its family's mastery track and logs the track's XP around it.
	it("craft=sacrifice feeds the item into its mastery track", function()
		load("stop_at=hub\nbuy_offer=credits\ncraft=sacrifice\ntimeout_s=1000")
		ap.forge.inventory = { ["gear-1"] = crafted(2, 300, 10, perk_a, bless_a) }
		ap.forge.masteries.w3_p1 = { current_xp = 100 }
		run_hub_purchase()
		assert.is_true(forge_calls():match("\n(.*)$") == table.concat({
			"{get_mastery_by_pattern w3_p1}",
			"{extract_weapon_mastery w3_p1 {gear-1}}",
			"{get_mastery_by_pattern w3_p1}",
		}, "\n"), "item not sacrificed into its family:\n" .. forge_calls())
		assert.is_true(
			has_echo(
				"autopilot: craft sacrifice track=w3_p1: "
					.. summary:format(2, 300, "perk_a:1", "bless_a:1", 10)
					.. " -> mastery_xp=100->250 amount=150"
			)
				and ap.quits == 1
				and has_echo("autopilot: quitting (hub checks done)"),
			"sacrifice not reported"
		)
	end)

	-- The service swallows a rejected extraction; without the item's gear id back it is a failure.
	it("craft=sacrifice fails on a swallowed rejected extraction", function()
		load("stop_at=hub\nbuy_offer=credits\ncraft=sacrifice\ntimeout_s=1000")
		ap.forge.inventory = { ["gear-1"] = crafted(2, 300, 10, perk_a, bless_a) }
		ap.forge.masteries.w3_p1, ap.forge.reject.extract_weapon_mastery = { current_xp = 100 }, true
		run_hub_purchase()
		assert.is_true(
			has_echo("autopilot: craft sacrifice failed (item not sacrificed)")
				and has_echo("autopilot: quitting (failed: craft sacrifice failed (item not sacrificed))"),
			"lost sacrifice not a failure"
		)
	end)

	-- A rejected operation ends the crafting: later operations and the equip do not run, the hub
	-- checks go on and the run fails with it.
	it("a rejected craft operation ends the crafting", function()
		load("stop_at=hub\nbuy_offer=credits\ncraft=upgrade_rarity,replace_perk\nequip_bought=true\ntimeout_s=1000")
		ap.forge.inventory = { ["gear-1"] = crafted(1, 300, 10, perk_a, bless_a) }
		ap.forge.reject.upgrade_weapon_rarity = { code = 500 }
		run_hub_purchase()
		assert.is_true(
			has_echo("autopilot: craft upgrade_rarity failed (500)")
				and not forge_calls():find("get_item_crafting_metadata")
				and #ap.equipping.calls == 0
				and #ap.opened == 2
				and has_echo("autopilot: quitting (failed: craft upgrade_rarity failed (500))"),
			"rejected craft not a failure, or the crafting and equip went on"
		)
	end)

	-- A gadget gets the gadget upgrade; a recipe refusal never reaches the service; an item missing
	-- from the crafting inventory fails the first operation.
	it("craft upgrades gadgets, honours recipe refusals and missing items", function()
		load("stop_at=hub\nbuy_offer=credits\ncraft=upgrade_rarity\ntimeout_s=1000")
		ap.forge.inventory =
			{ ["gear-1"] = { name = "content/items/gadgets/g1", gear_id = "gear-1", item_type = "GADGET", rarity = 1 } }
		ap.forge.results =
			{ { name = "content/items/gadgets/g1", gear_id = "gear-1", item_type = "GADGET", rarity = 2 } }
		run_hub_purchase()
		assert.is_true(
			ap.forge.calls[2]
				and call_text(ap.forge.calls[2]) == "{upgrade_gadget_rarity gear-1 {upgrade_item-costs}}"
				and has_echo(
					"autopilot: craft upgrade_rarity: master=content/items/gadgets/g1 rarity=1 level=nil perks=none "
						.. "blessings=none -> master=content/items/gadgets/g1 rarity=2 level=nil perks=none blessings=none"
				),
			"gadget not upgraded as a gadget"
		)
	end)

	-- A gadget's perk replacement asks for the perks and the mastery of its (missing) pattern as the
	-- perk view does, and without mastery data opens on the top rank.
	it("craft replaces a gadget's perk as the perk view does", function()
		load("stop_at=hub\nbuy_offer=credits\ncraft=replace_perk\ntimeout_s=1000")
		local gadget_perk = { id = "gadget_perk_a", rarity = 1 }
		ap.forge.inventory = {
			["gear-1"] = {
				name = "content/items/gadgets/g1",
				gear_id = "gear-1",
				item_type = "GADGET",
				rarity = 3,
				perks = { gadget_perk },
			},
		}
		ap.forge.perks["content/items/gadgets/g1"] = { [4] = { perks = { "gadget_perk_b" } } }
		ap.forge.results = {
			{
				name = "content/items/gadgets/g1",
				gear_id = "gear-1",
				item_type = "GADGET",
				rarity = 3,
				perks = { { id = "gadget_perk_b", rarity = 4 } },
			},
		}
		run_hub_purchase()
		assert.is_true(
			forge_calls():match("\n(.*)$")
					== table.concat({
						"{get_item_crafting_metadata content/items/gadgets/g1}",
						"{get_mastery_by_pattern}",
						"{replace_perk_in_weapon gear-1 1 gadget_perk_b {replace_perk-costs} 4}",
					}, "\n")
				and has_echo(
					"autopilot: craft replace_perk perk 1=gadget_perk_b rank=4: master=content/items/gadgets/g1 rarity=3 "
						.. "level=nil perks=gadget_perk_a:1 blessings=none -> master=content/items/gadgets/g1 rarity=3 level=nil "
						.. "perks=gadget_perk_b:4 blessings=none"
				),
			"gadget perk not replaced as the perk view does:\n" .. forge_calls()
		)
	end)

	-- The modify view offers no expertise or blessing recipe for a gadget, the barter view lists
	-- weapons only, and the perk option is disabled for a gadget without perks: each fails before
	-- any request.
	it("craft fails gadget operations the views do not offer", function()
		for op, reason in pairs({
			add_expertise = "not offered for GADGET",
			replace_blessing = "not offered for GADGET",
			sacrifice = "not offered for GADGET",
			replace_perk = "recipe refuses: loc_crafting_error_no_perks",
		}) do
			load("stop_at=hub\nbuy_offer=credits\ncraft=" .. op .. "\ntimeout_s=1000")
			ap.forge.inventory = {
				["gear-1"] = {
					name = "content/items/gadgets/g1",
					gear_id = "gear-1",
					item_type = "GADGET",
					rarity = 2,
					perks = {},
				},
			}
			run_hub_purchase()
			assert.is_true(
				#ap.forge.calls == 1
					and has_echo("autopilot: quitting (failed: craft " .. op .. " failed (" .. reason .. "))"),
				op .. " on a gadget not refused before any request:\n" .. forge_calls()
			)
		end
		load("stop_at=hub\nbuy_offer=credits\ncraft=upgrade_rarity\ntimeout_s=1000")
		ap.forge.inventory = { ["gear-1"] = crafted(5, 380, 10, perk_a, bless_a) }
		ap.forge.refuse.item = "loc_crafting_error_no_consecrate"
		run_hub_purchase()
		assert.is_true(
			#ap.forge.calls == 1
				and has_echo(
					"autopilot: quitting (failed: craft upgrade_rarity failed (recipe refuses: "
						.. "loc_crafting_error_no_consecrate))"
				),
			"recipe refusal not a failure, or the service was called"
		)
		load("stop_at=hub\nbuy_offer=credits\ncraft=upgrade_rarity\ntimeout_s=1000")
		run_hub_purchase()
		assert.is_true(
			has_echo(
				"autopilot: quitting (failed: craft upgrade_rarity failed (bought item not in the crafting inventory))"
			),
			"bought item missing from the crafting inventory not a failure"
		)
	end)

	-- buy_offer=marks buys the first offer of Melk's requisitions the marks cover, and logs it as a
	-- credits purchase; none affordable fails the run.
	it("buy_offer=marks buys the first offer the marks cover", function()
		local function marks_offer(state, amount)
			return { state = state, price = { amount = { type = "marks", amount = amount } } }
		end
		load("stop_at=main_menu\nbuy_offer=marks\ntimeout_s=1000")
		ap.melk.marks_offers = {
			marks_offer("completed", 10),
			marks_offer("active", 80),
			credits_offer("active", 30),
			marks_offer("active", 40),
		}
		ap.views.main_menu_view = true
		run(40)
		assert.is_true(
			#ap.purchases == 1 and ap.purchases[1] == ap.melk.marks_offers[4],
			"bought an owned, unaffordable or credits offer for marks"
		)
		assert.is_true(
			has_echo("autopilot: bought offer 4 of 4 price=40 marks; items=1")
				and has_echo("autopilot: wallet credits=1000 marks=10 plasteel=7 diamantine=?")
				and has_echo("autopilot: quitting (reached main menu)"),
			"marks purchase not reported"
		)
		load("stop_at=main_menu\nbuy_offer=marks\ntimeout_s=1000")
		ap.melk.marks_offers = { marks_offer("active", 80) }
		ap.views.main_menu_view = true
		run(7)
		assert.is_true(
			#ap.purchases == 0
				and has_echo("autopilot: buy marks failed (no affordable offer)")
				and has_echo("autopilot: quitting (failed: buy marks failed (no affordable offer))"),
			"unaffordable marks store not a failure"
		)
	end)
end)
