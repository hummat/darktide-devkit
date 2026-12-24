std = "lua51+luajit"
max_line_length = 120

read_globals = {
	"APPLICATION_SETTINGS",
	"Application",
	"BUILD_IDENTIFIER",
	"Clipboard",
	"HEALTH_ALIVE",
	"LOCAL_CONTENT_REVISION",
	"Localize",
	"Managers",
	"Mods",
	"ScriptUnit",
	"Unit",
	"Vector3",
	"Vector3Box",
	"fassert",
	"get_mod",
	"new_mod",
}

-- lookup_trait_item shadows the master_item_id() helper with a local id; harmless.
files["mods/build_dump/scripts/mods/build_dump/build_dump.lua"] = { ignore = { "431" } }

files["tests/log_report_spec.lua"] = { std = "+busted" }

-- The autopilot tests install the engine and DMF mocks as globals.
files["tests/autopilot_*.lua"] = {
	std = "+busted",
	globals = { "Application", "Managers", "Mods", "ScriptUnit", "Unit", "get_mod" },
}
