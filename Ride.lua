-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- Being summoned: who offers it, the request, and how it goes. The player accepts the invite and the summon, on a card of the phone's that
-- presses the game's own buttons, and pays in the game's own trade window. S.ride, kept over a /reload:
--   { id, key, name, addr, place, price, stage, at, heard }  stage: asking, accepted, line, invited, group, summoning, arrived, then over = true
local _, S = ...
local app = S.app
local KEEP, AWAY = 600, 1800      -- an offer nobody repeated; a player no whisper reaches
local AGAIN, SILENT, LOST = 8, 40, 150 -- ask once more; no answer; nothing more from who said yes
local REMEMBER, FEW = 86400, 6    -- warlocks of the last day are asked by whisper when the app opens, a few of them
S.offers = {}
local away = {}

local function now() return time() end
-- How it goes is told in one place, the phone: in a few words at its top, and on the page. A card comes only when there is something to press.
local LIVE = { asking = "Confirming", accepted = "Invite incoming", line = "In line", invited = "Invite incoming", group = "Joined the group", summoning = "Summoning you", arrived = "Time to pay" }
function S.RideWord(r)
	if r.stage == "summoning" then return r.going and "On your way" or r.ready and "Summon ready" or r.declined and "Summon declined" or LIVE.summoning end
	if r.stage == "line" and r.line then return ("Number %d in line"):format(r.line) end
	return LIVE[r.stage]
end
function S.Paying(r) return r.payee and S.Name(r.payee) or r.name end
local function seen() return app:IsOpen() and app:CurrentScreen() == "summons" end
-- bad news while the page isn't on the screen
local function tell(title, text) if not seen() then app:Notify({ title = title, text = text, screen = "summons" }) end end
local function save()
	local r = S.ride
	app.charDB.ride = r and not r.over and r or nil
	if app.KeepOpen then app:KeepOpen(S.RideOn()) end -- (there's a trade to click through)
	S.ShowLive()
	S.Changed()
end
local function over(text, good)
	local r = S.ride
	if not r then return end
	r.over, r.text, r.good = true, text, good
	S.Log("ride over:", text)
	save()
end
local ORDER = { asking = 1, accepted = 2, line = 2, invited = 3, group = 4, summoning = 5, arrived = 6 }
local function stage(s)
	local r = S.ride
	r.stage, r.ready, r.going, r.declined = s, nil, nil, nil
	S.Log("ride now", s)
	save()
end

---------------------------------------------------------------------------
-- Offers
---------------------------------------------------------------------------
function S.OnOffer(sender, key, o, channel)
	if channel == "WHISPER" then away[key] = nil end
	if S.IsAway(key) then return end
	local other = o.side ~= S.Side() and (o.side == "A" or o.side == "H")
	if other or not o.price or o.place == "" then S.offers[key] = nil return S.Changed() end
	o.key, o.name, o.addr, o.at = key, S.Name(sender), sender, GetTime()
	if not S.offers[key] then S.Log("offer from", o.name .. ":", o.place, S.Money(o.price), o.state, channel == "WHISPER" and "by whisper" or "") end
	S.offers[key] = o
	app.db.known = app.db.known or {}
	app.db.known[sender] = { at = now(), side = S.Side() }
	if S.ride and S.ride.key == key then S.ride.heard = now() end
	S.Changed()
end
function S.OnOfferGone(key) S.offers[key] = nil S.Changed() end
function S.IsAway(key) return away[key] ~= nil and GetTime() - away[key] < AWAY end
function S.Unreached(key)
	away[key], S.offers[key] = GetTime(), nil
	S.Log("can't be reached:", key)
	local r = S.ride
	if r and not r.over and r.key == key and r.stage == "asking" then over(r.name .. " can't be reached. Try somebody else.") end
	S.JobLost(key)
	S.OrderUnreached(key)
	S.GateUnreached(key)
	S.CallUnreached(key)
	S.Changed()
end
-- the cheapest open one first; those who can't right now at the end
function S.Offers(filter)
	local o = {}
	for _, d in pairs(S.offers) do
		if d.state ~= "paused" and (not filter or d.place:lower():find(filter:lower(), 1, true)) then o[#o + 1] = d end
	end
	local function free(d) return d.state == "open" and d.seats ~= 0 end
	table.sort(o, function(a, b)
		if free(a) ~= free(b) then return free(a) end
		if a.price ~= b.price then return a.price < b.price end
		return a.key < b.key
	end)
	return o
end
-- on the channel: warlocks met lately may not be heard there (the realms split it), but whispers reach them
function S.JoinedChannel()
	if S.open and not S.driving then
		local list = {}
		for name, k in pairs(app.db.known or {}) do
			if now() - k.at > REMEMBER then app.db.known[name] = nil
			elseif k.side == S.Side() and not S.offers[S.Key(name)] and not away[S.Key(name)] then list[#list + 1] = name end
		end
		table.sort(list, function(a, b) return app.db.known[a].at > app.db.known[b].at end)
		for i = 1, math.min(FEW, #list) do S.Whisper(list[i], "Q", 0) end
	end
	S.SayOffer(true)
	S.SayStock(true)
end

---------------------------------------------------------------------------
-- The ride
---------------------------------------------------------------------------
function S.RideOn() return S.ride ~= nil and not S.ride.over end
-- -> nil, or why this one can't be asked now
function S.WhyNoRide(d)
	if S.standDown then return S.USE_THAT end
	if S.RideOn() then return "You already have a summon on the way." end
	if S.driving then return "You're summoning others. Stop that first." end
	if IsInGroup() and not S.UnitOf(d.key) then return "Leave your group first: the warlock has to invite you." end
	if not S.offers[d.key] then return "This offer is gone." end
	if d.state ~= "open" or d.seats == 0 then return "They're busy right now." end
end
local function ask(r) S.Whisper(r.addr, "R", r.id, r.place, r.price, 0) end
function S.AskRide(d)
	local why = S.WhyNoRide(d)
	if why then S.Log("asked, but:", why) return app:Alert({ title = "Not now", text = why }) end
	S.ride = { id = S.NewId(), key = d.key, name = d.name, addr = d.addr, place = d.place, price = d.price, stage = "asking", at = now(), heard = now() }
	ask(S.ride)
	save()
end
function S.CancelRide()
	local r = S.ride
	if not r or r.over then return end
	S.Whisper(r.addr, "C", r.id)
	over("Cancelled.")
end
-- the player says it is all done
function S.EndRide() if S.RideOn() then S.ride.stars = 0 over("Done. Have a good trip.", true) end end
function S.ForgetRide() S.ride = nil save() end
function S.RateRide(n)
	local r = S.ride
	if not r or r.stars ~= 0 then return end
	r.stars = n
	S.Whisper(r.addr, "T", r.id, n)
	S.Changed()
end

local function mine(key, id)
	local r = S.ride
	if r and not r.over and r.key == key and r.id == id then r.heard = now() return r end
end
function S.OnYes(sender, key, id, price)
	local r = mine(key, id)
	if not r then return S.Whisper(sender, "C", id) end -- we gave up on it: they needn't come for us
	if price and price < r.price then r.price = price end -- never more than what was agreed
	if ORDER[r.stage] > 1 then return save() end
	stage(S.UnitOf(key) and "group" or "accepted")
end
local NO = { busy = "is busy right now.", full = "has too many waiting.", closed = "has stopped for now.", blocked = "doesn't summon you.", price = "asks more by now. Look at the list again.",
	group = "couldn't invite you: you're in a group.", hold = "says: try again in a moment." }
function S.OnNo(key, id, why)
	local r = mine(key, id)
	if not r or ORDER[r.stage] >= 5 or why == "closed" and ORDER[r.stage] >= 3 then return end
	over(r.name .. " " .. (NO[why] or "can't summon you now."))
	tell("No summon", r.text)
end
function S.OnLine(key, id, n)
	local r = mine(key, id)
	if not r or not n or ORDER[r.stage] > 2 then return end
	r.line = n
	stage("line")
end
function S.OnStage(key, id, s, payee)
	local r = mine(key, id)
	if not r then return end
	if payee and payee ~= "" and s ~= "gift" then r.payee = payee end
	if s == "gift" then r.price = 0 return save() end
	if s == "failed" then
		if ORDER[r.stage] < 6 then r.failed = true stage(S.UnitOf(key) and "group" or "accepted") end
		return
	end
	if s == "paid" or s == "done" then
		-- paid before the summon: that isn't the end of it
		if s == "paid" and ORDER[r.stage] < 5 then r.paid = true return save() end
		return S.EndRide()
	end
	s = s == "portal" and "summoning" or s
	if not ORDER[s] or ORDER[s] <= ORDER[r.stage] then return end
	if s == "arrived" and (r.paid or r.price == 0) then return S.EndRide() end
	stage(s)
	if s == "summoning" then r.failed = nil S.Changed()
	elseif s == "arrived" and not seen() and app.Prompt then
		app:Prompt({ picture = S.PIC.warlock, title = "You're in " .. r.place, text = ("Pay %s %s?"):format(S.Paying(r), S.Money(r.price)), yes = "Pay", no = "Later",
			alive = function() return S.ride == r and not r.over and not S.trading end, pressed = function(yes) if yes then S.PayRide() end end })
	end
end
-- what the game asks on the way, in our words
local function left(s) s = S.Read(s) return type(s) == "number" and s > 0 and ("%d:%02d"):format(s / 60, s % 60) or "" end
local function cost(r) return r.price == 0 and "It's free." or r.paid and "It's paid." or ("Cost is %s."):format(S.Money(r.price)) end
function S.SummonAsked()
	local r, info = S.ride, rawget(_G, "C_SummonInfo")
	if not app.Prompt or not S.RideOn() or not info then return end
	local where = S.Read(info.GetSummonConfirmAreaName())
	where = type(where) == "string" and where ~= "" and where or r.place
	local up = app:Prompt({ which = "CONFIRM_SUMMON", picture = S.PIC.summon, title = "Your summon is ready",
		note = function() return left(info.GetSummonConfirmTimeLeft()) end,
		text = function() return UnitAffectingCombat("player") and "You're in a fight. You can accept when it's over." or ("Go to %s now?"):format(where) end,
		pressed = function(yes) r.going, r.declined = yes or nil, not yes or nil end,
		gone = function() r.ready = nil save() end })
	if up then
		if ORDER[r.stage] < 5 then stage("summoning") end
		r.ready, r.declined = true, nil
		save()
	end
	S.Log("the game asks: summon", where, up and "shown" or "not shown")
end
function S.InviteAsked(name)
	name = S.Read(name)
	if not app.Prompt or type(name) ~= "string" then return end
	local key = S.Key(name)
	local r, g = S.RideOn() and S.ride, S.GateOn() and S.gate
	local o
	if r and r.key == key then
		o = { text = ("%s is inviting you for the %s summon. %s Accept?"):format(r.name, r.place, cost(r)), picture = S.PIC.warlock, pressed = function(yes) if not yes then S.CancelRide() end end }
	elseif g and (g.only == key or g.name and S.Key(g.name) == key) then
		o = { text = ("%s is inviting you for the portal to %s. %s Accept?"):format(S.Name(name), S.CityName(g.city), cost({ price = g.fare or 0 })), picture = S.PIC.mage }
	else return end -- somebody else's: that one is between you and them
	o.which, o.title = "PARTY_INVITE", "Group invite"
	S.Log("the game asks: invite from", S.Name(name), app:Prompt(o) and "shown" or "not shown")
end
-- Opens the trade with who gets the gold. The game lets no addon put gold in: that, and the last word, is the player's
function S.PayRide()
	local r = S.ride
	if not S.RideOn() then return end
	local unit, open = S.UnitOf(r.payee and S.Key(r.payee) or r.key), rawget(_G, "InitiateTrade")
	if not unit or not open then return app:Alert({ title = "Open a trade with " .. S.Paying(r), text = ("They aren't in your group any more. Right-click them, choose Trade, and put in %s."):format(S.Money(r.price)) }) end
	S.Log("opening the trade with", S.Paying(r))
	open(unit)
end
function S.RideGroup()
	local r = S.ride
	if not r or r.over then return end
	if S.UnitOf(r.key) then
		if ORDER[r.stage] > 1 and ORDER[r.stage] < 4 then stage("group") end
	elseif ORDER[r.stage] == 4 or ORDER[r.stage] == 5 then
		S.Whisper(r.addr, "C", r.id)
		over("You're no longer in the group.")
	end
end
function S.RideTrade(t)
	local r = S.ride
	if not r or r.over or t.gave < r.price or r.price == 0 then return end
	if t.key ~= r.key and t.key ~= (r.payee and S.Key(r.payee)) then return end
	r.paid = true
	if ORDER[r.stage] == 6 then S.EndRide() else save() end
end
function S.TickRide()
	for k, d in pairs(S.offers) do if GetTime() - d.at > KEEP then S.offers[k] = nil end end
	local r = S.ride
	if not r or r.over then return end
	local t = now()
	if r.stage == "asking" then
		if t - r.at > SILENT then S.Whisper(r.addr, "C", r.id) return over(r.name .. " didn't answer. Try somebody else.") end
		if t - r.at >= AGAIN and not r.again then r.again = true ask(r) end
	elseif ORDER[r.stage] < 4 and t - r.heard > LOST then
		S.Whisper(r.addr, "C", r.id)
		over("Nothing more came from " .. r.name .. ".")
	end
end
function S.StartRide(app)
	S.offers, S.ride, away = {}, nil, {}
	local r = app.charDB.ride
	if r and now() - r.heard < 600 and not S.standDown then S.ride = r save() else app.charDB.ride = nil end
end
