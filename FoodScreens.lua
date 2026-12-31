-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- What you see of food and water: how much, who brings it, the order on its way, and for mages a page to bring it.
local _, S = ...
local app, UI = S.app, WoWMobile.UI
local NAME = { water = "Water", food = "Food" }

local function doing(o)
	if o.over then return o.text end
	if o.stage == "waiting" then return "Asked. Waiting for an answer." end
	return ("%s. Trade them %s when they're here."):format(S.Where(o) or "On the way", S.Money(o.fee))
end

app:AddScreen("food", {
	title = "Food and water",
	build = function(body)
		local wide = body:GetWidth() - 32
		local scroll = UI.Scroll(body)
		local card = S.Card(scroll, wide, { "Asked", "On the way", "Traded" }, function()
			local o = S.order
			if o.over then S.ForgetOrder() elseif o.stage == "waiting" then S.CancelOrder() else
				app:Alert({ title = "Your order", text = o.name .. " is bringing it. Did you get it?", buttons = { { "Close" }, { "Cancel order", S.CancelOrder, danger = true }, { "I got it", S.GotOrder, primary = true } } })
			end
		end, S.RateOrder)

		-- how many stacks of each
		local pick = scroll:Add(CreateFrame("Frame", nil, scroll.body), 10)
		pick:SetSize(wide, 120)
		UI.Box(pick, 20, "surface")
		local line = pick:CreateTexture(nil, "BORDER")
		line:SetTexture("Interface\\Buttons\\WHITE8X8")
		UI.Paint(line, "SetVertexColor", "line")
		line:SetPoint("TOPLEFT", pick, "TOPLEFT", 66, -60)
		line:SetPoint("TOPRIGHT", pick, "TOPRIGHT", -14, -60)
		if UI.Hair then UI.Hair(line) else line:SetHeight(1) end
		for i, kind in ipairs(S.KINDS) do
			local y = -30 - (i - 1) * 60
			local name = UI.Text(pick, NAME[kind], { size = 16, weight = "medium" })
			name:SetPoint("LEFT", pick, "TOPLEFT", 66, y + 8)
			UI.Picture(pick, 40, S.PIC[kind]):SetPoint("LEFT", pick, "TOPLEFT", 14, y)
			UI.Text(pick, "Stacks of 20", { size = 12, color = "sub" }):SetPoint("LEFT", pick, "TOPLEFT", 66, y - 10)
			local more = UI.IconButton(pick, { glyph = "plus", size = 36, background = "raised", onClick = function() S.ChangePick(kind, 1) end })
			more:SetPoint("RIGHT", pick, "TOPRIGHT", -14, y)
			local less = UI.IconButton(pick, { glyph = "minus", size = 36, background = "raised", onClick = function() S.ChangePick(kind, -1) end })
			less:SetPoint("RIGHT", pick, "TOPRIGHT", -96, y)
			pick[kind] = UI.Text(pick, "0", { size = 18, weight = "bold", width = 40, justify = "CENTER" })
			pick[kind]:SetPoint("CENTER", pick, "TOPRIGHT", -73, y)
			pick[kind].more, pick[kind].less = more, less
		end

		local empty = scroll:Add(UI.Empty(scroll.body, wide, S.PIC.mage), 10)
		local flat = scroll:Heading("One fee, whether 1 stack or " .. S.MOST)
		local group = scroll:Add(UI.Group(scroll.body), 8)
		local rows = {}
		scroll:Note("Works with players who use Wuber.\nNot made by its author.")

		function S.RedrawFood(opening)
			if not opening and not body:IsVisible() then return end
			local o = S.order
			card:Say(o, o and { picture = S.PIC[S.KindOf(o.rows[1].item) or "water"], title = S.What(o.rows), class = "Mage", who = o.name, price = S.Money(o.fee), step = o.stage == "waiting" and 1 or 2, text = doing(o),
				button = o.over and "Close" or o.stage == "waiting" and "Cancel" or "Got it, or cancel" })
			local on, want = S.OrderOn(), S.Pick()
			pick:SetShown(not on)
			for _, kind in ipairs(S.KINDS) do
				pick[kind]:SetText(tostring(want[kind]))
				pick[kind].less:SetAlpha(want[kind] > 0 and 1 or .35)
				pick[kind].more:SetAlpha(want.water + want.food < S.MOST and 1 or .35)
			end
			local list, here = {}, nil
			if not on then list, here = S.Mages() end
			for i = 1, math.max(#list, #rows) do
				local c, row = list[i], rows[i]
				if not row then
					row = group:Row({ picture = S.PIC.mage, title = " ", sub = " ", value = " ", strong = true, onClick = function(self)
						local c = self.mage
						local order = S.RowsFor(c)
						if not order then return end
						app:Alert({ title = "Order from " .. c.name, text = ("%s, for %s. They walk over and trade it to you. Until it's done, they get to see where you are."):format(S.What(order, true), S.Money(c.fee)),
							buttons = { { "Cancel" }, { "Order", function() S.PlaceOrder(c) end, primary = true } } })
					end })
					rows[i] = row
				end
				row.mage = c
				row:SetShown(c ~= nil)
				if c then UI.Paint(row.title, "SetTextColor", UI.ClassColor("Mage")) row:Set({ title = c.name, sub = c.map == here and "In your zone" or S.ZoneName(c.map) and "In " .. S.ZoneName(c.map) or "Somewhere else", value = S.Money(c.fee) }) end
			end
			if want.water + want.food == 0 then empty:Say("How much do you want?", "Choose, and you see who can bring it.")
			elseif next(S.mages) then empty:Say("Nobody has that much", "No mage right now can bring all of that. Try fewer.")
			elseif S.barred then empty:Say("No way in", "The channel didn't let us in. Trying again later.")
			elseif S.on then empty:Say("No mage delivers right now", "They appear here as they are heard.")
			else empty:Say("Looking for mages") end
			empty:SetShown(not on and #list == 0)
			group:SetShown(#list > 0)
			flat:SetShown(#list > 0)
			group:Layout()
			scroll:Layout()
		end
	end,
	onShow = function() S.RedrawFood(true) end,
})

app:AddScreen("deliver", {
	title = "Deliver",
	build = function(body)
		local scroll = UI.Scroll(body)
		local top = scroll:Add(UI.Group(scroll.body), 10)
		local switch = top:Row({ picture = S.PIC.mage, title = "Deliver food and water", sub = " ", toggle = { get = function() return S.delivering end, set = function(on) if on then S.StartDelivering() else S.StopDelivering() end S.Changed() end } })
		local stock = top:Row({ picture = S.PIC.water, title = "In your bags", sub = " " })
		scroll:Heading("Your fee for an order")
		local fee = scroll:Add(UI.Input(scroll.body, { hint = "50s", max = 8, onEnter = function(text)
			if not S.SetFee(S.ReadMoney(text)) then app:Alert({ title = "Not a price", text = "Write it like 1g 50s." }) end
			body.fee:SetText(S.Money(S.Fee()))
			body.fee:ClearFocus()
		end }), 8)
		body.fee = fee
		scroll:Heading("Orders")
		local empty = scroll:Add(UI.Empty(scroll.body, UI.Wide(scroll.body), S.PIC.food), 0)
		local group = scroll:Add(UI.Group(scroll.body), 8)
		local rows = {}
		function S.RedrawDeliver(opening)
			if not opening and not body:IsVisible() then return end
			switch:Set({ sub = S.delivering and (S.DeliverRests() or "On. Players can order from you.") or "Off. You bring it to players." })
			stock:Set({ sub = ("%d water, %d food"):format((S.Stock("water")), (S.Stock("food"))) })
			for i = 1, math.max(#S.tasks, #rows) do
				local j, row = S.tasks[i], rows[i]
				if not row then
					row = group:Row({ picture = S.PIC.water, title = " ", sub = " ", value = " ", strong = true, onClick = function(self)
						local j = self.task
						local text = ("%s, for %s. %s."):format(S.What(j.rows, true), S.Money(j.fee), S.Where(j) or "Somewhere")
						if j.level then text = text .. (" Level %d."):format(j.level) end
						if j.stage == "new" then
							return app:Alert({ title = j.name, text = text, buttons = { { "Close" }, { "Decline", function() S.DropTask(j) end, danger = true }, { "Accept", function() S.AcceptTask(j) end, primary = true } } })
						end
						app:Alert({ title = j.name, text = text .. " Go there and trade.", buttons = { { "Close" }, { "I can't get there", function() S.DropTask(j, "r") end, danger = true },
							{ "Invite to group", function() S.InviteTask(j) end }, { "Delivered", function() S.DoneTask(j) end, primary = true } } })
					end })
					rows[i] = row
				end
				row.task = j
				row:SetShown(j ~= nil)
				if j then row:Set({ picture = S.PIC[S.KindOf(j.rows[1].item) or "water"], title = j.name, sub = j.stage == "new" and "New: " .. S.What(j.rows) or S.Where(j) or "On your way", value = S.Money(j.fee) }) end
			end
			if S.delivering then empty:Say("Nobody has ordered yet", "Orders appear here.") else empty:Say("You're not delivering", "Turn on the switch, and players can order.") end
			empty:SetShown(#S.tasks == 0)
			group:SetShown(#S.tasks > 0)
			group:Layout()
			scroll:Layout()
		end
	end,
	onShow = function(body)
		body.fee:SetText(S.Money(S.Fee()))
		S.RedrawDeliver(true)
	end,
})
