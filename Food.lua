-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- Food and water: what mages conjure, and ordering it. A mage walks over and trades it; the fee is for the whole order. Once a mage has said
-- yes, both hear where the other is until the order is over. The trade is the player's, in the game's own window.
-- S.order, kept over a /reload: { id, key, name, addr, rows = { { item, n } }, fee, stage = "waiting" or "accepted", at, over, text, good, peer }
local _, S = ...
local app = S.app
S.STACK, S.MOST = 20, 6                   -- a stack; stacks in one order, which is what a trade holds
local KEEP, ANSWER, LONGEST = 150, 45, 1800 -- a mage nobody hears of; an answer; an order altogether
local REST, SPAN, IN_SPAN = 30, 600, 4    -- after cancelling; orders in ten minutes
local ASK = 120                           -- between two questions on the channel
local EVERY, SAME, PLACES = 15, 30, 40    -- where we are: at most this often, when we stand still, and in one order
local asked, cancelled, sent

S.KINDS = { "water", "food" }
local ITEMS = { water = { 5350, 2288, 2136, 3772, 8077, 8078, 8079 }, food = { 5349, 1113, 1114, 1487, 8075, 8076, 22895 } }
local SPELLS = { water = { 5504, 5505, 5506, 6127, 10138, 10139, 10140 }, food = { 587, 597, 990, 6129, 10144, 10145, 28612 } }
local FROM = { 1, 5, 15, 25, 35, 45, 55 } -- the level each rank can be used from
S.LETTER = { water = "w", food = "f" }     -- in an order: this kind, whichever rank

-- an item of an order -> its kind, and its rank if it says one; nil for anything else
function S.KindOf(item)
	for _, kind in ipairs(S.KINDS) do
		if item == S.LETTER[kind] then return kind end
		for rank, id in ipairs(ITEMS[kind]) do if id == item then return kind, rank end end
	end
end
local function bag(id) return tonumber(S.Try(C_Item and C_Item.GetItemCount or rawget(_G, "GetItemCount"), id)) or 0 end
-- -> how many are in the bags, and a number whose bits are the ranks there is a full stack of
function S.Stock(kind, rank)
	local n, ready = 0, 0
	for r, id in ipairs(ITEMS[kind]) do
		if not rank or r == rank then
			local c = bag(id)
			n = n + c
			if c >= S.STACK then ready = ready + 2 ^ (r - 1) end
		end
	end
	return n, ready
end
-- the best rank this mage can conjure, 0 for none
function S.CanMake(kind)
	local best, knows = 0, rawget(_G, "IsPlayerSpell") or rawget(_G, "IsSpellKnown")
	for r, id in ipairs(SPELLS[kind]) do if S.Try(knows, id) then best = r end end
	return best
end
-- "2 water, 1 food"; full: "2 stacks of Conjured Sparkling Water", with the names the game has for them
function S.What(rows, full)
	local o = {}
	for _, r in ipairs(rows) do
		local kind = S.KindOf(r.item)
		local name = full and type(r.item) == "number" and S.Try(C_Item and C_Item.GetItemInfo or rawget(_G, "GetItemInfo"), r.item)
		o[#o + 1] = full and ("%d %s of %s"):format(r.n, r.n == 1 and "stack" or "stacks", name or kind) or ("%d %s"):format(r.n, kind)
	end
	return table.concat(o, ", ")
end

---------------------------------------------------------------------------
-- Where the other one is
---------------------------------------------------------------------------
local function world(map, x, y)
	if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D and map and x) then return nil end
	local ok, land, p = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x, y))
	if not ok or not S.Read(land) or type(p) ~= "table" then return nil end
	local a, b = p:GetXY()
	a, b = S.Read(a), S.Read(b)
	if a and b then return land, a, b end
end
function S.Yards(o)
	local p = o.peer
	if not p or not p.map then return nil end
	local map, x, y = S.Place()
	local land, a, b = world(map, x, y)
	local land2, c, d = world(p.map, p.x, p.y)
	if land and land == land2 then return math.sqrt((a - c) ^ 2 + (b - d) ^ 2) end
end
function S.ZoneName(map)
	local m = map and map > 0 and C_Map and S.Try(C_Map.GetMapInfo, map)
	return m and S.Read(m.name)
end
-- "About 240 yards away", "In Tanaris", or nil
function S.Where(o)
	local yards, zone = S.Yards(o), S.ZoneName(o.peer and o.peer.map or o.map)
	local text = yards and yards < 30 and "Right here" or yards and ("About %d yards away"):format(math.floor(yards / 10 + .5) * 10) or zone and "In " .. zone
	local old = text and o.peer and time() - o.peer.at
	if old and old > 90 then text = text .. (", %d min ago"):format(math.floor(old / 60 + .5)) end
	return text
end
-- Tells the other one of an order that goes on where we are
function S.TellPlace(o, mage)
	local t, map, x, y = time(), S.Place()
	if (o.places or 0) >= PLACES or o.placeAt and t - o.placeAt < EVERY then return end
	if not x or x == 0 and y == 0 or map < 1 then map, x, y = nil, nil, nil end
	x, y = x and math.floor(x * 1000 + .5), y and math.floor(y * 1000 + .5)
	local key = map and map .. ":" .. x .. ":" .. y or "none"
	if key == o.placeKey and (not map or t - o.placeAt < SAME) then return end
	if not map and not mage then return end
	o.places = (o.places or 0) + 1
	local final = o.places == PLACES and 1 or nil
	if mage then
		local yards = S.Yards(o)
		S.Order(o.addr, "m", o.id, o.places == 1 and "a" or not yards and "r" or yards <= 30 and "h" or yards <= 100 and "n" or "r", map, x, y, final)
	else S.Order(o.addr, "w", o.id, map, x, y, final) end
	o.placeAt, o.placeKey = t, key
end

---------------------------------------------------------------------------
-- The mages
---------------------------------------------------------------------------
function S.OnMage(sender, key, c, channel)
	if channel == "CHANNEL" and S.IsAway(key) then return end
	if not c.on or c.side ~= S.Side() then S.mages[key] = nil return S.Changed() end
	c.key, c.name, c.addr, c.at = key, S.Name(sender), sender, GetTime()
	if not S.mages[key] then S.Log("mage", c.name, "| fee", S.Money(c.fee), "| in", S.ZoneName(c.map) or c.map, "| ranks", c.water.best or "?", c.food.best or "?") end
	S.mages[key] = c
	S.Changed()
end
-- what this mage would bring for n stacks of a kind: an item, or nil. The best that we can use and the mage can make.
local function pickItem(c, kind)
	local have, level = c[kind], tonumber(S.Try(UnitLevel, "player")) or 1
	if not have.best then return (have.n == "r" or have.n >= S.STACK) and S.LETTER[kind] or nil end
	for r = have.best, 1, -1 do if level >= FROM[r] then return ITEMS[kind][r] end end
end
function S.Pick() app.charDB.pick = app.charDB.pick or { water = 2, food = 0 } return app.charDB.pick end
function S.ChangePick(kind, by)
	local p = S.Pick()
	local n = p[kind] + by
	if n < 0 or p.water + p.food + by > S.MOST then return end
	p[kind] = n
	S.Changed()
end
-- -> the rows of an order to this mage, or nil when they can't bring it all
function S.RowsFor(c)
	local rows = {}
	for _, kind in ipairs(S.KINDS) do
		local n = S.Pick()[kind]
		if n > 0 then
			local item = pickItem(c, kind)
			if not item then return nil end
			rows[#rows + 1] = { item = item, n = n }
		end
	end
	return rows[1] and rows or nil
end
-- those who can bring it: in our zone first, then the cheapest
function S.Mages()
	local o, here = {}, S.Place()
	for _, c in pairs(S.mages) do if S.RowsFor(c) then o[#o + 1] = c end end
	table.sort(o, function(a, b)
		if (a.map == here) ~= (b.map == here) then return a.map == here end
		if a.fee ~= b.fee then return a.fee < b.fee end
		return a.key < b.key
	end)
	return o, here
end

---------------------------------------------------------------------------
-- The order
---------------------------------------------------------------------------
function S.OrderOn() return S.order ~= nil and not S.order.over end
local function save()
	app.charDB.order = S.OrderOn() and S.order or nil
	S.ShowLive()
	S.Changed()
end
local function over(text, good)
	local o = S.order
	if not o or o.over then return end
	o.over, o.text, o.good = true, text, good
	if good then o.stars = 0 end
	S.Log("order over:", text)
	save()
end
local function tell(title, text) S.Tell("food", title, text) end
function S.OrderHere(o) local yards = S.Yards(o) return o.here or o.near and yards ~= nil and yards <= 30 end
function S.OrderWord(o) return o.stage == "waiting" and "Confirming" or S.OrderHere(o) and "Time to pay" or o.near and "Almost here" or "On the way" end
function S.PayOrder() local o = S.order if S.OrderOn() then S.Pay(o.name, o.key, o.fee) end end
function S.WhyNoOrder(c)
	if S.standDown then return S.USE_THAT end
	if S.OrderOn() then return "You already have an order on the way." end
	local t = GetTime()
	if cancelled and t - cancelled < REST then return ("You just cancelled. Try again in %d s."):format(math.ceil(REST - (t - cancelled))) end
	while sent[1] and t - sent[1] >= SPAN do table.remove(sent, 1) end
	if #sent >= IN_SPAN then return "That's four orders in ten minutes. Wait a little." end
	if S.Try(IsInInstance) then return "Nobody can bring it to you in here." end
	if not S.Place() then return "The game doesn't say where you are, so nobody could find you." end
	if S.mages[c.key] ~= c then return "This mage has stopped, or changed their offer. Look at the list again." end
	if not S.RowsFor(c) then return "This mage can't bring that." end
end
function S.PlaceOrder(c)
	local why = S.WhyNoOrder(c)
	if why then S.Log("ordered, but:", why) return app:Alert({ title = "Not now", text = why }) end
	local map, rows = S.Place(), S.RowsFor(c)
	S.order = { id = S.NewId(), key = c.key, name = c.name, addr = c.addr, rows = rows, fee = c.fee, stage = "waiting", at = time() }
	sent[#sent + 1] = GetTime()
	S.Order(c.addr, "o", S.order.id, map, S.PackRows(rows), S.Try(UnitLevel, "player"), S.Try(IsResting) and 1 or 0)
	save()
end
function S.CancelOrder()
	if not S.OrderOn() then return end
	S.Order(S.order.addr, "x", S.order.id, "c")
	cancelled = GetTime()
	over("Cancelled.")
end
-- it is in the bags: by the trade, or the player says so
function S.GotOrder()
	local o = S.order
	if not S.OrderOn() or o.stage ~= "accepted" then return end
	S.Order(o.addr, "g", o.id)
	over("Delivered. Enjoy.", true)
end
function S.ForgetOrder() S.order = nil save() end
function S.RateOrder(n)
	local o = S.order
	if not o or o.stars ~= 0 then return end
	o.stars = n
	S.Order(o.addr, "t", o.id, n)
	S.Changed()
end
function S.OrderUnreached(key)
	S.mages[key] = nil
	if S.OrderOn() and S.order.key == key then over(S.order.name .. " can't be reached. Try somebody else.") tell("Order over", S.order.text) end
end

local NO = { b = "is busy right now.", f = "has too many orders.", s = "is out of stock.", n = "didn't answer.", d = "said no." }
local GONE = { r = "couldn't get to you.", h = "had to pass it on.", o = "has stopped for now.", t = "ran out of time." }
-- what a mage says about our order. -> false when it isn't one of ours
function S.MageSays(sender, key, sub, id, a, b, c, d)
	local o = S.order
	if not o or o.id ~= id or o.key ~= key then
		if sub == "a" then S.Order(sender, "x", id, "c") end -- we know nothing of it: they needn't come
		return
	end
	if o.over then
		if sub == "a" and not o.good and not o.late then o.late = true S.Order(sender, "x", id, "t") end
		return
	end
	if sub == "a" and o.stage == "waiting" then
		o.stage, o.yes = "accepted", time()
		tell(o.name .. " is on the way", ("Have %s ready for the trade."):format(S.Money(o.fee)))
		save()
	elseif sub == "d" and o.stage == "waiting" then
		over(o.name .. " " .. (NO[a] or NO.d))
		tell("No delivery", o.text)
	elseif sub == "x" then
		over(o.name .. " " .. (GONE[a] or "cancelled."))
		tell("Order over", o.text)
	elseif sub == "m" then
		o.peer = { map = b, x = c, y = d, at = time() }
		if (a == "n" or a == "h") and o.stage == "accepted" then
			if not o.near then tell(o.name .. (a == "h" and " is here" or " is almost here"), ("Have %s ready for the trade."):format(S.Money(o.fee))) end
			o.near, o.here = true, o.here or a == "h" or nil
		end
		save()
	end
end
function S.OrderTrade(t)
	if S.OrderOn() and S.order.key == t.key and t.theirs ~= 0 then S.GotOrder() end
end

function S.TickFood()
	for k, c in pairs(S.mages) do if GetTime() - c.at > KEEP then S.mages[k] = nil end end
	if S.open and S.on and app:CurrentScreen() == "food" and not S.OrderOn() and not S.delivering and (not asked or GetTime() - asked > ASK) then
		asked = GetTime()
		S.AskMages()
	end
	local o = S.order
	if not S.OrderOn() then return end
	if o.stage == "waiting" then
		if time() - o.at > ANSWER then S.Order(o.addr, "x", o.id, "t") over(o.name .. " didn't answer. Try somebody else.") tell("No delivery", o.text) end
	elseif time() - o.yes > LONGEST then
		S.Order(o.addr, "x", o.id, "t")
		over("It took too long, so the order is over.")
	else S.TellPlace(o) end
end
function S.StartFood(app)
	S.mages, S.order, asked, cancelled, sent = {}, nil, nil, nil, {}
	local o = app.charDB.order
	if o and time() - o.at < LONGEST and not S.standDown then S.order = o save() else app.charDB.order = nil end
end
