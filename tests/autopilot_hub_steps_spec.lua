-- Hub check steps that change the account: buy_cosmetic, contracts, talents, claim_penances and buy_blessing. The
-- mocks are in autopilot_helper.lua.
-- luacheck: globals CLASS HEALTH_ALIVE Vector3 Vector3Box package
describe("autopilot", function()
	local ap = dofile("tests/autopilot_helper.lua")
	local credits_offer, has_echo, count, echo_index, TALENT_TREE, load, run =
		ap.credits_offer, ap.has_echo, ap.count, ap.echo_index, ap.TALENT_TREE, ap.load, ap.run

	-- buy_cosmetic: in the hub the cheapest affordable unowned character cosmetic is bought through the
	-- vendor tab's own purchase and equipped; then the weapon cosmetics option opens, the cheapest
	-- affordable skin that fits an equipped weapon is bought and applied to that weapon, and the
	-- inventory trinket with the lowest gear id goes on the skinned weapon. Each hub arrival echoes the
	-- equipped weapons' skin and trinket.
	it("buy_cosmetic buys and equips a character cosmetic and a weapon skin", function()
		do
			local function cosmetic_offer(state, amount, master, gear_id, slot)
				local offer = credits_offer(state, amount)
				offer.sku = { category = "item_instance" }
				offer.description = { id = master, gearId = gear_id }
				offer.gear = { uuid = gear_id, slots = { slot }, masterDataInstance = { id = master } }
				return offer
			end
			local function to_cosmetics(weapon_offers)
				load("stop_at=hub\nbuy_cosmetic=true\ntimeout_s=2000")
				ap.journey_ready, ap.wallet_amounts.credits, ap.equipping.host = true, 1000, true
				ap.blocked = {
					omnissiah = "loc_narrative_unknown_lock_reason",
					requisitorium = "loc_narrative_unknown_lock_reason",
					commissary = "loc_narrative_unknown_lock_reason",
				}
				ap.equipping.loadout = {
					slot_primary = {
						name = "melee_a",
						gear_id = "gw1",
						weapon_template = "tmpl_melee",
						gear = {
							masterDataInstance = {
								id = "melee_a",
								overrides = { slot_weapon_skin = "skin_old", trinket = "trinket_old" },
							},
						},
					},
					slot_secondary = {
						name = "ranged_a",
						gear_id = "gw2",
						weapon_template = "tmpl_ranged",
						gear = { masterDataInstance = { id = "ranged_a", overrides = {} } },
					},
				}
				ap.scene.offers.character = {
					cosmetic_offer("owned", 50, "c_owned", "go1", "slot_gear_head"),
					cosmetic_offer("active", 300, "c_head", "gc1", "slot_gear_head"),
					cosmetic_offer("active", 100, "c_mine", "gc3", "slot_gear_lowerbody"),
					cosmetic_offer("active", 200, "c_body", "gc2", "slot_gear_upperbody"),
				}
				ap.scene.owned.gc3 = true
				ap.scene.offers.weapon = weapon_offers
				ap.scene.restrictions = {
					skin_other = { "tmpl_x" },
					skin_ranged = { "tmpl_ranged" },
					skin_melee = { "tmpl_melee" },
					skin_dear = { "tmpl_ranged" },
				}
				ap.forge.inventory = {
					gt2 = { name = "trinket_b", gear_id = "gt2", slots = { "slot_trinket_1" } },
					gt1 = { name = "trinket_a", gear_id = "gt1", slots = { "slot_trinket_1" } },
					gx1 = { name = "skin_x", gear_id = "gx1", slots = { "slot_weapon_skin" } },
				}
				ap.views.main_menu_view = true
				run(6)
				ap.views.main_menu_view, ap.game_mode_name, ap.player_unit = false, "hub", {}
				run(60)
			end

			to_cosmetics({
				cosmetic_offer("active", 50, "skin_other", "gs0", "slot_weapon_skin"),
				cosmetic_offer("active", 120, "skin_ranged", "gs1", "slot_weapon_skin"),
				cosmetic_offer("active", 300, "skin_melee", "gs2", "slot_weapon_skin"),
				cosmetic_offer("active", 5000, "skin_dear", "gs3", "slot_weapon_skin"),
			})
			assert.is_true(
				has_echo("autopilot: weapon slot_primary=melee_a skin=skin_old trinket=trinket_old")
					and has_echo("autopilot: weapon slot_secondary=ranged_a skin=none trinket=none"),
				"equipped weapons' skin and trinket not echoed in the hub"
			)
			assert.is_true(
				has_echo("autopilot: cosmetics offers=4 owned=1")
					and has_echo(
						"autopilot: bought cosmetic offer 4 of 4 price=200 credits=1000 master=c_body; items=1"
					)
					and has_echo("autopilot: equipped cosmetic master=c_body in slot_gear_upperbody")
					and #ap.equipping.calls == 1
					and ap.equipping.calls[1].gear_ids.slot_gear_upperbody == "gc2",
				"cheapest affordable unowned character cosmetic not bought and equipped"
			)
			assert.is_true(
				ap.scene.back == 1
					and has_echo("autopilot: weapon cosmetics offers=4 owned=0")
					and has_echo(
						"autopilot: buying weapon skin offer 2 of 4 price=120 credits=800 master=skin_ranged for ranged_a"
					)
					and has_echo("autopilot: applied weapon skin master=skin_ranged on ranged_a"),
				"cheapest affordable fitting weapon skin not bought and applied"
			)
			assert.is_true(
				#ap.scene.applied == 2
					and ap.scene.applied[1] == "skin gw2 gs1"
					and ap.scene.applied[2] == "trinket gw2 gt1 skin=skin_ranged"
					and has_echo("autopilot: applied trinket master=trinket_a on ranged_a (equipped trinket=trinket_a)"),
				"trinket not applied to the skinned weapon"
			)
			assert.is_true(
				#ap.purchases == 2 and #ap.equipping.synced == 3 and ap.wallet_amounts.credits == 680,
				"purchases or profile refreshes wrong"
			)
			assert.is_true(
				count(ap.closed, "cosmetics_vendor_background_view") == 1
					and ap.quits == 1
					and has_echo("autopilot: quitting (hub checks done)"),
				"cosmetics vendor not closed, or the hub run failed"
			)

			-- No skin fits an equipped weapon: the hub run fails after closing the vendor; nothing is applied.
			to_cosmetics({ cosmetic_offer("active", 50, "skin_other", "gs0", "slot_weapon_skin") })
			assert.is_true(
				#ap.scene.applied == 0
					and #ap.purchases == 1
					and count(ap.closed, "cosmetics_vendor_background_view") == 1
					and ap.quits == 1
					and has_echo(
						"autopilot: quitting (failed: buy_cosmetic failed (no affordable unowned weapon skin "
							.. "for the equipped weapons of 1 (credits=800)))"
					),
				"no fitting weapon skin not a hub failure"
			)

			-- Outside the hub there is no vendor: the plan is refused.
			load("stop_at=mission\nbuy_cosmetic=true\ntimeout_s=2000")
			run(1)
			assert.is_true(
				ap.quits == 1
					and has_echo("autopilot: quitting (failed: buy_cosmetic needs stop_at=hub or hub_mission)"),
				"buy_cosmetic accepted outside the hub"
			)
		end
	end)

	-- contracts in the hub: after the wallet step Melk's facility opens as its hub interaction does,
	-- its contracts option is pressed, the tab's contract is logged without ids, then each reroll
	-- takes the first unfulfilled task with the reroll wallet's last transaction and the contract is
	-- logged again. The facility is not visited again among the other facilities.
	local function contract_task(task_type, target, value, reward, fulfilled, id)
		return {
			id = id,
			criteria = { taskType = task_type, count = target, value = value },
			reward = { type = "marks", amount = reward },
			fulfilled = fulfilled,
		}
	end
	local function new_contract(...)
		return {
			tasks = { ... },
			rerollCost = { type = "marks", amount = 20 },
			reward = { type = "marks", amount = 500 },
		}
	end
	local done_task = contract_task("KillMinions", 100, 100, 50, true, "t1")
	local boss_task = contract_task("KillBosses", 2, 0, 60, false, "t3")
	local function run_contracts(plan)
		load("stop_at=hub\ncontracts=true\n" .. plan .. "timeout_s=1000")
		ap.melk.contract = new_contract(done_task, contract_task("CollectPickup", 5, 1, 40, false, "t2"), boss_task)
		ap.melk.refreshed = {
			new_contract(done_task, contract_task("CompleteMissions", 3, 0, 70, false, "t4"), boss_task),
			new_contract(done_task, contract_task("BlockDamage", 500, 0, 30, false, "t5"), boss_task),
		}
		ap.journey_ready = true
		ap.blocked =
			{ omnissiah = "loc_narrative_unknown_lock_reason", commissary = "loc_narrative_unknown_lock_reason" }
	end
	local function run_hub_visit()
		ap.views.main_menu_view = true
		run(6)
		ap.views.main_menu_view, ap.game_mode_name, ap.player_unit, ap.menu_view = false, "hub", {}, nil
		run(40)
	end
	it("contracts logs and rerolls Melk's contract in the hub", function()
		run_contracts("contract_reroll=2\n")
		run_hub_visit()
		assert.is_true(
			has_echo(
				"contracts=true, contract_reroll=2, missions=1, buy_cosmetic=false, board_mission=false, havoc_mission=false, "
					.. "board_circumstance=false, soloplay_mode=normal, kill_enemies=false, side_pickups=false, "
					.. "horde_mission=false, expedition_mission=false, havoc_reward=false, exchange_offers=false)"
			),
			"contracts not parsed"
		)
		assert.is_true(
			ap.opened[1]
				and ap.opened[1].name == "contracts_background_view"
				and ap.opened[1].context.hub_interaction
				and ap.melk.pressed == 1
				and #ap.opened == 3
				and ap.opened[2].name == "credits_vendor_background_view"
				and ap.closed[1] == "contracts_background_view",
			"contracts facility not visited once before the other views"
		)
		assert.is_true(
			table.concat(ap.melk.rerolls, ",") == "char-1 t2 7 20,char-1 t4 7 20",
			"rerolls not of the first unfulfilled task"
		)
		local contract_lines = {
			"autopilot: contract tasks=3 fulfilled=1/3",
			"autopilot: contract task 1: type=KillMinions count=100 value=100 reward=50 marks fulfilled",
			"autopilot: contract task 2: type=CollectPickup count=5 value=1 reward=40 marks",
			"autopilot: contract task 3: type=KillBosses count=2 value=0 reward=60 marks",
			"autopilot: contract reroll 1: ok",
			"autopilot: contract reroll 2: ok",
			"autopilot: contract tasks=3 fulfilled=1/3",
			"autopilot: contract task 2: type=BlockDamage count=500 value=0 reward=30 marks",
		}
		local contract_at = echo_index("autopilot: wallet credits=1000 marks=50 plasteel=7 diamantine=?")
		for _, line in ipairs(contract_lines) do
			local index
			for i = (contract_at or #ap.echoes) + 1, #ap.echoes do
				if ap.echoes[i] == line then
					index = i
					break
				end
			end
			assert.is_truthy(index, "contract line missing or out of order: " .. line)
			contract_at = index
		end
		assert.is_true(
			ap.quits == 1 and has_echo("autopilot: quitting (hub checks done)"),
			"contracts hub run did not pass"
		)
	end)

	-- A reroll the marks do not cover never reaches the backend (the view's insufficient-funds popup);
	-- that and a rejected reroll fail the run after the hub checks, as does a fully fulfilled contract.
	it("fails unaffordable or rejected rerolls and a fulfilled contract", function()
		run_contracts("contract_reroll=1\n")
		ap.wallet_amounts.marks = 10
		run_hub_visit()
		assert.is_true(
			#ap.melk.rerolls == 0
				and has_echo("autopilot: contract reroll 1: failed (marks 10 below the cost 20)")
				and ap.closed[1] == "contracts_background_view"
				and #ap.opened == 3
				and has_echo("autopilot: quitting (failed: contract reroll 1 failed (marks 10 below the cost 20))"),
			"unaffordable reroll not refused"
		)
		run_contracts("contract_reroll=1\n")
		ap.melk.reject = { code = 409 }
		run_hub_visit()
		assert.is_true(
			#ap.melk.rerolls == 1 and has_echo("autopilot: quitting (failed: contract reroll 1 failed (409))"),
			"rejected reroll not a failure"
		)
		run_contracts("contract_reroll=1\n")
		ap.melk.contract = new_contract(done_task)
		run_hub_visit()
		assert.is_true(
			has_echo("autopilot: contract tasks=1 fulfilled=1/1")
				and has_echo("autopilot: quitting (failed: contract reroll 1 failed (no unfulfilled task))"),
			"reroll without an unfulfilled task not a failure"
		)
	end)

	-- A contracts tab that never shows a contract, and a blocked facility, fail the run.
	it("fails without a contract or with a blocked facility", function()
		run_contracts("")
		ap.melk.contract = nil
		run_hub_visit()
		assert.is_true(
			has_echo("autopilot: contract failed (no contract after 10 s)")
				and has_echo("autopilot: quitting (failed: contract failed (no contract after 10 s))"),
			"missing contract not a failure"
		)
		run_contracts("")
		ap.blocked.requisitorium = "loc_narrative_unknown_lock_reason"
		run_hub_visit()
		assert.is_true(
			ap.melk.pressed == 0
				and ap.opened[1].name == "credits_vendor_background_view"
				and has_echo("autopilot: quitting (failed: contract failed (contracts_background_view blocked))"),
			"blocked contracts facility not a failure"
		)

		for plan, refusal in pairs({
			["contracts=true"] = "contracts needs stop_at=hub or hub_mission",
			["contract_reroll=1\nstop_at=hub"] = "contract_reroll needs contracts",
		}) do
			load(plan .. "\ntimeout_s=1000")
			ap.views.main_menu_view = true
			run(1)
			assert.is_true(
				ap.quits == 1 and has_echo("autopilot: quitting (failed: " .. refusal .. ")"),
				"contracts plan not refused: " .. refusal
			)
		end
	end)

	-- talents with stop_at=hub: after the purchase step the builder takes, in layout order, the first
	-- node it allows until no point is left or no node is allowed, never a start node, a node whose
	-- exclusive group is taken or one whose ability slot conflicts with a taken node; the save has to
	-- reach the profile.
	local function run_talents(points, nodes)
		load("stop_at=hub\ntalents=true\ntimeout_s=1000")
		ap.sage.points, ap.sage.nodes = points, nodes or {}
		ap.journey_ready = true
	end
	-- A node's selection as the game keeps it in the builder and the profile.
	local function taken(tier)
		return { tier = tier or 1, choice = 0 }
	end
	it("talents takes the allowed nodes in layout order and saves them", function()
		run_talents(4)
		run_hub_visit()
		assert.is_true(
			table.concat(ap.sage.pressed, ",") == "d,a,c",
			"talent nodes not taken in layout order within the rules"
		)
		local talent_save = ap.sage.saves[1]
		assert.is_true(
			#ap.sage.saves == 1
				and talent_save.character_id == "char-1"
				and talent_save.info.layout == require(TALENT_TREE)
				and talent_save.specialization == nil
				and talent_save.info.node_tiers.d.tier == 1
				and talent_save.info.node_tiers.a.tier == 1
				and talent_save.info.node_tiers.c.tier == 1
				and not talent_save.info.node_tiers.e
				and not talent_save.info.node_tiers.b,
			"talents not saved as chosen"
		)
		assert.is_true(
			echo_index("autopilot: talents before points=0/4 nodes=0")
				and echo_index("autopilot: talents saved points=3/4 nodes=3 added=3")
				and has_echo("autopilot: quitting (hub checks done)"),
			"talents hub run did not pass"
		)
		run_talents(2, { a = taken() })
		run_hub_visit()
		assert.is_true(
			table.concat(ap.sage.pressed, ",") == "d"
				and has_echo("autopilot: talents before points=1/2 nodes=1")
				and has_echo("autopilot: talents saved points=2/2 nodes=2 added=1"),
			"talents not added to the profile's"
		)
	end)

	-- The game raises a taken node's tier in its selection table, and the synced profile holds new
	-- tables: a second point on a two-tier node and the profile check compare tier and choice.
	it("talents compares node selections by tier and choice", function()
		local c = require(TALENT_TREE).nodes[6]
		c.max_points = 2
		finally(function()
			c.max_points = 1
		end)
		run_talents(4)
		run_hub_visit()
		assert.is_true(
			table.concat(ap.sage.pressed, ",") == "d,a,c,c"
				and ap.sage.saves[1].info.node_tiers.c.tier == 2
				and has_echo("autopilot: talents saved points=4/4 nodes=3 added=4")
				and has_echo("autopilot: quitting (hub checks done)"),
			"a second tier on a node or the profile's equal selections not accepted"
		)
	end)

	-- Nothing to spend, a refused press or selection, a rejected save and a save the profile never
	-- shows fail the run after the hub checks.
	it("fails talents that cannot be spent or saved", function()
		for _, case in ipairs({
			{ 1, { a = taken() }, nil, "no points left, spent 1 of 1" },
			{ 5, { d = taken(), a = taken(), c = taken() }, nil, "no node allowed with 2 points left" },
			{ 4, {}, "refuse", "view refused talent_d" },
			{ 4, {}, "invalid", "view refused the selection" },
			{ 4, {}, "save_error", "save failed (500)" },
			{
				4,
				{},
				"no_sync",
				"profile shows nodes=0 after 10 s, saved nodes=3 points=3; saved->shown d:1->0, a:1->0, c:1->0",
			},
		}) do
			run_talents(case[1], case[2])
			if case[3] then
				ap.sage[case[3]] = case[3] == "save_error" and { code = 500 } or true
			end
			run_hub_visit()
			run(20) -- the profile wait takes 10 s before the facility views
			local saves = (case[3] == "save_error" or case[3] == "no_sync") and 1 or 0
			assert.is_true(
				#ap.sage.saves == saves
					and has_echo("autopilot: talents failed (" .. case[4] .. ")")
					and has_echo("autopilot: quitting (failed: talents failed (" .. case[4] .. "))"),
				"talents not failed: " .. case[4]
			)
		end
		load("talents=true\ntimeout_s=1000")
		ap.views.main_menu_view = true
		run(1)
		assert.is_true(
			ap.quits == 1 and has_echo("autopilot: quitting (failed: talents needs stop_at=hub or hub_mission)"),
			"talents outside the hub not refused"
		)
	end)

	-- A profile that shows other selections than the save names each differing node in layout order:
	-- another tier, a node it lacks and one the save did not take.
	it("talents names the nodes the profile shows differently", function()
		run_talents(4)
		ap.sage.shown = { d = taken(), a = taken(2), b = taken() }
		run_hub_visit()
		run(20)
		assert.is_true(
			has_echo(
				"autopilot: talents failed (profile shows nodes=3 after 10 s, saved nodes=3 points=3; "
					.. "saved->shown a:1->2, b:0->1, c:1->0)"
			),
			"talents mismatch does not name the differing nodes"
		)
	end)

	-- claim_penances with stop_at=hub: after the talents, every penance the backend lists a bundle for
	-- is claimed, its known item rewards become gear, then the track tiers past the last rewarded one
	-- that the experience reaches, in order (backend tier numbers from 0; tier 0 is claimed here).
	local function run_penances(plan)
		load("stop_at=hub\nclaim_penances=true\ntimeout_s=1000\n" .. (plan or ""))
		ap.journey_ready = true
	end
	it("claim_penances claims bundles and reached track tiers", function()
		run_penances("talents=true")
		ap.sage.points = 4
		ap.penance.ids, ap.penance.state = { "p1", "p_unknown" }, { xpTracked = 250, rewarded = 0 }
		run_hub_visit()
		assert.is_true(
			table.concat(ap.penance.claims, ",") == "bundle_p1,bundle_p_unknown,tier 1"
				and table.concat(ap.penance.gear, ",") == "item_p1=gear_p1,tier_item=gear_tier_1",
			"wrong penances claimed"
		)
		local penances_logged = echo_index("autopilot: penances claimable=2 track_tiers=1")
		assert.is_true(
			echo_index("autopilot: talents saved points=3/4 nodes=3 added=3") < penances_logged
				and penances_logged < echo_index("autopilot: penance claimed p1 items=1")
				and echo_index("autopilot: penance claimed p_unknown items=0") < echo_index(
					"autopilot: penance track tier 1 claimed items=tier_item"
				)
				and not has_echo("autopilot: penance track no tier reachable")
				and has_echo("autopilot: quitting (hub checks done)"),
			"penance claims not logged after the talents"
		)
	end)

	-- The view caps the track's points at 100 per tier: with two tiers 1000 experience shows as 200
	-- points, so the second tier's xpLimit of 350 is not reached. Without a state nothing is claimable.
	it("claim_penances caps track points per tier", function()
		run_penances()
		ap.penance.limits, ap.penance.state = { 100, 350 }, { xpTracked = 1000, rewarded = -1 }
		run_hub_visit()
		assert.is_true(
			table.concat(ap.penance.claims, ",") == "tier 0"
				and has_echo("autopilot: penances claimable=0 track_tiers=1"),
			"track tiers not claimed as the view allows"
		)
		-- With nothing claimable the log says why: the next tier and the experience it needs, every tier
		-- claimed, or no state.
		for _, case in ipairs({
			{ { xpTracked = 99, rewarded = -1 }, "xp=99, tier 0 needs 100" },
			{ { xpTracked = 400, rewarded = 3 }, "xp=400, all 4 tiers claimed" },
			{ false, "no track state xp" },
		}) do
			run_penances()
			ap.penance.state = case[1] or nil
			run_hub_visit()
			assert.is_true(
				#ap.penance.claims == 0
					and has_echo("autopilot: penances claimable=0 track_tiers=0")
					and has_echo("autopilot: penance track no tier reachable (" .. case[2] .. ")")
					and has_echo("autopilot: quitting (hub checks done)"),
				"nothing to claim not a pass: " .. case[2]
			)
		end
	end)

	-- A failed fetch, a missing track state and a rejected or empty claim stop the claims and fail
	-- the run after the hub checks.
	it("claim_penances fails on failed fetches and claims", function()
		for _, case in ipairs({
			{ "fetch", "fetch failed (503)", "" },
			{ "state", "no penance track state", "" },
			{ "p1", "penance p1: 409", "bundle_p1" },
			{ "p1", "penance p1 returned no rewards", "bundle_p1", "empty" },
			{ 1, "track tier 1: 500", "bundle_p1,bundle_p2,tier 1" },
			{ 1, "track tier 1 returned no rewards", "bundle_p1,bundle_p2,tier 1", "empty" },
		}) do
			run_penances()
			ap.penance.ids, ap.penance.state = { "p1", "p2" }, { xpTracked = 400, rewarded = 0 }
			if case[1] == "state" then
				ap.penance.state = "missing"
			else
				ap.penance.fail[case[1]] = case[4] or "reject"
			end
			run_hub_visit()
			assert.is_true(
				table.concat(ap.penance.claims, ",") == case[3]
					and has_echo("autopilot: penances claim failed (" .. case[2] .. ")")
					and has_echo("autopilot: quitting (failed: penances claim failed (" .. case[2] .. "))"),
				"penance claim failure not a failure: " .. case[2]
			)
		end
		load("claim_penances=true\ntimeout_s=1000")
		ap.views.main_menu_view = true
		run(1)
		assert.is_true(
			ap.quits == 1 and has_echo("autopilot: quitting (failed: claim_penances needs stop_at=hub or hub_mission)"),
			"claim_penances outside the hub not refused"
		)
	end)

	-- buy_blessing with stop_at=hub: after the wallet echo the masteries are claimed and read again;
	-- the first unlocked mastery by pattern id with points gets the blessing rank that costs the
	-- fewest points, of the blessings with a master item, past the highest bought rank.
	local LOCKED = "loc_narrative_unknown_lock_reason"
	local function run_blessing(masteries, claim, refuse)
		load("stop_at=hub\nbuy_blessing=true\ntimeout_s=1000")
		ap.shop.masteries, ap.shop.claim, ap.shop.refuse = masteries, claim or {}, refuse
		ap.journey_ready = true
		ap.blocked = { omnissiah = LOCKED, requisitorium = LOCKED, commissary = LOCKED }
		run_hub_visit()
	end
	local function blessing_masteries()
		local traits = {
			{ trait_name = "unknown", trait_status = { "unseen", "unseen", "unseen", "unseen" } },
			{ trait_name = "bless_a", trait_status = { "seen", "unseen", "unseen", "unseen" } },
			{ trait_name = "bless_b", trait_status = { "invalid", "unseen", "unseen", "unseen" } },
			{ trait_name = "bless_c", trait_status = { "unseen", "unseen", "unseen", "unseen" } },
			{ trait_name = "bless_d", trait_status = { "invalid", "seen", "seen", "seen" } },
			unlocked_rank = 2,
		}
		return {
			w1_p1 = { points = 9, locked = true, traits = {} },
			w3_p1 = { points = 0, traits = traits },
			w4_p1 = { points = 5, traits = {} },
		}
	end
	it("buy_blessing buys the cheapest blessing rank", function()
		run_blessing(blessing_masteries(), { w3_p1 = 3 })
		assert.is_true(
			has_echo("buy_blessing=true, talents=false, " .. "claim_penances=false, contracts=false"),
			"buy_blessing not parsed"
		)
		assert.is_true(
			table.concat(ap.shop.calls, ",")
				== "get_all_masteries_by_archetype veteran,check_and_claim_all_masteries_levels,"
					.. "get_all_masteries_by_archetype veteran,purchase_traits w3_p1 1 bless_c 1 4,get_mastery_by_pattern w3_p1",
			"blessing not bought as the mastery view does: " .. table.concat(ap.shop.calls, ",")
		)
		local bought_at = echo_index("autopilot: blessing bought pattern=w3_p1 trait=bless_c rank=1 points=3->2")
		assert.is_true(
			bought_at
				and bought_at > echo_index("autopilot: wallet credits=1000 marks=50 plasteel=7 diamantine=?")
				and ap.quits == 1
				and has_echo("autopilot: quitting (hub checks done)"),
			"blessing hub run did not pass"
		)
	end)

	-- Without points (after the claim), or with the purchase refused, the run fails.
	it("buy_blessing fails without points or on a refused purchase", function()
		run_blessing({ w1_p1 = { points = 9, locked = true, traits = {} }, w3_p1 = { points = 0, traits = {} } })
		assert.is_true(
			#ap.shop.calls == 3
				and has_echo("autopilot: buy blessing failed (no mastery with available points)")
				and has_echo("autopilot: quitting (failed: buy blessing failed (no mastery with available points))"),
			"no mastery with points not a failure"
		)
		run_blessing(blessing_masteries(), { w3_p1 = 3 }, true)
		assert.is_true(
			has_echo("autopilot: quitting (failed: buy blessing failed (purchase of bless_c rank 1 refused))"),
			"refused blessing purchase not a failure"
		)

		for plan, refusal in pairs({
			["buy_blessing=true"] = "buy_blessing needs stop_at=hub or hub_mission",
			["buy_blessing=true\nstop_at=mission"] = "buy_blessing needs stop_at=hub or hub_mission",
		}) do
			load(plan .. "\ntimeout_s=1000")
			ap.views.main_menu_view = true
			run(1)
			assert.is_true(
				ap.quits == 1 and has_echo("autopilot: quitting (failed: " .. refusal .. ")"),
				"buy_blessing plan not refused: " .. refusal
			)
		end
	end)
end)
