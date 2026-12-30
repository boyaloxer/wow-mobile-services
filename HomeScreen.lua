-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- The first page: every kind of service, with its icon. A press opens its page.
local _, S = ...
local app, UI = S.app, WoWMobile.UI
local AT = "Interface\\AddOns\\WoWMobile_Services\\icons\\"

local function many(n, one, more) return n == 1 and "One " .. one or n .. " " .. more end
local function from(list, price) -- the lowest price in a list
	local least
	for _, d in pairs(list) do local p = price(d) least = p and (not least or p < least) and p or least end
	return least and (least == 0 and ", from free" or ", from " .. S.Money(least)) or ""
end
local function size(list) local n = 0 for _ in pairs(list) do n = n + 1 end return n end
-- alone: it doesn't need the player's Wuber to be off. screen: its page. Without one it isn't made yet, and stands under the others.
-- going(): what is on its way there, or nil. now(): who offers it, or nil. about: what it is
local SERVICES = {
	{ id = "summons", name = "Summons", screen = "summons", about = "A warlock brings you to them", going = function() local r = S.ride return r and not r.over and S.RideWord(r) end,
		now = function() local l = S.Offers() return l[1] and many(#l, "warlock", "warlocks") .. from(l, function(d) return d.price end) end },
	{ id = "food", name = "Food and water", screen = "food", about = "A mage brings it to you", going = function() local o = S.order return o and not o.over and (o.stage == "waiting" and "Asking" or "On the way") end,
		now = function() return next(S.mages) and many(size(S.mages), "mage", "mages") .. from(S.mages, function(c) return c.fee end) end },
	{ id = "portals", name = "Portals", screen = "portals", alone = true, about = "A mage opens one for you", going = function() return S.GateOn() and S.GateWord(S.gate) end,
		now = function()
			local seen = {}
			for _, g in pairs(S.gates) do seen[g.key] = true end
			return next(seen) and many(size(seen), "mage", "mages") .. from(S.gates, function(g) local p for _, i in ipairs(S.OurCities()) do local c = g.prices[i] p = c and (not p or c < p) and c or p end return p end)
		end },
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
local ACROSS, ICON, HIGH = 3, 52, 84

-- the services that are made: a row for each, with what goes on there
local function made(scroll)
	local g = UI.Group(scroll.body)
	for _, s in ipairs(SERVICES) do
		if s.screen and (s.alone or not S.standDown) then
			local r = g:Row({ big = true, icon = { icon = AT .. s.id, mark = AT .. s.id .. "_mark", marks = true }, title = s.name, sub = s.about, chevron = true, onClick = function() app:Open(s.screen) end })
			r.service = s
		end
	end
	return g
end
-- those that aren't, smaller, in rows of three
local function later(scroll, wide)
	local g, n = CreateFrame("Frame", nil, scroll.body), 0
	for _, s in ipairs(SERVICES) do
		if not s.screen then
			local cell = CreateFrame("Button", nil, g)
			cell:SetSize(wide / ACROSS, HIGH)
			cell:SetPoint("TOPLEFT", g, "TOPLEFT", n % ACROSS * wide / ACROSS, -math.floor(n / ACROSS) * HIGH)
			local icon = UI.AppIcon(cell, ICON)
			icon:SetPoint("TOP", cell, "TOP", 0, -2)
			icon:SetApp({ icon = AT .. s.id, mark = AT .. s.id .. "_mark", marks = true })
			icon:SetAlpha(.45)
			UI.Text(cell, s.name, { size = 12, weight = "medium", width = wide / ACROSS - 2, justify = "CENTER", color = "sub" }):SetPoint("TOP", icon, "BOTTOM", 0, -6)
			cell:SetScript("OnClick", function() app:Alert({ title = s.name, text = "This one isn't ready yet. It comes in a later version.", buttons = { { "OK", primary = true } } }) end)
			n = n + 1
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
			ready = scroll:Add(made(scroll), 14)
		else
			ready = scroll:Add(made(scroll), 10)
			scroll:Heading("Not ready yet")
			scroll:Add(later(scroll, wide), 12)
		end
		local more = scroll:Add(UI.Group(scroll.body), 14)
		more:Row({ glyph = "list", title = "Log", chevron = true, onClick = function() app:Open("log") end })
		more:Layout()
		function S.RedrawHome(opening) -- opening: the page isn't on the screen yet
			if not ready or not opening and not body:IsVisible() then return end
			for _, r in ipairs(ready.rows) do
				local going = r.service.going()
				r:Set({ sub = going or r.service.now() or r.service.about })
				UI.Paint(r.sub, "SetTextColor", going and "accent" or "sub")
			end
		end
		scroll:Layout()
	end,
	onShow = function() S.RedrawHome(true) end,
})
