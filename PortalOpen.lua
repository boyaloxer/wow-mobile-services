-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- Opening portals for others: a mage's offer on both networks, who asks, and how it goes. The player answers every request and casts the portal.
-- S.calls, kept over a /reload: { net, id, key, name, addr, city, fare, place, stage = "new", "offered", "coming" or "open", at, heard, paid }
local _, S = ...
local app = S.app
local EVERY = { hh = 120, mu = 60 }  -- others forget a mage after 300 and 150 seconds
local QUIET, GAP, ANSWER_GAP = 240, 10, 30 -- when each has to be whispered; between two changes; between two answers to one player
local KEEP, WAIT, LONGEST, MOST = { hh = 120, mu = 300 }, 30, 1800, 10
local RUNE = 17032
local said, sig, answers, answered, declined

function S.GatePrice() return app.charDB.gatePrice or 5000 end
-- the cities this mage knows a portal to
function S.MyCities()
	local o, knows = {}, rawget(_G, "IsPlayerSpell") or rawget(_G, "IsSpellKnown")
	for _, i in ipairs(S.OurCities()) do if S.Try(knows, S.CITIES[i].spell) then o[#o + 1] = i end end
	return o
end
function S.Runes() return tonumber(S.Try(C_Item and C_Item.GetItemCount or rawget(_G, "GetItemCount"), RUNE)) or 0 end
local function call(net, key, what)
	for _, c in ipairs(S.calls) do if c.net == net and c.key == key and (net == "hh" and c.id or c.city) == what then return c end end
end
local function count(new)
	local n = 0
	for _, c in ipairs(S.calls) do if (c.stage == "new") == new then n = n + 1 end end
	return n
end
function S.NewCalls() return S.calls and count(true) or 0 end
local function save()
	app.charDB.calls = S.calls
	if S.IsMage() then S.MageBadge() end
	S.Changed()
end
local function remove(c, why)
	for i, x in ipairs(S.calls) do if x == c then table.remove(S.calls, i) break end end
	S.Log("portal for", c.name, "over:", why)
	save()
end
local function tell(title, text) S.Tell("gate", title, text) end

---------------------------------------------------------------------------
-- The offer
---------------------------------------------------------------------------
-- nil, or why nobody sees the offer just now
function S.OpenRests()
	if S.Try(UnitIsAFK, "player") then return "Paused while you're away." end
	if S.Try(IsInInstance) then return "Paused in here." end
	if S.Try(UnitIsDeadOrGhost, "player") then return "Paused while you're dead." end
	if S.CantInvite() then return "Paused: you can't invite in this group." end
	if S.Runes() == 0 then return "Paused: no Rune of Portals left." end
end
local function words(net, on)
	local cities = S.MyCities()
	if net == "mu" then return on and S.Mu.Offer(S.GatePrice(), cities) or S.Mu.Over() end
	local keys = {}
	for i, c in ipairs(cities) do keys[i] = S.CITIES[c].key end
	return S.Hh.Duty(on, S.GatePrice(), table.concat(keys), count(false))
end
function S.SayGate(force)
	if not S.opening then return end
	local t, on = GetTime(), not S.OpenRests()
	local s = tostring(on) .. S.GatePrice() .. "|" .. count(false)
	for net, l in pairs(S.links) do
		local ago = t - (said[net] or -1000)
		if on or sig[net] and sig[net] ~= s and sig[net]:find("^true") then -- off is said once
			if (force or sig[net] ~= s) and ago >= GAP or ago >= (l.mute and QUIET or EVERY[net]) then
				if S.SayOn(net, words(net, on)) then said[net], sig[net] = t, s end
			end
		end
	end
end
-- somebody asks who is there. They get a whisper, a little later, so that not all answer at once.
function S.OnWhoOpens(net, sender, key)
	if not S.opening or S.OpenRests() then return end
	local id, t = net .. key, GetTime()
	if answered[id] and t - answered[id] < ANSWER_GAP then return end
	answered[id] = t
	answers[#answers + 1] = { net = net, to = sender, at = t + .5 + math.random() * 2.5 }
end
function S.StartOpening()
	if S.NoPortals() then return app:Alert({ title = "Use those", text = S.WhyNoGate(1, 0) }) end
	if not S.IsMage() then return end
	if not S.MyCities()[1] then return app:Alert({ title = "No portals yet", text = "You don't know a portal spell. Mage trainers teach them from level 40." }) end
	if S.GateOn() then return app:Alert({ title = "Not now", text = "You have a portal on the way yourself." }) end
	S.opening, app.charDB.opening, sig, said = true, true, {}, {}
	S.Log("opening portals for", S.Money(S.GatePrice()))
	S.SayGate()
	S.Changed()
end
function S.StopOpening()
	if not S.opening then return end
	S.opening, app.charDB.opening = false, nil
	S.Log("stopped opening portals")
	for net in pairs(S.links) do if sig[net] then S.SayOn(net, words(net, false)) end end
	for i = #S.calls, 1, -1 do -- those who have a yes still get theirs
		local c = S.calls[i]
		if c.stage == "new" then S.DropCall(c) end
	end
	S.Changed()
end
function S.SetGatePrice(copper)
	if not copper or copper < 0 or copper > 99999999 then return false end
	app.charDB.gatePrice = copper
	S.SayGate()
	S.Changed()
	return true
end

---------------------------------------------------------------------------
-- Requests
---------------------------------------------------------------------------
local function knows(city) for _, c in ipairs(S.MyCities()) do if c == city then return true end end return false end
function S.OnCall(net, sender, key, id, city, fare, place)
	local old = call(net, key, net == "hh" and id or city)
	if old then old.heard = time() return end
	if not S.IsMage() or id and declined[id] then return end
	local function no(why) if net == "mu" then S.Post("mu", sender, S.Mu.No(city, why)) end end -- Hitchhiker's go to all, so nobody waits for a no
	if not S.opening or S.OpenRests() or not knows(city) or #S.calls >= MOST then return no("Busy") end
	if fare < (net == "mu" and math.min(S.GatePrice(), S.MU_MOST) or S.GatePrice()) then return no("Other") end
	for i = #S.calls, 1, -1 do -- the same player on the other network, or with another wish: one is enough
		local c = S.calls[i]
		if c.key == key then
			if c.stage ~= "new" or c.net == "hh" and net == "mu" then return no("Busy") end
			if c.net == "mu" then S.Post("mu", c.addr, S.Mu.No(c.city, "Busy")) end
			remove(c, "asked again")
		end
	end
	S.calls[#S.calls + 1] = { net = net, id = id, key = key, name = S.Name(sender), addr = sender, city = city, fare = fare, place = place, stage = "new", at = time(), heard = time(), paid = 0 }
	local c = S.calls[#S.calls]
	save()
	S.Request({ screen = "gate", title = "Portal request", picture = S.CityPic(city), ends = c.at + KEEP[net], text = ("%s wants a portal to %s. %s %s Accept?"):format(c.name, S.CityName(city),
		net == "hh" and ("You go to them%s."):format(place and place ~= "" and " at " .. place or "") or "They come to you.", S.Gain(fare)),
		alive = function() return c.stage == "new" and call(c.net, c.key, c.id or c.city) == c end, yes = function() S.AcceptCall(c) end, no = function() S.DropCall(c) end })
end
-- taken by another mage, or not wanted any more
function S.OnCallGone(net, key, id)
	local c = call(net, key, id)
	if not c or c.stage ~= "new" and c.stage ~= "offered" then return end
	if c.stage == "offered" then tell("Somebody was faster", c.name .. " has another mage.") end
	remove(c, "gone")
end
function S.InviteCall(c)
	local go = C_PartyInfo and C_PartyInfo.InviteUnit or rawget(_G, "InviteUnit")
	if go and not S.CantInvite() and not S.UnitOf(c.key) then go(c.addr) end
end
function S.AcceptCall(c)
	if c.stage ~= "new" or not call(c.net, c.key, c.id or c.city) then return end
	if S.CantInvite() then return app:Alert({ title = "Not now", text = "You can't invite in this group, and only your group can use the portal." }) end
	c.yes = time()
	if c.net == "hh" then
		c.stage = "offered"
		S.Post("hh", c.addr, S.Hh.Offer(c.id))
	else
		c.stage = "coming"
		S.Post("mu", c.addr, S.Mu.Yes(c.city))
		S.InviteCall(c)
	end
	save()
end
-- Hitchhiker: the player takes our offer
function S.OnCallTaken(sender, key, id, fare)
	local c = call("hh", key, id)
	if not c or c.stage == "new" then return S.Post("hh", sender, S.Hh.Off(id, "busy")) end
	if c.stage ~= "offered" then return end
	c.stage, c.fare = "coming", fare or c.fare
	tell(c.name .. " takes your portal", c.place and c.place ~= "" and "Go to them at " .. c.place .. "." or "Go to them.")
	S.InviteCall(c)
	save()
end
function S.CallOpen(c)
	if c.stage ~= "coming" then return end
	c.stage = "open"
	if c.net == "hh" then S.Post("hh", c.addr, S.Hh.Stage(c.id, "riding")) end
	save()
end
local function closed(c)
	S.Finished("gate", c.id or c.key, c.name, c.paid, c.fare, c.fare == 0 and "They went through, for free." or ("They went through. You haven't seen %s from them."):format(S.Money(c.fare)), S.CityPic(c.city))
end
function S.CallDone(c)
	if c.stage ~= "open" and c.stage ~= "coming" or not call(c.net, c.key, c.id or c.city) then return end
	S.Post(c.net, c.addr, c.net == "hh" and S.Hh.Stage(c.id, "dropped") or S.Mu.Done(c.city))
	remove(c, "done")
	closed(c)
end
-- a new one gets a no; one with a yes is called off
function S.DropCall(c)
	if not call(c.net, c.key, c.id or c.city) then return end
	if c.net == "mu" then S.Post("mu", c.addr, c.stage == "new" and S.Mu.No(c.city, "Busy") or S.Mu.Off(c.city))
	elseif c.stage == "new" then declined[c.id] = true
	else S.Post("hh", c.addr, S.Hh.Off(c.id, "driver")) end
	remove(c, "dropped")
end
function S.OnCallThrough(key, id)
	local c = call("hh", key, id)
	if not c or c.stage ~= "coming" and c.stage ~= "open" then return end
	remove(c, "through")
	closed(c)
end
function S.OnCallOff(net, key, what)
	local c = call(net, key, what)
	if not c then return end
	if c.stage ~= "new" then app:Notify({ title = c.name .. " cancelled", text = "They don't need the portal any more.", screen = "gate" }) end
	remove(c, "cancelled")
end
function S.CallUnreached(key)
	for i = #S.calls, 1, -1 do local c = S.calls[i] if c.key == key and c.stage ~= "open" then remove(c, "can't be reached") end end
end
function S.CallTrade(t)
	for _, c in ipairs(S.calls) do
		if c.key == t.key and (c.stage == "coming" or c.stage == "open") and t.got > 0 then c.paid = c.paid + t.got return save() end
	end
end
-- the portal stands: all in the group who want to go there can
local function cast(unit, _, spell)
	if S.Read(unit) ~= "player" then return end
	spell = S.Read(spell)
	for _, c in ipairs(S.calls) do
		if S.CITIES[c.city].spell == spell and S.UnitOf(c.key) then S.CallOpen(c) end
	end
end

function S.TickOpening()
	local t = time()
	for i = #S.calls, 1, -1 do
		local c = S.calls[i]
		if c.stage == "new" then if t - c.heard > KEEP[c.net] then remove(c, "not answered") end
		elseif c.stage == "offered" then
			if t - c.yes > WAIT then declined[c.id] = true remove(c, "no answer to our offer") end
		elseif t - c.yes > LONGEST then S.DropCall(c) end
	end
	for i = #answers, 1, -1 do
		local a = answers[i]
		if GetTime() >= a.at then
			table.remove(answers, i)
			if S.opening and not S.OpenRests() then S.Post(a.net, a.to, words(a.net, true)) end
		end
	end
	S.SayGate()
end
function S.StartOpen(app)
	said, sig, answers, answered, declined = {}, {}, {}, {}, {}
	S.calls, S.opening = {}, false
	if not S.IsMage() then return end
	for _, c in ipairs(app.charDB.calls or {}) do if time() - c.at < LONGEST and S.links[c.net] then S.calls[#S.calls + 1] = c end end
	S.opening = app.charDB.opening and not S.NoPortals() or false
	app:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED", cast)
	S.MageBadge()
end
