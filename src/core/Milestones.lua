-- Milestones: what Progress tracks (the attunements, entrance keys and
-- summoning items of WoW Forever), and the cell each shows for one character
-- from what it holds and its quests. Pure: no WoW API, no clock (decision
-- 0004); Client reads the game, Progress spreads the cells.
--
-- A cell is nil for "—", else a flat table, the same in memory and, once
-- Protocol writes it, on the wire:
--   state  "done" (✓) or "progress" (In progress); summons are only ever done
--   item   done: the item held that counts (the first of the milestone's
--          items held); progress: the item held that makes it in progress
--          (a seal step), if any. The item a milestone leads to is its
--          items[1].
--   quest  progress only: the milestone's quest in the log, if any
--   gems   a milestone with gems, in progress only: the gems held, a bit each
--          in the order of its gems (Upper Blackrock Spire: 1 Spirestone,
--          2 Smolderthorn, 4 Bloodaxe), every bit with a seal held
local _, ns = ...

local Milestones = {}
ns.Milestones = Milestones

-- The categories, one sub-tab each, in the order shown.
Milestones.CATEGORIES = { "attunements", "entrances", "shortcuts", "dungeonSummons", "t05Summons" }

-- One entry per milestone, in the order shown. Adding a milestone takes an
-- entry here (Client then reads its items and quests, Progress takes its id
-- and Grid gives it a column), its column's name (MILESTONE_<KEY> in each
-- locale, or its zone or itemNamed when the game names it), and the count in
-- spec/milestones_spec.lua. A field not listed below needs code in cell,
-- normalize and Grid.show; a new field in the cell, a new message kind
-- (decision 0009). Each id goes on the wire: never reuse or
-- renumber one, even after its milestone is dropped (older clients ignore IDs
-- they don't know).
--   items          held: done (✓)
--   quests         in the log: in progress (a character only ever has its
--                  own faction's)
--   finals         a chain's final quests: until one is completed, any of
--                  quests completed counts as in progress too
--   seals          held: in progress, with every gem lit
--   sealQuests     in the log: in progress, with every gem lit (a seal handed
--                  in for the quest)
--   sealText       a seal held shows "In progress (seal)"
--   progressItems  held: in progress
--   gems           held: in progress, each shown lit
--   doneQuests     in the log or completed: done (✓), with no item unless
--                  one of items is held
--   placeholder    shown greyed, tracks nothing
--   zone           named after this instance (GetRealZoneText's ID; WoW
--                  Forever's own found by scanning it in game)
--   itemNamed      named after its items[1], as the game names it
Milestones.LIST = {
	-- Attunements
	{
		id = 1,
		key = "onyxia",
		zone = 249,
		category = "attunements",
		kind = "attunement",
		items = { 16309 }, -- Drakefire Amulet
		quests = { 6403, 6501, 6502, 6585, 6601, 6602 }, -- Alliance 6403 → 6501 → 6502, Horde 6585 → 6601 → 6602
		finals = { 6502, 6602 },
	},
	-- Not in Forever yet: quests 7848 / 7487 kept for later.
	{ id = 2, key = "moltenCore", zone = 409, category = "attunements", kind = "attunement", placeholder = true },
	-- Its last three bosses, behind the Vord'anaar Prison's door. Its gems drop
	-- from the first five bosses; the five make the Corrupted Gemstone, handed
	-- in for Secret of the Barrow Deeps, whose reward is thought to be the
	-- Brooch.
	{
		id = 22,
		key = "barrowDeeps",
		zone = 3052,
		category = "attunements",
		kind = "attunement",
		items = { 277136 }, -- Brooch of the Wardens
		seals = { 277154 }, -- Corrupted Gemstone
		sealQuests = { 96266 }, -- Secret of the Barrow Deeps
		-- Corrupted Chillhowl, Amethrax, Tangleclaw, Dreadspinner, Sorrowful Shard
		gems = { 277172, 277179, 277175, 277174, 277178 },
	},
	-- Dungeon entrances: the key needed to get in.
	{
		id = 5,
		key = "scholomance",
		zone = 289,
		category = "entrances",
		kind = "entrance",
		items = { 13704 }, -- Skeleton Key
		quests = { 5505, 5511 }, -- The Key to Scholomance: Alliance, Horde
	},
	{
		id = 6,
		key = "upperBlackrockSpire",
		category = "entrances",
		kind = "entrance",
		items = { 12344 }, -- Seal of Ascension
		seals = { 12324, 12323 }, -- Forged, Unforged Seal of Ascension
		sealText = true,
		quests = { 4742, 4743 }, -- Seal of Ascension
		progressItems = { 12219 }, -- Unadorned Seal of Ascension
		gems = { 12336, 12335, 12337 }, -- Spirestone, Smolderthorn, Bloodaxe
	},
	{
		id = 18,
		key = "cityOfDalaran",
		zone = 2959,
		category = "entrances",
		kind = "entrance",
		items = { 277507 }, -- Dalaran Sewer Key
		quests = { 92458, 96984 }, -- Heart of Disruption: Alliance, Horde
	},
	-- Dungeon shortcuts: doors opened, or a boss made easy, inside a dungeon.
	{
		id = 3,
		key = "blackrockDepths",
		zone = 230,
		category = "shortcuts",
		kind = "entrance",
		items = { 11000 }, -- Shadowforge Key
		quests = { 3802 }, -- Dark Iron Legacy
	},
	-- By possession only, never a quest.
	{ id = 4, key = "direMaul", zone = 429, category = "shortcuts", kind = "entrance", items = { 18249 } }, -- Crescent Key
	-- Key to the City
	{ id = 7, key = "stratholme", zone = 329, category = "shortcuts", kind = "entrance", items = { 12382 } },
	-- The Scarlet Key
	{ id = 14, key = "scarletMonastery", zone = 189, category = "shortcuts", kind = "entrance", items = { 7146 } },
	-- Workshop Key
	{ id = 15, key = "gnomeregan", zone = 90, category = "shortcuts", kind = "entrance", items = { 6893 } },
	{
		id = 16,
		key = "maraudon",
		zone = 349,
		category = "shortcuts",
		kind = "entrance",
		items = { 17191 }, -- Scepter of Celebras
		quests = { 7044, 7046 },
	},
	{
		id = 17,
		key = "krolDokStronghold",
		zone = 3039,
		category = "shortcuts",
		kind = "entrance",
		items = { 267089 }, -- Krol'dok Compound Key
		quests = { 94973, 94974, 94980, 94981 }, -- Horde 94973 → 94974, Alliance 94980 → 94981
	},
	-- A quest taken or done: its item makes a boss easy.
	{
		id = 21,
		key = "dawnsGambit",
		itemNamed = true,
		category = "shortcuts",
		kind = "quest",
		items = { 12368 }, -- Dawn's Gambit: placed in Scholomance's Viewing Room, it makes Vectus easy
		doneQuests = { 4771 }, -- Dawn's Gambit
	},
	-- Dungeon summons
	{ id = 19, key = "gahzrilla", category = "dungeonSummons", kind = "summon", items = { 9240 } }, -- Mallet of Zul'Farrak
	-- Tome of Dalaran
	{ id = 20, key = "lynTheIgnored", category = "dungeonSummons", kind = "summon", items = { 275989 } },
	-- T0.5 Summons: the Brazier of Invocation (22057) counts for each
	-- Brazier of Beckoning's boss.
	{ id = 8, key = "theldren", category = "t05Summons", kind = "summon", items = { 21986 } }, -- Banner of Provocation
	{ id = 9, key = "morGrayhoof", category = "t05Summons", kind = "summon", items = { 22049, 22057 } },
	{ id = 10, key = "isalien", category = "t05Summons", kind = "summon", items = { 22050, 22057 } },
	{ id = 11, key = "jarienSothos", category = "t05Summons", kind = "summon", items = { 22051, 22057 } },
	{ id = 12, key = "kormok", category = "t05Summons", kind = "summon", items = { 22052, 22057 } },
	{ id = 13, key = "lordValthalak", category = "t05Summons", kind = "summon", items = { 22056, 22057 } },
}

-- Derived from the list: each milestone by its id, every item and quest the
-- milestones track (Client reads only those), each once, and the most gems a
-- milestone has.
Milestones.BY_ID = {}
Milestones.MAX_GEMS = 0
Milestones.ITEMS = {}
Milestones.QUESTS = {}
local seen = { [Milestones.ITEMS] = {}, [Milestones.QUESTS] = {} }
local function collect(into, values)
	for _, value in ipairs(values or {}) do
		if not seen[into][value] then
			seen[into][value] = true
			into[#into + 1] = value
		end
	end
end
for _, milestone in ipairs(Milestones.LIST) do
	Milestones.BY_ID[milestone.id] = milestone
	for _, field in ipairs({ "items", "seals", "progressItems", "gems" }) do
		collect(Milestones.ITEMS, milestone[field])
	end
	collect(Milestones.QUESTS, milestone.quests)
	collect(Milestones.QUESTS, milestone.sealQuests)
	Milestones.MAX_GEMS = math.max(Milestones.MAX_GEMS, #(milestone.gems or {}))
	collect(Milestones.QUESTS, milestone.doneQuests)
end

-- The first of values in the set, if any.
local function first(values, set)
	for _, value in ipairs(values or {}) do
		if set[value] then
			return value
		end
	end
end

local function cell(milestone, held, completed, inLog)
	local item = first(milestone.items, held)
	if item then
		return { state = "done", item = item }
	end
	if first(milestone.doneQuests, inLog) or first(milestone.doneQuests, completed) then
		return { state = "done" }
	end
	local seal = first(milestone.seals, held)
	if seal then
		return { state = "progress", item = seal, gems = 2 ^ #milestone.gems - 1 }
	end
	local sealQuest = first(milestone.sealQuests, inLog)
	if sealQuest then
		return { state = "progress", quest = sealQuest, gems = 2 ^ #milestone.gems - 1 }
	end
	local gems, bit = 0, 1
	for _, gem in ipairs(milestone.gems or {}) do
		gems = held[gem] and gems + bit or gems
		bit = bit * 2
	end
	local quest = first(milestone.quests, inLog)
	item = first(milestone.progressItems, held)
	local chain = milestone.finals and not first(milestone.finals, completed) and first(milestone.quests, completed)
	if quest or item or gems > 0 or chain then
		return { state = "progress", quest = quest, item = item, gems = milestone.gems and gems }
	end
end

-- Each milestone's cell for one character, by milestone id (nil for "—").
-- held: the items it holds in bags, keyring and bank as last seen;
-- completed: the quests it has completed; inLog: the quests in its log; each
-- a set ({ [id] = true }) of at least those in ITEMS or QUESTS.
function Milestones.cells(held, completed, inLog)
	local result = {}
	for _, milestone in ipairs(Milestones.LIST) do
		result[milestone.id] = cell(milestone, held, completed, inLog)
	end
	return result
end

-- Whether value is one of values.
local function among(value, ...)
	for i = 1, select("#", ...) do
		for _, candidate in ipairs(select(i, ...) or {}) do
			if value == candidate then
				return true
			end
		end
	end
	return false
end
Milestones.among = among

-- Whether value is absent, or one of values.
local function absentOrAmong(value, ...)
	return value == nil or among(value, ...)
end

-- A cell heard from a peer for milestone id, as a cell of its own, or nil to
-- drop it whole: an id it does not know (a later version's milestone,
-- ignored), a placeholder, a malformed cell, a summon in progress, or an
-- item, quest or gems that is not the milestone's. Never trimmed: a trimmed
-- copy would say other than the same revision a later version holds, which
-- disputes it there. Fields a cell does not have are left out.
function Milestones.normalize(id, heard)
	local milestone = Milestones.BY_ID[id]
	if not milestone or milestone.placeholder or type(heard) ~= "table" then
		return nil
	end
	local state, item, quest, gems = heard.state, heard.item, heard.quest, heard.gems
	if state == "done" then
		if absentOrAmong(item, milestone.items) and quest == nil and gems == nil then
			return { state = "done", item = item }
		end
		return nil
	end
	if state ~= "progress" or milestone.kind == "summon" then
		return nil
	end
	local gemsFit = gems == nil
		or (milestone.gems and type(gems) == "number" and gems >= 0 and gems < 2 ^ #milestone.gems and gems % 1 == 0)
	-- As in cell: only a chain is in progress with no quest, item or gems lit.
	local stepped = quest ~= nil or item ~= nil or (gemsFit and gems ~= nil and gems > 0) or milestone.finals
	if
		stepped
		and absentOrAmong(item, milestone.seals, milestone.progressItems)
		and absentOrAmong(quest, milestone.quests, milestone.sealQuests)
		and gemsFit
	then
		return { state = "progress", item = item, quest = quest, gems = gems }
	end
	return nil
end

-- Whether two cells (or nil) show the same.
function Milestones.equal(a, b)
	if a == nil or b == nil then
		return a == b
	end
	return a.state == b.state and a.item == b.item and a.quest == b.quest and a.gems == b.gems
end
