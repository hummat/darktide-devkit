LUA_FILES := $(shell find mods -name '*.lua' -o -name '*.mod')

.PHONY: check

# Parse-only check with the game's Lua dialect, luacheck from the sibling BetterBots checkout, then the Python tests.
check:
	@for f in $(LUA_FILES); do luajit -bl "$$f" >/dev/null || exit 1; done
	../BetterBots/bin/luacheck --config .luacheckrc $(LUA_FILES)
	python3 -m unittest discover -s tests
