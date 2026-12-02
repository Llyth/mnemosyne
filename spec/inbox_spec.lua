local ns = require("spec.helpers.addon")("Protocol", "Digest", "Memory", "Sync", "News", "Outbox", "Inbox")
local Protocol, Inbox = ns.Protocol, ns.Inbox

describe("Inbox", function()
	local now, inbox, memory, guildNews, outbox, dropped, newer, inScope, versions, ownVersion, sync, paused

	local function clock()
		return now
	end

	before_each(function()
		now, dropped, newer, versions, ownVersion, paused = 1000, {}, 0, {}, "1.4.0", false
		inScope = function(name)
			return name ~= "Mallory Knox"
		end
		local settings = { passOn = true }
		memory = ns.Memory.new({}, clock)
		outbox = ns.Outbox.new(clock, function()
			return true
		end)
		guildNews = ns.News.new(clock, function()
			return 0
		end, memory, settings)
		sync = ns.Sync.new({}, clock, memory, settings)
		inbox = Inbox.new({
			clock = clock,
			serverClock = clock,
			memory = memory,
			sync = sync,
			news = guildNews,
			reader = Protocol.newReader(clock),
			outbox = outbox,
			wake = function() end,
			canSend = function()
				return true
			end,
			inScope = function(name)
				return inScope(name)
			end,
			playerName = function()
				return "Hugh Jass"
			end,
			log = {
				isOn = function()
					return false
				end,
				received = function() end,
				dropped = function(sender, reason)
					dropped[#dropped + 1] = (sender or "?") .. " " .. reason
				end,
			},
			onNewer = function()
				newer = newer + 1
			end,
			versions = versions,
			version = function()
				return ownVersion
			end,
			paused = function()
				return paused
			end,
		})
	end)

	-- Whom the outbox sends to, each once, in the order first sent to; when
	-- withKinds, each with what it is sent ("answer", "digest", ...), once each,
	-- the rest of a message sent in chunks left out.
	local function targets(withKinds)
		local sent, seen = {}, {}
		local port = {
			paused = function()
				return false
			end,
			compose = function(job)
				return { text = job.text or job.key, target = job.target, kind = job.kind }
			end,
			send = function(out)
				local target = (out.target or "?") .. (withKinds and " " .. out.kind or "")
				if not seen[target] and not (withKinds and out.kind == "chunk") then
					seen[target] = true
					sent[#sent + 1] = target
				end
				return "sent"
			end,
		}
		repeat
			now = now + 10
		until not outbox:flush(port)
		return sent
	end

	local announce = Protocol.write({ kind = "announcement", nickname = "Tony", revision = 900 })
	local ask = Protocol.write({ kind = "ask" })

	it("learns a peer's announcement first-hand, under the name the server gives", function()
		inbox:receive("Anna Conda", "GUILD", announce)
		assert.equal("Tony", memory:recall("Anna Conda").nickname)
		assert.is_true(memory:recall("Anna Conda").firstHand)
	end)

	it("drops a message from the player or from no one", function()
		inbox:receive("Hugh Jass", "GUILD", announce)
		inbox:receive("", "GUILD", announce)
		assert.is_nil(memory:recall("Hugh Jass"))
		assert.same({}, dropped)
	end)

	it("drops a message from outside the scope, except on the guild's channel", function()
		inbox:receive("Mallory Knox", "WHISPER", announce)
		assert.is_nil(memory:recall("Mallory Knox"))
		assert.same({ "Mallory Knox scope" }, dropped)
		inbox:receive("Mallory Knox", "GUILD", announce)
		assert.equal("Tony", memory:recall("Mallory Knox").nickname)
	end)

	describe("versions", function()
		local version = Protocol.write({ kind = "version", version = "1.4.0" })

		it("keeps the version a peer runs, under the name the server gives", function()
			inbox:receive("Anna Conda", "GUILD", version)
			assert.equal("1.4.0", versions["Anna Conda"])
			assert.is_nil(memory:recall("Anna Conda"))
		end)

		it("whispers its own back, once a session, to a version heard on the guild's or the group's channel", function()
			inbox:receive("Anna Conda", "GUILD", version)
			inbox:receive("Anna Conda", "GUILD", version)
			inbox:receive("Barb Dwyer", "PARTY", version)
			assert.same({ "Anna Conda", "Barb Dwyer" }, targets())
		end)

		it("whispers its own back to a peer once a session, even after the first whisper went", function()
			inbox:receive("Anna Conda", "GUILD", version)
			assert.same({ "Anna Conda" }, targets())
			inbox:receive("Anna Conda", "GUILD", version)
			assert.same({}, targets())
		end)

		it("never whispers back a version that came by whisper, so two peers never loop", function()
			inbox:receive("Anna Conda", "WHISPER", version)
			assert.equal("1.4.0", versions["Anna Conda"])
			assert.same({}, targets())
		end)

		it("never whispers back when it has no version, in a copy the packager did not build", function()
			ownVersion = nil
			inbox:receive("Anna Conda", "GUILD", version)
			assert.equal("1.4.0", versions["Anna Conda"])
			assert.same({}, targets())
		end)

		it("keeps only the release's numbers of a peer's version, and tells only those", function()
			local told = {}
			inbox.onNewer = function(release)
				told[#told + 1] = release
			end
			inbox:receive("Anna Conda", "GUILD", "2:V:9.9.9-mnemo-dl.xyz")
			assert.equal("9.9.9", versions["Anna Conda"])
			assert.same({ "9.9.9" }, told)
		end)

		it(
			"keeps only the release's numbers of a version saved by an earlier copy, and forgets one that is not",
			function()
				local saved =
					{ ["Anna Conda"] = "9.9.9-mnemo-dl.xyz", ["Barb Dwyer"] = "1.4.0", ["Cole Slaw"] = "|cffff0000" }
				Inbox.new({ clock = clock, versions = saved })
				assert.same({ ["Anna Conda"] = "9.9.9", ["Barb Dwyer"] = "1.4.0" }, saved)
			end
		)

		it("drops a version from outside the scope", function()
			inbox:receive("Mallory Knox", "WHISPER", version)
			assert.is_nil(versions["Mallory Knox"])
			assert.same({ "Mallory Knox scope" }, dropped)
		end)
	end)

	it("says once a session that a newer Mnemosyne exists", function()
		local later = (Protocol.VERSION + 1) .. ":Q"
		inbox:receive("Anna Conda", "GUILD", later)
		inbox:receive("Barb Dwyer", "GUILD", later)
		assert.equal(1, newer)
		assert.same({ "Anna Conda newer", "Barb Dwyer newer" }, dropped)
	end)

	describe("a peer's release", function()
		local told

		before_each(function()
			told = {}
			inbox.onNewer = function(version)
				told[#told + 1] = version
			end
		end)

		local function hear(sender, version)
			inbox:receive(sender, "GUILD", Protocol.write({ kind = "version", version = version }))
		end

		it("says once a session that a peer runs a newer release, and which", function()
			hear("Anna Conda", "1.4.1")
			hear("Barb Dwyer", "1.5.0")
			assert.same({ "1.4.1" }, told)
		end)

		it("compares each part as a number, and ignores what follows the patch", function()
			ownVersion = "2.0.0-beta.1"
			hear("Barb Dwyer", "2.0.0")
			assert.same({}, told)
			ownVersion = "1.9.0"
			hear("Anna Conda", "1.10.0")
			assert.same({ "1.10.0" }, told)
		end)

		it("says nothing for the same or an older release, or in a copy without a version", function()
			hear("Anna Conda", "1.4.0")
			hear("Barb Dwyer", "1.3.9")
			hear("Cole Slaw", "0.9.0")
			ownVersion = nil
			hear("Dee Zaster", "9.0.0")
			assert.same({}, told)
		end)
	end)

	it("answers an ask once a minute per sender", function()
		inbox:receive("Anna Conda", "GUILD", ask)
		inbox:receive("Anna Conda", "GUILD", ask)
		assert.same({ "Anna Conda cooldown" }, dropped)
		assert.same({ "Anna Conda" }, targets())
		now = now + Inbox.ANSWER_COOLDOWN
		inbox:receive("Anna Conda", "GUILD", ask)
		assert.same({ "Anna Conda" }, targets())
	end)

	it("takes sync messages by whisper only, and news on the guild's channel only", function()
		inbox:receive("Anna Conda", "GUILD", Protocol.write({ kind = "done" }))
		local news = Protocol.write({ kind = "news", identity = { name = "Barb Dwyer", revision = 900 } })
		inbox:receive("Anna Conda", "WHISPER", news)
		assert.same({ "Anna Conda channel", "Anna Conda channel" }, dropped)
	end)

	it("posts to the guild the identities a sync by whisper brought", function()
		local digest = Protocol.write({ kind = "digest", digest = ns.Memory.new({}, clock):digest() })
		for _, chunk in ipairs(Protocol.newWriter():split(digest)) do
			inbox:receive("Anna Conda", "WHISPER", chunk)
		end
		local identities = Protocol.write({
			kind = "identities",
			identities = { { name = "Barb Dwyer", nickname = "Barb", revision = 900 } },
		})
		inbox:receive("Anna Conda", "WHISPER", identities)
		assert.same({ name = "Barb Dwyer", nickname = "Barb", revision = 900 }, guildNews:due())
	end)

	it("learns guild news second-hand, with the guildmate as source, and drops news it holds already", function()
		local posted =
			Protocol.write({ kind = "news", identity = { name = "Barb Dwyer", nickname = "Barb", revision = 900 } })
		inbox:receive("Anna Conda", "GUILD", posted)
		assert.equal("Barb", memory:recall("Barb Dwyer").nickname)
		assert.equal("Anna Conda", memory:recall("Barb Dwyer").source)
		assert.same({}, dropped)
		inbox:receive("Cole Slaw", "GUILD", posted)
		assert.same({ "Cole Slaw older" }, dropped)
	end)

	it("takes professions and their digest by whisper only, as other sync messages", function()
		local digest = Protocol.write({ kind = "professionDigest", digest = string.rep("0", Protocol.DIGEST_LENGTH) })
		local professions = Protocol.write({
			kind = "professions",
			professions = { { name = "Barb Dwyer", skillLine = 171, revision = 900 } },
		})
		for _, chunk in ipairs(Protocol.newWriter():split(digest)) do
			inbox:receive("Anna Conda", "GUILD", chunk)
		end
		inbox:receive("Anna Conda", "GUILD", professions)
		assert.same({ "Anna Conda channel", "Anna Conda channel" }, dropped)
		inbox:receive("Anna Conda", "WHISPER", professions)
		assert.same({ "Anna Conda channel", "Anna Conda channel" }, dropped)
	end)

	it("takes progress and its digest by whisper only, as other sync messages", function()
		local digest = Protocol.write({ kind = "progressDigest", digest = string.rep("0", Protocol.DIGEST_LENGTH) })
		local progress = Protocol.write({
			kind = "progress",
			progress = { { name = "Barb Dwyer", milestone = 4, revision = 900 } },
		})
		for _, chunk in ipairs(Protocol.newWriter():split(digest)) do
			inbox:receive("Anna Conda", "GUILD", chunk)
		end
		inbox:receive("Anna Conda", "GUILD", progress)
		assert.same({ "Anna Conda channel", "Anna Conda channel" }, dropped)
		inbox:receive("Anna Conda", "WHISPER", progress)
		assert.same({ "Anna Conda channel", "Anna Conda channel" }, dropped)
	end)

	it("syncs with a new group member who is a peer, which asks as it joins", function()
		inbox:loggedIn()
		now = now + Inbox.LOGIN_WINDOW
		inbox:receive("Anna Conda", "PARTY", ask)
		assert.same({ "Anna Conda answer", "Anna Conda digest" }, targets(true))
	end)

	it("does not sync with a group member announcing itself as the group grows", function()
		inbox:loggedIn()
		now = now + Inbox.LOGIN_WINDOW
		inbox:receive("Anna Conda", "RAID", announce)
		assert.same({}, targets())
	end)

	it("lets a group member's sync wait in combat or lockdown", function()
		paused = true
		inbox:receive("Anna Conda", "PARTY", ask)
		assert.same({ "Anna Conda answer" }, targets(true))
		assert.equal(1, sync:waitingCount())
	end)

	it("syncs after login with the first 3 peers answering within a minute", function()
		inbox:loggedIn()
		local answer = Protocol.write({ kind = "answer", nickname = "Tony", revision = 900 })
		local running = ns.Sync.MAX_RUNNING
		ns.Sync.MAX_RUNNING = 10
		for _, peer in ipairs({ "Anna Conda", "Barb Dwyer", "Carrie Oakey", "Dee Zaster" }) do
			inbox:receive(peer, "WHISPER", answer)
		end
		ns.Sync.MAX_RUNNING = running
		assert.same({ "Anna Conda", "Barb Dwyer", "Carrie Oakey" }, targets())
	end)

	it("starts syncs with the peers heard, the most recently heard first", function()
		inbox:receive("Anna Conda", "GUILD", announce)
		now = now + 1
		inbox:receive("Barb Dwyer", "GUILD", announce)
		assert.equal(2, inbox:peerCount())
		assert.equal(2, inbox:syncAll())
		assert.same({ "Barb Dwyer", "Anna Conda" }, targets())
		inbox:forget("Anna Conda")
		assert.equal(1, inbox:peerCount())
	end)

	describe("whispers waiting out combat or lockdown", function()
		local function park(sender, count)
			for i = 1, count do
				inbox:park(sender, "WHISPER", "chunk " .. i)
			end
		end

		it("lets a whisper wait while paused and hands it over once the pause ends", function()
			paused = true
			assert.is_true(inbox:park("Anna Conda", "WHISPER", "hello"))
			assert.is_nil(inbox:unpark())
			assert.equal(1, inbox:parked())
			paused = false
			assert.same({ "Anna Conda", "WHISPER", "hello" }, { inbox:unpark() })
			assert.equal(0, inbox:parked())
			assert.is_nil(inbox:unpark())
		end)

		it("lets only a whisper wait, while paused or while others wait", function()
			assert.is_false(inbox:park("Anna Conda", "WHISPER", "hello"))
			paused = true
			assert.is_false(inbox:park("Anna Conda", "GUILD", "hello"))
			inbox:park("Anna Conda", "WHISPER", "first")
			paused = false
			assert.is_true(inbox:park("Barb Dwyer", "WHISPER", "second"))
			assert.equal("first", select(3, inbox:unpark()))
			assert.equal("second", select(3, inbox:unpark()))
			assert.is_false(inbox:park("Anna Conda", "WHISPER", "third"))
		end)

		it("drops a whisper from outside the scope instead of letting it wait", function()
			paused = true
			assert.is_true(inbox:park("Mallory Knox", "WHISPER", "hello"))
			assert.equal(0, inbox:parked())
			assert.same({ "Mallory Knox scope" }, dropped)
		end)

		it("drops one peer's whispers past its share, and still lets another peer's wait", function()
			paused = true
			park("Mallory Fludd", Inbox.PARK_MAX)
			assert.equal(Inbox.PARK_PER_SENDER, inbox:parked())
			assert.equal(Inbox.PARK_MAX - Inbox.PARK_PER_SENDER, #dropped)
			assert.equal("Mallory Fludd flood", dropped[1])
			inbox:park("Anna Conda", "WHISPER", "chunk")
			assert.equal(Inbox.PARK_PER_SENDER + 1, inbox:parked())
		end)

		it("gives a peer its share back as its whispers are handed over", function()
			paused = true
			park("Anna Conda", Inbox.PARK_PER_SENDER)
			paused = false
			inbox:unpark()
			inbox:park("Anna Conda", "WHISPER", "one more")
			assert.equal(Inbox.PARK_PER_SENDER, inbox:parked())
			assert.same({}, dropped)
		end)

		it("drops any whisper once 1,000 wait", function()
			paused = true
			for i = 1, Inbox.PARK_MAX / Inbox.PARK_PER_SENDER do
				park("Peer " .. i, Inbox.PARK_PER_SENDER)
			end
			assert.equal(Inbox.PARK_MAX, inbox:parked())
			inbox:park("Anna Conda", "WHISPER", "chunk")
			assert.equal(Inbox.PARK_MAX, inbox:parked())
			assert.same({ "Anna Conda paused" }, dropped)
		end)
	end)
end)
