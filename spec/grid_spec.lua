local ns = require("spec.helpers.addon")("Memory", "Milestones", "Grid")
local Grid = ns.Grid

local ONYXIA, MOLTEN_CORE, SCHOLOMANCE, UBRS, DALARAN, MARAUDON = 1, 2, 5, 6, 18, 16

-- Each character's nickname as it shows, and bare (for sorting).
local NICKNAMES = { ["Hugh Jass"] = { "Tony", "Tony" }, ["Anna Conda"] = { "~Zoé", "Zoé" } }
local function nickname(name)
	local found = NICKNAMES[name]
	if found then
		return found[1], found[2]
	end
end

-- Progress:list() cells, sorted by name then milestone.
local function cells()
	return {
		{
			name = "Anna Conda",
			milestone = SCHOLOMANCE,
			state = "done",
			item = 13704,
			firstHand = false,
			source = "Hugh Jass",
		},
		{
			name = "Anna Conda",
			milestone = UBRS,
			state = "progress",
			gems = 5,
			firstHand = false,
			source = "Hugh Jass",
		},
		{ name = "Bob Ross", milestone = UBRS, state = "progress", gems = 3, firstHand = true },
		{ name = "Hugh Jass", milestone = ONYXIA, state = "progress", quest = 6403, firstHand = true },
		{ name = "Hugh Jass", milestone = UBRS, state = "done", item = 12344, firstHand = true },
		{ name = "Mip Wiq", milestone = SCHOLOMANCE, disputed = true },
		{ name = "Mip Wiq", milestone = MARAUDON, state = "done", item = 17191, firstHand = true },
		{ name = "Sal Monella", milestone = UBRS, state = "progress", item = 12323, gems = 7, own = true },
		{ name = "Zed Zed", milestone = DALARAN, state = "done", item = 277507, firstHand = true },
	}
end

local function names(rows)
	local found = {}
	for i, row in ipairs(rows) do
		found[i] = row.name
	end
	return found
end

describe("Grid", function()
	describe("columns", function()
		it("lists a category's milestones in the order shown, placeholders included", function()
			local ids = {}
			for i, milestone in ipairs(Grid.columns("attunements")) do
				ids[i] = milestone.id
			end
			assert.same({ ONYXIA, MOLTEN_CORE, 22 }, ids) -- 22: Barrow Deeps
		end)
	end)

	describe("rows", function()
		it("lists the characters with progress in a category, by nickname then name", function()
			local grid = Grid.new(cells(), true, nickname)
			-- Zoé and Tony by nickname, the others by name.
			assert.same(
				{ "Bob Ross", "Sal Monella", "Hugh Jass", "Zed Zed", "Anna Conda" },
				names(grid:rows("entrances", ""))
			)
		end)

		it("gives each row its nickname as it shows, whether it is yours, and its cells by milestone", function()
			local row = Grid.new(cells(), true, nickname):rows("entrances", "")[5]
			assert.equal("Anna Conda", row.name)
			assert.equal("~Zoé", row.nickname)
			assert.is_nil(row.own)
			assert.equal("done", row.cells[SCHOLOMANCE].state)
			assert.equal(5, row.cells[UBRS].gems)
			assert.is_true(Grid.new(cells(), true, nickname):rows("entrances", "")[2].own)
		end)

		it("leaves out a character with only a disputed cell there, unless everyone shows", function()
			local grid = Grid.new(cells(), true, nickname)
			assert.same({ "Mip Wiq" }, names(grid:rows("shortcuts", "")))
			local everyone = names(grid:rows("entrances", "", true))
			assert.same({ "Bob Ross", "Mip Wiq", "Sal Monella", "Hugh Jass", "Zed Zed", "Anna Conda" }, everyone)
			assert.is_true(grid:rows("entrances", "", true)[2].cells[SCHOLOMANCE].disputed)
		end)

		it("shows everyone heard of in any category when asked", function()
			local rows = Grid.new(cells(), true, nickname):rows("t05Summons", "", true)
			assert.equal(6, #rows)
			assert.same({}, rows[1].cells)
		end)

		it("leaves out second-hand cells while second-hand is off, but never your own", function()
			local grid = Grid.new(cells(), false, nickname)
			assert.same({ "Bob Ross", "Sal Monella", "Hugh Jass", "Zed Zed" }, names(grid:rows("entrances", "")))
		end)

		it("leaves out a disputed cell while second-hand is off, as any second-hand one", function()
			local rows = Grid.new(cells(), false, nickname):rows("entrances", "", true)
			for _, row in ipairs(rows) do
				assert.is_nil(row.cells[SCHOLOMANCE] and row.cells[SCHOLOMANCE].disputed)
			end
		end)

		it("shows your own characters with no progress, every cell empty, only when everyone shows", function()
			local grid = Grid.new(cells(), true, nickname, { "Ella Vator", "Hugh Jass" })
			assert.is_nil(names(grid:rows("t05Summons", ""))[1])
			local rows = grid:rows("t05Summons", "", true)
			local ella
			for _, row in ipairs(rows) do
				ella = row.name == "Ella Vator" and row or ella
			end
			assert.is_true(ella.own)
			assert.same({}, ella.cells)
		end)

		it("finds characters by name or nickname, ignoring case and accents", function()
			local grid = Grid.new(cells(), true, nickname)
			assert.same({ "Anna Conda" }, names(grid:rows("entrances", "zoe")))
			assert.same({ "Hugh Jass" }, names(grid:rows("entrances", "HUGH")))
		end)

		it("puts done first, then in progress, then the others, when sorted by a milestone", function()
			local grid = Grid.new(cells(), true, nickname)
			assert.same(
				{ "Anna Conda", "Bob Ross", "Sal Monella", "Hugh Jass", "Zed Zed" },
				names(grid:rows("entrances", "", false, SCHOLOMANCE))
			)
		end)

		it("sorts Upper Blackrock Spire by the gems lacking, then which", function()
			local grid = Grid.new(cells(), true, nickname)
			-- Tony done; Sal Monella's seal lacks none; Bob Ross lacks Bloodaxe (4),
			-- Zoé Smolderthorn (2): one each, Smolderthorn first; Zed Zed lacks all.
			assert.same(
				{ "Hugh Jass", "Sal Monella", "Anna Conda", "Bob Ross", "Zed Zed" },
				names(grid:rows("entrances", "", false, UBRS))
			)
		end)

		it("sorts Barrow Deeps by its five gems lacking, then which", function()
			local BARROW_DEEPS = 22
			local grid = Grid.new({
				{ name = "Anna Conda", milestone = BARROW_DEEPS, state = "progress", gems = 15, firstHand = true },
				{ name = "Bob Ross", milestone = BARROW_DEEPS, state = "progress", gems = 1, firstHand = true },
				{ name = "Cole Slaw", milestone = BARROW_DEEPS, state = "progress", gems = 30, firstHand = true },
			}, true, nickname)
			-- Anna lacks the fifth gem (16), Cole the first (1): one each, the
			-- first lacking first; Bob lacks four. Anna (Zoé) and Bob lack the fifth.
			assert.same(
				{ "Cole Slaw", "Anna Conda", "Bob Ross" },
				names(grid:rows("attunements", "", false, BARROW_DEEPS))
			)
			assert.same(
				{ "Bob Ross", "Anna Conda" },
				names(Grid.lacking(grid:rows("attunements", ""), BARROW_DEEPS, 5))
			)
		end)
	end)

	describe("show", function()
		local BY_ID = ns.Milestones.BY_ID
		local BARROW_DEEPS, DAWNS_GAMBIT = 22, 21

		it("greys a placeholder, whatever its cell", function()
			assert.same({ look = "placeholder" }, Grid.show(BY_ID[MOLTEN_CORE], nil))
		end)

		it("shows a cell that is neither done nor in progress as none", function()
			assert.same({ look = "none" }, Grid.show(BY_ID[ONYXIA], nil))
		end)

		it("shows a done cell with the item it holds, its icon and tooltip", function()
			assert.same(
				{ look = "done", icon = 22057, item = 22057 },
				Grid.show(BY_ID[9], { state = "done", item = 22057 }) -- Mor Grayhoof by the Brazier of Invocation
			)
		end)

		it("shows a done cell with no item with the item its milestone leads to", function()
			assert.same(
				{ look = "done", icon = 12368, item = 12368 },
				Grid.show(BY_ID[DAWNS_GAMBIT], { state = "done" })
			)
		end)

		it("shows a quest in progress in the tooltip, with the icon of the item it leads to", function()
			assert.same(
				{ look = "progress", icon = 16309, quest = 6403 },
				Grid.show(BY_ID[ONYXIA], { state = "progress", quest = 6403 })
			)
		end)

		it("shows a chain in progress with no quest in the log by the item it leads to", function()
			assert.same(
				{ look = "progress", icon = 16309, item = 16309 },
				Grid.show(BY_ID[ONYXIA], { state = "progress" })
			)
		end)

		it("puts the quest before the item in a gem milestone's tooltip, its gems lit", function()
			assert.same(
				{ look = "progress", quest = 4742, gems = { true, false, true, false, false } },
				Grid.show(BY_ID[UBRS], { state = "progress", quest = 4742, item = 12219, gems = 5 })
			)
			assert.same(
				{ look = "progress", item = 12219, gems = { false, false, false, false, false } },
				Grid.show(BY_ID[UBRS], { state = "progress", item = 12219 })
			)
		end)

		it("shows the seal text only for a milestone with sealText holding one of its seals", function()
			assert.is_true(Grid.show(BY_ID[UBRS], { state = "progress", item = 12323, gems = 7 }).seal)
			assert.is_nil(Grid.show(BY_ID[UBRS], { state = "progress", item = 12219 }).seal)
			assert.is_nil(Grid.show(BY_ID[BARROW_DEEPS], { state = "progress", item = 277154, gems = 31 }).seal)
		end)

		it("shows a disputed cell as disputed", function()
			assert.same({ look = "disputed" }, Grid.show(BY_ID[SCHOLOMANCE], { disputed = true }))
		end)

		it("names the source of a second-hand cell, never of a first-hand one", function()
			local heard = { state = "done", item = 13704, firstHand = false, source = "Hugh Jass" }
			assert.equal("Hugh Jass", Grid.show(BY_ID[SCHOLOMANCE], heard).source)
			assert.is_nil(Grid.show(BY_ID[SCHOLOMANCE], { state = "done", item = 13704, firstHand = true }).source)
		end)
	end)

	describe("gems", function()
		it("tells which gems a cell holds", function()
			assert.same({ true, false, true, false, false }, Grid.gems({ state = "progress", gems = 5 }))
			assert.same({ true, true, true, false, false }, Grid.gems({ state = "progress", item = 12323, gems = 7 }))
			assert.same({ true, true, true, true, true }, Grid.gems({ state = "progress", item = 277154, gems = 31 }))
			assert.same({ false, false, false, false, false }, Grid.gems({ state = "progress", quest = 4742 }))
			assert.same({ false, false, false, false, false }, Grid.gems(nil))
		end)

		it("lists the rows lacking a gem, leaving out those with the Seal", function()
			local rows = Grid.new(cells(), true, nickname):rows("entrances", "")
			assert.same({ "Bob Ross", "Zed Zed" }, names(Grid.lacking(rows, UBRS, 3)))
			assert.same({ "Zed Zed", "Anna Conda" }, names(Grid.lacking(rows, UBRS, 2)))
		end)
	end)
end)
