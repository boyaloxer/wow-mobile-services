-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- What you see of portals: where to, who opens one, the one on its way, and for mages a page to open them for others.
local _, S = ...
local app, UI = S.app, WoWMobile.UI

local function pay(o) return o.fare == 0 and "It's free." or o.paid >= o.fare and "It's paid." or ("Pay %s before you step through."):format(S.Money(o.fare)) end
local function doing(o)
	if o.over then return o.text end
	if o.stage == "asking" then return (o.only and "Asked. Waiting for an answer." or "Asking the mages. The first one who says yes opens it.") end
	if o.stage == "here" then return "They're here. The portal comes next. " .. pay(o) end
	if o.stage == "open" then return "It's open. " .. pay(o) end
	if o.line then return ("%d before you. "):format(o.line) .. pay(o) end
	if o.net == "mu" then return ("Take their invite, and go to them%s. "):format(o.place and o.place ~= "" and " in " .. o.place or "") .. pay(o) end
	local far = o.far and math.ceil((o.far - (time() - o.farAt)) / 60)
	return (far and far > 0 and ("They come to you, in about %d min. "):format(far) or "They come to you. ") .. pay(o)
end
function S.GateWord(o)
	return ({ asking = "Asking", coming = o.net == "mu" and "Go to them" or "On the way", here = "They're here", open = "It's open" })[o.stage]
end

app:AddScreen("portals", {
	title = "Portals",
	build = function(body)
		local wide = body:GetWidth() - 32
		local scroll = UI.Scroll(body)
		local card = S.Card(scroll, wide, { "Asked", "On the way", "Here", "Open" }, function()
			if S.gate.over then return S.ForgetGate() end
			if S.gate.stage == "asking" then return S.CancelGate() end
			app:Alert({ title = "Cancel the portal?", text = S.gate.name .. " has said yes.", buttons = { { "Keep it", primary = true }, { "Cancel portal", S.CancelGate, danger = true } } })
		end)
		local cities = S.OurCities()
		if not body.city then
			local want = app.charDB.city
			body.city = cities[1]
			for _, i in ipairs(cities) do if i == want then body.city = i end end
		end
		-- the cities, each with the picture of its portal
		local where = #cities > 0 and scroll:Add(CreateFrame("Frame", nil, scroll.body), 10)
		if where then
			local w = (wide - 10 * (#cities - 1)) / #cities
			where:SetSize(wide, 100)
			for n, i in ipairs(cities) do
				local b = CreateFrame("Button", nil, where)
				b:SetSize(w, 100)
				b:SetPoint("LEFT", where, "LEFT", (n - 1) * (w + 10), 0)
				UI.Box(b, 20, "surface")
				UI.Picture(b, 50, S.CityPic(i)):SetPoint("TOP", b, "TOP", 0, -14)
				b.name = UI.Text(b, S.CityName(i), { size = 13, weight = "medium", width = w - 8, justify = "CENTER" })
				b.name:SetPoint("BOTTOM", b, "BOTTOM", 0, 13)
				b.ring = UI.Ring(b, 20)
				b:SetScript("OnClick", function() app:PlaySound("tap") body.city, app.charDB.city = i, i S.Changed() end)
				b.city, where[n] = i, b
			end
		end
		local all = scroll:Add(UI.Button(scroll.body, { text = "Ask all mages", onClick = function() app:Open("offerfare") end }), 12)
		local empty = scroll:Add(UI.Empty(scroll.body, wide, S.PIC.rune), 10)
		local group = scroll:Add(UI.Group(scroll.body), 14)
		local rows = {}
		scroll:Note("Works with players who use Hitchhiker or Muber.\nNot made by their authors.")

		function S.RedrawPortals(opening)
			if not opening and not body:IsVisible() then return end
			local o, on, city = S.gate, S.GateOn(), body.city
			card:Say(o, o and { picture = S.CityPic(o.city), title = S.CityName(o.city), class = o.name and "Mage", who = o.name or "Any mage", price = S.Money(o.fare), step = ({ asking = 1, coming = 2, here = 3, open = 4 })[o.stage], text = doing(o), button = o.over and "Close" or "Cancel" })
			local usable = not on and city ~= nil and not S.NoPortals()
			if where then
				where:SetShown(usable)
				for _, b in ipairs(where) do b.ring:SetShown(b.city == city) UI.Paint(b.name, "SetTextColor", b.city == city and "text" or "sub") end
			end
			all:SetShown(usable)
			local list = usable and S.GatesTo(city) or {}
			for i = 1, math.max(#list, #rows) do
				local g, row = list[i], rows[i]
				if not row then
					row = group:Row({ picture = S.PIC.mage, title = " ", sub = " ", value = " ", strong = true, onClick = function(self)
						local g, city = self.gate, body.city
						local fare = g.prices[city]
						if not fare then return end
						local how = g.net == "mu" and ("You go to them%s, and they open it there."):format(g.place ~= "" and " in " .. g.place or "")
							or "They come to you. They get to see which place you're in."
						app:Alert({ title = "Ask " .. g.name, text = ("A portal to %s, for %s. %s"):format(S.CityName(city), S.Money(fare), how),
							buttons = { { "Cancel" }, { "Ask", function() S.AskGate(city, fare, g) end, primary = true } } })
					end })
					rows[i] = row
				end
				row.gate = g
				row:SetShown(g ~= nil)
				if g then
					row:Set({ title = g.name, sub = (g.net == "mu" and (g.place ~= "" and "Go to " .. g.place or "You go to them") or "Comes to you") .. (g.busy and ", busy" or ""), value = S.Money(g.prices[city]) })
					UI.Paint(row.title, "SetTextColor", g.busy and "faint" or UI.ClassColor("Mage"))
					UI.Paint(row.value, "SetTextColor", g.busy and "faint" or g.prices[city] == 0 and "good" or "text")
					row.picture:SetAlpha(g.busy and .45 or 1)
				end
			end
			if S.NoPortals() then empty:Say("No portals here", S.WhyNoGate(1, 0))
			elseif S.Linked("hh") or S.Linked("mu") then empty:Say("No mage has offered this yet", "You can still ask them all.")
			else empty:Say("Looking for mages") end
			empty:SetShown(not on and #list == 0)
			group:SetShown(#list > 0)
			group:Layout()
			scroll:Layout()
		end
	end,
	onShow = function() S.RedrawPortals(true) end,
})

-- one request to everybody, for a price of one's own
app:AddScreen("offerfare", {
	title = "Ask all mages",
	build = function(body)
		local scroll = UI.Scroll(body)
		body.to = scroll:Add(UI.Group(scroll.body), 10):Row({ picture = S.PIC.rune, title = " ", sub = "The first mage who says yes gets it" })
		scroll:Heading("What you pay")
		local fare = scroll:Add(UI.Input(scroll.body, { hint = "50s", max = 8, onEnter = function() body.fare:ClearFocus() end }), 8)
		body.fare = fare
		body.about = scroll:Paragraph(" ")
		scroll:Add(UI.Button(scroll.body, { text = "Ask", onClick = function()
			local copper = S.ReadMoney(fare:GetText())
			if not copper then return app:Alert({ title = "Not a price", text = "Write it like 1g 50s." }) end
			local city = app.charDB.city or S.OurCities()[1]
			app.charDB.payGate = copper
			if S.AskGate(city, copper) then app:Back() end
		end }), 14)
		scroll:Layout()
		body.scroll = scroll
	end,
	onShow = function(body)
		local city = app.charDB.city or S.OurCities()[1]
		body.fare:SetText(S.Money(app.charDB.payGate or 5000))
		if city then body.to:Set({ picture = S.CityPic(city), title = "A portal to " .. S.CityName(city) }) end
		body.about:SetText(("Mages with Hitchhiker only hear offers from %s. All of them get to see which place you're in."):format(S.Money(S.FLOOR)))
		body.scroll:Layout()
	end,
})

local STEP = { -- what a row says, and what a press on it can do
	new = { nil, "Accept", function(c) S.AcceptCall(c) end },
	offered = { "Offered. Waiting for them.", nil },
	coming = { nil, "It's open", function(c) S.CallOpen(c) end },
	open = { "It's open", "Done", function(c) S.CallDone(c) end },
}
local function line(c)
	if c.stage == "new" then return "New: to " .. S.CityName(c.city) end
	if c.stage ~= "coming" then return STEP[c.stage][1] end
	return (c.net == "hh" and c.place and c.place ~= "" and "Go to " .. c.place or "They come to you") .. (c.paid >= c.fare and c.fare > 0 and ", paid" or "")
end
app:AddScreen("gate", {
	title = "Open portals",
	build = function(body)
		local scroll = UI.Scroll(body)
		local top = scroll:Add(UI.Group(scroll.body), 10)
		local switch = top:Row({ picture = S.PIC.mage, title = "Open portals", sub = " ", toggle = { get = function() return S.opening end, set = function(on) if on then S.StartOpening() else S.StopOpening() end S.Changed() end } })
		local stock = top:Row({ picture = S.PIC.rune, title = "Rune of Portals", sub = " " })
		scroll:Heading("Your price")
		local price = scroll:Add(UI.Input(scroll.body, { hint = "50s", max = 8, onEnter = function(text)
			if not S.SetGatePrice(S.ReadMoney(text)) then app:Alert({ title = "Not a price", text = "Write it like 1g 50s." }) end
			body.price:SetText(S.Money(S.GatePrice()))
			body.price:ClearFocus()
		end }), 8)
		body.price = price
		scroll:Heading("Requests")
		local empty = scroll:Add(UI.Empty(scroll.body, UI.Wide(scroll.body), S.PIC.rune), 0)
		local group = scroll:Add(UI.Group(scroll.body), 8)
		local rows = {}
		function S.RedrawGate(opening)
			if not opening and not body:IsVisible() then return end
			switch:Set({ sub = S.opening and (S.OpenRests() or "On. Players can ask you.") or "Off. You open them for a fee." })
			stock:Set({ sub = ("%d in your bags"):format(S.Runes()) })
			for i = 1, math.max(#S.calls, #rows) do
				local c, row = S.calls[i], rows[i]
				if not row then
					row = group:Row({ picture = S.PIC.rune, title = " ", sub = " ", value = " ", strong = true, onClick = function(self)
						local c = self.call
						local step = STEP[c.stage]
						local text = ("To %s, for %s. "):format(S.CityName(c.city), S.Money(c.fare))
						if c.stage == "new" then text = text .. (c.net == "hh" and ("You go to them%s."):format(c.place ~= "" and " at " .. c.place or "") or "They come to you.")
						else text = text .. "They need to be in your group." end
						local buttons = { { "Close" }, { c.stage == "new" and "Decline" or "Call it off", function() S.DropCall(c) end, danger = true } }
						if c.stage == "coming" then buttons[#buttons + 1] = { "Invite again", function() S.InviteCall(c) end } end
						if step[2] then buttons[#buttons + 1] = { step[2], function() step[3](c) end, primary = true } end
						app:Alert({ title = c.name, text = text, buttons = buttons })
					end })
					rows[i] = row
				end
				row.call = c
				row:SetShown(c ~= nil)
				if c then row:Set({ picture = S.CityPic(c.city), title = c.name, sub = line(c), value = S.Money(c.fare) }) end
			end
			if S.opening then empty:Say("Nobody has asked yet", "Requests appear here.") else empty:Say("You're not opening any", "Turn on the switch, and players can ask.") end
			empty:SetShown(#S.calls == 0)
			group:SetShown(#S.calls > 0)
			group:Layout()
			scroll:Layout()
		end
	end,
	onShow = function(body)
		body.price:SetText(S.Money(S.GatePrice()))
		S.RedrawGate(true)
	end,
})
