-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- What you see: who summons and where to, the summon you have on the way, and for warlocks a page to give them.
local _, S = ...
local app, UI = S.app, WoWMobile.UI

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
		local scroll = UI.Scroll(area)

		local card = scroll:Add(CreateFrame("Frame", nil, scroll.body), 10)
		card:SetSize(wide, 118)
		UI.Box(card, 20, "surface")
		card.title = UI.Text(card, "", { size = 20, weight = "bold", width = wide - 32 })
		card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -16)
		card.who = UI.Text(card, "", { size = 13, color = "sub", width = wide - 32 })
		card.who:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -44)
		card.text = UI.Text(card, "", { size = 14, width = wide - 32, lines = 2 })
		card.text:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -68)
		local stars = scroll:Add(CreateFrame("Frame", nil, scroll.body), 12)
		stars:SetSize(wide, 44)
		for i = 1, 5 do
			stars[i] = UI.IconButton(stars, { glyph = "star", size = 40, background = "raised", onClick = function() S.RateRide(i) end })
			stars[i]:SetPoint("CENTER", stars, "CENTER", (i - 3) * 52, 0)
		end
		local button = scroll:Add(UI.Button(scroll.body, { text = "Cancel", style = "soft", onClick = function()
			local r = S.ride
			if not r then return end
			if r.over then S.ForgetRide() elseif r.stage == "arrived" then S.EndRide() else S.CancelRide() end
		end }), 12)

		local empty = scroll:Paragraph(" ")
		local group = scroll:Add(UI.Group(scroll.body), 14)
		local rows = {}
		local foot = scroll:Paragraph("You pay in the game's trade window, once you're there. Works with players who use Wuber. Not made by its author.")

		function S.Redraw(opening) -- opening: the page isn't on the screen yet
			if not opening and not body:IsVisible() then return end
			local r = S.ride
			card:SetShown(r ~= nil) button:SetShown(r ~= nil) stars:SetShown(r ~= nil and r.over and r.stars ~= nil)
			if r then
				card.title:SetText(r.place)
				card.who:SetText(r.name .. ", " .. S.Money(r.price))
				card.text:SetText(doing(r))
				button:SetText(r.over and "Close" or r.stage == "arrived" and "Done" or "Cancel")
				for i = 1, 5 do stars[i]:Lit(i <= (r.stars or 0)) end
			end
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
			empty:SetText(S.standDown and "The addon Wuber is on and does this already. To use Services, turn it off in the game's addon list and reload."
				or input:GetText() ~= "" and "Nobody offers that right now." or S.on and "Nobody offers a summon yet. Offers appear here as they are heard." or S.barred and "The channel didn't let us in. Trying again later."
				or "Looking for warlocks.")
			empty:SetShown(#list == 0 and (not r or r.over))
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
			switch:Set({ sub = S.standDown and "Wuber does this now." or S.driving and S.CantInvite() and "Paused: only a group's leader can invite." or S.driving and ("On, to " .. (zone or "nowhere")) or "Off. Players come to where you are." })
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
