return {
	run = function()
		fassert(rawget(_G, "new_mod"), "`Autopilot` encountered an error loading the Darktide Mod Framework.")

		new_mod("autopilot", {
			mod_script = "autopilot/scripts/mods/autopilot/autopilot",
			mod_data = "autopilot/scripts/mods/autopilot/autopilot_data",
			mod_localization = "autopilot/scripts/mods/autopilot/autopilot_localization",
		})
	end,
	packages = {},
}
