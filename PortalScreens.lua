-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- What you see of portals: where to, who opens one, the one on its way, and for mages a page to open them for others.
local _, S = ...
local app, UI = S.app, WoWMobile.UI

local TO_YOU, TO_THEM = { "Ask", "On the way", "Here", "Portal" }, { "Ask", "Invite", "Go there", "Portal" }
local function joined(o) return o.key and S.UnitOf(o.key) ~= nil end -- in the mage's group
local function step(o)
	if o.net == "mu" then return joined(o) and 3 or 2 end
	return ({ asking = 1, coming = 2, here = 3, open = 4 })[o.stage]
end
-- can the gold change hands now?
local function payable(o) return not o.over and S.GateDue(o) > 0 and (o.stage == "here" or o.stage == "open" or o.net == "mu" and joined(o) and S.Try(UnitIsVisible, S.UnitOf(o.key))) end -- (the game shows them near us)
local function doing(o)
	if o.over then return o.text end
	if o.stage == "asking" then return o.only and ("Waiting for %s to confirm."):format(o.name) or "Asking the mages. The first one who says yes opens it." end
	local due = S.GateDue(o)
	if S.trading and payable(o) then return ("Put %s in the trade window and press Trade."):format(S.Money(due)) end
	if o.stage == "open" then return due > 0 and "The portal is open. Pay, then step through." or "The portal is open. Step through." end
	if o.stage == "here" then return o.name .. " is here. The portal is next." end
	if o.line then return ("%s said yes. You're number %d in line."):format(o.name, o.line) end
	if o.net == "mu" then
		if not joined(o) then return o.name .. " said yes. A group invite is coming." end
		return ("Go to %s%s. They open the portal there."):format(o.name, o.place and o.place ~= "" and " in " .. o.place or "")
	end
	local far = o.far and math.ceil((o.far - (time() - o.farAt)) / 60)
	return o.name .. " is on the way" .. (far and far > 0 and (", about %d min"):format(far) or "") .. "."
end
function S.GateWord(o)
	if o.stage == "asking" then return o.only and "Confirming" or "Asking mages" end
	if o.stage == "open" then return S.GateDue(o) > 0 and "Time to pay" or "Step through" end
	if o.stage == "here" then return "Mage is here" end
	if o.line then return ("Number %d in line"):format(o.line) end
	return o.net ~= "mu" and "On the way" or joined(o) and "Go to the mage" or "Invite incoming"
end

app:AddScreen("portals", {
	title = "Portals",
	build = function(body)
		local wide = body:GetWidth() - 32
		local scroll = UI.Scroll(body)
		local card = S.Card(scroll, wide, TO_YOU, function()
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

		function S.RedrawPortals(opening)
			if not opening and not body:IsVisible() then return end
			local o, on, city = S.gate, S.GateOn(), body.city
			card:Say(o, o and { picture = S.CityPic(o.city), title = S.CityName(o.city), class = o.name and "Mage", who = o.name or "Any mage", price = S.Money(o.fare), step = step(o), steps = o.net == "mu" and TO_THEM or nil, main = payable(o) and not S.trading and { "Pay " .. S.Money(S.GateDue(o)), S.PayGate } or nil, text = doing(o), button = o.over and "Close" or "Cancel" })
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
						local text = g.net == "mu" and ("%s will open it for %s. You go to them%s. OK?"):format(g.name, S.Money(fare), g.place ~= "" and " in " .. g.place or "")
							or ("%s will come and open it for %s. They'll see which place you're in. OK?"):format(g.name, S.Money(fare))
						app:Alert({ title = "Portal to " .. S.CityName(city), text = text, buttons = { { "No Thanks" }, { "OK", function() S.AskGate(city, fare, g) end, primary = true } } })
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
		body.about:SetText(("Some mages only hear offers from %s. All of them get to see which place you're in."):format(S.Money(S.FLOOR)))
		body.scroll:Layout()
	end,
})

-- what a player's card says: the step, the words, and what to press
local function call(c)
	if c.stage == "new" then
		return nil, ("Wants a portal to %s. %s"):format(S.CityName(c.city), c.net == "hh" and ("You go to them%s."):format(c.place and c.place ~= "" and " at " .. c.place or "") or "They come to you."), "Accept", S.AcceptCall
	elseif c.stage == "offered" then return 1, "Offered. Waiting for them to take it."
	elseif c.stage == "coming" then
		return 2, (S.UnitOf(c.key) and "" or "Invited. ") .. (c.net == "hh" and ("Go to them%s, and open the portal."):format(c.place and c.place ~= "" and " at " .. c.place or "") or "They come to you. Open the portal when they're here."), "It's open", S.CallOpen
	end
	local due = c.fare - c.paid
	return due > 0 and 3 or 4, due > 0 and ("The portal is open. They trade you %s."):format(S.Money(due)) or "The portal is open. They step through.", "Done", S.CallDone
end
app:AddScreen("gate", {
	title = "Open portals",
	build = function(body)
		local scroll = UI.Scroll(body)
		local deck = S.Deck(scroll, UI.Wide(scroll.body), { "Offer", "Meet", "Pay", "Through" })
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
		local empty = scroll:Add(UI.Empty(scroll.body, UI.Wide(scroll.body), S.PIC.rune), 18)
		local function say(c)
			if c.past then return S.SayPast(c, "gate") end
			local at, text, word, go = call(c)
			local buttons = { { c.stage == "new" and "Decline" or "Cancel", function() S.DropCall(c) end } }
			if c.stage == "coming" and not S.UnitOf(c.key) then buttons[2] = { "Invite", function() S.InviteCall(c) end } end
			if word then buttons[#buttons + 1] = { word, function() go(c) end, main = true } end
			local paid = c.fare > 0 and c.paid >= c.fare
			return { picture = S.CityPic(c.city), title = c.name, price = paid and "Paid" or S.Money(c.fare), good = paid, step = at, text = text, buttons = buttons }
		end
		function S.RedrawGate(opening)
			if not opening and not body:IsVisible() then return end
			switch:Set({ sub = S.opening and (S.OpenRests() or "On. Players can ask you.") or "Off. You open them for a fee." })
			stock:Set({ sub = ("%d in your bags"):format(S.Runes()) })
			local list = S.WithPast(S.calls, "gate")
			deck:Fill(list, say)
			if S.opening then empty:Say("Nobody has asked yet", "When somebody does, you're asked right away.") else empty:Say("You're not opening any", "Turn on the switch, and players can ask.") end
			empty:SetShown(#list == 0)
			scroll:Layout()
		end
	end,
	onShow = function(body)
		body.price:SetText(S.Money(S.GatePrice()))
		S.RedrawGate(true)
	end,
})
