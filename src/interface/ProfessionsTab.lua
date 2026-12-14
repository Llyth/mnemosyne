-- ProfessionsTab: the window's Professions tab (decision 0008). Part of the
-- Interface adapter (decision 0004): it draws what Catalog gives, looking up
-- profession and recipe names in the game when shown. Its first page lists the
-- professions; a profession's page lists its recipes and its characters, and
-- a recipe hovered shows its tooltip, clicked shows who knows it, shift-clicked
-- is linked in chat, right-clicked is a favorite (kept on top, starred) or no
-- longer, and shift-right-clicked pins its tooltip. A recipe shown
-- also lists its reagents, under who knows it, with how many your bags and bank
-- hold.
local addonName, ns = ...

local L = ns.L
local Client = ns.Client
local Catalog = ns.Catalog
local commands = ns.commands
local text = ns.widgets.text

local WIDTH = ns.Window.WIDTH
local ROW = 20

-- One of your professions' name and icon (Client.ownProfessions), or nil.
local function ownProfession(skillLine)
	for _, profession in ipairs(Client.ownProfessions()) do
		if profession.skillLine == skillLine then
			return profession.name, profession.icon
		end
	end
end

-- The game's names, looked up when shown (decision 0008): one of yours as
-- GetProfessionInfo names it, the name your Professions window shows.
local lookups = {
	profession = function(skillLine)
		local name = ownProfession(skillLine)
		if name and name ~= "" then
			return name
		end
		name = C_TradeSkillUI.GetTradeSkillDisplayName(skillLine)
		if name and name ~= "" then
			return name
		end
		local info = C_TradeSkillUI.GetProfessionInfoBySkillLineID(skillLine)
		return info and info.professionName ~= "" and info.professionName or nil
	end,
	recipe = C_Spell.GetSpellName,
	nickname = function(name)
		local identity = ns.recognition:recall(name)
		return identity and ns.recognition:nickname(identity)
	end,
}

-- The game's professions' icons, by skill line: the game gives an icon only
-- for a profession the character has (GetProfessionInfo), not for another's.
local PROFESSION_ICONS = {
	[171] = "Interface\\Icons\\Trade_Alchemy",
	[164] = "Interface\\Icons\\Trade_BlackSmithing",
	[333] = "Interface\\Icons\\Trade_Engraving",
	[202] = "Interface\\Icons\\Trade_Engineering",
	[182] = "Interface\\Icons\\Trade_Herbalism",
	[165] = "Interface\\Icons\\Trade_LeatherWorking",
	[186] = "Interface\\Icons\\Trade_Mining",
	[393] = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",
	[197] = "Interface\\Icons\\Trade_Tailoring",
	[185] = "Interface\\Icons\\INV_Misc_Food_15",
	[129] = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
	[356] = "Interface\\Icons\\Trade_Fishing",
}
local UNKNOWN_ICON = 134400 -- the question mark

-- A profession's icon: the game's for one of yours, else the table's.
local function professionIcon(skillLine)
	local _, icon = ownProfession(skillLine)
	return icon or PROFESSION_ICONS[skillLine] or UNKNOWN_ICON
end

-- Recipes' crafted items (false for none) and icons, by recipe ID, looked up
-- once a session: a redraw shows every recipe row.
local items, icons = {}, {}

-- The item a recipe crafts, or nil (an enchant, or a recipe the game does not
-- know: the ID came from a peer).
local function craftedItem(recipeID)
	if items[recipeID] == nil then
		local ok, schematic = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
		local item = ok and schematic and schematic.outputItemID
		items[recipeID] = item and item ~= 0 and item or false
	end
	return items[recipeID] or nil
end

-- A recipe's icon: its item's, else its spell's, as the Professions window shows.
local function recipeIcon(recipeID)
	if not icons[recipeID] then
		local item = craftedItem(recipeID)
		icons[recipeID] = item and C_Item.GetItemIconByID(item) or C_Spell.GetSpellTexture(recipeID) or UNKNOWN_ICON
	end
	return icons[recipeID]
end

-- A recipe row's tooltip: the recipe link's (its reagents), else its item's,
-- right of the row.
local function showRecipe(row)
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	local link = C_TradeSkillUI.GetRecipeLink(row.recipe)
	local item = not link and craftedItem(row.recipe)
	if link then
		GameTooltip:SetHyperlink(link)
	elseif item then
		GameTooltip:SetItemByID(item)
	else
		GameTooltip:SetText(row.name:GetText())
	end
	GameTooltip:Show()
end

local function hideTooltip()
	GameTooltip:Hide()
end

-- Pins a recipe's tooltip as a clicked chat link does (SetItemRef): the recipe
-- link's, else its item's.
local function pinRecipe(recipeID)
	local item = craftedItem(recipeID)
	local link = C_TradeSkillUI.GetRecipeLink(recipeID) or item and "item:" .. item
	if not link then
		return
	end
	ShowUIPanel(ItemRefTooltip)
	if not ItemRefTooltip:IsShown() then
		ItemRefTooltip:SetOwner(UIParent, "ANCHOR_PRESERVE")
	end
	ItemRefTooltip:ItemRefSetHyperlink(link)
end

-- A recipe's reagents ({ item, count }), as its schematic gives them: the basic
-- ones, which the recipe always needs; empty for a recipe the game does not know.
local function reagents(recipeID)
	local found = {}
	local ok, schematic = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
	for _, slot in ipairs(ok and schematic and schematic.reagentSlotSchematics or {}) do
		local reagent = slot.reagents[1]
		if slot.reagentType == Enum.CraftingReagentType.Basic and reagent and reagent.itemID then
			table.insert(found, { item = reagent.itemID, count = slot.quantityRequired })
		end
	end
	return found
end

-- An item's name, empty until the game has it: its data is asked for, and the
-- views draw their reagents again once an item asked for arrives
-- (GET_ITEM_INFO_RECEIVED fires for every item the game loads).
local awaited = {}
local function itemName(item)
	local name = C_Item.GetItemNameByID(item)
	if not name and not awaited[item] then
		awaited[item] = true
		C_Item.RequestLoadItemDataByID(item)
	end
	return name or ""
end

-- Fills a row of the reagents list: its icon and name, and how many the recipe
-- needs (red when your bags and bank hold fewer), your bags hold and your bank
-- holds, as the Professions window counts them (ItemUtil.GetCraftingReagentCount).
local function fillReagent(row, reagent)
	row.item = reagent.item
	row.icon:SetTexture(C_Item.GetItemIconByID(reagent.item) or UNKNOWN_ICON)
	row.name:SetText(itemName(reagent.item))
	local bags = C_Item.GetItemCount(reagent.item)
	local all = C_Item.GetItemCount(reagent.item, true, false, true, true)
	row.need:SetText(reagent.count)
	row.need:SetTextColor((all < reagent.count and RED_FONT_COLOR or HIGHLIGHT_FONT_COLOR):GetRGB())
	row.bags:SetText(bags)
	row.bank:SetText(all - bags)
end

-- A price other addons give: a number of copper, else nil. What they give is
-- checked, not trusted; a call that fails gives nil.
local function copper(ok, value)
	return ok and type(value) == "number" and value >= 0 and value < 2 ^ 53 and math.floor(value) or nil
end

-- Where a reagent's price comes from (Catalog.cost), each taking an item ID.
local priceSources = {
	-- What a merchant sells it to you for: Naowh Forever's merchant data (not a
	-- public API: it may go). Not Auctionator's vendor price, which may be what a
	-- vendor pays you.
	vendor = function(item)
		local professions = NaowhForever and NaowhForever.Professions
		local vendors = type(professions) == "table" and professions.Vendors
		if type(vendors) == "table" and type(vendors.IsVendorItem) == "function" then
			local ok, sold = pcall(vendors.IsVendorItem, item)
			if ok and sold and type(vendors.Price) == "function" then
				return copper(pcall(vendors.Price, item))
			end
		end
	end,
	-- Binds on pickup, or a quest item (C_Item.GetItemInfo's bind type): never at
	-- auction.
	bound = function(item)
		local bind = select(14, C_Item.GetItemInfo(item))
		return bind == Enum.ItemBind.OnAcquire or bind == Enum.ItemBind.Quest
	end,
	-- Its auction price: Auctionator's public API (Naowh Forever answers it too
	-- when Auctionator is not installed), then Naowh Forever's own.
	auction = function(item)
		local api = Auctionator and Auctionator.API and Auctionator.API.v1
		local price = api and copper(pcall(api.GetAuctionPriceByItemID, addonName, item))
		if price then
			return price
		end
		if NaowhForever and type(NaowhForever.AuctionPrice) == "function" then
			return copper(pcall(NaowhForever.AuctionPrice, item))
		end
	end,
}

local function showReagent(row)
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:SetItemByID(row.item)
	GameTooltip:Show()
end

-- A scrolled list of clickable rows, at x, width wide, under top. Each row has
-- the font strings of columns ({ key, x, width }) and an icon at x 7, empty
-- until set; onClick(row) on a click, onEnter(row) on hover if given. Only the
-- rows that fit are created, and filled again as the list scrolls: peers' data
-- can make a list of thousands, and a frame is never freed. build(row), if
-- given, adds to each row as it is created.
local function scrolledList(parent, x, top, width, columns, onClick, onEnter, build)
	local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", x, -top)
	scroll:SetPoint("BOTTOMLEFT", x, 0)
	scroll:SetWidth(width - 28)
	local list = CreateFrame("Frame", nil, scroll)
	list:SetSize(width - 28, 1)
	scroll:SetScrollChild(list)
	list.empty = text(list, "GameFontDisableSmall", 7, 4, width - 35)
	list.rows = {}
	local count, fill = 0, nil -- what show was last given

	local function newRow()
		local row = CreateFrame("Button", nil, list)
		row:SetSize(width - 28, ROW)
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		for _, column in ipairs(columns) do
			row[column[1]] = text(row, "GameFontHighlightSmall", column[2], 4, column[3])
			row[column[1]]:SetWordWrap(false)
		end
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(16, 16)
		row.icon:SetPoint("LEFT", 7, 0)
		row:SetScript("OnClick", onClick)
		if onEnter then
			row:SetScript("OnEnter", onEnter)
			row:SetScript("OnLeave", hideTooltip)
		end
		if build then
			build(row)
		end
		return row
	end

	-- Fills the rows in view at the current scroll (within the list's new
	-- height, should it have shrunk), placed where the i-th row of the list
	-- goes, and hides the others.
	local function draw()
		local height = scroll:GetHeight()
		local offset = math.min(scroll:GetVerticalScroll(), math.max(0, list:GetHeight() - height))
		local first = math.floor(offset / ROW) + 1
		local last = math.min(count, first + math.ceil(height / ROW))
		local drawn = 0
		for i = first, last do
			drawn = drawn + 1
			local row = list.rows[drawn] or newRow()
			list.rows[drawn] = row
			row:SetPoint("TOPLEFT", 0, -((i - 1) * ROW))
			row:UnlockHighlight()
			row:SetAlpha(1)
			fill(row, i)
			row:Show()
			-- The row under the mouse now shows another line: its tooltip follows.
			if onEnter and GameTooltip:IsOwned(row) then
				onEnter(row)
			end
		end
		for i = drawn + 1, #list.rows do
			list.rows[i]:Hide()
		end
	end
	scroll:HookScript("OnVerticalScroll", draw)
	scroll:HookScript("OnSizeChanged", draw)

	-- Shows count rows, filling each with fill(row, i) as it comes into view;
	-- empty when none.
	function list:show(newCount, newFill, empty)
		count, fill = newCount, newFill
		self.empty:SetText(count == 0 and empty or "")
		self:SetHeight(count * ROW + 20)
		draw()
	end
	return list
end

-- Fills a row of the characters list from a Catalog row.
local function fillPerson(row, character)
	row.name:SetText(character.name)
	row.nickname:SetText(character.nickname or "")
	local skill = ("%d/%d"):format(character.level, character.maxLevel)
	row.skill:SetText(character.source and L.SECOND_HAND:format(skill) or skill)
	row.heard:SetText(
		character.own and L.PANEL_YOURS or character.source and L.PANEL_FROM:format(character.source) or ""
	)
	row.own = character.own
	row:SetAlpha(character.online and 1 or 0.6)
end

-- Builds the professions' view in content, viewWidth wide: Mnemosyne's window's
-- Professions tab, and the Guild & Communities window's (CommunitiesTab.lua).
-- Each view keeps its own page and selection.
local function newView(content, viewWidth)
	local refresh
	local RECIPES_WIDTH = math.floor(290 * viewWidth / WIDTH) -- the recipes list, left of the characters list
	local catalog, professions -- the Catalog and its professions, kept until the data changes
	local skillLine, recipe -- the profession and recipe selected, nil for none

	-- The first page: the professions as tiles, primary then secondary, laid out
	-- to fill the tab.
	local overview = CreateFrame("Frame", nil, content)
	overview:SetAllPoints()
	local GAP, HEADING = 6, 22
	local TILE_HEIGHT = 90 -- the icon, name and counts, about 82, and a margin
	local headings =
		{ text(overview, "GameFontNormal", 7, 4, viewWidth), text(overview, "GameFontNormal", 7, 4, viewWidth) }
	local tiles = {}

	-- The i-th tile: a profession's icon, name, recipe and character counts.
	local function tile(i)
		if not tiles[i] then
			local button = CreateFrame("Button", nil, overview)
			local background = button:CreateTexture(nil, "BACKGROUND")
			background:SetAllPoints()
			background:SetColorTexture(1, 1, 1, 0.06)
			button:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
			button.icon = button:CreateTexture(nil, "ARTWORK")
			button.icon:SetSize(36, 36)
			button.name = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			button.name:SetPoint("TOP", button.icon, "BOTTOM", 0, -6)
			button.name:SetWordWrap(false)
			button.recipes = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			button.recipes:SetPoint("TOP", button.name, "BOTTOM", 0, -4)
			button.characters = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			button.characters:SetPoint("TOP", button.recipes, "BOTTOM", 0, -2)
			button:SetScript("OnClick", function(self)
				skillLine, recipe = self.skillLine, nil
				refresh()
			end)
			tiles[i] = button
		end
		return tiles[i]
	end

	-- Lays the professions out as tiles filling the overview: the column count
	-- giving the biggest tiles, at most twice as wide as high, among those tall
	-- enough for their content when one is. The gathering
	-- professions start their own row, under the Primary heading too.
	local HEADING_OF = { 1, 1, 2 } -- crafting, gathering, secondary
	local function layOut(found)
		local sections = { {}, {}, {} }
		for _, profession in ipairs(found) do
			table.insert(sections[profession.secondary and 3 or profession.gathering and 2 or 1], profession)
		end
		local width, height = overview:GetSize()
		local primary = #sections[1] + #sections[2] > 0
		local headed = (primary and 1 or 0) + (#sections[3] > 0 and 1 or 0)
		local free = height - headed * HEADING
		local function rows(columns)
			local count = 0
			for _, section in ipairs(sections) do
				count = count + math.ceil(#section / columns)
			end
			return count
		end
		-- Tiles tall enough for their content first, then the biggest.
		local columns, best, fits = 1, 0, false
		for count = 1, math.max(#sections[1], #sections[2], #sections[3]) do
			local size = math.min(width / count, 2 * free / rows(count))
			local tall = free / rows(count) - GAP >= TILE_HEIGHT
			if (tall and not fits) or (tall == fits and size > best) then
				columns, best, fits = count, size, tall
			end
		end
		local tileWidth, tileHeight = width / columns - GAP, free / rows(columns) - GAP
		local y, shown = 0, 0
		headings[1]:SetShown(primary)
		headings[2]:SetShown(#sections[3] > 0)
		local placed = {}
		for i, section in ipairs(sections) do
			local h = HEADING_OF[i]
			if #section > 0 and not placed[h] then
				placed[h] = true
				headings[h]:SetText(h == 1 and L.PROFESSIONS_PRIMARY or L.PROFESSIONS_SECONDARY)
				headings[h]:SetPoint("TOPLEFT", 7, -(y + 4))
				y = y + HEADING
			end
			if #section > 0 then
				for j, profession in ipairs(section) do
					shown = shown + 1
					local button = tile(shown)
					button.skillLine = profession.skillLine
					button:SetSize(tileWidth, tileHeight)
					button:SetPoint(
						"TOPLEFT",
						((j - 1) % columns) * (tileWidth + GAP),
						-(y + math.floor((j - 1) / columns) * (tileHeight + GAP))
					)
					-- The icon, name and counts (about 82 high) centred in the tile.
					button.icon:SetPoint("TOP", 0, -math.max(4, (tileHeight - 82) / 2))
					button.icon:SetTexture(professionIcon(profession.skillLine))
					button.name:SetWidth(tileWidth - 8)
					button.name:SetText(profession.name)
					button.recipes:SetText(L.PROFESSIONS_RECIPE_COUNT:format(profession.recipes))
					button.characters:SetText(L.PROFESSIONS_CHARACTER_COUNT:format(profession.characters))
					button:Show()
				end
				y = y + math.ceil(#section / columns) * (tileHeight + GAP)
			end
		end
		for i = shown + 1, #tiles do
			tiles[i]:Hide()
		end
	end

	-- A profession's page.
	local page = CreateFrame("Frame", nil, content)
	page:SetAllPoints()
	ns.widgets.button(page, L.PROFESSIONS_BACK, 4, 2, 70, function()
		skillLine, recipe = nil, nil
		refresh()
	end)
	local titleIcon = page:CreateTexture(nil, "ARTWORK")
	titleIcon:SetSize(20, 20)
	titleIcon:SetPoint("TOPLEFT", 90, -3)
	local title = text(page, "GameFontNormalLarge", 114, 6, viewWidth - 424)
	local search = CreateFrame("EditBox", nil, page, "SearchBoxTemplate")
	search:SetSize(260, 20)
	search:SetPoint("TOPRIGHT", -8, -4)
	-- Every recipe, or only those someone you know knows (and the favorites):
	-- left of the search box, saved for the account, as the settings' switch.
	local show = ns.widgets.button(page, L.PROFESSIONS_SHOW_ALL, 0, 3, 1, function()
		MnemosyneDB.settings.knownRecipesOnly = not MnemosyneDB.settings.knownRecipesOnly or nil
		-- Both views, and the settings' switch should the panel show.
		ns.Window.refresh("professions")
		ns.Panel.refresh()
	end)
	ns.widgets.fit(show, L.PROFESSIONS_SHOW_KNOWN, L.PROFESSIONS_SHOW_ALL)
	show:ClearAllPoints()
	show:SetPoint("RIGHT", search, "LEFT", -10, 0)
	title:SetWidth(viewWidth - 424 - show:GetWidth())
	search.Instructions:SetText(L.PROFESSIONS_SEARCH)
	ns.widgets.onSearch(search, function()
		refresh()
	end)
	local recipesHeading = text(page, "GameFontNormalSmall", 7, 36, RECIPES_WIDTH - 14)
	recipesHeading:SetText(L.PROFESSIONS_RECIPES)
	recipesHeading:SetWordWrap(false)
	-- The recipes' sort, by name or by skill level then name, and its direction,
	-- ascending or descending: two buttons left of the list's scroll bar, saved
	-- for the account. Both as narrow as their labels, so the heading shows in
	-- every locale.
	local order = ns.widgets.button(page, L.PROFESSIONS_ASCENDING, -(RECIPES_WIDTH - 30), 30, 1, function()
		MnemosyneDB.settings.sortRecipesDescending = not MnemosyneDB.settings.sortRecipesDescending or nil
		refresh()
	end)
	ns.widgets.fit(order, L.PROFESSIONS_DESCENDING, L.PROFESSIONS_ASCENDING)
	-- The direction's arrow, right of the label: the Auction House's sort arrow,
	-- flipped as it flips it.
	local arrow = order:CreateTexture(nil, "ARTWORK")
	arrow:SetAtlas("auctionhouse-ui-sortarrow", true)
	order:SetWidth(order:GetWidth() + arrow:GetWidth() + 2)
	order:GetFontString():SetPoint("CENTER", -(arrow:GetWidth() + 2) / 2, 0)
	arrow:SetPoint("LEFT", order:GetFontString(), "RIGHT", 2, 0)
	local sort = ns.widgets.button(page, L.PROFESSIONS_SORT_NAME, 0, 30, 1, function()
		MnemosyneDB.settings.sortRecipesBySkill = not MnemosyneDB.settings.sortRecipesBySkill or nil
		refresh()
	end)
	ns.widgets.fit(sort, L.PROFESSIONS_SORT_SKILL, L.PROFESSIONS_SORT_NAME)
	sort:ClearAllPoints()
	sort:SetPoint("TOPRIGHT", order, "TOPLEFT", -4, 0)
	-- The heading gives way to the buttons, cut short in a narrow view.
	recipesHeading:SetWidth(math.max(1, RECIPES_WIDTH - 30 - order:GetWidth() - sort:GetWidth() - 4 - 7 - 4))
	local recipes = scrolledList(
		page,
		0,
		52,
		RECIPES_WIDTH,
		{
			{ "name", 27, RECIPES_WIDTH - 115 }, -- the star after it
			{ "count", RECIPES_WIDTH - 68, 40 },
		},
		function(row, button)
			if button == "RightButton" then
				if IsShiftKeyDown() then
					pinRecipe(row.recipe)
				else
					local favorites = MnemosyneDB.favoriteRecipes
					favorites[row.recipe] = not favorites[row.recipe] or nil
					ns.Window.refresh("professions") -- both views, the Guild & Communities window's too
				end
				return
			end
			-- With a modifier, Blizzard's own handling of a clicked link: in chat.
			local link = IsModifiedClick() and C_TradeSkillUI.GetRecipeLink(row.recipe)
			local inner = link and link:match("|H(.-)|h")
			if inner then
				SetItemRef(inner, link, "LeftButton")
				return
			end
			recipe = recipe ~= row.recipe and row.recipe or nil
			refresh()
		end,
		showRecipe,
		function(row)
			row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
			-- A favorite's star, left of the count.
			row.star = row:CreateTexture(nil, "ARTWORK")
			row.star:SetAtlas("auctionhouse-icon-favorite")
			row.star:SetSize(13, 13)
			row.star:SetPoint("RIGHT", row, "LEFT", RECIPES_WIDTH - 72, 0)
		end
	)
	local headingIcon = page:CreateTexture(nil, "ARTWORK")
	headingIcon:SetSize(14, 14)
	headingIcon:SetPoint("TOPLEFT", RECIPES_WIDTH + 7, -35)
	local heading = text(page, "GameFontNormalSmall", RECIPES_WIDTH + 7, 36, viewWidth - RECIPES_WIDTH - 32)
	local PEOPLE_WIDTH = viewWidth - RECIPES_WIDTH
	local scale = viewWidth / WIDTH -- the columns shrink in a narrower view
	local people = scrolledList(page, RECIPES_WIDTH, 52, PEOPLE_WIDTH, {
		{ "name", 7, math.floor(125 * scale) },
		{ "nickname", math.floor(135 * scale), math.floor(85 * scale) },
		{ "skill", math.floor(223 * scale), 60 },
		{ "heard", math.floor(285 * scale), math.floor(95 * scale) },
	}, function(row)
		if not row.own then
			ChatFrameUtil.SendTell(row.name:GetText())
		end
	end)
	-- The selected recipe's reagents, in the lower half, under who knows it:
	-- Need, Bags and Bank columns, headed on the Reagents heading's line.
	local lower = CreateFrame("Frame", nil, page)
	lower:SetPoint("TOPLEFT", page, "LEFT", RECIPES_WIDTH, 0)
	lower:SetPoint("BOTTOMRIGHT")
	local COLUMN = math.floor(50 * scale)
	local columnsX = PEOPLE_WIDTH - 28 - 3 * COLUMN
	local reagentsHeading = text(lower, "GameFontNormalSmall", 7, 4, columnsX - 7 - 4)
	reagentsHeading:SetText(L.PROFESSIONS_REAGENTS)
	reagentsHeading:SetWordWrap(false)
	local reagentList = scrolledList(lower, 0, 20, PEOPLE_WIDTH, {
		{ "name", 27, columnsX - 27 - 4 },
		{ "need", columnsX, COLUMN },
		{ "bags", columnsX + COLUMN, COLUMN },
		{ "bank", columnsX + 2 * COLUMN, COLUMN },
	}, function() end, showReagent)
	-- Under the list, at its bottom left: what one recipe's reagents cost, at a
	-- vendor's price or else at auction, by Auctionator's prices, else Naowh
	-- Forever's; a reagent that binds on pickup and no vendor sells is left out.
	reagentList:GetParent():SetPoint("BOTTOMLEFT", 0, 20)
	local cost = text(lower, "GameFontHighlightSmall", 7, 0, PEOPLE_WIDTH - 35)
	cost:ClearAllPoints()
	cost:SetPoint("BOTTOMLEFT", 7, 4)
	cost:SetWordWrap(false)
	for i, label in ipairs({ L.PROFESSIONS_NEED, L.PROFESSIONS_BAGS, L.PROFESSIONS_BANK }) do
		local columnHeading = text(lower, "GameFontNormalSmall", columnsX + (i - 1) * COLUMN, 4, COLUMN)
		columnHeading:SetText(label)
		columnHeading:SetWordWrap(false)
	end

	local function drawReagents()
		local list = reagents(recipe)
		reagentList:show(#list, function(row, i)
			fillReagent(row, list[i])
		end, L.PROFESSIONS_NO_REAGENTS)
		local total, unpriced = Catalog.cost(list, priceSources)
		local line = total and L.PROFESSIONS_TOTAL_COST:format(GetMoneyString(total, true)) or ""
		if total and unpriced > 0 then
			line = line .. " " .. L.PROFESSIONS_UNPRICED:format(unpriced)
		end
		cost:SetText(line)
	end
	-- Your bags change, or an item's name arrives: the reagents shown follow.
	local events = CreateFrame("Frame", nil, page)
	events:RegisterEvent("BAG_UPDATE_DELAYED")
	events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
	-- A burst of events (one per item arriving) draws them once, 0.2 seconds on,
	-- as ProgressTab does.
	local redrawPending = false
	events:SetScript("OnEvent", function(_, event, item)
		-- Kept once asked for: both views (this window's, the Guild & Communities
		-- window's) wait for the same items.
		if event == "GET_ITEM_INFO_RECEIVED" and not awaited[item] or redrawPending then
			return
		end
		redrawPending = true
		C_Timer.After(0.2, function()
			redrawPending = false
			if recipe and page:IsVisible() then
				drawReagents()
			end
		end)
	end)

	function refresh()
		if not Client.playerName() then
			return -- before login: nothing to show yet
		end
		if not catalog then
			local SKILL_LINES = ns.Professions.SKILL_LINES
			catalog = Catalog.new(
				ns.professions:list(),
				MnemosyneDB.settings.showSecondHand,
				lookups,
				SKILL_LINES,
				ns.RecipeData
			)
			professions = catalog:professions()
		end
		local shown
		for _, profession in ipairs(professions) do
			if profession.skillLine == skillLine then
				shown = profession
			end
		end
		overview:SetShown(not shown)
		page:SetShown(shown ~= nil)
		if not shown then
			skillLine, recipe = nil, nil
			layOut(professions)
			return
		end
		title:SetText(shown.name)
		titleIcon:SetTexture(professionIcon(skillLine))
		local wanted = search:GetText()
		local online = Client.onlineNames()
		local bySkill = MnemosyneDB.settings.sortRecipesBySkill == true
		sort:SetText(bySkill and L.PROFESSIONS_SORT_SKILL or L.PROFESSIONS_SORT_NAME)
		local descending = MnemosyneDB.settings.sortRecipesDescending == true
		order:SetText(descending and L.PROFESSIONS_DESCENDING or L.PROFESSIONS_ASCENDING)
		if descending then
			arrow:SetTexCoord(0, 1, 0, 1)
		else
			arrow:SetTexCoord(0, 1, 1, 0)
		end
		local knownOnly = MnemosyneDB.settings.knownRecipesOnly == true
		show:SetText(knownOnly and L.PROFESSIONS_SHOW_KNOWN or L.PROFESSIONS_SHOW_ALL)
		local recipeList =
			catalog:recipes(skillLine, wanted, bySkill, descending, MnemosyneDB.favoriteRecipes, knownOnly)
		recipes:show(#recipeList, function(row, i)
			row.recipe = recipeList[i].recipe
			row.name:SetText(recipeList[i].name)
			row.icon:SetTexture(recipeIcon(row.recipe))
			row.count:SetText(recipeList[i].characters)
			row.star:SetShown(recipeList[i].favorite == true)
			if row.recipe == recipe then
				row:LockHighlight()
			end
		end, L.PROFESSIONS_NO_RECIPE)
		local characters
		headingIcon:SetTexture(recipe and recipeIcon(recipe) or nil)
		heading:SetPoint("TOPLEFT", RECIPES_WIDTH + (recipe and 25 or 7), -36)
		-- A recipe shown: who knows it in the upper half, its reagents in the lower.
		lower:SetShown(recipe ~= nil)
		if recipe then
			people:GetParent():SetPoint("BOTTOMLEFT", lower, "TOPLEFT", 0, 4)
			drawReagents()
		else
			people:GetParent():SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", RECIPES_WIDTH, 0)
		end
		if recipe then
			heading:SetText(L.PROFESSIONS_KNOWN_BY:format(lookups.recipe(recipe) or recipe))
			characters = catalog:knowers(skillLine, recipe, online)
		else
			heading:SetText(L.PROFESSIONS_CHARACTERS)
			characters = catalog:characters(skillLine, wanted, online)
		end
		people:show(#characters, function(row, i)
			fillPerson(row, characters[i])
		end, recipe and L.PROFESSIONS_NOBODY_KNOWS or "")
	end
	-- From outside (Window.refresh, on showing), the professions, your own or the
	-- setting may have changed: the Catalog is built again. A search, a click or
	-- Back keeps it.
	local function rebuild()
		catalog = nil
		refresh()
	end
	content.refresh = rebuild
	content:SetScript("OnShow", rebuild)
end

local ProfessionsTab = {}
ns.ProfessionsTab = ProfessionsTab
ProfessionsTab.newView = newView
ProfessionsTab.scrolledList = scrolledList

newView(ns.Window.addTab("professions", L.PROFESSIONS), WIDTH)

commands.professions = function()
	ns.Window.open("professions")
end
