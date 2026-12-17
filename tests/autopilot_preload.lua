-- The game modules the autopilot requires, as package.preload entries over the mocks' state in ap
-- (tests/autopilot_helper.lua). Each entry answers like the game file its comment cites.
-- luacheck: globals CLASS HEALTH_ALIVE Vector3 Vector3Box package
return function(ap)
	local settled = ap.settled
	package.preload["scripts/utilities/main_path_queries"] = function()
		return {
			is_main_path_registered = function()
				return true
			end,
			total_path_distance = function()
				return ap.path_total
			end,
			position_from_distance = function(distance)
				return { x = distance, y = 0, z = ap.scene.path_z }
			end,
		}
	end
	-- The local player's unit moves to where it is teleported.
	package.preload["scripts/utilities/player_movement"] = function()
		return {
			teleport = function(player, position)
				if player.bot then
					ap.bot_teleports[#ap.bot_teleports + 1] = position
				else
					ap.teleports[#ap.teleports + 1] = position.x
					ap.scene.heights[#ap.scene.heights + 1] = position.z
					player.player_unit.x, player.player_unit.y, player.player_unit.z =
						position.x, position.y, position.z
				end
			end,
		}
	end
	-- No nav mesh: position_on_mesh gives the position as it is, in a new table.
	package.preload["scripts/utilities/nav_queries"] = function()
		return {
			position_on_mesh = function(_, position)
				return { x = position.x, y = position.y, z = position.z }
			end,
		}
	end
	-- The settings the decode solve reads (minigame_settings.lua:6, companion_servo_skull_settings.lua:31-38).
	package.preload["scripts/settings/minigame/minigame_settings"] = function()
		return { game_states = { complete = "complete" } }
	end
	package.preload["scripts/settings/companion/companion_servo_skull_settings"] = function()
		return { hacking_minigame_duration = { balance = 45, decode_symbols = 15, default = 15 } }
	end
	package.preload["scripts/utilities/component"] = function()
		return {
			event = function(_, event)
				ap.scene.used[#ap.scene.used + 1] = event
			end,
		}
	end
	-- Attack.execute takes its arguments as name/value pairs (attack.lua:45-84) and answers the damage
	-- and the attack result (:446), "died" for a kill; the death manager then removes the minion's
	-- health extension, and its HEALTH_ALIVE entry, before the next second (minion_death_manager.lua:
	-- 203-243, health_system.lua:53-58). A unit in scene.tough survives.
	package.preload["scripts/utilities/attack/attack"] = function()
		return {
			execute = function(unit, profile, ...)
				local args = {}
				for i = 1, select("#", ...), 2 do
					local name, value = select(i, ...)
					args[name] = value
				end
				ap.kills[#ap.kills + 1] = { unit = unit, profile = profile, kind = (...), args = args }
				if ap.scene.tough[unit] then
					return 0, "damaged"
				end
				HEALTH_ALIVE[unit] = nil
				return 1, "died"
			end,
		}
	end
	-- Breed.is_minion breed.lua:46-48.
	package.preload["scripts/utilities/breed"] = function()
		return {
			is_minion = function(breed)
				return breed and breed.breed_type == "minion"
			end,
		}
	end
	-- PlayerUnitStatus disabled and assist-only states (player_unit_status.lua:9-39).
	package.preload["scripts/utilities/attack/player_unit_status"] = function()
		local disabled = { pounced = true, netted = true, knocked_down = true, dead = true }
		local assist_only = { netted = true, knocked_down = true }
		return {
			is_disabled = function(component)
				return disabled[component.state_name]
			end,
			requires_allied_interaction_help = function(component)
				return assist_only[component.state_name]
			end,
		}
	end
	package.preload["scripts/settings/damage/damage_profile_templates"] = function()
		return { default = "default_profile" }
	end
	-- Material pickups register their type and size like register_material_collected
	-- (pickup_system.lua:1084-1096); small_clip is a pickup the collection must leave alone.
	package.preload["scripts/settings/pickup/pickups"] = function()
		local by_name = {
			small_clip = {
				on_pickup_func = function()
					ap.picked_by[#ap.picked_by + 1] = "small_clip"
				end,
			},
		}
		for name, material in pairs({
			small_metal = "plasteel/small",
			large_metal = "plasteel/large",
			small_platinum = "diamantine/small",
			large_platinum = "diamantine/large",
		}) do
			local material_type, size = material:match("(%a+)/(%a+)")
			by_name[name] = {
				on_pickup_func = function(_, interactor_unit)
					ap.picked_by[#ap.picked_by + 1] = interactor_unit
					local sizes = ap.pickup_system.collected[material_type] or {}
					ap.pickup_system.collected[material_type] = sizes
					sizes[size] = (sizes[size] or 0) + 1
				end,
			}
		end
		-- Side mission pickups add to their objective's progression (grimoire_pickup.lua:15-27).
		for _, name in ipairs({ "grimoire", "tome" }) do
			by_name[name] = {
				group = "side_mission_collect",
				on_pickup_func = function(unit, interactor_unit)
					ap.scene.side_picked[#ap.scene.side_picked + 1] = { name = name, unit = unit, by = interactor_unit }
				end,
			}
		end
		return { by_name = by_name }
	end
	package.preload["scripts/settings/player/player_progression_unlocks"] = function()
		return {
			contracts = "requisitorium",
			cosmetics_vendor = "commissary",
			crafting = "omnissiah",
			credits_vendor = "armoury",
			havoc_missions = 30,
		}
	end
	-- get_item: a master item named after its id, with the test's weapon_template_restriction;
	-- get_item_instance: an inventory item of the gear (master_items.lua:306), whose trinket the test
	-- keeps in the gear's overrides.
	package.preload["scripts/backend/master_items"] = function()
		return {
			get_item = function(id)
				return id ~= "unknown" and { name = id, weapon_template_restriction = ap.scene.restrictions[id] } or nil
			end,
			item_exists = function(id)
				return id ~= "unknown"
			end,
			get_item_instance = function(gear, gear_id)
				return {
					name = gear.masterDataInstance.id,
					gear_id = gear_id,
					gear = gear,
					slots = gear.slots,
					weapon_template = gear.weapon_template,
				}
			end,
		}
	end
	-- Veteran unlocks: w1 at level 1, w3 at 3, w4 at 4, w20 at 20 (the test operative is level 12).
	package.preload["scripts/settings/weapon_unlock/weapon_unlock_settings"] = function()
		local veteran = {}
		for level = 1, 20 do
			veteran[level] = {}
		end
		veteran[1], veteran[3], veteran[4], veteran[20] = { "w1" }, { "w3" }, { "w4" }, { "w20" }
		return { veteran = veteran }
	end
	-- equip_weapon_skin/equip_weapon_trinket answer like GearService.attach_item_as_override
	-- (gear_service.lua:376-391): { item = gear } with the override set.
	package.preload["scripts/utilities/items"] = function()
		local function attached(weapon, key, value)
			local overrides = {}
			for name, old in pairs(weapon.gear and weapon.gear.masterDataInstance.overrides or {}) do
				overrides[name] = old
			end
			overrides[key] = value
			return settled(true, {
				item = {
					masterDataInstance = { id = weapon.name, overrides = overrides },
					weapon_template = weapon.weapon_template,
				},
			})
		end
		return {
			get_expertise_multiplier = function()
				return 10
			end,
			expertise_level = function(item)
				return tostring(item.expertise or 0), item.expertise ~= nil
			end,
			trait_category = function(item)
				return item.trait_category
			end,
			register_reward = function(id, gear_id)
				ap.penance.gear[#ap.penance.gear + 1] = id .. "=" .. gear_id
			end,
			register_track_reward = function(reward)
				ap.penance.gear[#ap.penance.gear + 1] = reward.id .. "=" .. reward.gearId
			end,
			equip_weapon_skin = function(weapon, skin)
				ap.scene.applied[#ap.scene.applied + 1] = "skin " .. weapon.gear_id .. " " .. skin.gear_id
				return attached(weapon, "slot_weapon_skin", skin.name)
			end,
			equip_weapon_trinket = function(weapon, trinket)
				local overrides = weapon.gear and weapon.gear.masterDataInstance.overrides or {}
				ap.scene.applied[#ap.scene.applied + 1] = string.format(
					"trinket %s %s skin=%s",
					weapon.gear_id,
					trinket.gear_id,
					tostring(overrides.slot_weapon_skin)
				)
				return attached(weapon, "trinket", trinket.name)
			end,
			get_current_equipped_trinket = function(item)
				local gear = item.gear
				return gear and gear.masterDataInstance.overrides and gear.masterDataInstance.overrides.trinket
			end,
		}
	end
	package.preload["scripts/utilities/mastery"] = function()
		return {
			get_max_perk_rarity_unlocked_level = function(mastery_data)
				return mastery_data.perk_rank
			end,
			get_current_expertise_cap = function(mastery_data)
				return mastery_data.expertise_cap
			end,
			get_max_expertise_cap = function(mastery_data)
				return mastery_data.max_expertise_cap
			end,
			get_available_points = function(mastery_data)
				return mastery_data.points
			end,
			get_trait_cost = function(rarity)
				return ap.shop.costs[rarity]
			end,
			get_max_blessing_rarity_unlocked_level_by_points_spent = function(traits)
				return traits.unlocked_rank
			end,
			is_mastery_unlocked = function(mastery_data)
				return not mastery_data.locked
			end,
		}
	end
	package.preload["scripts/settings/item/rank_settings"] = function()
		return { max_trait_rank = 4, max_perk_rank = 4 }
	end
	-- Recipes whose can_craft refuses the candidates the test lists in forge.refuse (by perk or
	-- blessing name, or "item") and whose costs name the recipe. validation_function offers the
	-- expertise and blessing recipes for weapons only (crafting_mechanicus_settings.lua:207-209,319-321;
	-- the others for any craftable item, :75-77,424-426); replace_perk's is_valid_item wants perks (:427-432).
	package.preload["scripts/settings/item/crafting_mechanicus_settings"] = function()
		local recipes = {}
		local weapons_only = { upgrade_expertise = true, replace_trait = true }
		for _, name in ipairs({ "upgrade_item", "upgrade_expertise", "replace_perk", "replace_trait" }) do
			recipes[name] = {
				validation_function = function(item)
					return not weapons_only[name]
						or item.item_type == "WEAPON_MELEE"
						or item.item_type == "WEAPON_RANGED"
				end,
				can_craft = function(ingredients, context)
					ap.forge.checks[#ap.forge.checks + 1] =
						{ recipe = name, ingredients = ingredients, context = context }
					local candidate = context
						and (
							context.perk_items and context.perk_items[1]
							or context.trait_items and context.trait_items[1]
						)
					local refusal = ap.forge.refuse[candidate and candidate.name or "item"]
					return not refusal, refusal
				end,
				get_costs = function()
					return { name .. "-costs" }
				end,
			}
		end
		recipes.replace_perk.is_valid_item = function(item)
			local valid = item.perks and #item.perks > 0
			return valid, not valid and "loc_crafting_error_no_perks" or ""
		end
		return { recipes = recipes }
	end
	-- talents: a class tree like the archetype layouts (layouts/*_tree.lua: a start node with cost 0,
	-- nodes of cost 1 and max_points 1, parents, requirements.exclusive_group, ability nodes with a
	-- target_slot), in this layout order: start s, d and e on the same ability slot, a and b in one
	-- exclusive group, c below a.
	local TALENT_TREE = ap.TALENT_TREE
	local function talent_node(name, node_type, parents, group, slot)
		return {
			widget_name = name,
			type = node_type,
			talent = "talent_" .. name,
			cost = node_type == "start" and 0 or 1,
			max_points = 1,
			parents = parents,
			target_slot = slot,
			requirements = { exclusive_group = group },
		}
	end
	package.preload[TALENT_TREE] = function()
		return {
			version = 1,
			nodes = {
				talent_node("s", "start", {}),
				talent_node("d", "ability", { "s" }, nil, "slot_x"),
				talent_node("e", "ability", { "s" }, nil, "slot_x"),
				talent_node("a", "default", { "s" }, "g1"),
				talent_node("b", "default", { "s" }, "g1"),
				talent_node("c", "default", { "a" }),
			},
		}
	end
	-- The talent builder's node rules in short (node_builder_view_base.lua:187-202,899-1062;
	-- talent_builder_view.lua:1378-1387,1495-1519): points from profile.talent_points, a node is available
	-- when the points cover it, no other node of its exclusive group is taken and a parent is the start
	-- or taken; two nodes on one ability slot conflict. A node's selection is a { tier, choice } table
	-- that a press raises in place (node_builder_view_base.lua:1025-1037,1076-1100).
	package.preload["scripts/ui/views/talent_builder_view/talent_builder_view"] = function()
		local View = { NODE_STATUS = { locked = "locked", available = "available" } }
		View.__index = View
		function View:_node_by_name(name)
			for _, node in ipairs(self._active_layout.nodes) do
				if node.widget_name == name then
					return node
				end
			end
		end
		function View:_max_layout_points()
			return self._preview_player:profile().talent_points
		end
		function View:_node_points_spent()
			local spent = 0
			for _, node in ipairs(self._active_layout.nodes) do
				local selection = self._node_widget_tiers[node.widget_name]
				spent = spent + (selection and selection.tier or 0) * node.cost
			end
			return spent
		end
		function View:_points_available()
			return self:_max_layout_points() - self:_node_points_spent()
		end
		function View:_node_tiers_by_widget(widget)
			local selection = self._node_widget_tiers[widget.name]
			return selection and selection.tier or 0, widget.content.node_data.max_points
		end
		function View:_node_availability_status(node)
			local tiers, group = self._node_widget_tiers, node.requirements.exclusive_group
			for _, other in ipairs(self._active_layout.nodes) do
				if
					group
					and other ~= node
					and other.requirements.exclusive_group == group
					and tiers[other.widget_name]
				then
					return "locked"
				end
			end
			if self:_points_available() >= node.cost then
				for _, parent in ipairs(node.parents) do
					if self:_node_by_name(parent).type == "start" or tiers[parent] then
						return "available"
					end
				end
			end
			return "locked"
		end
		function View._has_conflicting_abilities(_, widget, other)
			local slot = widget.content.node_data.target_slot
			return widget.name ~= other.name and slot ~= nil and slot == other.content.node_data.target_slot
		end
		function View:_on_node_widget_left_pressed(widget)
			if ap.sage.refuse then
				return
			end
			ap.sage.pressed[#ap.sage.pressed + 1] = widget.name
			local tiers = self._node_widget_tiers
			tiers[widget.name] = tiers[widget.name] or { tier = 0 }
			tiers[widget.name].tier = tiers[widget.name].tier + 1
			tiers[widget.name].choice = 0
		end
		return View
	end
	package.preload["scripts/ui/views/talent_builder_view/utilities/talent_layout_parser"] = function()
		return {
			-- Copies the layout's selections (talent_layout_parser.lua:176-193, table.clone_instance).
			filter_layout_talents = function(profile, _, selected_nodes, out)
				out = out or {}
				for _, node in ipairs(require(profile.archetype.talent_layout_file_path).nodes) do
					local selection = selected_nodes[node.widget_name]
					out[node.widget_name] = selection and { tier = selection.tier, choice = selection.choice }
				end
				return out
			end,
			validate_talent_layouts = function() end,
			is_talent_selection_valid = function()
				return not ap.sage.invalid
			end,
			node_points_spent = function(layout, selected_nodes)
				local spent = 0
				for _, node in ipairs(layout.nodes) do
					local selection = selected_nodes[node.widget_name]
					spent = spent + (selection and selection.tier or 0) * node.cost
				end
				return spent
			end,
		}
	end
	package.preload["scripts/utilities/profile_utils"] = function()
		return {
			get_active_profile_preset_id = function()
				return nil
			end,
		}
	end
	-- DLCUtils.is_archetype_available (dlc_utils.lua:50-75): resolves { archetype, available }, rejects
	-- { archetype, error }.
	package.preload["scripts/utilities/dlc_utils"] = function()
		return {
			is_archetype_available = function(archetype)
				if ap.dlc.error then
					return settled(false, { archetype = archetype, error = ap.dlc.error })
				end
				return settled(true, { archetype = archetype, available = not ap.dlc.unowned[archetype.name] })
			end,
		}
	end
end
