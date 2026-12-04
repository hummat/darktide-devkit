LUA_FILES := $(shell find mods tests -name '*.lua' -o -name '*.mod')

.PHONY: check

# Parse-only check with the game's Lua dialect, luacheck from the sibling BetterBots checkout, then the Lua and Python tests.
check:
	@for f in $(LUA_FILES); do luajit -bl "$$f" >/dev/null || exit 1; done
	../BetterBots/bin/luacheck --config .luacheckrc $(LUA_FILES)
	bash -n tools/autopilot.sh
	luajit tests/autopilot.lua
	python3 -m unittest discover -s tests
