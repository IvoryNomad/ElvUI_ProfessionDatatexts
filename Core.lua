--[[
	ElvUI Profession Datatexts - Core
	Reads the player's professions once, caches them, and exposes them through a
	small public API so other ElvUI plugins (e.g. ElvUI Profession Bars) can use the
	same data, formatting, tooltip and click behaviour.

	Public API (API_VERSION 1). Get it with either:
	    local PDT = _G.ElvUI_ProfessionDatatexts
	    local PDT = E:GetModule('ProfessionDatatexts', true)

	  PDT.API_VERSION                    -> 1
	  PDT.KEYS                           -> { 'primary1', 'primary2', 'cooking', 'fishing', 'firstaid', 'archaeology', 'comprehension' }
	  PDT:IsKeyAvailable(key)            -> false for class-only keys on other classes (comprehension = mage only)
	  PDT.SUMMARY_DATATEXT               -> 'Professions' (ElvUI datatext name)
	  PDT:GetDatatextName(key)           -> ElvUI datatext name for a key, e.g. 'Profession_primary1'
	  PDT:GetProfessions()               -> ordered array of entries (do not modify)
	  PDT:GetProfession(key)             -> entry or nil
	  PDT:GetLabel(key)                  -> display label for a key ('Primary 1', 'Cooking', ...)
	  PDT:FormatText(entry, style)       -> string; style is optional, see FORMATS below
	  PDT:GetProgressColor(entry)        -> r, g, b (red -> yellow -> green by rank/maxRank)
	  PDT:AddTooltipLines(tooltip)       -> fills a GameTooltip-like object with the profession list
	  PDT:OpenProfession(keyOrEntry)     -> opens/closes that profession's window (book for fishing/archaeology)
	  PDT:ToggleBook()                   -> toggles the profession book
	  PDT:RegisterCallback(owner, func)  -> func(owner, professions) after every update
	  PDT:UnregisterCallback(owner)

	Entry fields: key, name, icon, rank, maxRank, modifier, skillLine, primary (bool)
	  modifier is the skill bonus as the Skills pane shows it (can be negative); use PDT:BonusString(entry) to display it.
	  Extra (debug) fields: professionModifier, tempPoints, source
]]

local AddOnName, Engine = ...
local E, L, V, P, G = unpack(ElvUI)

local PDT = E:NewModule('ProfessionDatatexts')
Engine.PDT = PDT
_G.ElvUI_ProfessionDatatexts = PDT

local _G = _G
local ipairs, pairs, select, format, wipe, tinsert = ipairs, pairs, select, format, wipe, tinsert
local strlower, type, pcall, next = strlower, type, pcall, next

local CreateFrame = CreateFrame
local HideUIPanel = HideUIPanel
local GetProfessions = _G.GetProfessions
local GetProfessionInfo = _G.GetProfessionInfo
local GetNumSkillLines = _G.GetNumSkillLines
local GetSkillLineInfo = _G.GetSkillLineInfo
local C_TradeSkillUI = _G.C_TradeSkillUI
local C_SkillInfo = _G.C_SkillInfo -- Forever: skill line data that matches the character sheet's Skills pane
local C_Timer = _G.C_Timer

PDT.API_VERSION = 1
PDT.SUMMARY_DATATEXT = 'Professions'
PDT.KEYS = { 'primary1', 'primary2', 'cooking', 'fishing', 'firstaid', 'archaeology', 'comprehension' }

-- Keys that only exist for some classes. The datatext is only registered for these classes,
-- and the entry only appears when the character actually has the skill.
PDT.CLASS_KEYS = { comprehension = 'MAGE' }

local _, playerClass = _G.UnitClass('player')
function PDT:IsKeyAvailable(key)
	local class = PDT.CLASS_KEYS[key]
	return not class or class == playerClass
end

---------------------------------------------------------------------------
-- Defaults (profile)
---------------------------------------------------------------------------
P.professionDatatexts = {
	textFormat = 'RANK_MAX',    -- see PDT.FORMATS ("150/300")
	summaryFormat = 'NAME_RANK',
	showIcon = false,
	showModifier = true,
	separator = ' | ',
	colorValue = false,         -- color the level with ElvUI's value color
	hideUnlearned = true,       -- per-profession datatexts show nothing instead of "None"
}

PDT.FORMATS = {
	NAME_RANK = 'Name 150',
	NAME_RANK_MAX = 'Name 150/300',
	NAME_PERCENT = 'Name 50%',
	RANK = '150',
	RANK_MAX = '150/300',
	NAME = 'Name',
}

G.professionDatatexts = {
	debug = false, -- toggle with /pdt debug; prints what the addon is doing to chat
}

local GetAddOnMetadata = (_G.C_AddOns and _G.C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
PDT.version = GetAddOnMetadata and GetAddOnMetadata(AddOnName, 'Version') or '?'

local PREFIX = '|cff1784d1Profession Datatexts|r: '

function PDT:Print(msg, ...)
	_G.print(PREFIX..(select('#', ...) > 0 and format(msg, ...) or msg))
end

function PDT:IsDebug()
	return E.global and E.global.professionDatatexts and E.global.professionDatatexts.debug
end

-- Only prints when debug mode is on.
function PDT:Debug(msg, ...)
	if PDT:IsDebug() then
		PDT:Print('|cff888888[debug]|r '..msg, ...)
	end
end

function PDT:GetDB()
	return (E.db and E.db.professionDatatexts) or P.professionDatatexts
end

---------------------------------------------------------------------------
-- Labels / secondary profession identification
---------------------------------------------------------------------------
local L_PRIMARY = _G.PRIMARY or 'Primary'

local SECONDARY = {
	{ key = 'cooking',     skillLine = 185, label = _G.PROFESSIONS_COOKING or 'Cooking',         english = 'cooking' },
	{ key = 'fishing',     skillLine = 356, label = _G.PROFESSIONS_FISHING or 'Fishing',         english = 'fishing' },
	{ key = 'firstaid',    skillLine = 129, label = _G.PROFESSIONS_FIRST_AID or 'First Aid',     english = 'first aid' },
	{ key = 'archaeology', skillLine = 794, label = _G.PROFESSIONS_ARCHAEOLOGY or 'Archaeology', english = 'archaeology' },
	-- Forever mage-only secondary skill. GetProfessions does not return it, so it is looked up in the
	-- skill lines: by ID first (3012, seen in game with /pdt), then by English name as a backup in case
	-- the ID differs on another realm or patch. Matching by ID is what makes it work on non-English clients.
	{ key = 'comprehension', skillLine = 3012, label = 'Comprehension', english = 'comprehension', skillLinesOnly = true },
}

local LABELS = { primary1 = L_PRIMARY..' 1', primary2 = L_PRIMARY..' 2' }
local secondaryBySkillLine, secondaryByEnglish = {}, {}
for _, info in ipairs(SECONDARY) do
	if info.skillLine then secondaryBySkillLine[info.skillLine] = info end
	secondaryByEnglish[info.english] = info
	LABELS[info.key] = info.label
end

-- No crafting window: clicking opens the profession book instead.
local NO_TRADESKILL_WINDOW = { fishing = true, archaeology = true, comprehension = true }

function PDT:GetLabel(key)
	return LABELS[key] or key
end

function PDT:GetDatatextName(key)
	return 'Profession_'..key
end

---------------------------------------------------------------------------
-- Scanning
---------------------------------------------------------------------------
local professions, byKey = {}, {}
local dirty = true

local function AddEntry(entry)
	tinsert(professions, entry)
	byKey[entry.key] = entry
end

local function ScanModern()
	local n = select('#', GetProfessions())
	local ids = { GetProfessions() }
	local primaryCount = 0

	for i = 1, n do
		local index = ids[i]
		if index then
			local name, icon, rank, maxRank, _, _, skillLine, modifier = GetProfessionInfo(index)
			if name then
				local entry = { name = name, icon = icon, rank = rank or 0, maxRank = maxRank or 0, modifier = modifier or 0, skillLine = skillLine }
				entry.professionModifier = entry.modifier -- what GetProfessionInfo reported, kept for /pdt

				-- GetProfessionInfo's bonus can differ from the Skills pane (e.g. +87 vs +90 for Fishing on Forever).
				-- When the skill line API exists, prefer its numbers so we match what the character sheet shows.
				local info = skillLine and C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID and C_SkillInfo.GetSkillLineInfoByID(skillLine)
				if not info and C_SkillInfo and C_SkillInfo.GetNumSkillLines and C_SkillInfo.GetSkillLineInfo then
					for line = 1, C_SkillInfo.GetNumSkillLines() do -- IDs did not match: find it by name instead
						local candidate = C_SkillInfo.GetSkillLineInfo(line)
						if candidate and not candidate.isHeader and candidate.name == name then
							info = candidate
							break
						end
					end
				end
				if info then
					entry.rank = info.rank or entry.rank
					entry.maxRank = info.maxRank or entry.maxRank
					entry.modifier = info.modifier or entry.modifier
					entry.tempPoints = info.tempPoints
					entry.source = 'C_SkillInfo'
				else
					entry.source = 'GetProfessionInfo'
				end
				local secondary = skillLine and secondaryBySkillLine[skillLine]

				if i <= 2 and not secondary then
					primaryCount = primaryCount + 1
					entry.key = 'primary'..primaryCount
					entry.primary = true
				elseif secondary then
					entry.key = secondary.key
				else
					entry.key = 'other'..i
				end

				AddEntry(entry)
			end
		end
	end
end

-- Fallback for classic-style clients without GetProfessions.
local function ScanSkillLines()
	local section, primaryCount = nil, 0
	local primaryHeader = strlower(_G.TRADE_SKILLS or 'Professions')
	local secondaryHeader = strlower(_G.SECONDARY_SKILLS or 'Secondary Skills')

	for i = 1, GetNumSkillLines() do
		local name, isHeader, _, rank, _, modifier, maxRank = GetSkillLineInfo(i)
		if name then
			local lower = strlower(name)
			if isHeader then
				if lower == primaryHeader then
					section = 'primary'
				elseif lower == secondaryHeader or lower == secondaryHeader..':' then
					section = 'secondary'
				else
					section = nil
				end
			elseif section then
				local entry = { name = name, rank = rank or 0, maxRank = maxRank or 0, modifier = modifier or 0 }
				local secondary = secondaryByEnglish[lower]

				if section == 'primary' and primaryCount < 2 then
					primaryCount = primaryCount + 1
					entry.key = 'primary'..primaryCount
					entry.primary = true
				elseif secondary then
					entry.key = secondary.key
				else
					entry.key = 'other'..i
				end

				AddEntry(entry)
			end
		end
	end
end

-- Skills that only show up in the skill lines (e.g. Comprehension on Forever).
local function ScanExtraSkillLines()
	if not (C_SkillInfo and C_SkillInfo.GetNumSkillLines and C_SkillInfo.GetSkillLineInfo) then return end

	for _, extra in ipairs(SECONDARY) do
		if extra.skillLinesOnly and not byKey[extra.key] and PDT:IsKeyAvailable(extra.key) then
			-- Fast path: ask for the skill line by ID directly.
			local info = extra.skillLine and C_SkillInfo.GetSkillLineInfoByID and C_SkillInfo.GetSkillLineInfoByID(extra.skillLine)
			-- maxRank > 0 guards against the API answering for a skill the character has not learned.
			local found = info and info.name and (info.maxRank or 0) > 0 and 'ID' or nil

			-- Backup: walk the skill list and match by ID or English name.
			if not found then
				info = nil
				for line = 1, C_SkillInfo.GetNumSkillLines() do
					local candidate = C_SkillInfo.GetSkillLineInfo(line)
					if candidate and not candidate.isHeader and (candidate.skillID == extra.skillLine or (candidate.name and strlower(candidate.name) == extra.english)) then
						info = candidate
						found = candidate.skillID == extra.skillLine and 'ID (list)' or 'name'
						break
					end
				end
			end

			if info then
				PDT:Debug('%s found by %s (skill line %s)', extra.key, found, tostring(info.skillID))
				AddEntry({
					key = extra.key, name = info.name, rank = info.rank or 0, maxRank = info.maxRank or 0,
					modifier = info.modifier or 0, tempPoints = info.tempPoints, skillLine = info.skillID or extra.skillLine,
					source = 'C_SkillInfo by '..found,
				})
			end
		end
	end
end

function PDT:Scan()
	wipe(professions)
	wipe(byKey)

	local source = 'none'
	if GetProfessions and GetProfessionInfo then
		source = 'GetProfessions'
		ScanModern()
		ScanExtraSkillLines()
	elseif GetNumSkillLines and GetSkillLineInfo then
		source = 'skill lines'
		ScanSkillLines()
	end

	dirty = false
	PDT.lastSource = source

	if PDT:IsDebug() then
		local names = {}
		for _, entry in ipairs(professions) do
			tinsert(names, format('%s=%s %d/%d', entry.key, entry.name, entry.rank, entry.maxRank))
		end
		PDT:Debug('scanned %d professions via %s: %s', #professions, source, #names > 0 and table.concat(names, ', ') or 'none')
	end
end

function PDT:GetProfessions()
	if dirty then PDT:Scan() end
	return professions
end

function PDT:GetProfession(key)
	if dirty then PDT:Scan() end
	return byKey[key]
end

-- Aliases requested by ElvUI Profession Bars. Work with both PDT.GetEntry(key) and PDT:GetEntry(key).
function PDT.GetEntry(a, b)
	return PDT:GetProfession(a == PDT and b or a)
end

function PDT.GetAll()
	return PDT:GetProfessions()
end

---------------------------------------------------------------------------
-- Formatting
---------------------------------------------------------------------------
-- "+90" in green or "-5" in red, like the character sheet; '' when there is no bonus.
function PDT:BonusString(entry)
	local mod = entry and entry.modifier or 0
	if mod > 0 then
		return format('|cff20ff20+%d|r', mod)
	elseif mod < 0 then
		return format('|cffff2020%d|r', mod)
	end
	return ''
end

function PDT:IconString(icon, size)
	if not icon then return '' end
	size = size or 12
	return format('|T%s:%d:%d:0:0:64:64:4:60:4:60|t ', icon, size, size)
end

function PDT:GetProgressColor(entry)
	local perc = (entry and entry.maxRank > 0) and (entry.rank / entry.maxRank) or 0
	return E:ColorGradient(perc, 1, .1, .1, 1, 1, .1, .1, 1, .1)
end

-- style: one of PDT.FORMATS keys. opts (optional): { icon = bool, color = hex or false, modifier = bool }
function PDT:FormatText(entry, style, opts)
	if not entry then return '' end
	local db = PDT:GetDB()
	style = style or db.textFormat
	opts = opts or {}

	local showIcon = opts.icon
	if showIcon == nil then showIcon = db.showIcon end
	local showModifier = opts.modifier
	if showModifier == nil then showModifier = db.showModifier end
	local hex = opts.color
	if hex == nil then hex = db.colorValue and E.media.hexvaluecolor or nil end

	local value
	if style == 'NAME' then
		value = nil
	elseif style == 'NAME_PERCENT' then
		value = format('%d%%', entry.maxRank > 0 and (entry.rank / entry.maxRank * 100) or 0)
	elseif (style == 'NAME_RANK_MAX' or style == 'RANK_MAX') and entry.maxRank > 0 then
		value = format('%d/%d', entry.rank, entry.maxRank)
	else
		value = format('%d', entry.rank)
	end

	if value and showModifier and entry.modifier and entry.modifier ~= 0 then
		value = format('%s %s', value, PDT:BonusString(entry))
	end
	if value and hex then
		value = hex..value..'|r'
	end

	local icon = showIcon and PDT:IconString(entry.icon) or ''
	if style == 'RANK' or style == 'RANK_MAX' then
		return icon..(value or '')
	elseif value then
		return format('%s%s %s', icon, entry.name, value)
	end
	return icon..entry.name
end

---------------------------------------------------------------------------
-- Tooltip
---------------------------------------------------------------------------
local function AddTooltipEntry(tooltip, entry)
	local r, g, b = PDT:GetProgressColor(entry)
	local level = entry.maxRank > 0 and format('%d/%d', entry.rank, entry.maxRank) or format('%d', entry.rank)
	if entry.modifier and entry.modifier ~= 0 then
		level = format('%s %s', level, PDT:BonusString(entry))
	end
	tooltip:AddDoubleLine(PDT:IconString(entry.icon, 14)..entry.name, level, 1, 1, 1, r, g, b)
end

function PDT:AddTooltipLines(tooltip, hideHints)
	local list = PDT:GetProfessions()
	tooltip:AddLine(_G.TRADE_SKILLS or 'Professions')

	if #list == 0 then
		tooltip:AddLine('No Professions', .7, .7, .7)
	else
		for pass = 1, 2 do
			local wantPrimary = pass == 1
			local header = false
			for _, entry in ipairs(list) do
				if (entry.primary and true or false) == wantPrimary then
					if not header then
						tooltip:AddLine(' ')
						tooltip:AddLine(wantPrimary and L_PRIMARY or (_G.SECONDARY or 'Secondary'), .6, .8, 1)
						header = true
					end
					AddTooltipEntry(tooltip, entry)
				end
			end
		end
	end

	if not hideHints then
		tooltip:AddLine(' ')
		tooltip:AddLine('|cffaaaaaaLeft Click:|r Open profession', 1, 1, 1)
		tooltip:AddLine('|cffaaaaaaRight Click:|r Open profession book', 1, 1, 1)
	end
end

---------------------------------------------------------------------------
-- Opening windows
---------------------------------------------------------------------------
local lastOpenedSkillLine

function PDT:ToggleBook()
	if _G.ToggleProfessionsBook then
		_G.ToggleProfessionsBook()
	elseif _G.ToggleSpellBook then
		_G.ToggleSpellBook(_G.BOOKTYPE_SPELL or 'spell')
	end
end

function PDT:OpenProfession(entry)
	if E:AlertCombat() then return end
	if type(entry) == 'string' then entry = PDT:GetProfession(entry) end

	if not entry or NO_TRADESKILL_WINDOW[entry.key] or not entry.skillLine then
		PDT:Debug('opening profession book (%s)', entry and entry.key or 'not learned')
		return PDT:ToggleBook()
	end

	local frame = _G.ProfessionsFrame or _G.TradeSkillFrame
	if frame and frame:IsShown() and lastOpenedSkillLine == entry.skillLine then
		HideUIPanel(frame)
		return
	end

	if C_TradeSkillUI and C_TradeSkillUI.OpenTradeSkill then
		local opened = C_TradeSkillUI.OpenTradeSkill(entry.skillLine)
		PDT:Debug('OpenTradeSkill(%s) for %s returned %s', tostring(entry.skillLine), entry.name, tostring(opened))
		if opened ~= false then
			lastOpenedSkillLine = entry.skillLine
			return
		end
	end

	PDT:ToggleBook()
end

---------------------------------------------------------------------------
-- Updates and callbacks
---------------------------------------------------------------------------
local callbacks = {}

function PDT:RegisterCallback(owner, func)
	callbacks[owner] = func
end

function PDT:UnregisterCallback(owner)
	callbacks[owner] = nil
end

PDT.datatextNames = {} -- filled by Datatexts.lua

function PDT:RefreshDatatexts()
	local DT = E:GetModule('DataTexts', true)
	if not (DT and DT.ForceUpdate_DataText) then return end
	for name in pairs(PDT.datatextNames) do
		DT:ForceUpdate_DataText(name)
	end
end

function PDT:Update()
	PDT:Scan()
	PDT:RefreshDatatexts()
	for owner, func in pairs(callbacks) do
		local ok, err = pcall(func, owner, professions)
		if not ok then E:Print('ProfessionDatatexts callback error: '..tostring(err)) end
	end
end

local pending = false
local function QueueUpdate(_, event)
	dirty = true
	if event then PDT:Debug('event %s', event) end
	if pending then return end
	pending = true
	C_Timer.After(0.2, function()
		pending = false
		PDT:Update()
	end)
end

local EVENTS = {
	'PLAYER_ENTERING_WORLD',
	'SKILL_LINES_CHANGED',
	'SKILL_LINE_SPECS_RANKS_CHANGED',
	'CHAT_MSG_SKILL',
	'TRADE_SKILL_LIST_UPDATE',
	'LEARNED_SPELL_IN_TAB',
	'LEARNED_SPELL_IN_SKILL_LINE',
}

function PDT:ProfileUpdate()
	PDT.db = E.db.professionDatatexts
	PDT:RefreshDatatexts()
end

function PDT:Initialize()
	PDT.db = E.db.professionDatatexts

	local frame = CreateFrame('Frame')
	for _, event in ipairs(EVENTS) do
		pcall(frame.RegisterEvent, frame, event) -- some events do not exist on every client
	end
	frame:SetScript('OnEvent', QueueUpdate)
	PDT.eventFrame = frame

	_G.hooksecurefunc(E, 'UpdateAll', PDT.ProfileUpdate)
	E.Libs.EP:RegisterPlugin(AddOnName, PDT.InsertOptions)

	QueueUpdate()

	local count = 0
	local DT = E:GetModule('DataTexts', true)
	for name in pairs(PDT.datatextNames) do
		if DT and DT.RegisteredDataTexts and DT.RegisteredDataTexts[name] then count = count + 1 end
	end
	PDT:Debug('loaded v%s (API %d), %d datatexts registered with ElvUI', PDT.version, PDT.API_VERSION, count)
end

---------------------------------------------------------------------------
-- Slash command: /pdt (status), /pdt debug (toggle debug output)
---------------------------------------------------------------------------
function PDT:PrintStatus()
	local client = (E.Forever and 'Forever') or (E.Retail and 'Retail') or (E.Classic and 'Classic') or 'other'
	PDT:Print('v%s loaded, client: %s, debug: %s', PDT.version, client, PDT:IsDebug() and 'on' or 'off')
	PDT:Print('profession source: %s', (GetProfessions and 'GetProfessions') or (GetNumSkillLines and 'skill lines') or 'none found')

	local DT = E:GetModule('DataTexts', true)
	local missing = {}
	for name in pairs(PDT.datatextNames) do
		if not (DT and DT.RegisteredDataTexts and DT.RegisteredDataTexts[name]) then tinsert(missing, name) end
	end
	PDT:Print('datatexts: %s', #missing == 0 and 'all registered' or ('missing '..table.concat(missing, ', ')))

	local list = PDT:GetProfessions()
	if #list == 0 then
		PDT:Print('no professions found')
	end
	for _, entry in ipairs(list) do
		PDT:Print('  %s: %s %d/%d bonus %d (GetProfessionInfo said %s, tempPoints %s, from %s), skillLine %s', entry.key, entry.name, entry.rank, entry.maxRank, entry.modifier or 0,
			tostring(entry.professionModifier), tostring(entry.tempPoints), tostring(entry.source), tostring(entry.skillLine))
	end
end

_G.SLASH_PROFESSIONDATATEXTS1 = '/pdt'
_G.SlashCmdList.PROFESSIONDATATEXTS = function(msg)
	msg = strlower(msg or '')
	if msg == 'debug' then
		local db = E.global.professionDatatexts
		db.debug = not db.debug
		PDT:Print('debug %s', db.debug and 'on' or 'off')
	else
		PDT:PrintStatus()
		PDT:Print('type /pdt debug to toggle debug messages')
	end
end

E:RegisterModule(PDT:GetName())
