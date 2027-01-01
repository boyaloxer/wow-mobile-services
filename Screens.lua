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
-- card:Say(it, { picture, title, who, price, step, text, button, main }): it is nil when there is nothing to show. main = { text, press }: what to do now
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
	local way = UI.Steps(card, wide - 16, steps)
	way:SetPoint("TOP", card, "TOP", 0, -84)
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
	local button = scroll:Add(UI.Button(scroll.body, { text = "Cancel", style = "soft", onClick = press }), 12)
	function card:Say(it, o)
		self:SetShown(it ~= nil) button:SetShown(it ~= nil) stars:SetShown(it ~= nil and it.over and it.stars ~= nil)
		go = it and o.main and o.main[2]
		main:SetShown(go ~= nil)
		if go then main:SetText(o.main[1]) end
		if not it then return end
		UI.Paint(by, "SetTextColor", o.class and UI.ClassColor(o.class) or "sub")
		pic:SetFile(o.picture)
		top:SetText(o.title) by:SetText(o.who) price:SetText(o.price) what:SetText(o.text) button:SetText(o.button)
		way:SetShown(not it.over)
		if not it.over then way:Set(o.step or 1) end
		local y = it.over and 80 or 134
		what:SetPoint("TOPLEFT", self, "TOPLEFT", 16, -y)
		self:SetHeight(y + what:GetStringHeight() + 17)
		local n = it.stars or 0
		stars.ask:SetText(n == 0 and ("How was %s? Tap a star."):format(o.who) or ("Thanks! %s gets your %d %s."):format(o.who, n, n == 1 and "star" or "stars"))
		for i = 1, 5 do stars[i]:Lit(i <= n) end
	end
	return card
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
			local list = (r and not r.over) and {} or S.Offers(input:GetText() ~= "" and input:GetText() or nil)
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
			if input:GetText() ~= "" then empty:Say("Nobody summons there", "Not right now. Offers appear here as they are heard.")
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

local STEP = { -- what a passenger's row says, and what a press on it can do
	new = { "Wants a summon", "Accept", function(j) S.AcceptJob(j) end },
	accepted = { "In line", nil },
	invited = { "Invited", "Invite again", function(j) S.InviteJob(j) end },
	group = { "In your group. Target them and summon.", "It's cast", function(j) S.JobStage(j, "summoning") end },
	summoning = { "Summoned. Not here yet.", "They're here", function(j) S.JobStage(j, "arrived") end },
	arrived = { "Here. They trade you the gold.", "Done", function(j) S.JobStage(j, "done") end },
}
app:AddScreen("drive", {
	title = "Summon others",
	build = function(body)
		local scroll = UI.Scroll(body)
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
		scroll:Heading("Passengers")
		local empty = scroll:Add(UI.Empty(scroll.body, UI.Wide(scroll.body), S.PIC.warlock), 0)
		local group = scroll:Add(UI.Group(scroll.body), 8)
		local rows = {}
		function S.RedrawDrive(opening)
			if not opening and not body:IsVisible() then return end
			local _, _, _, zone = S.Place()
			switch:Set({ sub = S.driving and S.CantInvite() and "Paused: only a group's leader can invite." or S.driving and ("On, to " .. (zone or "nowhere")) or "Off. Players come to you." })
			for i = 1, math.max(#S.jobs, #rows) do
				local j, row = S.jobs[i], rows[i]
				if not row then
					row = group:Row({ glyph = "person", title = " ", sub = " ", value = " ", strong = true, onClick = function(self)
						local j = self.job
						local step, buttons = STEP[j.stage], { { "Close" } }
						buttons[2] = { j.stage == "new" and "Decline" or "Drop", function() S.DeclineJob(j) end, danger = true }
						if step[2] then buttons[3] = { step[2], function() step[3](j) end, primary = true } end
						app:Alert({ title = j.name, text = step[1] .. (step[1]:find("%.$") and "" or ".") .. " " .. S.Money(j.price) .. (j.paid and ", paid." or "."), buttons = buttons })
					end })
					rows[i] = row
				end
				row.job = j
				row:SetShown(j ~= nil)
				if j then row:Set({ title = j.name, sub = STEP[j.stage][1], value = j.paid and "Paid" or S.Money(j.price) }) UI.Paint(row.value, "SetTextColor", j.paid and "good" or "text") end
			end
			if S.driving then empty:Say("Nobody has asked yet", "Who asks for a summon appears here.") else empty:Say("You're not offering", "Turn on the switch, and players can ask.") end
			empty:SetShown(#S.jobs == 0)
			group:Layout()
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
