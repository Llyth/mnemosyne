-- Grid: what the window's Progress tab shows, decided here and drawn by the
-- Interface adapter (decision 0004): for each category of Milestones, one row
-- per character and one column per milestone. Pure: it takes the progress as
-- Progress:list gives it, whether second-hand copies show, and the nickname
-- lookup as arguments.
local _, ns = ...

local Milestones = ns.Milestones

local Grid = {}
Grid.__index = Grid
ns.Grid = Grid

-- A category's milestones (attunements, entrances, shortcuts, dungeonSummons
-- or t05Summons), in the order shown, placeholders included.
function Grid.columns(category)
	local found = {}
	for _, milestone in ipairs(Milestones.LIST) do
		if milestone.category == category then
			found[#found + 1] = milestone
		end
	end
	return found
end

-- cells: Progress:list(). showSecondHand: the setting; while it is off,
-- second-hand copies are left out (disputed ones too), your own characters'
-- never. nickname(name): the character's nickname as it shows and bare (for
-- sorting), or nil when its identity does not show. own (optional): your
-- own characters' names, each a row even with no progress (shown when
-- everyone shows).
function Grid.new(cells, showSecondHand, nickname, own)
	local characters, byName = {}, {}
	local function characterOf(name)
		local character = byName[name]
		if not character then
			local shown, bare = nickname(name)
			character = { name = name, nickname = shown, cells = {} }
			character.sortKey = ns.Memory.fold(bare or name)
			byName[name] = character
			characters[#characters + 1] = character
		end
		return character
	end
	for _, cell in ipairs(cells) do
		-- A dispute is between second-hand copies: a disputed cell is second-hand.
		if showSecondHand or cell.own or (cell.firstHand ~= false and not cell.disputed) then
			local character = characterOf(cell.name)
			character.cells[cell.milestone] = cell
			character.own = character.own or cell.own
		end
	end
	for _, name in ipairs(own or {}) do
		characterOf(name).own = true
	end
	return setmetatable({ characters = characters }, Grid)
end

-- Which of a cell's gems (in the order of its milestone's gems) it holds: a
-- list of as many booleans as the most gems a milestone has.
function Grid.gems(cell)
	local gems = cell and cell.gems or 0
	local held, bit = {}, 1
	for i = 1, Milestones.MAX_GEMS do
		held[i] = math.floor(gems / bit) % 2 == 1
		bit = bit * 2
	end
	return held
end

-- What a milestone's cell (a Progress:list() cell, or nil) looks like:
--   look    "placeholder", "done", "progress", "disputed" or "none"
--   icon    the item whose icon shows: done, or in progress without gems
--   quest   the tooltip's quest, if any; else
--   item    the tooltip's item, if any; else the milestone's name
--   gems    in progress with gems: which it holds, as Grid.gems
--   seal    in progress, a seal held that shows "In progress (seal)"
--   source  second-hand: the peer it was heard from
function Grid.show(milestone, cell)
	local shown = { look = "none", source = cell and cell.source }
	if milestone.placeholder then
		shown.look = "placeholder"
	elseif cell and cell.state == "done" then
		-- A done quest holds no item: the one the milestone leads to shows.
		shown.look, shown.item = "done", cell.item or milestone.items[1]
		shown.icon = shown.item
	elseif cell and cell.state == "progress" then
		shown.look, shown.quest = "progress", cell.quest
		if milestone.gems then
			shown.item = not cell.quest and cell.item or nil
			shown.gems = Grid.gems(cell)
			shown.seal = milestone.sealText and Milestones.among(cell.item, milestone.seals) or nil
		else
			shown.icon = cell.item or milestone.items[1]
			shown.item = not cell.quest and shown.icon or nil
		end
	elseif cell and cell.disputed then
		shown.look = "disputed"
	end
	return shown
end

-- How a cell sorts in its column: done first, then in progress, then the
-- others (none or disputed). A milestone with gems puts, among those in
-- progress, the fewest lacking first, then by which (the lacking ones' bits).
local function rank(milestone, cell)
	if cell and cell.state == "done" then
		return 0, 0
	end
	if not (cell and cell.state == "progress") then
		return 2, 0
	end
	if not milestone.gems then
		return 1, 0
	end
	-- The bits read here, not through Grid.gems: a table per comparison, in a sort.
	local gems, lacking, mask, bit = cell.gems or 0, 0, 0, 1
	for _ = 1, #milestone.gems do
		if math.floor(gems / bit) % 2 == 0 then
			lacking, mask = lacking + 1, mask + bit
		end
		bit = bit * 2
	end
	return 1, lacking * 2 ^ Milestones.MAX_GEMS + mask
end

-- The rows of a category whose name or nickname contains the text, ignoring
-- case and accents: { name, nickname, own, cells (the category's, by
-- milestone ID) }. A character with no cell there that is done or in
-- progress shows only when everyone does. By nickname (or name when none
-- shows), then name; with sortBy (a milestone ID), by that column first.
function Grid:rows(category, text, everyone, sortBy)
	local columns = Grid.columns(category)
	local found = {}
	for _, character in ipairs(self.characters) do
		local row = { name = character.name, nickname = character.nickname, own = character.own, cells = {} }
		local any = false
		for _, milestone in ipairs(columns) do
			local cell = character.cells[milestone.id]
			row.cells[milestone.id] = cell
			any = any or (cell ~= nil and cell.state ~= nil)
		end
		if (any or everyone) and ns.Memory.matches(text, character.name, character.nickname) then
			found[#found + 1] = row
			row.sortKey = character.sortKey
		end
	end
	local sorted = sortBy and Milestones.BY_ID[sortBy]
	table.sort(found, function(a, b)
		if sorted then
			local aState, aDetail = rank(sorted, a.cells[sortBy])
			local bState, bDetail = rank(sorted, b.cells[sortBy])
			if aState ~= bState then
				return aState < bState
			end
			if aDetail ~= bDetail then
				return aDetail < bDetail
			end
		end
		if a.sortKey ~= b.sortKey then
			return a.sortKey < b.sortKey
		end
		return a.name < b.name
	end)
	return found
end

-- The rows that lack a milestone's gem (its index in the milestone's gems):
-- not done, and not holding it, in the order given.
function Grid.lacking(rows, milestoneID, gem)
	local found = {}
	for _, row in ipairs(rows) do
		local cell = row.cells[milestoneID]
		if not (cell and cell.state == "done") and not Grid.gems(cell)[gem] then
			found[#found + 1] = row
		end
	end
	return found
end
