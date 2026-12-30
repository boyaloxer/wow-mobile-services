-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- The first page: every kind of service, with its icon. A press opens its page.
local _, S = ...
local app, UI = S.app, WoWMobile.UI
local AT = "Interface\\AddOns\\WoWMobile_Services\\icons\\"

-- alone: it doesn't need the player's Wuber to be off. screen: its page. Without one it isn't made yet, and stands under the others. word(): what is going on there, or nil
local SERVICES = {
	{ id = "summons", name = "Summons", screen = "summons", word = function() local r = S.ride return r and not r.over and S.RideWord(r) end },
	{ id = "food", name = "Food and water", screen = "food", word = function() local o = S.order return o and not o.over and (o.stage == "waiting" and "Asking" or "On the way") end },
	{ id = "portals", name = "Portals", screen = "portals", alone = true, word = function() return S.GateOn() and S.GateWord(S.gate) end },
	{ id = "enchanting", name = "Enchanting" },
	{ id = "crafting", name = "Crafting" },
	{ id = "lockpicking", name = "Lockpicking" },
	{ id = "tanking", name = "Tanking" },
	{ id = "healing", name = "Healing" },
	{ id = "buffs", name = "Buffs" },
	{ id = "carries", name = "Carries" },
	{ id = "bounties", name = "Bounties" },
	{ id = "companion", name = "Companion" },
}
local ACROSS, ICON, HIGH = 3, 60, 104

-- the services that are made, or those that aren't, in rows of three
local function grid(scroll, wide, made)
	local g, n = CreateFrame("Frame", nil, scroll.body), 0
	for _, s in ipairs(SERVICES) do
		if (s.screen ~= nil) == made and (s.alone or not S.standDown) then
			local cell = CreateFrame("Button", nil, g)
			cell:SetSize(wide / ACROSS, HIGH)
			cell:SetPoint("TOPLEFT", g, "TOPLEFT", n % ACROSS * wide / ACROSS, -math.floor(n / ACROSS) * HIGH)
			local icon = UI.AppIcon(cell, ICON)
			icon:SetPoint("TOP", cell, "TOP", 0, -2)
			icon:SetApp({ icon = AT .. s.id, mark = AT .. s.id .. "_mark", marks = true })
			UI.Text(cell, s.name, { size = 12, weight = "medium", width = wide / ACROSS - 2, justify = "CENTER", color = made and "text" or "sub" }):SetPoint("TOP", icon, "BOTTOM", 0, -6)
			cell.word = UI.Text(cell, "", { size = 11, width = wide / ACROSS - 2, justify = "CENTER", color = "sub" })
			cell.word:SetPoint("TOP", icon, "BOTTOM", 0, -22)
			if not made then icon:SetAlpha(.45) end
			cell:SetScript("OnClick", function()
				if made then return app:Open(s.screen) end
				app:Alert({ title = s.name, text = "This one isn't ready yet. It comes in a later version.", buttons = { { "OK", primary = true } } })
			end)
			n = n + 1
			cell.service, g[n] = s, cell
		end
	end
	g:SetSize(wide, math.ceil(n / ACROSS) * HIGH)
	return g
end

app:AddScreen("main", {
	title = "Services",
	build = function(body)
		local wide = body:GetWidth() - 32
		local scroll = UI.Scroll(body)
		local ready
		if S.standDown then
			local notice = scroll:Add(CreateFrame("Frame", nil, scroll.body), 10)
			notice:SetSize(wide, 146)
			UI.Box(notice, 20, "surface")
			local title = UI.Text(notice, "Use Wuber", { size = 20, weight = "bold", width = wide - 32 })
			title:SetPoint("TOPLEFT", notice, "TOPLEFT", 16, -16)
			local why = UI.Text(notice, S.USE_THAT, { size = 14, width = wide - 32, lines = 5 })
			why:SetPoint("TOPLEFT", notice, "TOPLEFT", 16, -46)
			notice:SetHeight(46 + why:GetStringHeight() + 18)
			ready = scroll:Add(grid(scroll, wide, true), 10)
		else
			ready = scroll:Add(grid(scroll, wide, true), 10)
			scroll:Heading("Not ready yet")
			scroll:Add(grid(scroll, wide, false), 10)
		end
		local more = scroll:Add(UI.Group(scroll.body), 14)
		more:Row({ title = "Log", chevron = true, onClick = function() app:Open("log") end })
		more:Layout()
		function S.RedrawHome(opening) -- opening: the page isn't on the screen yet
			if not ready or not opening and not body:IsVisible() then return end
			for _, cell in ipairs(ready) do cell.word:SetText(cell.service.word() or "") end
		end
		scroll:Layout()
	end,
	onShow = function() S.RedrawHome(true) end,
})
