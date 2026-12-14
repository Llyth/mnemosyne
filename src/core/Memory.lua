-- Memory: every identity the character played holds, keyed by the
-- character's full name as the server gives it ("First Last", decision 0003).
-- Pure: it takes its saved table and the clock (the server time) as arguments
-- (decision 0004).
--
-- The rules of decision 0001 live here: a first-hand identity always wins;
-- among second-hand copies the later revision wins; the same revision with
-- different nicknames is disputed and hidden until the character speaks;
-- unregistering and anonymous are revisions without a nickname; at most
-- 20,000 second-hand identities are kept (the oldest heard with a nickname
-- dropped first, a removal only once no nickname is left) and
-- at most 1,000 changes (new, later, removed or disputed) accepted from one
-- peer a day, and 5,000 more it vouches it heard first-hand in the last day.
-- Staleness too (decision 0003): an identity keeps its
-- character's GUID once seen in the game (see) or passed on with it, and goes
-- stale, hidden until its full name speaks first-hand, when the name shows up
-- with another GUID. A forgotten character's second-hand copies are refused
-- (only the player's choice, nobody is told). What peers say about this
-- account's own characters is held as anyone's (decision 0001), the GUID a
-- peer passed on included; only the game showing one of them with the GUID
-- Self knows tells its name is yours (ownSeen).
local _, ns = ...

local Digest, Protocol = ns.Digest, ns.Protocol

local Memory = {}
Memory.__index = Memory
ns.Memory = Memory

Memory.MAX_SECOND_HAND = 20000
Memory.MAX_CHANGES_PER_PEER = 1000
-- Changes a peer vouches it heard first-hand in the last day, taken from it a
-- day besides its 1,000 (decision 0001).
Memory.MAX_VOUCHED_PER_PEER = 5000

local DAY = 24 * 60 * 60
-- A loaded identity's place in the drop queue, as one number: when it was
-- heard times this, plus the order met (at most 2^21 identities; exact in a
-- Lua number until the year 2106).
local QUEUE_KEYS = 2 ^ 21
-- How old, at most, a vouched change may be (its revision) to count as vouched;
-- one ahead of the clock never does: no real change is.
Memory.VOUCHED_WINDOW = DAY

-- Latin letters with accents, by code point ranges, and the letters they fold
-- to for a search: Latin-1 Supplement and Latin Extended-A, both cases.
local FOLDS = {
	{ 0xC0, 0xC5, "a" },
	{ 0xC6, 0xC6, "ae" },
	{ 0xC7, 0xC7, "c" },
	{ 0xC8, 0xCB, "e" },
	{ 0xCC, 0xCF, "i" },
	{ 0xD0, 0xD0, "d" },
	{ 0xD1, 0xD1, "n" },
	{ 0xD2, 0xD6, "o" },
	{ 0xD8, 0xD8, "o" },
	{ 0xD9, 0xDC, "u" },
	{ 0xDD, 0xDD, "y" },
	{ 0xDF, 0xDF, "ss" },
	{ 0xE0, 0xE5, "a" },
	{ 0xE6, 0xE6, "ae" },
	{ 0xE7, 0xE7, "c" },
	{ 0xE8, 0xEB, "e" },
	{ 0xEC, 0xEF, "i" },
	{ 0xF0, 0xF0, "d" },
	{ 0xF1, 0xF1, "n" },
	{ 0xF2, 0xF6, "o" },
	{ 0xF8, 0xF8, "o" },
	{ 0xF9, 0xFC, "u" },
	{ 0xFD, 0xFD, "y" },
	{ 0xFF, 0xFF, "y" },
	{ 0x100, 0x105, "a" },
	{ 0x106, 0x10D, "c" },
	{ 0x10E, 0x111, "d" },
	{ 0x112, 0x11B, "e" },
	{ 0x11C, 0x123, "g" },
	{ 0x124, 0x127, "h" },
	{ 0x128, 0x131, "i" },
	{ 0x132, 0x133, "ij" },
	{ 0x134, 0x135, "j" },
	{ 0x136, 0x138, "k" },
	{ 0x139, 0x142, "l" },
	{ 0x143, 0x14B, "n" },
	{ 0x14C, 0x151, "o" },
	{ 0x152, 0x153, "oe" },
	{ 0x154, 0x159, "r" },
	{ 0x15A, 0x161, "s" },
	{ 0x162, 0x167, "t" },
	{ 0x168, 0x173, "u" },
	{ 0x174, 0x175, "w" },
	{ 0x176, 0x178, "y" },
	{ 0x179, 0x17E, "z" },
	{ 0x17F, 0x17F, "s" },
}

-- The two-byte UTF-8 sequence of each folded letter, and its plain letters.
local FOLDED = {}
for _, range in ipairs(FOLDS) do
	for codePoint = range[1], range[2] do
		FOLDED[string.char(0xC0 + math.floor(codePoint / 64), 0x80 + codePoint % 64)] = range[3]
	end
end

-- Text as a search compares it: lower case and without accents. Other
-- alphabets are compared as they are.
local function fold(text)
	return (text:gsub("[\192-\223][\128-\191]", FOLDED):lower())
end
Memory.fold = fold -- for sorting by name elsewhere (Catalog)

-- A name as the server writes it: each word's first letter upper case, the
-- rest lower case.
-- shortcut: upper and lower only change ASCII letters, so an accented or
-- non-Latin first letter typed in lower case is kept as typed; fold the UTF-8
-- case too if players forget such names typed so.
local function asWritten(name)
	return (name:gsub("(%S)(%S*)", function(first, rest)
		return first:upper() .. rest:lower()
	end))
end

-- Whether a character's name or nickname contains the folded text.
local function matches(wanted, name, nickname)
	return fold(name):find(wanted, 1, true) or (nickname and fold(nickname):find(wanted, 1, true))
end

-- Text as a search compares it (fold), remembered for the session: a search
-- through the whole memory then folds each name and nickname once.
-- shortcut: never emptied, so it also holds nicknames since replaced; about
-- 4 MB for 20,000 identities. Empty it when the panel closes if memory matters.
local function cachedFold(self, text)
	local value = self.folds[text]
	if not value then
		value = fold(text)
		self.folds[text] = value
	end
	return value
end

-- Whether the folded text is in a character's name or nickname, as matches.
local function contains(self, wanted, name, nickname)
	return cachedFold(self, name):find(wanted, 1, true)
		or (nickname and cachedFold(self, nickname):find(wanted, 1, true))
end

-- Whether a character (name, nickname) comes before a listed one ({ name,
-- nickname }): by nickname, ignoring case and accents (as folded by foldOf),
-- then by name; a character without a nickname (forgotten) after the rest.
local function precedes(foldOf, name, nickname, other)
	local mine, theirs = nickname and foldOf(nickname), other.nickname and foldOf(other.nickname)
	if mine ~= theirs then
		if not mine or not theirs then
			return mine ~= nil
		end
		return mine < theirs
	end
	return name < other.name
end

-- The order Memory:list sorts in, for a table.sort of { name, nickname }.
function Memory.byNickname(a, b)
	return precedes(fold, a.name, a.nickname, b)
end

-- Whether a character's name or nickname contains the text, ignoring case and
-- accents, as Memory:list matches.
function Memory.matches(text, name, nickname)
	return matches(fold(text), name, nickname) ~= nil
end

-- Adds (sign 1) or takes out (sign -1) an identity's hash, with its revision
-- and nickname, in the sum of its bucket for the digest. A disputed identity
-- is left out. A stale one is not, so peers still holding the same old copy
-- match; nor is the GUID hashed, or peers that know it and peers that do not
-- would never match: neither changes a sum.
local function sum(self, name, known, sign, bucket)
	if known and not known.disputed then
		local hashed = Digest.hash(name .. "\n" .. known.revision .. "\n" .. (known.nickname or ""))
		if sign > 0 then
			self.sums:addIn(bucket or Digest.bucket(name), hashed)
		else
			self.sums:remove(name, hashed)
		end
	end
end

-- Adds (or with held false, takes out) a name in the index of full names by
-- folded text. Two names rarely fold the same: then the index holds both, as
-- a set.
local function index(self, name, held)
	local key = fold(name)
	local indexed = self.byFolded[key]
	if held then
		if indexed == nil then
			self.byFolded[key] = name
		elseif type(indexed) == "table" then
			indexed[name] = true
		elseif indexed ~= name then
			self.byFolded[key] = { [indexed] = true, [name] = true }
		end
	elseif indexed == name then
		self.byFolded[key] = nil
	elseif type(indexed) == "table" then
		indexed[name] = nil
		local only = next(indexed)
		if next(indexed, only) == nil then
			self.byFolded[key] = only
		end
	end
end

-- Stores an identity (or nil to drop it), keeping the digest's sums, the
-- names of its bucket and, once built, the index of full names in step.
-- Takes a name out of its drop queue (queue), if it is in one.
local function unqueue(self, name)
	local ends = self.queued[name]
	if not ends then
		return
	end
	local previous, following = self.previous[name], self.following[name]
	if previous then
		self.following[previous] = following
	else
		ends.oldest = following
	end
	if following then
		self.previous[following] = previous
	else
		ends.newest = previous
	end
	self.queued[name], self.previous[name], self.following[name] = nil, nil, nil
end

local function store(self, name, known)
	local before = self.identities[name]
	unqueue(self, name) -- whatever replaces it was heard later, or is first-hand
	sum(self, name, before, -1)
	self.identities[name] = known
	sum(self, name, known, 1)
	self.names[Digest.bucket(name)][name] = known and true or nil
	if self.byFolded and (before == nil) ~= (known == nil) then
		index(self, name, known ~= nil)
	end
end

-- Queues the second-hand identity just stored for a name to be dropped after
-- the ones heard before it: a drop queue is a list linked by name, oldest
-- first, which store takes a name out of when its identity is replaced or
-- dropped. Removals have a queue of their own, dropped only once no nickname
-- is left (dropOldest). Each step costs the same however long the queue.
local function queue(self, name)
	local ends = self.identities[name].nickname and self.nicknames or self.removals
	self.queued[name] = ends
	self.previous[name] = ends.newest
	if ends.newest then
		self.following[ends.newest] = name
	else
		ends.oldest = name
	end
	ends.newest = name
end

-- One of this account's characters is seen with its GUID (Self:ownsGuid: the
-- game showing it there tells the name is that character's now, decision
-- 0003; never by name alone, nor asked with a GUID a peer passed on). A
-- second-hand copy of it is stale no more: it never speaks first-hand to its
-- own account, so stale it would refuse every later revision for good. A
-- first-hand identity under its name is dropped: only another player's
-- character speaks first-hand to this account (no client hears itself or its
-- account's others), and that character no longer has the name; what peers say
-- of yours then comes in as anyone's.
local function ownSeen(self, name, known, guid)
	if known.firstHand then
		store(self, name, nil)
	else
		known.stale = nil
		known.guid = guid
	end
end

-- saved: the table Memory keeps its identities in
-- (MnemosyneCharacterDB.memory), and
-- how many second-hand changes each peer brought today. Counts older
-- than a day are let go here, and so are identities whose nickname the rules
-- now refuse (an older version took it): every updated peer refuses it, so it
-- could be neither passed on nor matched, and it would show on this side only.
-- It is not tidied as Self tidies a typed one: only the character's player
-- gives a new revision, and the tidied one at the same revision would make a
-- peer holding the old one hold it disputed. It comes back once its player
-- updates: Self.new then tidies it with a new revision, or asks again.
-- clock: returns the server time, in seconds.
-- forgotten: the characters forgotten, as a set of full names
-- (MnemosyneCharacterDB.forgotten); an empty one when left out. Only the exact
-- full name is forgotten; fullName finds it from what a player types. A name
-- forgotten before this rule, or by an older version since (none in
-- saved.forgottenExact), still matches ignoring case and accents: it may have
-- been typed without them. The set stays names only, as 1.6.0 reads it.
-- characters: this account's characters (Self), told apart by GUID; none when
-- left out. Each identity held with the GUID Self knows for its name is taken
-- as seen with it (ownSeen): the seed (Seed) could hold one gone stale
-- there, which this character, never online with it, would never see.
function Memory.new(saved, clock, forgotten, characters)
	saved.identities = saved.identities or {}
	saved.newFrom = saved.newFrom or {} -- counts every change, not only new ones (key kept)
	local now = clock()
	for peer, counted in pairs(saved.newFrom) do
		if now - counted.since >= DAY then
			saved.newFrom[peer] = nil
		end
	end
	local self = setmetatable({
		identities = saved.identities, -- written only through store, which keeps names in step
		newFrom = saved.newFrom,
		forgottenNames = forgotten or {},
		loose = {}, -- folded name -> true, for each forgotten name not in exact
		characters = characters,
		secondHand = 0,
		clock = clock,
		sums = Digest.new(),
		names = {}, -- bucket -> set of the names held in it, so missing hashes no name
		folds = {}, -- text -> its folded text, for searches (cachedFold)
		byFolded = nil, -- folded text -> full name held (or a set of them), built on the first fullName
		-- The drop queues (queue): the second-hand identities by when heard,
		-- those with a nickname and the removals, each with its oldest and newest name.
		nicknames = {},
		removals = {},
		queued = {}, -- name -> the queue it is in
		previous = {}, -- name -> the name heard before it
		following = {}, -- name -> the name heard after it
	}, Memory)
	for bucket = 1, Digest.BUCKETS do
		self.names[bucket] = {}
	end
	-- Names forgotten before were kept as typed: write them as the server does.
	local typed = {}
	for name in pairs(self.forgottenNames) do
		if type(name) == "string" and name ~= asWritten(name) then -- the saved file may have been edited by hand
			typed[#typed + 1] = name
		end
	end
	for _, name in ipairs(typed) do
		self.forgottenNames[name] = nil
		self.forgottenNames[asWritten(name)] = true
	end
	-- Names forgotten since the update, kept apart so a downgrade leaves the set as 1.6.0 reads it.
	saved.forgottenExact = saved.forgottenExact or {}
	self.exact = saved.forgottenExact
	for name in pairs(self.exact) do
		if not self.forgottenNames[name] then -- unforgotten by an older version
			self.exact[name] = nil
		end
	end
	for name in pairs(self.forgottenNames) do
		if type(name) == "string" and not self.exact[name] then
			self.loose[fold(name)] = true
		end
	end
	local heard, byKey, latest = {}, {}, clock() + DAY
	for name, known in pairs(saved.identities) do
		-- One far ahead was kept before it was refused (hear): no later revision could replace it.
		if (known.nickname and not Protocol.checkNickname(known.nickname)) or known.revision > latest then
			saved.identities[name] = nil
		else
			local bucket = Digest.bucket(name)
			sum(self, name, known, 1, bucket)
			self.names[bucket][name] = true
			if not known.firstHand then
				self.secondHand = self.secondHand + 1
				-- Sorted as numbers, the fastest sort: when heard, then the order met.
				local key = known.heard * QUEUE_KEYS + self.secondHand
				heard[self.secondHand], byKey[key] = key, name
			end
		end
	end
	table.sort(heard)
	for _, key in ipairs(heard) do
		queue(self, byKey[key])
	end
	local seen = {}
	for name, known in pairs(saved.identities) do
		if characters and characters:ownsGuid(name, known.guid) then
			seen[#seen + 1] = name
		end
	end
	for _, name in ipairs(seen) do
		ownSeen(self, name, self.identities[name], self.identities[name].guid)
	end
	return self
end

-- A memory's saved table copied whole (as Memory.new takes it), for another
-- of the account's characters to start from (the seed, decision 0001): every
-- identity but the disputed ones (so the character takes the honest copy of
-- one the source refuses),
-- each its own table, as see changes one in place; not the daily counts of
-- each peer.
function Memory.copy(saved)
	local identities = {}
	for name, known in pairs(saved.identities or {}) do
		if not known.disputed then
			local copied = {}
			for key, value in pairs(known) do
				copied[key] = value
			end
			identities[name] = copied
		end
	end
	return { identities = identities }
end

-- Counts one second-hand change from a peer, toward its 5,000 vouched ones
-- while they last when vouched, else its 1,000. Returns false once the peer
-- brought all it may of the day.
local function countChange(self, peer, now, vouched)
	local counted = self.newFrom[peer]
	if not counted or now - counted.since >= DAY then
		counted = { since = now, count = 0 }
		self.newFrom[peer] = counted
	end
	if vouched and (counted.vouched or 0) < Memory.MAX_VOUCHED_PER_PEER then
		counted.vouched = (counted.vouched or 0) + 1
		return true
	end
	if counted.count >= Memory.MAX_CHANGES_PER_PEER then
		return false
	end
	counted.count = counted.count + 1
	return true
end

-- Drops the second-hand identity with a nickname heard the longest ago: the
-- first in its queue (heard only grows, so the queue stays in the order
-- heard). A removal goes only once no nickname is left, the oldest first:
-- dropped, the older nickname a peer still holds would come back as new.
-- Refusing what comes instead would let forged removals fill the memory for good.
local function dropOldest(self)
	local nicknames = self.nicknames
	-- One disputed by a removal since it was queued is held as a removal now.
	while nicknames.oldest and not self.identities[nicknames.oldest].nickname do
		local name = nicknames.oldest
		unqueue(self, name)
		queue(self, name)
	end
	store(self, nicknames.oldest or self.removals.oldest, nil)
	self.secondHand = self.secondHand - 1
end

local function hearSecondHand(self, name, heard, known)
	local now = self.clock()
	-- A revision is the server time of the change: one far ahead is forged, and
	-- no real change could ever beat it.
	if heard.revision > now + DAY then
		return false
	end
	if known then
		if known.firstHand or known.stale or known.revision > heard.revision then
			return false
		elseif known.revision == heard.revision and known.disputed then
			-- A removal among the disputed copies holds it withdrawn (isWithdrawn), whichever came first.
			known.nickname = heard.nickname and known.nickname
			return false
		elseif known.revision == heard.revision and known.nickname == heard.nickname then
			return false
		end
	end
	-- Every change counts, not only new identities: else a peer could rewrite
	-- all it was ever told, with no limit.
	-- Vouched only lately: a revision older than a day, or ahead of the clock, counts as any other.
	local age = now - heard.revision
	if not countChange(self, heard.source, now, heard.vouched and age >= 0 and age <= Memory.VOUCHED_WINDOW) then
		return false
	end
	if not known then
		if self.secondHand >= Memory.MAX_SECOND_HAND then
			dropOldest(self)
		end
		self.secondHand = self.secondHand + 1
	elseif known.revision == heard.revision then
		sum(self, name, known, -1)
		known.disputed = true
		known.nickname = heard.nickname and known.nickname
		return true, "disputed"
	end
	local stored = {
		nickname = heard.nickname,
		revision = heard.revision,
		firstHand = false,
		source = heard.source,
		heard = now,
		-- A peer's GUID is taken on a first sighting only, and the GUID held
		-- stays: if the name changed hands, better hidden until it speaks than
		-- shown on another character, and a forged GUID never stops it going
		-- stale, nor makes it stale once the real character is seen. One of this
		-- account's characters takes a peer's as anyone's would: holding none, or
		-- Self's, would tell a peer which names are this account's.
		guid = (known or heard).guid,
	}
	store(self, name, stored)
	queue(self, name)
	return true
end

-- Hears an identity: heard.nickname and heard.revision, or heard.revision
-- alone when the character unregistered or is anonymous; heard.source, the
-- peer that passed it on, and heard.guid, the GUID it passed on with it, when
-- it is second-hand. Returns true when the identity changed, and "disputed"
-- after it when it became disputed.
--
-- First-hand (from the character itself), it replaces any second-hand copy
-- and a stale identity, and a revision older than the first-hand one held, or
-- more than a day ahead of the clock, is ignored. Second-hand, it never replaces a first-hand or stale identity, a
-- later revision wins (but not one more than a day ahead of the clock), and the
-- same revision with another nickname makes the identity disputed.
function Memory:hear(name, heard)
	local known = self.identities[name]
	if heard.source and self:isForgotten(name) then
		return false
	elseif heard.source then
		return hearSecondHand(self, name, heard, known)
	end
	-- One far ahead is forged, as second-hand: peers would refuse it at every sync.
	if heard.revision > self.clock() + DAY then
		return false
	elseif known and known.firstHand and not known.stale and known.revision > heard.revision then
		return false
	end
	if known and not known.firstHand then
		self.secondHand = self.secondHand - 1
	end
	-- The GUID stays, even a peer's or one from before a new registration: if it
	-- is not this character's, the identity goes stale when the character is
	-- seen, and is asked as a stranger, until it speaks first-hand again. But not
	-- the GUID Self knows for one of this account's characters: what speaks
	-- first-hand under that name is another player's character, as no client
	-- hears itself or its account's others.
	store(self, name, {
		nickname = heard.nickname,
		revision = heard.revision,
		firstHand = true,
		heard = self.clock(),
		guid = known and not (self.characters and self.characters:ownsGuid(name, known.guid)) and known.guid or nil,
	})
	return true
end

-- Sees a character's GUID where the game gives it reliably: a chat line or a
-- group member. An identity without a GUID takes it. One held with another
-- GUID goes stale: its full name now belongs to another character (the old
-- one was deleted or renamed), so it is hidden until the name speaks
-- first-hand, and keeps the new GUID for that character. Neither changes the
-- digest's sums (sum), so the identity is changed in place, keeping its place
-- in the drop queue. One of this account's characters seen with the GUID Self
-- knows is told apart (ownSeen).
function Memory:see(name, guid)
	local known = self.identities[name]
	if known and self.characters and self.characters:ownsGuid(name, guid) then
		ownSeen(self, name, known, guid)
	elseif known and known.guid ~= guid then
		if known.guid then
			known.stale = true
		end
		known.guid = guid
	end
end

-- The GUID an identity's character was last seen or passed on with, or nil
-- when unknown.
function Memory:guid(name)
	local known = self.identities[name]
	return known and known.guid
end

-- Whether an identity is passed on (and shows, with a nickname): neither
-- disputed nor stale.
local function passesOn(known)
	return not known.disputed and not known.stale
end

-- Whether an identity shows: it has a nickname and is passed on.
local function shows(known)
	return known and known.nickname and passesOn(known)
end

-- Recalls the identity of a character: { nickname, revision, firstHand,
-- source, heard }, a copy, or nil when its player's nickname is not known, is
-- disputed or is stale.
function Memory:recall(name)
	local known = self.identities[name]
	if not shows(known) then
		return nil
	end
	return {
		nickname = known.nickname,
		revision = known.revision,
		firstHand = known.firstHand,
		source = known.source,
		heard = known.heard,
	}
end

-- Finds the identities whose character name or nickname contains the text,
-- ignoring case and accents. Returns a list of { name, nickname, revision,
-- firstHand, heard }, copies, sorted by name; every identity for an empty text.
function Memory:search(text)
	local wanted = cachedFold(self, text)
	local found = {}
	for name, known in pairs(self.identities) do
		if shows(known) and contains(self, wanted, name, known.nickname) then
			local identity = self:recall(name)
			identity.name = name
			found[#found + 1] = identity
		end
	end
	table.sort(found, function(a, b)
		return a.name < b.name
	end)
	return found
end

-- Lists, for the window's Identities tab, every identity with a nickname, disputed
-- ones included (marked disputed) and stale ones left out (hidden, as recall
-- hides them), and every forgotten character (marked
-- forgotten, with its identity if heard first-hand since), whose name or
-- nickname contains the text, ignoring case and accents. Returns a list of
-- { name, nickname, firstHand, source, heard, disputed, forgotten }, copies,
-- sorted by nickname (Memory.byNickname), and how many it found.
-- max: at most this many identities, the first by nickname (all when left out).
-- keep(name, identity, forgotten): whether to list one, identity nil for a
-- forgotten character not held; all when left out. Only those count.
function Memory:list(text, max, keep)
	local wanted = cachedFold(self, text)
	local found, total = {}, 0
	local function foldOf(value)
		return cachedFold(self, value)
	end
	local function add(name, known)
		local isForgotten = self:isForgotten(name)
		if keep and not keep(name, known, isForgotten) then
			return
		end
		total = total + 1
		local last = found[#found]
		local nickname = known and known.nickname
		if max and #found >= max and not (last and precedes(foldOf, name, nickname, last)) then
			return
		end
		local identity = { name = name, forgotten = isForgotten or nil }
		if known then
			identity.nickname, identity.firstHand, identity.source = known.nickname, known.firstHand, known.source
			identity.heard, identity.disputed = known.heard, known.disputed
		end
		if not max then
			found[#found + 1] = identity
			return
		end
		-- Kept sorted, and at most max long: a search of the whole memory sorts
		-- only the rows it shows.
		local at = #found + 1
		while at > 1 and precedes(foldOf, name, nickname, found[at - 1]) do
			at = at - 1
		end
		table.insert(found, at, identity)
		found[max + 1] = nil
	end
	local function listed(name)
		local known = self.identities[name]
		return known and known.nickname and not known.stale and contains(self, wanted, name, known.nickname)
	end
	for name, known in pairs(self.identities) do
		if listed(name) then
			add(name, known)
		end
	end
	for name in pairs(self.forgottenNames) do
		if not listed(name) and contains(self, wanted, name) then
			add(name, nil)
		end
	end
	if not max then
		table.sort(found, function(a, b)
			return precedes(foldOf, a.name, a.nickname, b)
		end)
	end
	return found, total
end

-- How many identities show (a nickname, neither disputed nor stale); only
-- first-hand ones when firstHandOnly is true.
function Memory:count(firstHandOnly)
	local count = 0
	for _, known in pairs(self.identities) do
		if shows(known) and not (firstHandOnly and known.source) then
			count = count + 1
		end
	end
	return count
end

-- Whether it heard a character itself (first-hand): a nickname, or that the
-- character has none (it unregistered or is anonymous). Not a stale identity:
-- the character that took its name is a stranger.
function Memory:knows(name)
	local known = self.identities[name]
	return known ~= nil and known.firstHand == true and not known.stale
end

-- The digest of the memory, for a sync (decision 0002): each identity, hashed
-- with its revision and nickname, summed in the bucket of its character's
-- name; 8 hexadecimal digits a bucket. How it was heard does not count, so two
-- memories holding the same identities give the same digest. A disputed
-- identity is left out, as it is never passed on. The sums are kept as the
-- identities change (store), so a digest only writes them out.
function Memory:digest()
	return self.sums:write()
end

-- What to pass on to a peer, from its digest: the names of every identity in a
-- bucket whose digest differs from this memory's, removals included; never a
-- disputed or stale one. Names only, so a whole memory costs no table each:
-- passOn gives what to send of the ones chosen. The peer keeps what is newer
-- than what it holds. step(count), when given, is called after each bucket
-- with how many names were found so far (a lazy answer pauses there).
function Memory:missing(digest, step)
	local found = {}
	for _, bucket in ipairs(Digest.differing(self:digest(), digest)) do
		for name in pairs(self.names[bucket]) do
			if passesOn(self.identities[name]) then
				found[#found + 1] = name
			end
		end
		if step then
			step(#found)
		end
	end
	return found
end

-- What to pass on of a character's identity: { name, nickname, revision, guid },
-- a removal without a nickname, guid when known; nil when it is not passed on
-- (not held, disputed or stale).
function Memory:passOn(name)
	local known = self.identities[name]
	if known and passesOn(known) then
		return { name = name, nickname = known.nickname, revision = known.revision, guid = known.guid }
	end
end

-- Whether a character's identity is held as a removal (without a nickname),
-- even disputed or stale: what the character withdrew stays withdrawn. A
-- dispute between a nickname and a removal holds no nickname, whichever came
-- first. Then whether that removal is disputed.
function Memory:isWithdrawn(name)
	local known = self.identities[name]
	return known ~= nil and known.nickname == nil, known ~= nil and known.disputed == true
end

-- Forgets a character (its full name in any case, accents or not): drops its
-- identity and refuses its second-hand copies
-- until unforgotten; first-hand ones still get through. With no identity
-- left, it is out of the digest and never passed on; once heard first-hand,
-- it is passed on like any other. Returns false when it was already
-- forgotten, and the full name.
-- shortcut: a peer that still holds it keeps that digest bucket differing, so
-- each sync with it (at most every hour) resends the bucket, about 1/128 of
-- the memory, to be refused or already held; keep a hidden copy in the digest
-- if players forget many characters.
function Memory:forget(name)
	name = asWritten(name)
	name = self:fullName(name) or name -- the name as written first, then one that folds the same
	if self:isForgotten(name) then
		return false, name
	end
	self.forgottenNames[name] = true
	self.exact[name] = true
	local known = self.identities[name]
	if known and not known.firstHand then
		self.secondHand = self.secondHand - 1
	end
	store(self, name, nil)
	return true, name
end

-- Drops every identity, every forgotten character and every peer's daily
-- count: a character new since the update starts empty, not from the seed
-- it was given before its name was known (Seed).
function Memory:empty()
	for name in pairs(self.identities) do
		store(self, name, nil)
	end
	for _, saved in ipairs({ self.forgottenNames, self.exact, self.loose, self.newFrom }) do
		for key in pairs(saved) do
			saved[key] = nil
		end
	end
	self.secondHand = 0
end

-- Lets a forgotten character's second-hand copies in again, and drops each
-- name forgotten loosely (isForgotten) that folds the same. Returns false
-- when it was not forgotten, and the full name.
function Memory:unforget(name)
	name = asWritten(name)
	name = self:fullName(name) or name -- the name as written first, then one that folds the same
	if not self:isForgotten(name) then
		return false, name
	end
	self.forgottenNames[name], self.exact[name] = nil, nil
	local folded = fold(name)
	if self.loose[folded] then
		self.loose[folded] = nil
		for forgotten in pairs(self.forgottenNames) do
			if type(forgotten) == "string" and not self.exact[forgotten] and fold(forgotten) == folded then
				self.forgottenNames[forgotten] = nil
			end
		end
	end
	return true, name
end

-- The full name of a character held or forgotten, from the text a player
-- typed, ignoring case and accents; nil when none matches. The text itself
-- when held or forgotten as typed; else the first in byte order of those
-- matching. The first call indexes the names held.
function Memory:fullName(text)
	if self.identities[text] or self.forgottenNames[text] then
		return text
	end
	if not self.byFolded then
		self.byFolded = {}
		for name in pairs(self.identities) do
			index(self, name, true)
		end
	end
	local folded = fold(text)
	local held = self.byFolded[folded]
	if type(held) == "string" then
		return held
	end
	local first
	for name in pairs(held or self.forgottenNames) do -- a set of held names, or each forgotten one
		local matching = held or (type(name) == "string" and fold(name) == folded) -- saved file may be hand-edited
		if matching and (not first or name < first) then
			first = name
		end
	end
	return first
end

-- Whether the player forgot the character: by its exact name, or ignoring
-- case and accents for a name forgotten loosely (Memory.new).
function Memory:isForgotten(name)
	return self.forgottenNames[name] ~= nil or (next(self.loose) ~= nil and self.loose[fold(name)] ~= nil)
end

-- The forgotten characters' full names, sorted.
function Memory:forgotten()
	local names = {}
	for name in pairs(self.forgottenNames) do
		names[#names + 1] = name
	end
	table.sort(names)
	return names
end
