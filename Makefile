LUA_FILES := $(shell find mods tests -name '*.lua' -o -name '*.mod')
LUACHECK ?= ../BetterBots/bin/luacheck
DARKTIDE_SOURCE ?= ../Darktide-Source-Code

.PHONY: check engine-check

# Parse-only check with the game's Lua dialect, luacheck (default: the sibling BetterBots wrapper), the Lua and Python tests, then engine-check.
check:
	@for f in $(LUA_FILES); do luajit -bl "$$f" >/dev/null || exit 1; done
	$(LUACHECK) --config .luacheckrc $(LUA_FILES)
	bash -n tools/autopilot.sh
	luajit tests/autopilot.lua
	python3 -m unittest discover -s tests
	@$(MAKE) --no-print-directory engine-check

# The mods' module paths and hook targets against the decompiled source in DARKTIDE_SOURCE.
engine-check:
	python3 tools/engine_check.py --source $(DARKTIDE_SOURCE)
