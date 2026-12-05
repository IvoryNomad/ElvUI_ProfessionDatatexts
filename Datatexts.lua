--[[
	ElvUI Profession Datatexts - datatext registration
	Names are stable and used by other plugins:
	  'Professions'                -> both primary professions
	  'Profession_<key>'           -> key = primary1, primary2, cooking, fishing, firstaid, archaeology
	Registered at file load so ElvUI's DataTexts module sees them when it initializes.
]]

local _, Engine = ...
local E = unpack(ElvUI)
local DT = E:GetModule('DataTexts')
local PDT = Engine.PDT

local _G = _G
local ipairs, format, wipe, tinsert, concat = ipairs, format, wipe, tinsert, table.concat
local IsShiftKeyDown = IsShiftKeyDown

local CATEGORY = _G.TRADE_SKILLS or 'Professions'

local function OnEnter()
	DT.tooltip:ClearLines()
	PDT:AddTooltipLines(DT.tooltip)
	DT.tooltip:Show()
end

-- Datatext events are handled centrally in Core.lua, which calls DT:ForceUpdate_DataText
-- for every name below. So the datatexts themselves register no events.

-- Summary: both primaries
do
	local name = PDT.SUMMARY_DATATEXT
	local parts = {}

	local function OnEvent(panel)
		local db = PDT:GetDB()
		wipe(parts)

		for _, key in ipairs({ 'primary1', 'primary2' }) do
			local entry = PDT:GetProfession(key)
			if entry then tinsert(parts, PDT:FormatText(entry, db.summaryFormat)) end
		end

		panel.text:SetText(#parts == 0 and 'No Professions' or concat(parts, db.separator or ' | '))
	end

	local function OnClick(_, button)
		if button == 'RightButton' then
			PDT:ToggleBook()
		else
			PDT:OpenProfession(IsShiftKeyDown() and 'primary2' or 'primary1')
		end
	end

	PDT.datatextNames[name] = true
	DT:RegisterDatatext(name, CATEGORY, nil, OnEvent, nil, OnClick, OnEnter, nil, CATEGORY)
end

-- One per profession slot
local function RegisterSlot(key)
	local name = PDT:GetDatatextName(key)
	local label = PDT:GetLabel(key)

	local function OnEvent(panel)
		local entry = PDT:GetProfession(key)
		if entry then
			panel.text:SetText(PDT:FormatText(entry))
		elseif PDT:GetDB().hideUnlearned then
			panel.text:SetText('')
		else
			panel.text:SetFormattedText('%s: |cff888888%s|r', label, _G.NONE or 'None')
		end
	end

	local function OnClick(_, button)
		if button == 'RightButton' then
			PDT:ToggleBook()
		else
			PDT:OpenProfession(key)
		end
	end

	PDT.datatextNames[name] = true
	DT:RegisterDatatext(name, CATEGORY, nil, OnEvent, nil, OnClick, OnEnter, nil, format('%s: %s', CATEGORY, label))
end

for _, key in ipairs(PDT.KEYS) do
	if PDT:IsKeyAvailable(key) then -- e.g. Comprehension is only registered for mages
		RegisterSlot(key)
	end
end
