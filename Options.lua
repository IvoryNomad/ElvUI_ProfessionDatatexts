local _, Engine = ...
local E = unpack(ElvUI)
local PDT = Engine.PDT

local function Get(info)
	return PDT:GetDB()[info[#info]]
end

local function Set(info, value)
	PDT:GetDB()[info[#info]] = value
	PDT:RefreshDatatexts()
end

function PDT.InsertOptions()
	local ACH = E.Libs.ACH

	local group = ACH:Group('|cff1784d1Profession Datatexts|r', nil, 49, nil, Get, Set)
	E.Options.args.professionDatatexts = group

	local args = group.args
	args.header = ACH:Header('Profession Datatexts', 0)
	args.desc = ACH:Description('Pick these datatexts in DataTexts > Panels, under the "'..(_G.TRADE_SKILLS or 'Professions')..'" category. Other plugins such as Profession Bars can show them too.', 1)

	args.text = ACH:Group('Text', nil, 10)
	args.text.inline = true
	args.text.args.textFormat = ACH:Select('Single Profession Format', 'Used by the per-profession datatexts.', 1, PDT.FORMATS)
	args.text.args.summaryFormat = ACH:Select('Summary Format', 'Used by the "Professions" datatext, which shows both primaries.', 2, PDT.FORMATS)
	args.text.args.separator = ACH:Input('Summary Separator', nil, 3)
	args.text.args.showIcon = ACH:Toggle('Show Icon', nil, 4)
	args.text.args.showModifier = ACH:Toggle('Show Bonus (+X)', 'Show skill bonuses from gear or racials.', 5)
	args.text.args.colorValue = ACH:Toggle('Color Value', 'Color the skill level with ElvUI\'s value color.', 6)
	args.debugGroup = ACH:Group('Troubleshooting', nil, 90)
	args.debugGroup.inline = true
	args.debugGroup.args.debug = ACH:Toggle('Debug Messages', 'Print what the addon is doing to chat. Same as typing /pdt debug. Type /pdt for a status report.', 1, nil, nil, nil,
		function() return E.global.professionDatatexts.debug end,
		function(_, value) E.global.professionDatatexts.debug = value end)

	args.text.args.hideUnlearned = ACH:Toggle('Hide Unlearned', 'Per-profession datatexts show nothing instead of "None" when you do not have that profession.', 7)
end
