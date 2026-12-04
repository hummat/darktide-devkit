std = "lua51+luajit"
max_line_length = 160

read_globals = {
	"APPLICATION_SETTINGS",
	"Application",
	"BUILD_IDENTIFIER",
	"LOCAL_CONTENT_REVISION",
	"Localize",
	"Managers",
	"Mods",
	"ScriptUnit",
	"Unit",
	"fassert",
	"get_mod",
	"new_mod",
}

-- lookup_trait_item shadows the master_item_id() helper with a local id; harmless.
files["mods/build_dump/scripts/mods/build_dump/build_dump.lua"] = { ignore = { "431" } }

-- The autopilot test installs the engine and DMF mocks as globals.
files["tests/autopilot.lua"] = {
	globals = { "Application", "Managers", "Mods", "ScriptUnit", "Unit", "get_mod" },
}
