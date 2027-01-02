-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- Every message that players' Wuber understands, and nothing else in this app knows how they look.
-- Wuber is by Anita Lift, GPL-3.0-only. This file was written from its protocol; none of its code is in here.
--
-- Hidden messages with the prefix "WUBER": kind~1~field~field... , at most 255 bytes, no "~" or "|" in a field.
-- On the channel, or by whisper from the player it is about:
--   D  a warlock's offer: place, map, x and y (0-1000), price in copper, title, open/busy/paused, team, seats, faction (A/H), version,
--      badge, how many wait, hears others (1/0), realm, may be listed (1/0). Wuber adds more fields after these; we don't need them.
--   X  that offer is over
--   Q  who summons? hears others (1/0)
-- Only by whisper. id is six letters, made by who asks:
--   R  id, place as the offer named it, price, level, rides       "summon me"
--   A  id, price, seconds until the invite                        yes
--   N  id, busy/full/closed/blocked/price/...                     no
--   P  id, place in the line, seconds                             you wait
--   S  id, invited/summoning/portal/arrived/paid/done/failed/gift, whom to pay
--   C  id                                                         never mind
--   T  id, 1 to 5 stars
--   K  up to eight names of warlocks who summon, from anybody we whispered with
-- Food and water, "e1" being the version of this part:
--   E  e1, on (1/0), faction, water and food in the bags (or r: ready), fee, map, title 0-6, best ranks as two digits, ranks of water and
--      of food that are ready, as bits. A mage's offer, on the channel. The last three may be missing.
--   E  e1, a, faction: who has food and water? On the channel
--   O  letter, e1, id and more, only by whisper. From the customer: o map, items ("5350x2,1113x1", or wx2 and fx1 for any rank), level,
--      resting; x why (c cancelled, t no answer); w map, x, y, last (1); g got it; t stars.
--      From the mage: a yes; d why (b busy, f full, s no stock, n no answer, d no); x why (c, t, r can't get there, h, o);
--      m a/r/n/h (accepted, on the road, near, here), map, x, y, last
-- The version stays empty: that is Wuber's own, and we aren't Wuber.
local _, S = ...
local app = S.app
S.PREFIX = "WUBER"
local WORDS = { "Ride", "Lift", "Road", "Trip", "Fare", "Route", "Wheel", "Lane", "Mile", "Path", "Hop", "Way" } -- the channels, in the order they are tried
S.PLACES = 24 -- after the last word they go on with "WuberRideA2"
function S.Side()
	local f = S.Try(UnitFactionGroup, "player")
	return f == "Horde" and "H" or f == "Alliance" and "A" or nil
end
function S.ChannelName(i)
	if not (S.Side() and i and i >= 1) then return nil end
	local round = math.floor((i - 1) / #WORDS)
	return "Wuber" .. WORDS[(i - 1) % #WORDS + 1] .. S.Side() .. (round > 0 and round + 1 or "")
end

local function clean(v)
	if v == nil then return "" end
	return (tostring(v):gsub("[~|%c]", ""))
end
function S.Pack(kind, ...)
	local o = { kind, "1" }
	for i = 1, select("#", ...) do o[#o + 1] = clean((select(i, ...))) end
	return table.concat(o, "~")
end
-- the game says how it went only when it didn't
function S.Sent(result) if result ~= 0 then S.Log("the game refused a message:", result) end end
S.whispered = {} -- key -> { name, at }: when the game says there is no such player, it was one of these
local function post(to, text)
	S.whispered[S.Key(to)] = { name = to, at = GetTime() }
	if not text:find("^O~1~[wm]~") then S.Log("to", to .. ":", text) end -- places would fill the log
	return app:SendRaw(S.PREFIX, text, "WHISPER", to, S.Sent)
end
function S.Whisper(to, ...) return post(to, S.Pack(...)) end
function S.WhisperOffer(to, o) return post(to, S.PackOffer(o)) end
function S.Order(to, letter, id, ...) return post(to, (S.Pack("O", letter, "e1", id, ...):gsub("~+$", ""))) end
function S.NewId()
	local o = {}
	for i = 1, 6 do local n = math.random(0, 51) o[i] = string.char(n < 26 and 65 + n or 71 + n) end
	return table.concat(o)
end

local function int(s, most)
	local n = s and s:match("^%d+$") and #s <= 9 and tonumber(s) or nil
	return n and (not most or n <= most) and n or nil
end
-- What others wrote ends up on the screen: letters, digits, spaces and little else, and not long
local function words(s, most)
	s = (s or ""):gsub("|", ""):gsub("%c", ""):gsub("^%s+", ""):gsub("%s+$", "")
	if #s > most then s = s:sub(1, most):gsub("[\192-\255][\128-\191]*$", "") end
	return s
end

local STATE = { open = true, busy = true, paused = true }
function S.PackOffer(o)
	return S.Pack("D", o.place, o.map, o.x and math.floor(o.x * 1000 + .5), o.y and math.floor(o.y * 1000 + .5), o.price, "", o.state, 1, o.seats, S.Side(),
		"", "", o.waiting, o.hears and 1 or 0, (S.Try(GetRealmName) or ""):gsub("[^%w ]", ""):sub(1, 32), 1)
end
local function readOffer(f)
	return { place = words(f[1], 40), map = int(f[2]), price = int(f[5]), state = STATE[f[7]] and f[7] or "paused", seats = int(f[9], 40), side = f[10], waiting = int(f[13], 40) or 0, on = int(f[27], 400) }
end

function S.PackStock(o)
	return S.Pack("E", "e1", o.on and 1 or 0, S.Side(), o.water.n, o.food.n, o.fee, o.map or 0, 0, o.water.best .. o.food.best, o.water.ready, o.food.ready)
end
function S.AskMages() return S.Say(S.Pack("E", "e1", "a", S.Side())) end
function S.PackRows(rows)
	local o = {}
	for i, r in ipairs(rows) do o[i] = r.item .. "x" .. r.n end
	return table.concat(o, ",")
end
local function readRows(s)
	local rows, all = {}, 0
	for part in ((s or "") .. ","):gmatch("(.-),") do
		local item, n = part:match("^(%w+)x(%d)$")
		item, n = tonumber(item) or item, tonumber(n)
		if not item or n < 1 or not S.KindOf(item) then return nil end
		all = all + n
		rows[#rows + 1] = { item = item, n = n }
	end
	return all <= S.MOST and rows or nil
end
local function readStock(f)
	local fee, map = int(f[6]), int(f[7], 99999)
	local function stock(s) return s == "r" and "r" or int(s, 999) end
	local water, food = stock(f[4]), stock(f[5])
	if not (fee and fee > 0 and map and water and food) or f[2] ~= "1" and f[2] ~= "0" then return nil end
	local w, d = (f[9] or ""):match("^([0-7])([0-7])$")
	return { on = f[2] == "1", side = f[3], fee = fee, map = map, water = { n = water, best = tonumber(w) }, food = { n = food, best = tonumber(d) } }
end
local function heardFood(sender, key, f)
	local letter, id = f[1], f[3]
	if f[2] ~= "e1" or not id or not id:match("^%w%w%w%w%w%w$") then return end
	if letter == "a" or letter == "d" then S.MageSays(sender, key, letter, id, f[4])
	elseif letter == "x" then S.MageSays(sender, key, letter, id, f[4]) S.CustomerSays(sender, key, letter, id, f[4])
	elseif letter == "m" or letter == "w" then
		local at = letter == "m" and 5 or 4
		local map, x, y = int(f[at], 99999), int(f[at + 1], 1000), int(f[at + 2], 1000)
		if not (map and map > 0 and x and y) then map, x, y = nil, nil, nil end
		x, y = x and x / 1000, y and y / 1000
		if letter == "m" then S.MageSays(sender, key, letter, id, f[4], map, x, y) elseif map then S.CustomerSays(sender, key, letter, id, map, x, y) end
	elseif letter == "o" then
		local map, rows = int(f[4], 99999), readRows(f[5])
		if map and map > 0 and rows then S.CustomerSays(sender, key, letter, id, map, rows, int(f[6], 99)) end
	elseif letter == "t" then S.CustomerSays(sender, key, letter, id, int(f[4], 5))
	elseif letter == "g" then S.CustomerSays(sender, key, letter, id) end
end

function S.Heard(text, sender, channel)
	if channel ~= "CHANNEL" and channel ~= "WHISPER" then return end -- guild and party carry only questions, for others to pass on
	local f = {}
	for x in (text .. "~"):gmatch("(.-)~") do f[#f + 1] = x end
	local kind, proto = table.remove(f, 1), table.remove(f, 1)
	if proto ~= "1" then return end
	local key, me = S.Key(sender), S.UnitFull("player")
	if me and key == S.Key(me) then -- the channel brings our own back
		if channel == "CHANNEL" then S.CameBack() end
		return
	end
	if channel == "CHANNEL" then S.heardOthers = GetTime() end
	if kind == "D" then return S.OnOffer(sender, key, readOffer(f), channel) end
	if kind == "X" then return S.OnOfferGone(key) end
	if kind == "Q" and channel == "CHANNEL" and (f[8] or "") == "" then S.OthersAsked() end -- (one with an id is answered to them alone)
	if kind == "Q" then return S.OnQuestion(sender, key, channel) end
	if kind == "E" then
		if f[1] ~= "e1" then return end
		if f[2] == "a" then return channel == "CHANNEL" and S.OnWhoCooks(f[3]) or nil end
		local c = readStock(f)
		return c and S.OnMage(sender, key, c, channel)
	end
	if channel ~= "WHISPER" then return end
	if not text:find("^O~1~[wm]~") then S.Log("from", sender .. ":", (words(text, 120))) end
	if kind == "O" then return heardFood(sender, key, f) end
	if kind == "K" then return S.OnNames(f) end
	local id = f[1]
	if not id or not id:match("^%a%a%a%a%a%a$") then return end
	if kind == "R" then S.OnRequest(sender, key, id, words(f[2], 40), int(f[3]), f[9] == "g")
	elseif kind == "C" then S.OnCancel(key, id)
	elseif kind == "T" then S.OnStars(key, id, int(f[2], 5))
	elseif kind == "A" then S.OnYes(sender, key, id, int(f[2]), int(f[3], 3600))
	elseif kind == "N" then S.OnNo(key, id, f[2])
	elseif kind == "P" then S.OnLine(key, id, int(f[2], 40), int(f[3], 3600))
	elseif kind == "S" then S.OnStage(key, id, f[2], f[3] and words(f[3], 40)) end
end
