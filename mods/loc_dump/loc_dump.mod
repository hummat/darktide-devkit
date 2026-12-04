return {
	run = function()
		if not rawget(_G, "new_mod") then
			error("loc_dump must be lower than Darktide Mod Framework in your mod load order.")
		end

		new_mod("loc_dump", {
			mod_script = "loc_dump/scripts/mods/loc_dump/loc_dump",
			mod_data = "loc_dump/scripts/mods/loc_dump/loc_dump_data",
		})
	end,
	packages = {},
}
