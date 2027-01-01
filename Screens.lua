-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- What you see: who summons and where to, the summon you have on the way, and for warlocks a page to give them.
local _, S = ...
local app, UI = S.app, WoWMobile.UI

-- the game's own pictures of what this is about
S.PIC = {
	warlock = UI.ClassIcon("Warlock"), mage = UI.ClassIcon("Mage"),
	summon = UI.GameIcon("Spell_Shadow_Twilight"), rune = UI.GameIcon("INV_Misc_Rune_08"),
	water = UI.GameIcon("INV_Drink_18"), food = UI.GameIcon("INV_Misc_Food_73CinnamonRoll", "INV_Misc_Food_33"),
}
local GATE = { SW = "StormWind", IF = "IronForge", DN = "Darnassus", ORG = "Orgrimmar", UC = "UnderCity", TB = "ThunderBluff" }
function S.CityPic(i) return UI.GameIcon("Spell_Arcane_Portal" .. GATE[S.CITIES[i].code]) end

-- A card for what is on its way, with its button, and stars when it is over. steps: what it goes through; press() is the button, rate(n) a star.
-- card:Say(it, { picture, title, who, price, step, text, button, main, also, steps }): it is nil when there is nothing to show. main = { text, press }: what to do now,
-- also = the same for a button under it. steps: others than usual
function S.Card(scroll, wide, steps, press, rate)
	local card = scroll:Add(CreateFrame("Frame", nil, scroll.body), 10)
	card:SetSize(wide, 118)
	UI.Box(card, 20, "surface")
	local pic = UI.Picture(card, 48)
	pic:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -16)
	local top = UI.Text(card, "", { size = 19, weight = "bold", width = wide - 78 - 106 })
	top:SetPoint("LEFT", card, "TOPLEFT", 78, -30)
	local price = UI.Text(card, "", { size = 17, weight = "medium", width = 90, justify = "RIGHT" })
	price:SetPoint("RIGHT", card, "TOPRIGHT", -16, -30)
	local by = UI.Text(card, "", { size = 13, color = "sub", width = wide - 78 - 16 })
	by:SetPoint("LEFT", card, "TOPLEFT", 78, -53)
	local ways = {}
	local function way(names)
		if not ways[names] then
			ways[names] = UI.Steps(card, wide - 16, names)
			ways[names]:SetPoint("TOP", card, "TOP", 0, -84)
		end
		for n, w in pairs(ways) do w:SetShown(n == names) end
		return ways[names]
	end
	local what = UI.Text(card, "", { size = 14, width = wide - 32, lines = 3 })
	local stars = scroll:Add(CreateFrame("Frame", nil, scroll.body), 12)
	stars:SetSize(wide, 78)
	stars.ask = UI.Text(stars, "", { size = 15, weight = "medium", width = wide, justify = "CENTER" })
	stars.ask:SetPoint("TOP", stars, "TOP", 0, -4)
	for i = 1, 5 do
		stars[i] = UI.IconButton(stars, { glyph = "star", size = 40, background = "raised", onClick = function() rate(i) end })
		stars[i]:SetPoint("CENTER", stars, "BOTTOM", (i - 3) * 52, 22)
	end
	local main, go = nil, nil
	main = scroll:Add(UI.Button(scroll.body, { text = "", onClick = function() if go then go() end end }), 12)
	main:Hide()
	local also, goalso = nil, nil
	also = scroll:Add(UI.Button(scroll.body, { text = "", style = "soft", onClick = function() if goalso then goalso() end end }), 12)
	also:Hide()
	local button = scroll:Add(UI.Button(scroll.body, { text = "Cancel", style = "soft", onClick = press }), 12)
	function card:Say(it, o)
		self:SetShown(it ~= nil) button:SetShown(it ~= nil) stars:SetShown(it ~= nil and it.over and it.stars ~= nil)
		go = it and o.main and o.main[2]
		main:SetShown(go ~= nil)
		if go then main:SetText(o.main[1]) end
		goalso = it and o.also and o.also[2]
		also:SetShown(goalso ~= nil)
		if goalso then also:SetText(o.also[1]) end
		if not it then return end
		UI.Paint(by, "SetTextColor", o.class and UI.ClassColor(o.class) or "sub")
		pic:SetFile(o.picture)
		top:SetText(o.title) by:SetText(o.who) price:SetText(o.price) what:SetText(o.text) button:SetText(o.button)
		if it.over then for _, w in pairs(ways) do w:Hide() end else way(o.steps or steps):Set(o.step or 1) end
		local y = it.over and 80 or 134
		what:SetPoint("TOPLEFT", self, "TOPLEFT", 16, -y)
		self:SetHeight(y + what:GetStringHeight() + 17)
		local n = it.stars or 0
		stars.ask:SetText(n == 0 and ("How was %s? Tap a star."):format(o.who) or ("Thanks! %s gets your %d %s."):format(o.who, n, n == 1 and "star" or "stars"))
		for i = 1, 5 do stars[i]:Lit(i <= n) end
	end
	return card
end

-- The customers of somebody who offers something: a card for each, with how far it is and what to do next.
-- deck:Fill(list, say): say(it) -> { picture, title, price, good, step, text, buttons = { { "Cancel", fn }, { "It's cast", fn, main = true } } }, three at most
function S.Deck(scroll, wide, steps)
	local deck, cards = scroll:Add(CreateFrame("Frame", nil, scroll.body), 10), {}
	deck:SetSize(wide, 1)
	local function make()
		local c = CreateFrame("Frame", nil, deck)
		c:SetWidth(wide)
		UI.Box(c, 20, "surface")
		c.pic = UI.Picture(c, 40)
		c.pic:SetPoint("TOPLEFT", c, "TOPLEFT", 16, -14)
		c.title = UI.Text(c, "", { size = 17, weight = "bold", width = wide - 70 - 96 })
		c.title:SetPoint("LEFT", c, "TOPLEFT", 70, -34)
		c.price = UI.Text(c, "", { size = 16, weight = "medium", width = 80, justify = "RIGHT" })
		c.price:SetPoint("RIGHT", c, "TOPRIGHT", -16, -34)
		c.way = UI.Steps(c, wide - 16, steps)
		c.way:SetPoint("TOP", c, "TOP", 0, -68)
		c.text = UI.Text(c, "", { size = 14, width = wide - 32, lines = 3 })
		c.act = {}
		for i = 1, 4 do -- the last one is what to do next
			local b
			b = UI.Button(c, { text = "", style = i == 4 and "primary" or "soft", width = 90, height = 40, size = 14, onClick = function() if b.go then b.go() end end })
			c.act[i] = b
		end
		return c
	end
	function deck:Fill(list, say)
		local y = 0
		for i = 1, math.max(#list, #cards) do
			local it = list[i]
			cards[i] = cards[i] or make()
			local c = cards[i]
			c:SetShown(it ~= nil)
			if it then
				local o = say(it)
				c.pic:SetFile(o.picture)
				c.title:SetText(o.title) c.price:SetText(o.price or "") c.text:SetText(o.text)
				UI.Paint(c.price, "SetTextColor", o.good and "good" or "text")
				c.way:SetShown(o.step ~= nil)
				if o.step then c.way:Set(o.step) end
				local high = o.step and 116 or 66
				c.text:SetPoint("TOPLEFT", c, "TOPLEFT", 16, -high)
				high = high + c.text:GetStringHeight() + 12
				for _, b in ipairs(c.act) do b:Hide() end
				local n = #o.buttons
				local w = (wide - 32 - (n - 1) * 8) / math.max(1, n)
				for k, e in ipairs(o.buttons) do
					local b = c.act[e.main and 4 or k]
					b.go = e[2]
					b:SetText(e[1]) b:SetWidth(w)
					b:SetPoint("TOPLEFT", c, "TOPLEFT", 16 + (k - 1) * (w + 8), -high)
					b:Show()
				end
				c:SetHeight(high + (n > 0 and 40 or 0) + 14)
				c:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
				y = y + c:GetHeight() + 10
			end
		end
		self:SetHeight(math.max(1, y - 10))
		self:SetShown(#list > 0)
	end
	return deck
end
-- those that go on, and under them what came in
function S.WithPast(list, screen) local o = {} for _, l in ipairs({ list, S.Past(screen) }) do for _, x in ipairs(l) do o[#o + 1] = x end end return o end
function S.SayPast(p, screen)
	return { picture = p.picture, title = p.name, price = p.got and p.got > 0 and "+" .. S.Money(p.got) or "", good = true, text = p.text .. (p.stars and (" They gave you %s."):format(p.stars) or ""), buttons = { { "OK", function() S.Forget(screen, p) end } } }
end

local function doing(r)
	if r.over then return r.text end
	if r.stage == "summoning" then
		return r.going and ("On your way to %s."):format(r.place) or r.ready and "Your summon is ready." or r.declined and "You declined the summon." or r.name .. " is summoning you."
	elseif r.stage == "arrived" then
		return S.trading and ("Put %s in the trade window and press Trade."):format(S.Money(r.price)) or ("You're there. %s gets %s."):format(S.Paying(r), S.Money(r.price))
	end
	local again = r.failed and "The summon didn't work. They try again."
	return ({
		asking = ("Waiting for %s to confirm."):format(r.name),
		accepted = again or r.name .. " said yes. A group invite is coming.",
		line = ("%s said yes. You're number %d in line."):format(r.name, r.line or 1),
		invited = r.name .. " is inviting you to their group.",
		group = again or "You're in the group. The summon is next.",
	})[r.stage]
end

local STEPAT = { asking = 1, accepted = 2, line = 2, invited = 2, group = 3, summoning = 4, arrived = 5 }

app:AddScreen("summons", {
	title = "Summons",
	build = function(body)
		local wide = body:GetWidth() - 32
		local input = UI.Input(body, { hint = "Where to?", max = 30, clear = true, search = true, onChange = function() S.Changed() end })
		input:SetPoint("TOP", body, "TOP", 0, -4)
		body.input = input
		local area = CreateFrame("Frame", nil, body)
		area:SetPoint("TOPLEFT", 0, -56)
		area:SetSize(body:GetWidth(), body:GetHeight() - 56)
		local scroll = UI.Scroll(area)
		local card = S.Card(scroll, wide, { "Ask", "Invite", "Group", "Summon", "Pay" }, function()
			local r = S.ride
			if r.over then S.ForgetRide() elseif r.stage == "arrived" then S.EndRide() else S.CancelRide() end
		end, S.RateRide)

		local empty = scroll:Add(UI.Empty(scroll.body, wide, S.PIC.summon), 10)
		local group = scroll:Add(UI.Group(scroll.body), 14)
		local rows = {}
		local note = scroll:Note("You pay in the trade window, once you're there.")

		function S.Redraw(opening) -- opening: the page isn't on the screen yet
			if not opening and not body:IsVisible() then return end
			local r = S.ride
			local free = not r or r.over or false -- while one is on its way there is nothing to look for
			input:SetShown(free)
			area:SetPoint("TOPLEFT", 0, free and -56 or 0)
			area:SetHeight(body:GetHeight() - (free and 56 or 0))
			card:Say(r, r and { picture = S.PIC.warlock, class = "Warlock", title = r.place, who = r.name, price = S.Money(r.price), step = STEPAT[r.stage], text = doing(r), button = r.over and "Close" or r.stage == "arrived" and "I've paid" or "Cancel", main = not r.over and r.stage == "arrived" and not S.trading and { "Pay " .. S.Money(r.price), S.PayRide } or nil })
			if note then note:SetShown(free) end
			local want = input:GetText():match("^%s*(.-)%s*$")
			S.want = free and want ~= "" and want or nil
			local list, paused = {}, 0
			if free then list, paused = S.Offers(S.want) end
			for i = 1, math.max(#list, #rows) do
				local d, row = list[i], rows[i]
				if not row then
					row = group:Row({ picture = S.PIC.warlock, title = " ", sub = " ", value = " ", strong = true, onClick = function(self)
						local d = self.offer
						app:Alert({ title = d.place, text = ("%s will summon you for %s. OK?"):format(d.name, d.price == 0 and "free" or S.Money(d.price)),
							buttons = { { "No Thanks" }, { "OK", function() S.AskRide(d) end, primary = true } } })
					end })
					rows[i] = row
				end
				row.offer = d
				row:SetShown(d ~= nil)
				if d then
					local busy = d.state ~= "open" or d.seats == 0
					row:Set({ title = d.place, sub = d.name .. (busy and ", busy" or d.waiting > 0 and (", %d waiting"):format(d.waiting) or ""), value = S.Money(d.price) })
					UI.Paint(row.title, "SetTextColor", busy and "faint" or "text")
					UI.Paint(row.value, "SetTextColor", busy and "faint" or d.price == 0 and "good" or "text")
					row.picture:SetAlpha(busy and .45 or 1)
				end
			end
			if S.want and S.Asking() then empty:Say("Asking around", "Warlocks who go there appear here as they answer.")
			elseif S.want and paused > 0 then empty:Say("Nobody summons there right now", (paused == 1 and "One warlock is there but has paused." or ("%d warlocks are there but have paused."):format(paused)) .. " They appear here when they go on.")
			elseif S.want then empty:Say("Nobody summons there", "Not right now. They appear here when somebody does.")
			elseif S.on and S.Asking() then empty:Say("Asking around", "Offers appear here as warlocks answer.")
			elseif S.on then empty:Say("Nobody offers a summon yet", "Offers appear here as they are heard.")
			elseif S.barred then empty:Say("No way in", "The channel didn't let us in. Trying again later.")
			else empty:Say("Looking for warlocks") end
			empty:SetShown(#list == 0 and (not r or r.over))
			group:SetShown(#list > 0)
			group:Layout()
			scroll:Layout()
		end
	end,
	onShow = function() S.Redraw(true) end,
})

-- what a passenger's card says: the step, the words, and what to press
local PASSENGER = {
	new = function(j) return nil, "Wants a summon to " .. (j.place ~= "" and j.place or "you") .. ".", "Accept", S.AcceptJob end,
	accepted = function(j) return 1, j.line and ("Number %d in line. They're invited when there's room in your group."):format(j.line) or "Waiting for room in your group." end,
	invited = function() return 1, "Invited. Waiting for them to join your group.", "Invite again", S.InviteJob end,
	group = function() return 2, "They're in your group. Target them and cast the summon.", "It's cast", function(j) S.JobStage(j, "summoning") end end,
	summoning = function() return 3, "Waiting for them to accept and arrive.", "They're here", function(j) S.JobStage(j, "arrived") end end,
	arrived = function(j) return 4, ("They're here. They trade you %s."):format(S.Money(j.price)), "They paid", function(j) S.JobStage(j, "done") end end,
}
app:AddScreen("drive", {
	title = "Summon others",
	build = function(body)
		local scroll = UI.Scroll(body)
		local deck = S.Deck(scroll, UI.Wide(scroll.body), { "Invite", "Summon", "Arrive", "Pay" })
		local top = scroll:Add(UI.Group(scroll.body), 10)
		local switch = top:Row({ picture = S.PIC.summon, title = "Offer summons", sub = " ", toggle = { get = function() return S.driving end, set = function(on) S.SetDriving(on) end } })
		scroll:Heading("Your price")
		local price = scroll:Add(UI.Input(scroll.body, { hint = "1g 50s", max = 8, onEnter = function(text)
			local copper = S.ReadMoney(text)
			if not S.SetPrice(copper) then app:Alert({ title = "Not a price", text = "Write it like 1g 50s, or free." }) end
			body.price:SetText(S.Money(S.Price()))
			body.price:ClearFocus()
		end }), 8)
		body.price = price
		local empty = scroll:Add(UI.Empty(scroll.body, UI.Wide(scroll.body), S.PIC.warlock), 18)
		function S.RedrawDrive(opening)
			if not opening and not body:IsVisible() then return end
			local _, _, _, zone = S.Place()
			switch:Set({ sub = S.driving and S.CantInvite() and "Paused: only a group's leader can invite." or S.driving and ("On, to " .. (zone or "nowhere")) or "Off. Players come to you." })
			local list = S.WithPast(S.jobs, "drive")
			deck:Fill(list, function(j)
				if j.past then return S.SayPast(j, "drive") end
				local step, text, word, go = PASSENGER[j.stage](j)
				local buttons = { { j.stage == "new" and "Decline" or "Cancel", function() S.DeclineJob(j) end } }
				if word then buttons[2] = { word, function() go(j) end, main = true } end
				return { picture = S.PIC.summon, title = j.name, price = j.paid and "Paid" or S.Money(j.price), good = j.paid, step = step, text = text, buttons = buttons }
			end)
			if S.driving then empty:Say("Nobody has asked yet", "When somebody does, you're asked right away.") else empty:Say("You're not offering", "Turn on the switch, and players can ask.") end
			empty:SetShown(#list == 0)
			scroll:Layout()
		end
	end,
	onShow = function(body)
		body.price:SetText(S.Money(S.Price()))
		S.RedrawDrive(true)
	end,
})

app:AddScreen("log", {
	title = "Log",
	build = function(body)
		local scroll = UI.Scroll(body)
		scroll:Paragraph("What Services did, newest first. It's kept on this computer, and saved when you type /reload or log out.")
		local lines = scroll:Add(UI.Lines(scroll.body, UI.Wide(scroll.body), 60), 12)
		function S.RedrawLog(opening)
			if not opening and not body:IsVisible() then return end
			local log, o = app.db.log, {}
			for i = #log, math.max(1, #log - 59), -1 do o[#o + 1] = { log[i]:match("^%d+%-%d+ (%d+:%d+):%d+ (.*)$") } if not o[#o][2] then o[#o] = { "", log[i] } end end
			lines:Fill(o)
			scroll:Layout()
		end
	end,
	onShow = function() S.RedrawLog(true) end,
})
