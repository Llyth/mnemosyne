-- Widgets: the pieces the Interface adapter's pages are built of (decision
-- 0004), shared by the settings panel and Mnemosyne's window: a label, a button
-- that fits its labels, a search box's wait, a scrolled list, and an item's
-- name and icon looked up in the game, with the views drawn again once the
-- data arrives.
local _, ns = ...

local ROW = 20 -- a scrolled list's row
local UNKNOWN_ICON = 134400 -- the question mark
local ITEM_WAIT = 0.2 -- a burst of items arriving draws a view once

local function text(parent, font, x, top, width)
	local label = parent:CreateFontString(nil, "OVERLAY", font)
	label:SetPoint("TOPLEFT", x, -top)
	label:SetWidth(width)
	label:SetJustifyH("LEFT")
	return label
end

-- Widens a button to fit the longest of its labels, so no translation spills out
-- of it; it is left showing the last one.
local function fit(frame, ...)
	local width = frame:GetWidth()
	for i = 1, select("#", ...) do
		frame:SetText((select(i, ...)))
		width = math.max(width, frame:GetFontString():GetStringWidth() + 24)
	end
	frame:SetWidth(width)
end

-- A button at least width wide, wider if its label needs it. A negative x places
-- its right edge that far from the parent's left, so it grows to the left.
local function button(parent, label, x, top, width, onClick)
	local frame = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	frame:SetSize(width, 22)
	fit(frame, label)
	if x < 0 then
		frame:SetPoint("TOPRIGHT", parent, "TOPLEFT", -x, -top)
	else
		frame:SetPoint("TOPLEFT", x, -top)
	end
	frame:SetScript("OnClick", onClick)
	return frame
end

-- Runs onSearch 0.2 seconds after the last change to a search box's text, so
-- typing a word searches once, not at each key.
local SEARCH_WAIT = 0.2
local function onSearch(box, search)
	local due
	box:HookScript("OnTextChanged", function()
		if due then
			due:Cancel()
		end
		due = C_Timer.NewTimer(SEARCH_WAIT, function()
			due = nil
			search()
		end)
	end)
end

local function hideTooltip()
	GameTooltip:Hide()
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

-- An item's name, or icon (the question mark), until the game has it: its data
-- is asked for, and the views (onItemData) are drawn again once an item asked
-- for arrives, not for every item the game loads (GET_ITEM_INFO_RECEIVED fires
-- for each).
local awaited = {}
local function await(item)
	if not awaited[item] then
		awaited[item] = true
		C_Item.RequestLoadItemDataByID(item)
	end
end

local function itemName(item)
	local name = C_Item.GetItemNameByID(item)
	if not name then
		await(item)
	end
	return name or ""
end

local function itemIcon(item)
	local icon = C_Item.GetItemIconByID(item)
	if not icon then
		await(item)
	end
	return icon or UNKNOWN_ICON
end

-- Each view's redraw soon, by the view.
local views = {}

-- Has view (a frame) drawn again by redraw(), while shown, ITEM_WAIT seconds
-- after an item asked for arrives, once for a burst. Returns that redraw soon,
-- for other events that call for it.
local function onItemData(view, redraw)
	local pending = false
	local function soon()
		if pending then
			return
		end
		pending = true
		C_Timer.After(ITEM_WAIT, function()
			pending = false
			if view:IsVisible() then
				redraw()
			end
		end)
	end
	views[view] = soon
	return soon
end

local events = CreateFrame("Frame")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
events:SetScript("OnEvent", function(_, _, item)
	if awaited[item] then
		awaited[item] = nil
		for _, soon in pairs(views) do
			soon()
		end
	end
end)

ns.widgets = {
	ROW = ROW,
	UNKNOWN_ICON = UNKNOWN_ICON,
	text = text,
	fit = fit,
	button = button,
	onSearch = onSearch,
	scrolledList = scrolledList,
	itemName = itemName,
	itemIcon = itemIcon,
	onItemData = onItemData,
}
