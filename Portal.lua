-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- Getting a portal. One request goes to mages with Hitchhiker and with Muber (PortalWire.lua), and the first yes ends it everywhere else.
-- Hitchhiker: all mages hear it, and an offer binds nobody until we take it. Muber: a mage's yes can't be taken back, so they are asked one at a
-- time, the cheapest first, and only while nobody else has said yes.
-- S.gates: the mages, [net .. key] = { net, key, name, addr, prices = { [city] = copper }, place, busy, at, keep }
-- S.gate, kept over a /reload: { city, fare, stage = "asking", "coming", "here" or "open", at, only = one mage's key, id = Hitchhiker's,
--   asked = { key, name, addr, fare, at } at Muber, tried = { [key] = true }, then net, key, name, addr, line, far, paid, over, text, good }
local _, S = ...
local app = S.app
local AGAIN, ONE, TURN, LOOK, LONGEST = 45, 60, 40, 300, 1800 -- the request again; one mage's answer; each at Muber's; looking altogether; a portal altogether
local ASK, ASK_FIRST, REST = 120, 3, 5
local asked, last

local function now() return time() end
function S.GateOn() return S.gate ~= nil and not S.gate.over end
function S.NoPortals() return next(S.links) == nil end
function S.CityName(i)
	local c = S.CITIES[i]
	local name = (S.ZoneName(c.map) or c.name):gsub(" City$", "")
	return name
end
local function save()
	app.charDB.gate = S.GateOn() and S.gate or nil
	S.ShowLive()
	S.Changed()
end
local function tell(title, text) S.Tell("portals", title, text) end

---------------------------------------------------------------------------
-- The mages
---------------------------------------------------------------------------
function S.OnGate(net, sender, key, prices, place, busy, keep)
	local id = net .. key
	if not prices then
		if S.gates[id] then S.gates[id] = nil S.Changed() end
		return
	end
	if S.IsAway(key) then return end
	if not S.gates[id] then S.Log(net, "mage", S.Name(sender), "in", place) end
	S.gates[id] = { net = net, key = key, name = S.Name(sender), addr = sender, prices = prices, place = place, busy = busy, at = GetTime(), keep = keep }
	S.Changed()
end
-- who opens one to this city: free ones first, then the cheapest. Somebody on both networks is there once.
function S.GatesTo(city)
	local best, o = {}, {}
	for _, g in pairs(S.gates) do
		local p, b = g.prices[city], best[g.key]
		if p and (not b or p < b.prices[city] or p == b.prices[city] and g.net == "hh") then best[g.key] = g end
	end
	for _, g in pairs(best) do o[#o + 1] = g end
	table.sort(o, function(a, b)
		if a.busy ~= b.busy then return b.busy end
		if a.prices[city] ~= b.prices[city] then return a.prices[city] < b.prices[city] end
		return a.key < b.key
	end)
	return o
end

---------------------------------------------------------------------------
-- The request
---------------------------------------------------------------------------
local function over(text, good)
	local o = S.gate
	if not o or o.over then return end
	o.over, o.text, o.good = true, text, good
	S.Log("portal over:", text)
	save()
end
-- Hitchhiker's request goes to all, or by whisper to the one we picked
local function hh(o, text) if o.only then return S.Post("hh", o.addr, text) end return S.SayOn("hh", text) end
local function takeBack(o, why)
	if o.id and S.links.hh then hh(o, S.Hh.Gone(o.id, why)) end
	if o.asked and S.links.mu then S.Post("mu", o.asked.addr, S.Mu.Off(o.city)) end
	o.asked = nil
end
local function askMuber(o, g)
	o.asked = { key = g.key, name = g.name, addr = g.addr, place = g.place, fare = g.prices[o.city], at = now() }
	o.tried[g.key] = true
	S.Post("mu", g.addr, S.Mu.Want(o.city, o.asked.fare))
	save()
end
-- the next mage at Muber's who does it for that, if nobody there is thinking about it
local function nextMuber(o)
	if o.only or o.asked or not S.links.mu then return end
	for _, g in ipairs(S.GatesTo(o.city)) do
		if g.net == "mu" and not o.tried[g.key] and g.prices[o.city] <= o.fare then return askMuber(o, g) end
	end
end
function S.WhyNoGate(city, fare, g)
	if S.NoPortals() then return "Your addons Hitchhiker and Muber are both turned on, so use those for portals." end
	if S.GateOn() then return "You already have a portal on the way." end
	if S.opening then return "You're opening portals for others. Turn that off first." end
	if last and GetTime() - last < REST then return "One moment. You just asked." end
	if S.Try(IsInInstance) then return "Nobody can come to you in here." end
	if S.Place() == S.CITIES[city].map then return "You're already in " .. S.CityName(city) .. "." end
	if g and (S.gates[g.net .. g.key] ~= g or g.prices[city] ~= fare) then return "This mage has stopped, or changed their offer. Look at the list again." end
	if not g and fare < S.FLOOR and not S.links.mu then return ("Some mages only hear offers from %s."):format(S.Money(S.FLOOR)) end
	if not g and not (S.Linked("hh") or S.Linked("mu")) then return "Still connecting. Try again in a few seconds." end
end
-- g: one mage from the list; without it, everybody who does it for that much
function S.AskGate(city, fare, g)
	local why = S.WhyNoGate(city, fare, g)
	if why then S.Log("portal, but:", why) return app:Alert({ title = "Not now", text = why }) end
	last = GetTime()
	local o = { city = city, fare = fare, stage = "asking", at = now(), tried = {} }
	S.gate = o
	if g then
		o.only, o.name, o.addr = g.key, g.name, g.addr
		if g.net == "mu" then return askMuber(o, g) end
	end
	if S.links.hh and (g or fare >= S.FLOOR) then
		o.id = S.RideId()
		o.said = hh(o, S.Hh.Want(o.id, city, fare)) and now() or 0
	end
	nextMuber(o)
	save()
	return true
end
local function agreed(o, net, sender, key, fare)
	o.net, o.key, o.name, o.addr, o.fare, o.stage, o.yes, o.paid = net, key, S.Name(sender), sender, fare, "coming", now(), 0
	if net == "hh" then tell(o.name .. " is on the way", ("To open your portal to %s."):format(S.CityName(o.city))) end
	save()
end
-- Hitchhiker: a mage offers. The first one gets it, as their addon expects.
function S.OnGateOffer(sender, key, id, far)
	local o = S.gate
	if not S.GateOn() or o.id ~= id or o.stage ~= "asking" or o.only and o.only ~= key then
		if not (S.GateOn() and o.id == id and o.key == key) then S.Post("hh", sender, S.Hh.Other(id)) end
		return
	end
	if o.asked then S.Post("mu", o.asked.addr, S.Mu.Off(o.city)) o.asked = nil end
	S.Post("hh", sender, S.Hh.Take(id, o.fare))
	if not o.only then S.SayOn("hh", S.Hh.Gone(id, "taken")) end
	o.far, o.farAt = far, now()
	agreed(o, "hh", sender, key, o.fare)
end
-- Muber: the mage we asked says yes, and invites us
function S.OnGateYes(sender, key, city)
	local o = S.gate
	if not o or o.city ~= city then return end
	if not o.over and o.stage == "asking" and o.asked and o.asked.key == key then
		if o.id then S.SayOn("hh", S.Hh.Gone(o.id, "taken")) end
		local fare = o.asked.fare
		o.place = o.asked.place
		o.asked, o.id = nil, nil
		return agreed(o, "mu", sender, key, fare)
	end
	if o.tried[key] and o.key ~= key and not o.late then -- our "never mind" and their yes crossed
		o.late = true
		app:Notify({ screen = "portals", title = S.Name(sender) .. " also said yes", text = "That came too late. Decline their invite." })
	end
end
local function noFrom(o, name)
	o.asked = nil
	if o.only then
		over(name .. " can't right now. Try somebody else.")
		tell("No portal", o.text)
	else nextMuber(o) save() end
end
function S.OnGateNo(key, city)
	local o = S.gate
	if S.GateOn() and o.stage == "asking" and o.city == city and o.asked and o.asked.key == key then noFrom(o, o.asked.name) end
end
-- ours, and with this mage. what: Hitchhiker's id or, at Muber's, the city
local function ours(net, key, what)
	local o = S.gate
	return S.GateOn() and o.net == net and o.key == key and (net == "hh" and o.id or o.city) == what and o or nil
end
function S.OnGateOff(net, key, what, why)
	local o = ours(net, key, what)
	if not o then return end
	if net == "hh" and why == "busy" and o.stage == "coming" and not o.only then -- they gave up on us before our yes came: on with looking
		o.stage, o.net, o.key, o.name, o.addr, o.line, o.far, o.said = "asking", nil, nil, nil, nil, nil, nil, 0
		return save()
	end
	over(o.name .. " called it off.")
	tell("Portal called off", o.text)
end
local RANK = { asking = 0, coming = 1, here = 2, open = 3, through = 4 }
function S.OnGateStage(key, id, stage)
	local o = ours("hh", key, id)
	if not o or RANK[stage] <= RANK[o.stage] then return end
	o.line, o.far = nil, nil
	if stage == "through" then return over(("You're in %s."):format(S.CityName(o.city)), true) end
	o.stage = stage
	if not o.told then
		o.told = true
		tell(o.name .. " is here", o.fare > o.paid and ("Your portal to %s is next. Have %s ready."):format(S.CityName(o.city), S.Money(o.fare - o.paid)) or ("Your portal to %s is next."):format(S.CityName(o.city)))
	end
	save()
end
function S.OnGateLine(key, id, n) local o = ours("hh", key, id) if o then o.line = n > 0 and n or nil save() end end
function S.OnGateFar(key, id, far) local o = ours("hh", key, id) if o then o.far, o.farAt = far, now() S.Changed() end end
function S.OnGateDone(key, city) if ours("mu", key, city) then over("Done. Enjoy " .. S.CityName(city) .. ".", true) end end

function S.CancelGate()
	local o = S.gate
	if not S.GateOn() then return end
	last = GetTime()
	if o.stage == "asking" then takeBack(o, "cancelled") return over("Cancelled.") end
	if o.net == "hh" then S.Post("hh", o.addr, S.Hh.Off(o.id, "rider")) return over("Cancelled.") end
	over(("Cancelled here, but %s's addon can't be told. Leave their group, or tell them."):format(o.name))
end
function S.GateDue(o) return math.max(0, o.fare - (o.paid or 0)) end
function S.PayGate() local o = S.gate if S.GateOn() and o.key then S.Pay(o.name, o.key, S.GateDue(o)) end end
function S.ForgetGate() S.gate = nil save() end
function S.GateUnreached(key)
	S.gates["hh" .. key], S.gates["mu" .. key] = nil, nil
	local o = S.gate
	if not S.GateOn() then return end
	if o.stage == "asking" then
		if o.asked and o.asked.key == key then noFrom(o, o.asked.name)
		elseif o.only == key then over(o.name .. " can't be reached. Try somebody else.") tell("No portal", o.text) end
	end
end
function S.GateTrade(t)
	local o = S.gate
	if not S.GateOn() or o.key ~= t.key or t.gave == 0 then return end
	o.paid = o.paid + t.gave
	save()
end

-- the two hidden channels are only joined while somebody has a use for them
function S.TickPortals()
	local page = S.open and app:CurrentScreen()
	S.TickLinks(page == "portals" or page == "offerfare" or S.GateOn() or S.opening or S.calls[1] ~= nil)
	S.TickGate()
	S.TickOpening()
end
function S.TickGate()
	for id, g in pairs(S.gates) do if GetTime() - g.at > g.keep then S.gates[id] = nil end end
	if S.open and app:CurrentScreen() == "portals" and not S.GateOn() then
		for id, l in pairs(S.links) do
			if l.on and GetTime() - l.on > ASK_FIRST and (not asked[id] or GetTime() - asked[id] > ASK) then
				asked[id] = GetTime()
				S.SayOn(id, id == "hh" and S.Hh.Ask() or S.Mu.Ask())
			end
		end
	end
	local o, t = S.gate, now()
	if not S.GateOn() then return end
	if o.stage ~= "asking" then
		if S.Place() == S.CITIES[o.city].map then -- we are there, so it worked
			if o.net == "hh" then S.Post("hh", o.addr, S.Hh.Through(o.id)) end
			over(("You're in %s."):format(S.CityName(o.city)) .. (o.paid < o.fare and (" Did you pay %s?"):format(o.name) or ""), true)
		elseif t - o.yes > LONGEST then
			if o.net == "hh" then S.Post("hh", o.addr, S.Hh.Off(o.id, "rider")) end
			over("It took too long, so this is over.")
		end
		return
	end
	if t - o.at > (o.only and ONE or LOOK) then
		takeBack(o, "expired")
		over(o.only and o.name .. " didn't answer. Try somebody else." or "Nobody could come. Try again later, or offer more.")
		return tell("No portal", o.text)
	end
	if o.only then return end
	if o.asked and t - o.asked.at > TURN then
		S.Post("mu", o.asked.addr, S.Mu.Off(o.city))
		noFrom(o, o.asked.name)
	else nextMuber(o) end
	if o.id and t - (o.said or 0) > AGAIN and S.SayOn("hh", S.Hh.Want(o.id, o.city, o.fare)) then o.said = t end
end
function S.StartGate(app)
	S.gates, S.gate, asked, last = {}, nil, {}, nil
	local o = app.charDB.gate
	if o and now() - o.at < LONGEST and not (o.net and not S.links[o.net]) then S.gate = o save() else app.charDB.gate = nil end
end
