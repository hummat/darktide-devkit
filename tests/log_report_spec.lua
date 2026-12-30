-- log_report.lua over real log files: what a player pastes after a crash and a restart.
local LogReport = dofile("lua/log_report.lua")

local CRASHED = [[
10:00:01.000 [Lua] INFO [Uncategorized] [MyMod] loaded
10:00:02.000 [Lua] INFO [Uncategorized] [MyMod] save write failed (open failed)
10:00:03.000 [Lua] INFO [Uncategorized] [OtherMod] request failed
10:00:04.000 <<Crash>>Access violation (0xc0000005)
    in C:\Users\Jane Doe\AppData\x.dll

The crash occurred in module ''.
<</Crash>>
<<crashify-property>>steam_id = 0110000102023157<</crashify-property>>
]]
local RUNNING = [[
11:00:01.000 [Lua] INFO [Uncategorized] [MyMod] GET /data/11111111-2222-4333-8444-555555555555 denied
11:00:02.000 [Lua] INFO [Uncategorized] [MyMod] GET /social denied
11:00:03.000 [Lua] INFO [Uncategorized] [MyMod] GET /social denied
11:00:04.000 [Lua] INFO [Uncategorized] [MyMod] GET /track?errorOnEmpty=1 served
]]

describe("log report", function()
	local dir, copied, logged, saved

	before_each(function()
		dir = os.tmpname()
		os.remove(dir)
		assert(os.execute("mkdir " .. dir))
		copied, logged = nil, {}
		-- busted runs a spec in its own environment; the module reads the real globals.
		saved = { Application = _G.Application, Clipboard = _G.Clipboard, Mods = _G.Mods }
		_G.Mods = { lua = { io = io, os = os } }
		_G.Clipboard = {
			put = function(text)
				copied = text
				return true
			end,
		}
	end)

	after_each(function()
		os.execute("rm -r " .. dir)
		_G.Application, _G.Clipboard, _G.Mods = saved.Application, saved.Clipboard, saved.Mods
	end)

	local function start(name, text)
		local path = dir .. "/" .. name
		local file = assert(io.open(path, "wb"))
		file:write(text)
		file:close()
		_G.Application = {
			get_filelog_local = function()
				return path
			end,
		}
		return LogReport.new({
			name = "MyMod",
			tags = { "[MyMod]" },
			versions = { "MyMod 1.0", "Darktide 1.14.3" },
			state_path = dir .. "/last_log",
		})
	end

	it("copies this session's problems and the crash before it, without ids or names", function()
		start("crashed.log", CRASHED)
		start("running.log", RUNNING)
		local report = start("running.log", RUNNING) -- A hot reload keeps the crashed session.
		local mod = {
			get_name = function()
				return "MyMod"
			end,
			error = function(_, message, ...)
				logged[#logged + 1] = message:format(...)
			end,
		}
		report:watch(mod)
		mod:error("hook %s broke", "update")
		report:record("[MyMod] GET /social denied") -- Already in the file.

		assert.is_true((report:share()))
		assert.are.same({ "hook update broke" }, logged)
		assert.are.equal(
			[[
MyMod 1.0, Darktide 1.14.3

This session:
11:00:01.000 [Lua] INFO [Uncategorized] [MyMod] GET /data/<id> denied
11:00:02.000 [Lua] INFO [Uncategorized] [MyMod] GET /social denied (x2)
[MOD][MyMod][ERROR] hook update broke

Previous session:
10:00:02.000 [Lua] INFO [Uncategorized] [MyMod] save write failed (open failed)
10:00:04.000 <<Crash>>Access violation (0xc0000005)
    in C:\Users\<name>\AppData\x.dll
The crash occurred in module ''.
<</Crash>>
]],
			copied
		)
	end)

	it("keeps a native crash whole, from its address to the end of the Lua stack", function()
		-- As long as the longest crash seen in a real log: 7 crash, 24 callstack and 24 Lua stack lines.
		local crash = { "10:00:04.000 <<Crash>>Access violation (0xc0000005)" }
		for i = 1, 5 do
			crash[#crash + 1] = "    crash detail " .. i
		end
		crash[#crash + 1] = "<</Crash>>"
		crash[#crash + 1] = "<<Callstack>>"
		for i = 1, 22 do
			crash[#crash + 1] = ("0x00006ffffa3f0000:0x%016x "):format(i)
		end
		crash[#crash + 1] = "<</Callstack>>"
		crash[#crash + 1] = "<<Lua Stack>>  [0] =[C]: in function get_occluded_points"
		for i = 1, 22 do
			crash[#crash + 1] = "  [" .. i .. "] @scripts/file.lua:" .. i
		end
		crash[#crash + 1] = "<</Lua Stack>>"
		local text = table.concat(crash, "\n")

		start("crashed.log", text .. "\n")
		assert.is_true((start("running.log", RUNNING):share()))
		assert.are.equal(text .. "\n", copied:match("Previous session:\n(.*)$"))
	end)

	it("opens the log folder on Windows but not under Proton, where the window would keep the game running", function()
		local opened = {}
		_G.Mods.lua.os = {
			execute = function(command)
				opened[#opened + 1] = command
			end,
		}
		for _, user in ipairs({ "Jane Doe", "steamuser" }) do
			_G.Application = {
				get_filelog_local = function()
					return "C:\\Users\\" .. user .. "\\console_logs\\console-1.log"
				end,
			}
			local report = LogReport.new({ name = "MyMod", tags = { "[MyMod]" }, versions = { "MyMod 1.0" } })
			local _, message = report:share()
			assert.is_true(message:find("console-1.log in C:\\Users\\" .. user .. "\\console_logs", 1, true) ~= nil)
		end
		assert.are.same({ 'start "" "C:\\Users\\Jane Doe\\console_logs"' }, opened)
	end)
end)
