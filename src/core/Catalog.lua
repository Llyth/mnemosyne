-- Catalog: what the window's Professions tab shows, decided here and drawn by
-- the Interface adapter (decision 0004). Pure: it takes the professions as
-- Professions:list gives them, whether second-hand ones show, and the game's
-- lookups (names are looked up when shown, decision 0008) as arguments.
local _, ns = ...

local Catalog = {}
Catalog.__index = Catalog
ns.Catalog = Catalog

-- Whether a skill line is a secondary profession (Professions.SKILL_LINES);
-- every other one is primary.
function Catalog.isSecondary(skillLine)
	return ns.Professions.SKILL_LINES[skillLine] == "secondary"
end

-- copies: Professions:list(). showSecondHand: the setting; while it is off,
-- second-hand professions are left out, your own characters' never.
-- lookups: { profession = function(skillLine), recipe = function(recipeID),
-- nickname = function(name) }, each giving the name to show, or nil: a
-- profession or recipe the game cannot name shows its ID, a character whose
-- identity does not show has no nickname. known: the game's professions, a
-- table keyed by skill line (Professions.SKILL_LINES), shown even when nobody
-- has them (nil for none). recipeData: the game's recipes, RecipeData's shape
-- (skill line to recipe IDs as keys), shown even when nobody knows them (nil
-- for none), except those only hidden second-hand professions know.
function Catalog.new(copies, showSecondHand, lookups, known, recipeData)
	local shown, hidden = {}, {}
	for _, copy in ipairs(copies) do
		if not copy.disputed then
			local list = (showSecondHand or copy.own or copy.firstHand ~= false) and shown or hidden
			list[#list + 1] = copy
		end
	end
	return setmetatable({
		copies = shown,
		hidden = hidden,
		lookups = lookups,
		known = known or {},
		recipeData = recipeData or {},
	}, Catalog)
end

local function named(lookup, id)
	return lookup and lookup(id) or tostring(id)
end

-- Sorts found by folded name, then by id, the other way round when descending;
-- before(a, b) comes first when it decides. Each name is folded once, not in
-- every comparison.
local function sortByName(found, idKey, before, descending)
	local folded = {}
	for _, item in ipairs(found) do
		folded[item] = ns.Memory.fold(item.name)
	end
	table.sort(found, function(a, b)
		local first = before and before(a, b)
		if first ~= nil then
			return first
		end
		if descending then
			a, b = b, a
		end
		if folded[a] ~= folded[b] then
			return folded[a] < folded[b]
		end
		return a[idKey] < b[idKey]
	end)
end

-- Every profession that shows: { skillLine, name, secondary, gathering,
-- recipes (how many distinct recipes its characters know), characters (how
-- many) }, the known ones and those heard of: the primary crafting ones, then
-- the primary gathering ones, then the secondary ones, each part by name.
function Catalog:professions()
	local found, bySkillLine = {}, {}
	local function add(skillLine)
		if not bySkillLine[skillLine] then
			bySkillLine[skillLine] = {
				skillLine = skillLine,
				name = named(self.lookups.profession, skillLine),
				secondary = Catalog.isSecondary(skillLine),
				gathering = ns.Professions.SKILL_LINES[skillLine] == "gathering",
				recipes = 0,
				characters = 0,
				known = {},
			}
			found[#found + 1] = bySkillLine[skillLine]
		end
		return bySkillLine[skillLine]
	end
	for skillLine in pairs(self.known) do
		add(skillLine)
	end
	for _, copy in ipairs(self.copies) do
		local profession = add(copy.skillLine)
		profession.characters = profession.characters + 1
		for _, recipe in ipairs(copy.recipes or {}) do
			if not profession.known[recipe] then
				profession.known[recipe] = true
				profession.recipes = profession.recipes + 1
			end
		end
	end
	for _, profession in ipairs(found) do
		profession.known = nil
	end
	sortByName(found, "skillLine", function(a, b)
		if a.secondary ~= b.secondary then
			return b.secondary
		end
		if a.gathering ~= b.gathering then
			return b.gathering
		end
	end)
	return found
end

-- A profession's recipes whose name contains the text, ignoring case and
-- accents: { recipe, name, skill (the skill level it needs, nil when
-- RecipeData does not list it), characters (how many know it, 0 for one of
-- the game's recipes nobody knows) }, by name; with
-- bySkill, by skill level first, those without one last; descending turns
-- both orders round, those without a skill level still last. The favorites (a
-- set of recipe IDs) come first, marked favorite, in the same order. knownOnly
-- leaves out the recipes nobody knows, but the favorites.
function Catalog:recipes(skillLine, text, bySkill, descending, favorites, knownOnly)
	favorites = favorites or {}
	local found, byRecipe = {}, {}
	local function add(id)
		local recipe = byRecipe[id]
		if not recipe then
			local _, skill = ns.Professions.recipe(id)
			recipe = {
				recipe = id,
				name = named(self.lookups.recipe, id),
				skill = skill,
				characters = 0,
				favorite = favorites[id] or nil,
			}
			byRecipe[id] = recipe
			if ns.Memory.matches(text, recipe.name) then
				found[#found + 1] = recipe
			end
		end
		return recipe
	end
	for _, copy in ipairs(self.copies) do
		if copy.skillLine == skillLine then
			for _, id in ipairs(copy.recipes or {}) do
				local recipe = add(id)
				recipe.characters = recipe.characters + 1
			end
		end
	end
	-- Not "nobody knows" one that hidden second-hand professions know.
	local hidden = {}
	for _, copy in ipairs(self.hidden) do
		if copy.skillLine == skillLine then
			for _, id in ipairs(copy.recipes or {}) do
				hidden[id] = true
			end
		end
	end
	for id in pairs(self.recipeData[skillLine] or {}) do
		if not hidden[id] then
			add(id)
		end
	end
	local function before(a, b)
		if a.favorite ~= b.favorite then
			return a.favorite == true
		end
		if bySkill and a.skill ~= b.skill then
			if not (a.skill and b.skill) then
				return b.skill == nil
			end
			return descending and a.skill > b.skill or not descending and a.skill < b.skill
		end
	end
	if knownOnly then
		local known = {}
		for _, recipe in ipairs(found) do
			if recipe.characters > 0 or recipe.favorite then
				known[#known + 1] = recipe
			end
		end
		found = known
	end
	sortByName(found, "recipe", before, descending)
	return found
end

-- A recipe's reagents' ({ item, count }) total price, and how many have none:
-- each at a vendor's price (sources.vendor), else, unless it binds on pickup
-- (sources.bound: it is left out), at an auction's (sources.auction); nil
-- when none has a price. Each source takes an item ID.
function Catalog.cost(reagents, sources)
	local total, priced, unpriced = 0, 0, 0
	for _, reagent in ipairs(reagents) do
		local price = sources.vendor(reagent.item)
		if not price and not sources.bound(reagent.item) then
			price = sources.auction(reagent.item)
			if not price then
				unpriced = unpriced + 1
			end
		end
		if price then
			total, priced = total + price * reagent.count, priced + 1
		end
	end
	if priced > 0 then
		return total, unpriced
	end
end

-- A character's row: { name, nickname, level, maxLevel, own, source, online }.
local function row(self, copy, online)
	return {
		name = copy.name,
		nickname = self.lookups.nickname and self.lookups.nickname(copy.name),
		level = copy.level,
		maxLevel = copy.maxLevel,
		own = copy.own,
		source = copy.source,
		online = online[copy.name] == true,
	}
end

local function byLevel(a, b)
	if a.level ~= b.level then
		return a.level > b.level
	end
	return a.name < b.name
end

-- Who knows a recipe of a profession, as rows: online first (online: a set
-- of names), then by skill level.
function Catalog:knowers(skillLine, recipe, online)
	local found = {}
	for _, copy in ipairs(self.copies) do
		if copy.skillLine == skillLine then
			for _, id in ipairs(copy.recipes or {}) do
				if id == recipe then
					found[#found + 1] = row(self, copy, online)
				end
			end
		end
	end
	table.sort(found, function(a, b)
		if a.online ~= b.online then
			return a.online
		end
		return byLevel(a, b)
	end)
	return found
end

-- A profession's characters whose name or nickname contains the text,
-- ignoring case and accents, as rows, by skill level.
function Catalog:characters(skillLine, text, online)
	local found = {}
	for _, copy in ipairs(self.copies) do
		if copy.skillLine == skillLine then
			local character = row(self, copy, online)
			if ns.Memory.matches(text, character.name, character.nickname) then
				found[#found + 1] = character
			end
		end
	end
	table.sort(found, byLevel)
	return found
end
