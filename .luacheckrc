std = "lua51+luajit"
max_line_length = 160

read_globals = {
	"APPLICATION_SETTINGS",
	"BUILD_IDENTIFIER",
	"LOCAL_CONTENT_REVISION",
	"Localize",
	"Managers",
	"Mods",
	"fassert",
	"get_mod",
	"new_mod",
}

-- lookup_trait_item shadows the master_item_id() helper with a local id; harmless.
files["mods/build_dump/scripts/mods/build_dump/build_dump.lua"] = { ignore = { "431" } }
