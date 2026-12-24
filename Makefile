MOD_FILES := $(shell find mods lua -name '*.lua' -o -name '*.mod')
LUA_FILES := $(shell find mods lua tests -name '*.lua')
SH_FILES := tools/autopilot.sh
LUACHECK ?= luacheck
# busted on LuaJIT, the game's Lua: Arch's lua51-busted, else a busted on PATH (CI installs it for LuaJIT).
BUSTED_LUAJIT := $(firstword $(wildcard /usr/lib/luarocks/rocks-5.1/busted/*/bin/busted))
BUSTED ?= $(if $(BUSTED_LUAJIT),luajit $(BUSTED_LUAJIT),busted)
DARKTIDE_SOURCE ?= ../Darktide-Source-Code

.PHONY: format format-check lint lsp-check type test check check-ci engine-check

format:
	stylua $(LUA_FILES)
	uv run ruff format .

format-check:
	stylua --check $(LUA_FILES)
	uv run ruff format --check .

# The mods parse as LuaJIT, the game's Lua, before luacheck, ruff and shellcheck.
lint:
	@for f in $(MOD_FILES); do luajit -e "assert(loadfile('$$f'))" || exit 1; done
	$(LUACHECK) $(LUA_FILES)
	uv run ruff check .
	shellcheck $(SH_FILES)

lsp-check:
	@mkdir -p build/luals-log
	lua-language-server --configpath=.luarc.json --check=. --check_format=pretty --logpath=build/luals-log

type:
	uv run pyright

test:
	$(BUSTED)
	uv run pytest

check: format lint lsp-check type test engine-check

check-ci: format-check lint lsp-check type test engine-check

# The mods' module paths and hook targets against the decompiled source in DARKTIDE_SOURCE.
engine-check:
	python3 tools/engine_check.py --source $(DARKTIDE_SOURCE)
