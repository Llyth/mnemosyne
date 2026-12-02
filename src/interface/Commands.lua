-- Commands: the slash commands that read the memory and the debug log
-- (lookup, status, debug, echo, sync, forget, unforget). Part of the Interface
-- adapter (decision 0004): it adds to the commands table of Interface.lua.
local _, ns = ...

local L = ns.L
local Client = ns.Client
local say = ns.say
local commands = ns.commands

local MAX_FOUND = 20 -- lines a lookup prints before it says how many more it found

function commands.lookup(text)
	if text == "" then
		say(L.LOOKUP_EMPTY)
		return
	end
	local found = ns.recognition:search(text)
	if not found[1] then
		say(L.LOOKUP_NONE:format(text))
		return
	end
	for i = 1, math.min(#found, MAX_FOUND) do
		say(ns.recognition:lookupLine(found[i]))
	end
	if #found > MAX_FOUND then
		say(L.LOOKUP_MORE:format(#found - MAX_FOUND))
	end
end

function commands.status()
	for _, line in ipairs(ns.recognition:statusLines(ns.sync:recent(), Client.peerCount())) do
		say(line)
	end
	say(ns.recognition:registrationLine(Client.playerName()))
	if not Client.canSend() then
		say(L.STATUS_CANNOT_SEND)
	end
end

function commands.debug(text)
	if text:lower() == "copy" then
		ns.showDebugLog() -- ReportWindow loads after this file
		return
	end
	say(ns.Debug.toggle() and L.DEBUG_ON or L.DEBUG_OFF)
end

function commands.echo()
	say(Client.toggleEcho() and L.ECHO_ON or L.ECHO_OFF)
end

function commands.sync(text)
	if text:lower() == "reset" then
		ns.sync:resetCooldowns()
		say(L.SYNC_RESET)
		return
	end
	local count = Client.sync()
	say(count > 0 and L.SYNC_STARTED:format(count) or L.SYNC_NONE)
end

-- The forgotten characters, or how to forget one.
local function sayForgotten()
	local names = ns.memory:forgotten()
	say(names[1] and L.FORGOTTEN_LIST:format(table.concat(names, ", ")) or L.FORGOTTEN_NONE)
end

-- The full name held or forgotten that the player typed, else the text as
-- typed when it is a full name ("First Last"); nil after saying so.
local function fullName(text)
	local name = ns.memory:fullName(text) or (text:find(" ", 1, true) and text)
	if not name then
		say(L.FORGET_FULL_NAME)
	end
	return name
end

function commands.forget(text)
	if text == "" then
		sayForgotten()
		return
	end
	local name = fullName(text)
	if not name then
		return
	end
	local forgot, written = ns.memory:forget(name)
	say((forgot and L.FORGOTTEN or L.ALREADY_FORGOTTEN):format(written, written))
	-- Every view that shows: Mnemosyne's window and the Guild & Communities
	-- window can both list the character.
	if forgot then
		ns.Window.refresh()
	end
end

function commands.unforget(text)
	if text == "" then
		sayForgotten()
		return
	end
	local unforgot, written = ns.memory:unforget(text)
	say((unforgot and L.UNFORGOTTEN or L.NOT_FORGOTTEN):format(written))
	if unforgot then
		ns.Window.refresh()
	end
end
