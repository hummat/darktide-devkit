-- The game's managers (Managers.*) as the autopilot calls them, over the mocks' state in ap
-- (tests/autopilot_helper.lua).
-- luacheck: globals CLASS HEALTH_ALIVE Vector3 Vector3Box package
return function(ap)
	local settled, TALENT_TREE = ap.settled, ap.TALENT_TREE
	-- claim_penances: the penance track the account's state is in.
	local PENANCE_TRACK = "dec942ce-b6ba-439c-95e2-022c5d71394d"
	-- A crafting operation: records its arguments and answers with the next crafted item, or rejects
	-- when the test lists it in forge.reject.
	local function crafting_operation(method)
		return function(_, ...)
			ap.forge.calls[#ap.forge.calls + 1] = { method, ... }
			if ap.forge.reject[method] then
				return settled(false, ap.forge.reject[method])
			end
			return settled(true, { items = { table.remove(ap.forge.results, 1) } })
		end
	end
	_G.Managers = {
		time = {
			delta_time = function(_, timer)
				return timer == "gameplay" and 1 or nil
			end,
			time = function(_, timer)
				return timer == "gameplay" and 0 or nil
			end,
		},
		-- SaveManager.queue_save save_manager.lua:69: counted.
		save = {
			queue_save = function()
				ap.scene.saves = (ap.scene.saves or 0) + 1
			end,
		},
		ui = {
			_ui_constant_elements = {
				element = function(_, name)
					return ap.scene[name]
				end,
			},
			view_active = function(_, name)
				return ap.views[name] == true
			end,
			active_popups = function()
				return ap.scene.popups
			end,
			view_instance = function(_, name)
				if ap.views[name] and ap.scene.ui[name] ~= nil then
					return ap.scene.ui[name]
				end
				if name == "main_menu_view" then
					return ap.menu_view
				end
				if name == "class_selection_view" then
					return ap.class_view
				end
				if name == "character_appearance_view" then
					return ap.appearance_view
				end
				if name == "contracts_background_view" and ap.views[name] then
					return ap.melk.background
				end
				if name == "contracts_view" and ap.views[name] then
					return { _contract_data = ap.melk.contract }
				end
				if name == "cosmetics_vendor_background_view" and ap.views[name] then
					return ap.scene.vendor
				end
				if name == "cosmetics_vendor_view" and ap.views[name] then
					return ap.scene.tab
				end
				if name == "mission_board_view" and ap.views[name] then
					return ap.scene.board
				end
				if name == "havoc_background_view" and ap.views[name] then
					return ap.scene.havoc
				end
				return name == "title_view"
						and { _parent = {
							state = function()
								return ap.title_state
							end,
						} }
					or nil
			end,
			open_view = function(_, name, _, _, _, _, context)
				ap.opened[#ap.opened + 1] = { name = name, context = context }
				ap.views[name] = ap.vendor_activates
				return true
			end,
			close_view = function(_, name)
				ap.closed[#ap.closed + 1] = name
				ap.views[name] = false
			end,
		},
		event = {
			trigger = function(_, name, ...)
				ap.events[#ap.events + 1] = name
				ap.event_args[#ap.events] = { ... }
			end,
		},
		player = {
			local_player = function()
				return {
					player_unit = ap.player_unit,
					profile = function()
						return {
							current_level = ap.scene.level or 12,
							archetype = { name = "veteran", talent_layout_file_path = TALENT_TREE },
							loadout = ap.equipping.loadout,
							talent_points = ap.sage.points,
							selected_nodes = ap.sage.nodes,
						}
					end,
					character_id = function()
						return "char-1"
					end,
					peer_id = function()
						return "peer-1"
					end,
					local_player_id = function()
						return 1
					end,
				}
			end,
			players = function()
				local players = {
					{
						player_unit = ap.player_unit,
						is_human_controlled = function()
							return true
						end,
						unit_is_alive = function()
							return ap.player_unit ~= nil
						end,
					},
				}
				for _, bot in ipairs(ap.bots) do
					players[#players + 1] = bot
				end
				return players
			end,
		},
		state = {
			cinematic = {
				is_playing = function()
					return false
				end,
			},
			game_mode = {
				game_mode = function()
					return ap.scene.mode
				end,
				game_mode_name = function()
					return ap.game_mode_name
				end,
				-- GameModeManager.complete_game_mode(reason): counted, the reason kept.
				complete_game_mode = function(_, reason)
					ap.completions = ap.completions + 1
					ap.scene.completion_reason = reason
				end,
				-- GameModeManager.fail_game_mode(reason): counted, the reason kept.
				fail_game_mode = function(_, reason)
					ap.failures = ap.failures + 1
					ap.scene.failure_reason = reason
				end,
				end_conditions_met = function()
					return ap.end_conditions
				end,
				end_conditions_met_outcome = function()
					return ap.end_conditions and ap.outcome or nil
				end,
			},
			extension = {
				system = function(_, name)
					if name == "interactee_system" then
						return {
							unit_to_extension_map = function()
								return ap.scene.interactees
							end,
						}
					elseif name == "mission_objective_zone_system" then
						return {
							current_active_zone = function()
								return ap.scene.zone
							end,
						}
					elseif name == "mission_objective_system" then
						return ap.objective_system
					elseif name == "side_system" then
						-- SideSystem.side_by_unit and Side.relation_units (side_system.lua:228-246, side.lua:281-283):
						-- the player's side has scene.enemies as its enemy units.
						local side = {
							relation_units = function(_, relation)
								return relation == "enemy" and ap.scene.enemies or {}
							end,
						}
						return { side_by_unit = { [ap.player_unit] = side } }
					end
					return name == "pickup_system" and ap.pickup_system or nil
				end,
			},
			nav_mesh = {
				nav_world = function()
					return "nav_world"
				end,
			},
		},
		backend = {
			interfaces = {
				characters = {
					fetch = function()
						if ap.roster.error then
							return settled(false, ap.roster.error)
						end
						return settled(true, ap.roster.characters)
					end,
				},
				player_rewards = {
					get_penance_rewards_by_source = function()
						if ap.penance.fail.fetch then
							return settled(false, { code = 503 })
						end
						local rewards = {}
						for i, id in ipairs(ap.penance.ids) do
							rewards[i] = {
								penance_id = id,
								reward_bundle = { id = "bundle_" .. id, sourceInfo = { sourceIdentifier = id } },
							}
						end
						return settled(true, rewards)
					end,
					claim_bundle_reward = function(_, bundle_id)
						local id = bundle_id:gsub("^bundle_", "")
						ap.penance.claims[#ap.penance.claims + 1] = bundle_id
						if ap.penance.fail[id] == "reject" then
							return settled(false, { code = 409 })
						end
						if ap.penance.fail[id] == "empty" then
							return settled(true, { body = {} })
						end
						return settled(true, {
							body = {
								rewards = {
									{ type = "track-xp", xp = 10 },
									{
										type = "item",
										id = id == "p_unknown" and "unknown" or "item_" .. id,
										gearId = "gear_" .. id,
									},
								},
							},
						})
					end,
				},
				tracks = {
					get_track_state = function(_, track_id)
						return settled(
							true,
							track_id == PENANCE_TRACK and ap.penance.state ~= "missing" and { state = ap.penance.state }
								or nil
						)
					end,
					claim_track_tier = function(_, track_id, tier)
						ap.penance.claims[#ap.penance.claims + 1] = track_id == PENANCE_TRACK and "tier " .. tier
							or "other track"
						if ap.penance.fail[tier] == "reject" then
							return settled(false, { code = 500 })
						end
						if ap.penance.fail[tier] == "empty" then
							return settled(true, { body = {} })
						end
						return settled(true, {
							body = {
								rewards = { { type = "item", id = "tier_item", gearId = "gear_tier_" .. tier } },
							},
						})
					end,
				},
			},
		},
		multiplayer_session = {
			leave = function(_, reason)
				ap.leaves[#ap.leaves + 1] = reason
			end,
			boot_singleplayer_session = function()
				ap.mechanism_calls[#ap.mechanism_calls + 1] = "boot"
			end,
		},
		data_service = {
			penance_track = {
				get_track = function(_, track_id)
					local tiers = {}
					for i, limit in ipairs(ap.penance.limits) do
						tiers[i] = { xpLimit = limit, rewards = {} }
					end
					return settled(true, track_id == PENANCE_TRACK and { tiers = tiers } or nil)
				end,
			},
			account = {
				set_selected_character_id = function(_, character_id)
					ap.writes[#ap.writes + 1] = character_id
					return ap.selection_promise
				end,
				has_completed_onboarding = function()
					return true
				end,
			},
			store = {
				combined_wallets = function()
					if ap.wallet_error then
						return settled(false, ap.wallet_error)
					end
					return settled(true, {
						by_type = function(_, wallet_type)
							local amount = ap.wallet_amounts[wallet_type]
							return amount
								and { balance = { type = wallet_type, amount = amount }, lastTransactionId = 7 }
						end,
					})
				end,
				get_credits_store = function()
					return settled(true, { offers = ap.offers })
				end,
				get_credits_goods_store = function()
					return settled(true, { offers = ap.armoury_offers })
				end,
				get_marks_store_temporary = function()
					return settled(true, { offers = ap.melk.marks_offers })
				end,
				purchase_item = function(_, offer)
					ap.purchases[#ap.purchases + 1] = offer
					if ap.purchase_promise then
						return ap.purchase_promise
					end
					local price = offer.price.amount
					ap.wallet_amounts[price.type] = ap.wallet_amounts[price.type] - price.amount
					return settled(true, { items = { offer.gear or {} } })
				end,
			},
			contracts = {
				reroll_task = function(_, character_id, task_id, last_transaction_id, reroll_cost)
					ap.melk.rerolls[#ap.melk.rerolls + 1] =
						table.concat({ character_id, task_id, last_transaction_id, reroll_cost.amount }, " ")
					if ap.melk.reject then
						return settled(false, ap.melk.reject)
					end
					return settled(true, table.remove(ap.melk.refreshed, 1))
				end,
			},
			gear = {
				fetch_gear = function()
					return settled(true, { g1 = {}, g2 = {} })
				end,
				fetch_inventory = function(_, character_id, slots, item_types)
					ap.forge.calls[#ap.forge.calls + 1] = { "fetch_inventory", character_id, slots, item_types }
					return settled(true, ap.forge.inventory)
				end,
			},
			crafting = {
				upgrade_weapon_rarity = crafting_operation("upgrade_weapon_rarity"),
				upgrade_gadget_rarity = crafting_operation("upgrade_gadget_rarity"),
				add_weapon_expertise = crafting_operation("add_weapon_expertise"),
				replace_perk_in_weapon = crafting_operation("replace_perk_in_weapon"),
				replace_trait_in_weapon = crafting_operation("replace_trait_in_weapon"),
				get_item_crafting_metadata = function(_, master_id)
					ap.forge.calls[#ap.forge.calls + 1] = { "get_item_crafting_metadata", master_id }
					return settled(true, { perks = ap.forge.perks[master_id] })
				end,
				trait_sticker_book = function(_, trait_category)
					ap.forge.calls[#ap.forge.calls + 1] = { "trait_sticker_book", trait_category }
					return settled(true, ap.forge.sticker_books[trait_category])
				end,
				get_sacrifice_mastery_costs = function()
					return { minimumRarity = 1, minimumExpertiseLevel = 10 }
				end,
				-- Like the service, a rejected extraction answers with no gear ids.
				extract_weapon_mastery = function(_, pattern, gear_ids)
					ap.forge.calls[#ap.forge.calls + 1] = { "extract_weapon_mastery", pattern, gear_ids }
					if ap.forge.reject.extract_weapon_mastery then
						return settled(true, { amount = 0, gear_ids = {} })
					end
					ap.forge.masteries[pattern].current_xp = ap.forge.masteries[pattern].current_xp + 150
					return settled(true, { amount = 150, gear_ids = gear_ids })
				end,
			},
			mastery = {
				get_mastery_by_pattern = function(_, pattern)
					ap.forge.calls[#ap.forge.calls + 1] = { "get_mastery_by_pattern", pattern }
					if ap.shop.masteries[pattern] then
						ap.shop.calls[#ap.shop.calls + 1] = "get_mastery_by_pattern " .. pattern
						return settled(true, ap.shop.masteries[pattern])
					end
					local mastery_data = ap.forge.masteries[pattern] or {}
					return settled(true, {
						current_xp = mastery_data.current_xp,
						perk_rank = mastery_data.perk_rank,
						expertise_cap = mastery_data.expertise_cap,
						max_expertise_cap = mastery_data.max_expertise_cap,
					})
				end,
				get_all_masteries_by_archetype = function(_, archetype_name)
					ap.shop.calls[#ap.shop.calls + 1] = "get_all_masteries_by_archetype " .. archetype_name
					return settled(true, ap.shop.masteries)
				end,
				check_and_claim_all_masteries_levels = function(_, masteries_data)
					ap.shop.calls[#ap.shop.calls + 1] = "check_and_claim_all_masteries_levels"
					for pattern, points in pairs(ap.shop.claim) do
						masteries_data[pattern].points = masteries_data[pattern].points + points
					end
					ap.shop.claim = {}
					return settled(true, {})
				end,
				purchase_traits = function(_, pattern, traits_data)
					local op = traits_data[1]
					ap.shop.calls[#ap.shop.calls + 1] = string.format(
						"purchase_traits %s %d %s %d %d",
						pattern,
						#traits_data,
						op.trait_name,
						op.rarity,
						op.index
					)
					if ap.shop.refuse then
						return settled(true, { op })
					end
					local mastery_data = ap.shop.masteries[pattern]
					mastery_data.traits[op.index].trait_status[op.rarity] = "seen"
					mastery_data.points = mastery_data.points - ap.shop.costs[op.rarity]
					return settled(true, {})
				end,
			},
			talents = {
				set_talents_v2 = function(_, _, character_id, talent_info, specialization_talent_info)
					ap.sage.saves[#ap.sage.saves + 1] =
						{ character_id = character_id, info = talent_info, specialization = specialization_talent_info }
					if ap.sage.save_error then
						return settled(false, ap.sage.save_error)
					end
					-- The synced profile unpacks the saved string into new selection tables
					-- (talent_layout_parser.lua:58-113, profile_utils.lua:39-48).
					if ap.sage.shown then
						ap.sage.nodes = ap.sage.shown
					elseif not ap.sage.no_sync then
						ap.sage.nodes = {}
						for name, selection in pairs(talent_info.node_tiers) do
							ap.sage.nodes[name] = { tier = selection.tier, choice = selection.choice }
						end
					end
					return settled(true, {})
				end,
			},
			profiles = {
				equip_items_in_slots = function(_, character_id, gear_ids, names)
					ap.equipping.calls[#ap.equipping.calls + 1] =
						{ character_id = character_id, gear_ids = gear_ids, names = names }
					return ap.equipping.promise or settled(true, {})
				end,
			},
			mission_board = {
				has_cached_progression_data = function()
					return ap.journey_ready
				end,
				get_block_reason = function(_, kind, key)
					ap.block_queries[#ap.block_queries + 1] = kind .. ":" .. key
					return ap.blocked[key]
				end,
			},
		},
		connection = {
			is_host = function()
				return ap.equipping.host
			end,
			is_client = function()
				return false
			end,
		},
		profile_synchronization = {
			synchronizer_host = function()
				return {
					profile_changed = function(_, peer_id, local_player_id)
						ap.equipping.synced[#ap.equipping.synced + 1] = peer_id .. ":" .. local_player_id
					end,
				}
			end,
		},
		mechanism = {
			change_mechanism = function(_, name)
				ap.mechanism_calls[#ap.mechanism_calls + 1] = "change_mechanism " .. name
			end,
			trigger_event = function(_, event)
				ap.mechanism_calls[#ap.mechanism_calls + 1] = "trigger_event " .. event
			end,
			wanted_transition = function()
				return "StateLoading", {}
			end,
		},
	}
end
