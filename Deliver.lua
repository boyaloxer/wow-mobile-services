-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- Bringing food and water: a mage's offer, the orders, and the way to each customer. The player answers every order, conjures, walks and
-- trades; the app keeps the list and tells the customer.
-- S.tasks, kept over a /reload: { id, key, name, addr, rows, fee, map, level, stage = "new" or "accepted", at, peer }
local _, S = ...
local app = S.app
local EVERY, GAP, ANSWER_GAP = 120, 5, 15    -- others forget a mage after 150 s; between two changes; between two answers on the channel
local ANSWER_BY, LONGEST = 45, 1800
local WAITING, SPAN, IN_SPAN, MISSES = 3, 600, 4, 2 -- unanswered orders at once; orders of one customer in ten minutes; missed in a row: we're away
local HIGHEST = 99999999
local said, sig, due, missed, orders, stars = -1000, nil, nil, 0, {}, {}

function S.IsMage() return select(2, UnitClass("player")) == "MAGE" end
function S.Fee() return app.charDB.fee or 5000 end
local function task(id, key) for _, j in ipairs(S.tasks) do if j.id == id and j.key == key then return j end end end
local function fresh()
	local n = 0
	for _, j in ipairs(S.tasks) do if j.stage == "new" then n = n + 1 end end
	return n
end
-- orders and portals that wait for an answer
function S.MageBadge() app:SetBadge(fresh() + S.NewCalls()) end
local function save()
	app.charDB.tasks = S.tasks
	if S.IsMage() then S.MageBadge() end
	S.Changed()
end
local function remove(j, why)
	for i, x in ipairs(S.tasks) do if x == j then table.remove(S.tasks, i) break end end
	S.Log("order of", j.name, "over:", why)
	save()
end

---------------------------------------------------------------------------
-- The offer
---------------------------------------------------------------------------
-- nil, or why nobody sees the offer just now
function S.DeliverRests()
	if S.Try(UnitIsAFK, "player") then return "Paused while you're away." end
	if S.Try(IsInInstance) then return "Paused in here." end
	if not S.Place() then return "Paused: the game doesn't say where you are." end
end
local function offer(on)
	local o = { on = on, fee = S.Fee(), map = S.Place() }
	for _, kind in ipairs(S.KINDS) do
		local n, ready = S.Stock(kind)
		o[kind] = { n = math.min(n, 999), ready = ready, best = S.CanMake(kind) }
	end
	return o
end
function S.SayStock(force)
	if not S.delivering then return end
	local t, rests = GetTime(), S.DeliverRests()
	local o = offer(not rests)
	local s = table.concat({ tostring(o.on), o.fee, o.map or 0, o.water.best, o.food.best }, "|")
	if rests and s == sig then return end -- once is enough
	if not force and s == sig and t - said < EVERY or t - said < GAP then return end
	if S.Say(S.PackStock(o)) then said, sig = t, s end
end
-- somebody asks on the channel who has food and water
function S.OnWhoCooks(side)
	if S.delivering and side == S.Side() and not due and GetTime() - said >= ANSWER_GAP then due = GetTime() + .5 + math.random() * 3.5 end
end
function S.StartDelivering()
	if S.standDown then return app:Alert({ title = "Wuber is on", text = S.USE_THAT }) end
	if not S.IsMage() then return end
	if S.CanMake("water") + S.CanMake("food") == 0 and S.Stock("water") + S.Stock("food") < S.STACK then
		return app:Alert({ title = "Nothing to bring", text = "You can't conjure food or water yet." })
	end
	S.delivering, app.charDB.delivering, sig, missed = true, true, nil, 0
	S.Log("delivering for", S.Money(S.Fee()))
	S.TickChannel()
	S.SayStock()
	S.Changed()
end
function S.StopDelivering()
	if not S.delivering then return end
	S.delivering, app.charDB.delivering = false, nil
	S.Log("stopped delivering")
	if sig then S.Say(S.PackStock(offer(false))) end
	for i = #S.tasks, 1, -1 do -- those who have a yes still get theirs
		local j = S.tasks[i]
		if j.stage == "new" then S.Order(j.addr, "d", j.id, "b") remove(j, "stopped") end
	end
	S.Changed()
end
function S.SetFee(copper)
	if not copper or copper < 1 or copper > HIGHEST then return false end
	app.charDB.fee = copper
	S.SayStock()
	S.Changed()
	return true
end

---------------------------------------------------------------------------
-- Orders
---------------------------------------------------------------------------
local function canBring(rows)
	for _, r in ipairs(rows) do
		local kind, rank = S.KindOf(r.item)
		local best = S.CanMake(kind)
		if not (best > 0 and best >= (rank or 1)) and S.Stock(kind, rank) < r.n * S.STACK then return false end
	end
	return true
end
local function onOrder(sender, key, id, map, rows, level)
	if not S.IsMage() or task(id, key) then return end
	local function no(why) S.Order(sender, "d", id, why) end
	if not S.delivering or S.DeliverRests() then return no("b") end
	for _, j in ipairs(S.tasks) do if j.key == key then return no("b") end end
	local t, list = GetTime(), orders[key] or {}
	while list[1] and t - list[1] >= SPAN do table.remove(list, 1) end
	if #list >= IN_SPAN then return no("b") end
	if fresh() >= WAITING then return no("f") end
	if not canBring(rows) then return no("s") end
	list[#list + 1] = t
	orders[key] = list
	local j = { id = id, key = key, name = S.Name(sender), addr = sender, rows = rows, fee = S.Fee(), map = map, level = level, stage = "new", at = time() }
	S.tasks[#S.tasks + 1] = j
	save()
	S.Request({ screen = "deliver", title = "New order", picture = S.PIC[S.KindOf(rows[1].item) or "water"], ends = j.at + ANSWER_BY,
		text = ("%s wants %s. %s%s Accept?"):format(j.name, S.What(rows), S.ZoneName(map) and "They're in " .. S.ZoneName(map) .. ". " or "", S.Gain(j.fee)),
		alive = function() return j.stage == "new" and task(j.id, j.key) == j end, yes = function() S.AcceptTask(j) end, no = function() S.DropTask(j) end })
end
local function miss(j)
	remove(j, "not answered")
	missed = missed + 1
	if missed >= MISSES and S.delivering then
		S.StopDelivering()
		app:Notify({ title = "Deliveries are off", text = "You missed two orders in a row. Turn them on again when you're back.", screen = "deliver" })
	end
end
function S.AcceptTask(j)
	if j.stage ~= "new" or not task(j.id, j.key) then return end
	missed, j.stage, j.yes = 0, "accepted", time()
	S.Order(j.addr, "a", j.id)
	S.TellPlace(j, true)
	save()
end
-- why: r can't get there, c anything else; a new one gets a plain no
function S.DropTask(j, why)
	if not task(j.id, j.key) then return end
	missed = 0
	if j.stage == "new" then S.Order(j.addr, "d", j.id, "d") else S.Order(j.addr, "x", j.id, why or "c") end
	remove(j, "dropped")
end
-- got: the gold of the trade, if there was one
function S.DoneTask(j, got)
	if not task(j.id, j.key) then return end
	stars[j.id] = j.key
	remove(j, "delivered")
	S.Finished("deliver", j.id, j.name, got, j.fee, got and ("Delivered, but %s didn't come with it."):format(S.Money(j.fee)) or "Delivered to " .. j.name .. ".", S.PIC.mage)
end
-- so that both see each other on the map
function S.InviteTask(j)
	local go = C_PartyInfo and C_PartyInfo.InviteUnit or rawget(_G, "InviteUnit")
	if go and not S.CantInvite() then go(j.addr) end
end
-- what a customer says
function S.CustomerSays(sender, key, sub, id, a, b, c, d)
	if sub == "o" then return onOrder(sender, key, id, a, b, c) end
	if sub == "t" then
		if stars[id] ~= key or not a or a < 1 then return end
		stars[id] = nil
		return S.Starred("deliver", id, S.Name(sender), a)
	end
	local j = task(id, key)
	if not j then return end
	if sub == "x" then
		if j.stage == "new" and a == "t" then return miss(j) end
		if j.stage ~= "new" then app:Notify({ title = j.name .. " cancelled", text = "You needn't go there any more.", screen = "deliver" }) end
		remove(j, "cancelled")
	elseif j.stage ~= "accepted" then return
	elseif sub == "w" then
		j.peer = { map = a, x = b, y = c, at = time() }
		S.Changed()
	elseif sub == "g" then S.DoneTask(j) end
end
function S.TaskTrade(t)
	if t.ours == 0 then return end
	for _, j in ipairs(S.tasks) do if j.key == t.key and j.stage == "accepted" then return S.DoneTask(j, t.got) end end
end
function S.TickDeliver()
	for i = #S.tasks, 1, -1 do
		local j = S.tasks[i]
		if not j then -- the ones after it went with it
		elseif j.stage == "new" then if time() - j.at > ANSWER_BY then S.Order(j.addr, "d", j.id, "n") miss(j) end
		elseif time() - j.yes > LONGEST then S.Order(j.addr, "x", j.id, "t") remove(j, "too long")
		else S.TellPlace(j, true) end
	end
	if not S.delivering then return end
	if due and GetTime() >= due then due = nil S.SayStock(true) else S.SayStock() end
end
function S.StartDeliver(app)
	said, sig, due, missed, orders, stars = -1000, nil, nil, 0, {}, {}
	S.tasks, S.delivering = {}, false
	if S.standDown or not S.IsMage() then return end
	for _, j in ipairs(app.charDB.tasks or {}) do if time() - j.at < LONGEST then S.tasks[#S.tasks + 1] = j end end
	S.delivering = app.charDB.delivering or false
	S.MageBadge()
end
