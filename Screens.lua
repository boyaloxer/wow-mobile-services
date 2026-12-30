-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- What you see: who summons and where to, the summon you have on the way, and for warlocks a page to give them.
local _, S = ...
local app, UI = S.app, WoWMobile.UI

-- A card for what is on its way, with its button, and stars when it is over. press() is the button, rate(n) a star.
-- card:Say(it, title, who, text, button): it is nil when there is nothing to show
function S.Card(scroll, wide, press, rate)
	local card = scroll:Add(CreateFrame("Frame", nil, scroll.body), 10)
	card:SetSize(wide, 118)
	UI.Box(card, 20, "surface")
	local top = UI.Text(card, "", { size = 20, weight = "bold", width = wide - 32 })
	top:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -16)
	local by = UI.Text(card, "", { size = 13, color = "sub", width = wide - 32 })
	by:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -44)
	local what = UI.Text(card, "", { size = 14, width = wide - 32, lines = 2 })
	what:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -68)
	local stars = scroll:Add(CreateFrame("Frame", nil, scroll.body), 12)
	stars:SetSize(wide, 44)
	for i = 1, 5 do
		stars[i] = UI.IconButton(stars, { glyph = "star", size = 40, background = "raised", onClick = function() rate(i) end })
		stars[i]:SetPoint("CENTER", stars, "CENTER", (i - 3) * 52, 0)
	end
	local button = scroll:Add(UI.Button(scroll.body, { text = "Cancel", style = "soft", onClick = press }), 12)
	function card:Say(it, title, who, text, label)
		self:SetShown(it ~= nil) button:SetShown(it ~= nil) stars:SetShown(it ~= nil and it.over and it.stars ~= nil)
		if not it then return end
		top:SetText(title) by:SetText(who) what:SetText(text) button:SetText(label)
		for i = 1, 5 do stars[i]:Lit(i <= (it.stars or 0)) end
	end
	return card
end

local function doing(r)
	if r.over then return r.text end
	local pay = r.price == 0 and "It's free." or r.paid and "It's paid." or ("You pay %s when you're there."):format(S.Money(r.price))
	return ({
		asking = "Asked. Waiting for an answer.",
		accepted = r.failed and "The summon didn't work. They try again." or "Accepted. An invite is on its way. " .. pay,
		line = ("Accepted. You're number %d in line."):format(r.line or 1),
		invited = "They invite you. Press Accept in the game's window.",
		group = r.failed and "The summon didn't work. They try again." or "You're in their group. The summon comes next. " .. pay,
		summoning = "Accept the summon in the game's window. " .. pay,
		arrived = ("You're there. Trade %s to %s."):format(S.Money(r.price), r.payee or r.name),
	})[r.stage]
end

app:AddScreen("main", {
	title = "Summons",
	build = function(body)
		local wide = body:GetWidth() - 32
		local input = UI.Input(body, { hint = "Where to?", max = 30, clear = true, search = true, onChange = function() S.Changed() end })
		input:SetPoint("TOP", body, "TOP", 0, -4)
		body.input = input
		local area = CreateFrame("Frame", nil, body)
		area:SetPoint("TOPLEFT", 0, -56)
		area:SetSize(body:GetWidth(), body:GetHeight() - 56)
		if S.standDown then -- nothing to look for: the page says why, from the top
			input:Hide()
			area:SetPoint("TOPLEFT", 0, 0)
			area:SetHeight(body:GetHeight())
		end
		local scroll = UI.Scroll(area)
		local notice = scroll:Add(CreateFrame("Frame", nil, scroll.body), 10)
		notice:SetSize(wide, 146)
		UI.Box(notice, 20, "surface")
		local title = UI.Text(notice, "Use Wuber", { size = 20, weight = "bold", width = wide - 32 })
		title:SetPoint("TOPLEFT", notice, "TOPLEFT", 16, -16)
		local why = UI.Text(notice, S.USE_THAT, { size = 14, width = wide - 32, lines = 5 })
		why:SetPoint("TOPLEFT", notice, "TOPLEFT", 16, -46)
		notice:SetHeight(46 + why:GetStringHeight() + 18)

		local card = S.Card(scroll, wide, function()
			local r = S.ride
			if r.over then S.ForgetRide() elseif r.stage == "arrived" then S.EndRide() else S.CancelRide() end
		end, S.RateRide)

		local empty = scroll:Paragraph(" ")
		local group = scroll:Add(UI.Group(scroll.body), 14)
		local rows = {}
		local more = scroll:Add(UI.Group(scroll.body), 14)
		more:Row({ title = "Log", chevron = true, onClick = function() app:Open("log") end })
		more:Layout()
		local foot = scroll:Paragraph("You pay in the game's trade window, once you're there. Works with players who use Wuber. Not made by its author.")

		function S.Redraw(opening) -- opening: the page isn't on the screen yet
			if not opening and not body:IsVisible() then return end
			local r = S.ride
			card:Say(r, r and r.place, r and r.name .. ", " .. S.Money(r.price), r and doing(r), r and (r.over and "Close" or r.stage == "arrived" and "Done" or "Cancel"))
			local list = (S.standDown or r and not r.over) and {} or S.Offers(input:GetText() ~= "" and input:GetText() or nil)
			for i = 1, math.max(#list, #rows) do
				local d, row = list[i], rows[i]
				if not row then
					row = group:Row({ title = " ", sub = " ", value = " ", onClick = function(self)
						local d = self.offer
						app:Alert({ title = d.place, text = ("%s summons you for %s. They invite you to their group, and you pay when you're there."):format(d.name, S.Money(d.price)),
							buttons = { { "Cancel" }, { "Ask", function() S.AskRide(d) end, primary = true } } })
					end })
					rows[i] = row
				end
				row.offer = d
				row:SetShown(d ~= nil)
				if d then
					local busy = d.state ~= "open" or d.seats == 0
					row:Set({ title = d.place, sub = d.name .. (busy and ", busy" or d.waiting > 0 and (", %d waiting"):format(d.waiting) or ""), value = S.Money(d.price) })
					UI.Paint(row.title, "SetTextColor", busy and "faint" or "text")
				end
			end
			empty:SetText(input:GetText() ~= "" and "Nobody offers that right now." or S.on and "Nobody offers a summon yet. Offers appear here as they are heard." or S.barred and "The channel didn't let us in. Trying again later."
				or "Looking for warlocks.")
			empty:SetShown(not S.standDown and #list == 0 and (not r or r.over))
			notice:SetShown(S.standDown)
			group:SetShown(#list > 0)
			foot:SetShown(not S.standDown)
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
		local switch = top:Row({ title = "Offer summons", sub = " ", toggle = { get = function() return S.driving end, set = function(on) S.SetDriving(on) end } })
		scroll:Heading("Your price")
		local price = scroll:Add(UI.Input(scroll.body, { hint = "1g 50s", max = 8, onEnter = function(text)
			local copper = S.ReadMoney(text)
			if not S.SetPrice(copper) then app:Alert({ title = "Not a price", text = "Write it like 1g 50s. The lowest is " .. S.Money(S.LOWEST) .. "." }) end
			body.price:SetText(S.Money(S.Price()))
			body.price:ClearFocus()
		end }), 8)
		body.price = price
		local head = scroll:Heading("Passengers")
		local empty = scroll:Paragraph(" ")
		local group = scroll:Add(UI.Group(scroll.body), 8)
		local rows = {}
		function S.RedrawDrive(opening)
			if not opening and not body:IsVisible() then return end
			local _, _, _, zone = S.Place()
			switch:Set({ sub = S.driving and S.CantInvite() and "Paused: only a group's leader can invite." or S.driving and ("On, to " .. (zone or "nowhere")) or "Off. Players come to where you are." })
			for i = 1, math.max(#S.jobs, #rows) do
				local j, row = S.jobs[i], rows[i]
				if not row then
					row = group:Row({ title = " ", sub = " ", value = " ", onClick = function(self)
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
				if j then row:Set({ title = j.name, sub = STEP[j.stage][1], value = j.paid and "Paid" or S.Money(j.price) }) end
			end
			empty:SetText(S.driving and "Nobody has asked yet." or "Turn on the switch, and players can ask you.")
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
		local text = scroll:Add(UI.Text(scroll.body, " ", { size = 12, width = body:GetWidth() - 40, lines = 400 }), 12, 20)
		function S.RedrawLog(opening)
			if not opening and not body:IsVisible() then return end
			local log, o = app.db.log, {}
			for i = #log, math.max(1, #log - 59), -1 do o[#o + 1] = log[i] end
			text:SetText(table.concat(o, "\n"))
			scroll:Layout()
		end
	end,
	onShow = function() S.RedrawLog(true) end,
})
