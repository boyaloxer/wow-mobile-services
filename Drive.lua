-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- Summoning others: a warlock's offer, who asks for it, and how it goes. Nobody gets an answer the player didn't give: Accept sends the
-- invite, the player casts the ritual, and takes the gold in the game's trade window.
-- S.jobs, kept over a /reload: { id, key, name, addr, price, stage, at }  stage: new, accepted, invited, group, summoning, arrived
local _, S = ...
local app = S.app
local EVERY, GAP, ANSWER = 120, 5, 15 -- an offer is forgotten by others after 150 s; between two changes; between two answers to questions
local ANSWER_BY, INVITE, HOLD, GRACE = 30, 60, 20, 360 -- a request waits for us; an invite is open; requests at most; an old price still counts
local RITUAL = 698
local said, sig, due, prices, answered, stars = -1000, nil, nil, {}, {}, {}

local function now() return time() end
function S.IsWarlock() return select(2, UnitClass("player")) == "WARLOCK" end
function S.Price() return app.charDB.price or 10000 end
local function save() app.charDB.jobs = S.jobs S.Changed() end
local function job(key, id) for _, j in ipairs(S.jobs) do if j.key == key and (not id or j.id == id) then return j end end end
local function remove(j)
	for i, x in ipairs(S.jobs) do if x == j then table.remove(S.jobs, i) break end end
	local new = 0
	for _, x in ipairs(S.jobs) do if x.stage == "new" then new = new + 1 end end
	app:SetBadge(new)
	save()
end
local function count(...)
	local n = 0
	for _, j in ipairs(S.jobs) do for i = 1, select("#", ...) do if j.stage == (select(i, ...)) then n = n + 1 end end end
	return n
end

---------------------------------------------------------------------------
-- The offer
---------------------------------------------------------------------------
local function seats()
	local n = 0
	for i = 1, 4 do if S.Try(UnitExists, "party" .. i) then n = n + 1 end end
	return 4 - n
end
function S.CantInvite() return IsInRaid() or IsInGroup() and not S.Try(UnitIsGroupLeader, "player") end
local function offer()
	local map, x, y, zone = S.Place()
	if not S.driving or not zone then return nil end
	local paused = S.Try(IsInInstance) or S.CantInvite() or S.Try(UnitIsDeadOrGhost, "player")
	local left = seats()
	return { place = zone, map = map, x = x, y = y, price = S.Price(), state = paused and "paused" or left == 0 and "busy" or "open", seats = left,
		waiting = count("new", "accepted", "invited"), hears = S.HearsOthers() }
end
local function sign(o) return table.concat({ o.place, o.price, o.state, o.seats, o.waiting }, "|") end
-- force: also when nothing changed
function S.SayOffer(force)
	local o, t = offer(), GetTime()
	if not o then return end
	local s = sign(o)
	if not force and s == sig and t - said < EVERY or t - said < GAP then return end
	if not S.Say(S.PackOffer(o)) then return end
	said, sig, prices[o.price] = t, s, t
end
function S.OnQuestion(sender, key, channel)
	if not S.driving then return end
	local t = GetTime()
	if channel == "WHISPER" then
		if job(key) or answered[key] and t - answered[key] < ANSWER then return end
		answered[key] = t
		local o = offer()
		if o then prices[o.price] = t S.WhisperOffer(sender, o) end
	elseif not due and t - said >= 25 then -- all who summon hear the question: not all at once
		due = t + 1.5 + math.random() * 5.5
	end
end
function S.SetDriving(on)
	if on then
		if S.standDown then return app:Alert({ title = "Wuber is on", text = S.USE_THAT }) end
		if not S.IsWarlock() then return end
		if S.RideOn() then return app:Alert({ title = "Not now", text = "You have a summon on the way yourself." }) end
		S.driving, app.charDB.driving, sig = true, true, nil
		S.Log("offering summons for", S.Money(S.Price()))
		S.TickChannel()
		S.SayOffer()
	else S.StopDrive() end
	S.Changed()
end
function S.StopDrive()
	if not S.driving then return end
	S.driving, app.charDB.driving = false, nil
	S.Log("stopped offering")
	S.Say(S.Pack("X"))
	for i = #S.jobs, 1, -1 do -- who is invited or here is still taken care of
		local j = S.jobs[i]
		if j.stage == "new" or j.stage == "accepted" then S.Whisper(j.addr, "N", j.id, "closed") remove(j) end
	end
end
function S.SetPrice(copper)
	if not copper or copper < 0 or copper > 99999999 then return false end
	prices[S.Price()] = GetTime()
	app.charDB.price = copper
	S.SayOffer()
	S.Changed()
	return true
end

---------------------------------------------------------------------------
-- Requests
---------------------------------------------------------------------------
function S.OnRequest(sender, key, id, place, price, about)
	local old = job(key, id)
	if old then -- they didn't hear our answer
		if old.stage ~= "new" and not about then S.Whisper(sender, "A", id, old.price, 5) end
		return
	end
	if about then return end
	if not S.driving then
		if answered[key] and GetTime() - answered[key] < 10 then return end
		answered[key] = GetTime()
		if S.IsWarlock() then S.Whisper(sender, "N", id, "closed") end
		return
	end
	local fine = price and (price >= S.Price() or prices[price] and GetTime() - prices[price] < GRACE)
	if not fine then return S.Whisper(sender, "N", id, "price") end
	local other = job(key)
	if other and other.stage ~= "new" then return S.Whisper(sender, "N", id, "busy") end
	if other then remove(other) end
	if #S.jobs >= HOLD then return S.Whisper(sender, "N", id, "full") end
	S.jobs[#S.jobs + 1] = { id = id, key = key, name = S.Name(sender), addr = sender, place = place, price = price, stage = "new", at = now() }
	app:SetBadge(count("new"))
	local j = S.jobs[#S.jobs]
	save()
	S.Request({ screen = "drive", title = "Summon request", picture = S.PIC.summon, ends = j.at + ANSWER_BY, text = ("%s wants a summon to %s. %s Accept?"):format(j.name, j.place ~= "" and j.place or "you", S.Gain(price)),
		alive = function() return j.stage == "new" and job(j.key, j.id) == j end, yes = function() S.AcceptJob(j) end, no = function() S.DeclineJob(j) end })
end
local function invite(j)
	local go = C_PartyInfo and C_PartyInfo.InviteUnit or rawget(_G, "InviteUnit")
	go(j.addr)
	j.stage, j.at = "invited", now()
	S.Whisper(j.addr, "S", j.id, "invited")
end
function S.JobLost(key) local j = job(key) if j then remove(j) end end
-- those who wait get their place in the line, and an invite as soon as there is a seat
local function serve()
	local free, n = seats() - count("invited"), 0
	for _, j in ipairs(S.jobs) do
		if j.stage == "accepted" then
			if S.UnitOf(j.key) then j.stage = "group"
			elseif free > 0 and not S.CantInvite() then free = free - 1 invite(j)
			else
				n = n + 1
				if j.line ~= n then j.line = n S.Whisper(j.addr, "P", j.id, n, n * 90) end
			end
		end
	end
end
function S.AcceptJob(j)
	if j.stage ~= "new" then return end
	j.stage, j.at = "accepted", now()
	S.Whisper(j.addr, "A", j.id, j.price, 5)
	serve()
	app:SetBadge(count("new"))
	save()
end
function S.DeclineJob(j, why)
	if not job(j.key, j.id) then return end
	S.Whisper(j.addr, "N", j.id, why or "busy")
	remove(j)
end
function S.InviteJob(j) if j.stage == "invited" then invite(j) save() end end
function S.OnCancel(key, id)
	local j = job(key, id)
	if not j then return end
	if j.stage ~= "new" then app:Notify({ title = j.name .. " cancelled", text = "They don't need the summon any more.", screen = "drive" }) end
	remove(j)
end
function S.OnStars(key, id, n)
	if stars[id] ~= key or not n or n < 1 then return end
	stars[id] = nil
	S.Starred("drive", id, (S.Name(key):gsub("(%S+)", function(w) return w:sub(1, 1):upper() .. w:sub(2) end)), n)
end

---------------------------------------------------------------------------
-- How it goes
---------------------------------------------------------------------------
function S.JobStage(j, s)
	if not job(j.key, j.id) then return end
	S.Whisper(j.addr, "S", j.id, s)
	if s == "paid" or s == "done" then
		stars[j.id] = j.key
		remove(j)
		return S.Finished("drive", j.id, j.name, j.price > 0 and (j.got or j.price) or nil, j.price, "You summoned them for free.", S.PIC.warlock)
	end
	j.stage, j.at = s, now()
	if s == "arrived" and (j.paid or j.price == 0) then return S.JobStage(j, "paid") end
	save()
end
function S.DriveGroup()
	for i = #S.jobs, 1, -1 do
		local j = S.jobs[i]
		local here = S.UnitOf(j.key)
		if here and (j.stage == "invited" or j.stage == "accepted") then j.stage, j.at = "group", now()
		elseif not here and (j.stage == "group" or j.stage == "summoning") then S.DeclineJob(j, "group") end
	end
	serve()
	save()
end
function S.DriveTrade(t)
	local j = job(t.key)
	if not j or j.stage == "new" or t.got < j.price then return end
	j.got = t.got
	if j.stage == "arrived" then return S.JobStage(j, "paid") end
	j.paid = true
	save()
end
local function ritual(unit, _, spell)
	if S.Read(unit) ~= "player" or S.Read(spell) ~= RITUAL then return end
	local who = S.UnitFull("target")
	local j = who and job(S.Key(who))
	if not j or j.stage ~= "group" and j.stage ~= "summoning" then return end
	S.JobStage(j, "summoning")
end
function S.TickDrive()
	local t = now()
	for i = #S.jobs, 1, -1 do
		local j = S.jobs[i]
		if j.stage == "new" and t - j.at > ANSWER_BY then S.DeclineJob(j, "busy")
		elseif j.stage == "invited" and t - j.at > INVITE then S.DeclineJob(j, "invite")
		elseif j.stage == "summoning" and t - j.at > 3 then -- the game shows them near us: the summon worked
			local u = S.UnitOf(j.key)
			if u and S.Try(UnitIsVisible, u) then S.JobStage(j, "arrived") end
		end
	end
	if not S.driving then return end
	if due and GetTime() >= due then due = nil S.SayOffer(true) else S.SayOffer() end
end
-- a new login is a new evening; a /reload goes on
function S.FreshLogin() S.StopDrive() S.StopDelivering() S.StopOpening() end
function S.StartDrive(app)
	said, sig, due, prices, answered, stars = -1000, nil, nil, {}, {}, {}
	S.jobs, S.driving = {}, false
	if S.standDown then return end
	if S.IsWarlock() then
		for _, j in ipairs(app.charDB.jobs or {}) do if now() - j.at < 600 then S.jobs[#S.jobs + 1] = j end end
		S.driving = app.charDB.driving or false
		app:SetBadge(count("new"))
		app:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START", ritual)
	end
end
