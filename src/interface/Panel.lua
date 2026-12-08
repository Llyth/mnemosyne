-- Panel: the settings panel, one Mnemosyne page in the game's Options, AddOns,
-- also opened from the addon compartment (the minimap's addon drawer) and by
-- /mnemosyne settings. Part of the Interface adapter (decision 0004): it draws,
-- with the Settings panel's own templates, what the rest decides. The
-- registration buttons run the commands and the prompt's Keep anonymous, the
-- switches are the saved settings (Client's DEFAULTS), and the Status is the
-- status command's, with a button for the report command. The list of
-- identities is in Mnemosyne's window (Identities.lua).
local addonName, ns = ...

local L = ns.L
local Client = ns.Client
local Interface = ns.Interface
local commands = ns.commands

local WIDTH = 600 -- of the page's content; the Settings canvas is about 650 wide
local INDENT = 37 -- a label's inset under a section header, as in the Settings list
local COLUMN = 220 -- where the controls start, as the Settings list's checkboxes do
local LINE = 26

-- The switches, by category, in two columns (1 left, 2 right), each category
-- under the one before in its column: its heading, then each switch's setting
-- key, label and tooltip.
local CATEGORIES = {
	{
		1,
		L.PANEL_DISPLAY,
		{ "tooltip", L.PANEL_TOOLTIP, L.PANEL_TOOLTIP_HELP },
		{ "chat", L.PANEL_CHAT, L.PANEL_CHAT_HELP },
		{ "showSecondHand", L.PANEL_SECOND_HAND, L.PANEL_SECOND_HAND_HELP },
	},
	{
		1,
		L.PANEL_SHARING,
		{ "passOn", L.PANEL_PASS_ON, L.PANEL_PASS_ON_HELP },
		{ "everyone", L.PANEL_EVERYONE, L.PANEL_EVERYONE_HELP },
	},
	{
		1,
		L.PANEL_OTHER,
		{ "askStrangers", L.PANEL_ASK_STRANGERS, L.PANEL_ASK_STRANGERS_HELP },
		{ "offerReport", L.PANEL_OFFER_REPORT, L.PANEL_OFFER_REPORT_HELP },
	},
	{
		2,
		L.PROFESSIONS,
		{ "shareProfessions", L.PANEL_SHARE_PROFESSIONS, L.PANEL_SHARE_PROFESSIONS_HELP },
		{ "knownRecipesOnly", L.PANEL_KNOWN_RECIPES, L.PANEL_KNOWN_RECIPES_HELP },
	},
	{
		2,
		L.PROGRESS,
		{ "shareProgress", L.PANEL_SHARE_PROGRESS, L.PANEL_SHARE_PROGRESS_HELP },
		{ "progressEveryone", L.PROGRESS_EVERYONE, L.PANEL_PROGRESS_EVERYONE_HELP },
	},
}
local HALF = WIDTH / 2 -- a column's width
local HALF_COLUMN = HALF - 50 -- where a column's checkboxes go

local page = CreateFrame("Frame")
page:Hide()
local scroll = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 0, -8)
scroll:SetPoint("BOTTOMRIGHT", -28, 8)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(WIDTH, 1)
scroll:SetScrollChild(content)

-- A section header at top, WIDTH wide, or width wide at x.
local function header(parent, top, text, x, width)
	local frame = CreateFrame("Frame", nil, parent, "SettingsListSectionHeaderTemplate")
	frame:SetSize(width or WIDTH, 45)
	frame:SetPoint("TOPLEFT", x or 0, -top)
	frame.Title:SetText(text)
	return 45
end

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

-- Shared with Mnemosyne's window, which loads after this file.
ns.widgets = { text = text, fit = fit, button = button, onSearch = onSearch }

local title = text(content, "GameFontHighlightHuge", 7, 0, WIDTH)
title:SetText(addonName)
-- The fixed part of the page is laid out top to bottom: y is where the next
-- piece goes.
local y = 24

-- This character: its registration, the nickname and the buttons, or why a
-- trial account cannot register.
local refresh
y = y + header(content, y, L.PANEL_CHARACTER)
local registration = text(content, "GameFontHighlight", INDENT, y, WIDTH - INDENT)
y = y + LINE
local cannotRegister = text(content, "GameFontRed", INDENT, y, WIDTH - INDENT)
cannotRegister:SetText(L.PANEL_CANNOT_REGISTER)
local controls = CreateFrame("Frame", nil, content)
controls:SetPoint("TOPLEFT", 0, -y)
controls:SetSize(WIDTH, 2 * LINE)
text(controls, "GameFontNormal", INDENT, 4, COLUMN - INDENT):SetText(L.PANEL_NICKNAME)
local nickname = CreateFrame("EditBox", nil, controls, "InputBoxTemplate")
nickname:SetSize(180, 20)
nickname:SetPoint("TOPLEFT", COLUMN + 6, 0)
nickname:SetAutoFocus(false)
nickname:SetMaxLetters(ns.Protocol.MAX_NICKNAME_CHARACTERS)
local function register()
	-- Like the command: says in the chat frame why a nickname breaks the rules.
	if commands.register(nickname:GetText()) then
		nickname:ClearFocus()
	end
	refresh()
end
nickname:SetScript("OnEscapePressed", nickname.ClearFocus)
local registerButton = button(controls, L.PANEL_REGISTER, COLUMN, LINE, 110, register)
fit(registerButton, L.PANEL_CHANGE, L.PANEL_REGISTER) -- refresh switches it to Change
-- As in the prompt: nothing to register while the nickname is empty.
local function enableRegister()
	registerButton:SetEnabled(nickname:GetText():find("%S") ~= nil)
end
nickname:SetScript("OnTextChanged", enableRegister)
nickname:SetScript("OnEnterPressed", function()
	if registerButton:IsEnabled() then
		register()
	end
end)
local unregisterButton = button(controls, L.PANEL_UNREGISTER, COLUMN + 114, LINE, 110, function()
	commands.unregister()
	refresh()
end)
local anonymousButton = button(controls, L.PROMPT_ANONYMOUS, COLUMN + 228, LINE, 130, function()
	Interface.keepAnonymous()
	refresh()
end)
-- Each after the one before, however wide its translation made it.
unregisterButton:ClearAllPoints()
unregisterButton:SetPoint("LEFT", registerButton, "RIGHT", 4, 0)
anonymousButton:ClearAllPoints()
anonymousButton:SetPoint("LEFT", unregisterButton, "RIGHT", 4, 0)
y = y + 2 * LINE

-- The switches, each saved as it is clicked and read where it is used.
local checkboxes = {}
local columnY = { y, y } -- where each column's next piece goes
for _, category in ipairs(CATEGORIES) do
	local column = category[1]
	local x = (column - 1) * HALF
	columnY[column] = columnY[column] + header(content, columnY[column], category[2], x, HALF - 8)
	for i = 3, #category do
		local key, label, help = category[i][1], category[i][2], category[i][3]
		local switchY = columnY[column]
		text(content, "GameFontNormal", x + INDENT, switchY + 7, HALF_COLUMN - INDENT - 4):SetText(label)
		local checkbox = CreateFrame("CheckButton", nil, content, "SettingsCheckboxTemplate")
		checkbox:SetPoint("TOPLEFT", x + HALF_COLUMN, -switchY)
		checkbox:SetTooltipFunc(function()
			Settings.InitTooltip(label, help)
		end)
		checkbox:SetScript("OnClick", function()
			MnemosyneDB.settings[key] = checkbox:GetChecked()
			refresh() -- Show second-hand changes the status
			ns.Window.refresh() -- and the window's list
		end)
		checkboxes[key] = checkbox
		columnY[column] = switchY + LINE
	end
end
y = math.max(columnY[1], columnY[2])

-- The status, whose lines may wrap.
y = y + header(content, y, L.PANEL_STATUS)
-- On the header's line. commands.report is looked up on click (ReportWindow loads
-- after this file); its window is DIALOG strata, above the Settings panel's HIGH.
button(content, L.PANEL_REPORT, -WIDTH, y - 33, 130, function()
	commands.report()
end)
local status = text(content, "GameFontHighlight", INDENT, y, WIDTH - INDENT)
status:SetSpacing(4)

function refresh()
	if not Client.playerName() then
		return -- before login: nothing to show yet
	end
	local canSend = Client.canSend()
	registration:SetText(ns.recognition:registrationLine(Client.playerName()))
	controls:SetShown(canSend)
	cannotRegister:SetShown(not canSend)
	local name = Client.playerName()
	local state = ns.characters:state(name)
	if not nickname:HasFocus() then
		local offer = ns.characters:prompt(name, ns.memory:recall(name))
		local current = ns.characters:registration(name)
		nickname:SetText((current and current.nickname) or (offer and offer.nickname) or "")
	end
	enableRegister()
	registerButton:SetText(state == "registered" and L.PANEL_CHANGE or L.PANEL_REGISTER)
	unregisterButton:SetEnabled(state == "registered")
	anonymousButton:SetEnabled(state ~= "anonymous")

	for key, checkbox in pairs(checkboxes) do
		checkbox:SetChecked(MnemosyneDB.settings[key])
	end

	status:SetText(table.concat(ns.recognition:statusLines(ns.sync:recent(), Client.peerCount()), "\n"))
	content:SetHeight(y + status:GetStringHeight() + 8)
end

-- The Settings panel calls these on a canvas page: each time it shows it, and when
-- the player resets all settings to their defaults, which puts each switch
-- back as Client's DEFAULTS has it.
page.OnRefresh = refresh

-- Redraws the page while it shows: a switch changed from a tab's own button.
ns.Panel = {
	refresh = function()
		if page:IsVisible() then
			refresh()
		end
	end,
}
function page.OnDefault()
	for key, value in pairs(Client.DEFAULTS) do
		MnemosyneDB.settings[key] = value
	end
	refresh()
	ns.Window.refresh()
end

local category = Settings.RegisterCanvasLayoutCategory(page, addonName)
Settings.RegisterAddOnCategory(category)

local function open()
	Settings.OpenToCategory(category:GetID())
end
commands.settings = open

-- The addon compartment calls it by name (AddonCompartmentFunc in the .toc).
function Mnemosyne_OnAddonCompartmentClick()
	open()
end
