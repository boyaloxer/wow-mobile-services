-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- Portals are done by players with two other addons, and each has its own words. All of them are here, and nothing else in this app knows them.
-- Written from how the messages look; none of either addon's code is in here.
--
-- HITCHHIKER, by SideQuest Guild (MIT). Prefix "Hitchhiker", channel HitchhikerRides. 5~kind~id~field... ; id: up to 16 letters and digits.
-- A place is four fields: map (0: not said), x and y (0-1000), words. Money is copper. No portal goes for less than 30 silver there.
--   To all, or by whisper:  R id P fare side level from(4) to(4)      I want a portal. The first mage who offers gets it
--                           G id taken/cancelled/expired              not any more
--                           H 0 services side level ahead helpers portal-price summon-price food-price cities conjures pace at(4) trips
--                                                                     on duty. "P" in services: portals; none: off duty. cities: letters
--                           Q 0                                       who is on duty? They whisper an H
--   By whisper:  O id side level seconds at(4)  a mage offers        A id fare  yes, you       D id  no, somebody else
--                S id arrived/riding/dropped    here / it is open / through       L id  I am through        X id why  called off
--                P id ahead   so many before you      E id seconds at(4)  that far away       C id seconds helpers  casting
-- MUBER, by its own author (GPL-3.0). Prefix "MUBER", channel MuberNet. kind~3~field... Money is gold, like 0.5; 9.99 at most.
--   To all, or by whisper:  D side version hears zone SW:1,IF:0.5 food water note stars count      a mage's offer, forgotten after 150 s
--                           X side why      that offer is over         Q side   who is there? Mages answer with a D
--   By whisper:  R city price side   I want that one     A city   yes (and an invite follows)     N city why   no
--                C city   the rider takes back a request nobody answered, or the mage a yes. A rider can't take back an answered one
--                E city   done
local _, S = ...
local HH, MU = "5", "3"
S.FLOOR = 3000 -- what Hitchhiker takes for a portal at least

S.CITIES = {
	{ key = "a", code = "SW", spell = 10059, map = 1453, side = "A", name = "Stormwind" },
	{ key = "b", code = "IF", spell = 11416, map = 1455, side = "A", name = "Ironforge" },
	{ key = "c", code = "DN", spell = 11419, map = 1457, side = "A", name = "Darnassus" },
	{ key = "d", code = "ORG", spell = 11417, map = 1454, side = "H", name = "Orgrimmar" },
	{ key = "e", code = "UC", spell = 11418, map = 1458, side = "H", name = "Undercity" },
	{ key = "f", code = "TB", spell = 11420, map = 1456, side = "H", name = "Thunder Bluff" },
}
local byCode, byMap = {}, {}
for i, c in ipairs(S.CITIES) do byCode[c.code], byMap[c.map] = i, i end
-- our side's cities, by their number in S.CITIES
function S.OurCities()
	local o = {}
	for i, c in ipairs(S.CITIES) do if c.side == S.Side() then o[#o + 1] = i end end
	return o
end

local function clean(v, most)
	v = tostring(v or ""):gsub("[~|%c]", " ")
	if #v > (most or 64) then v = v:sub(1, most or 64):gsub("[\192-\255][\128-\191]*$", "") end
	return v
end
local function join(...)
	local o = {}
	for i = 1, select("#", ...) do o[i] = clean((select(i, ...))) end
	return table.concat(o, "~")
end
local function split(text)
	local f = {}
	for x in (text .. "~"):gmatch("(.-)~") do f[#f + 1] = x end
	return f
end
local function int(s, most)
	local n = s and s:match("^%d+$") and #s <= 9 and tonumber(s) or nil
	return n and (not most or n <= most) and n or nil
end
local function level() return tonumber(S.Try(UnitLevel, "player")) or 1 end
-- where we are, in words
function S.PlaceWords()
	local zone, part = S.Try(rawget(_G, "GetZoneText")) or "", S.Try(rawget(_G, "GetSubZoneText")) or ""
	return part ~= "" and part ~= zone and part .. ", " .. zone or zone
end
local function here()
	local map, x, y = S.Place()
	if not map or not x or x == 0 and y == 0 then return 0, 0, 0, S.PlaceWords() end
	return map, math.floor(x * 1000 + .5), math.floor(y * 1000 + .5), S.PlaceWords()
end
local LETTERS = "abcdefghijkmnopqrstuvwxyz23456789"
function S.RideId()
	local o = {}
	for i = 1, 8 do local n = math.random(#LETTERS) o[i] = LETTERS:sub(n, n) end
	return table.concat(o)
end

---------------------------------------------------------------------------
-- Hitchhiker
---------------------------------------------------------------------------
S.Hh = {}
-- where we stand is said in words only: this goes to everybody
function S.Hh.Want(id, city, fare)
	local c = S.CITIES[city]
	return join(HH, "R", id, "P", fare, S.Side(), level(), 0, 0, 0, S.PlaceWords(), c.map, 500, 500, c.name)
end
function S.Hh.Gone(id, why) return join(HH, "G", id, why) end
function S.Hh.Ask() return join(HH, "Q", "0") end
function S.Hh.Duty(on, price, cities, ahead)
	local map, x, y, words = here()
	return join(HH, "H", "0", on and "P" or "", S.Side(), level(), math.min(ahead, 9), 0, price, 0, 0, on and cities or "", "00", 0, map, x, y, words, 0)
end
function S.Hh.Offer(id) return join(HH, "O", id, S.Side(), level(), "", here()) end
function S.Hh.Take(id, fare) return join(HH, "A", id, fare) end
function S.Hh.Other(id) return join(HH, "D", id) end
function S.Hh.Stage(id, stage) return join(HH, "S", id, stage) end
function S.Hh.Through(id) return join(HH, "L", id) end
function S.Hh.Off(id, why) return join(HH, "X", id, why) end

local STAGE = { arrived = "here", riding = "open", dropped = "through" }
local function hears5(text, sender, key, channel)
	local f = split(text)
	local kind, id = f[2], f[3]
	if f[1] ~= HH or #text > 255 or not id or not id:match("^%w+$") or #id > 16 then return end
	if kind == "H" then
		local prices, price = {}, int(f[9])
		if (f[4] or ""):find("P", 1, true) and price and f[5] == S.Side() then
			for i, c in ipairs(S.CITIES) do
				if c.side == f[5] and (f[12] or ""):find(c.key, 1, true) then prices[i] = math.max(price, S.FLOOR) end
			end
		end
		return S.OnGate("hh", sender, key, next(prices) and prices, clean(f[18], 40), (int(f[7], 9) or 0) > 0, 300)
	elseif kind == "Q" then return S.OnWhoOpens("hh", sender, key)
	elseif kind == "R" then
		local fare, city = int(f[5]), byMap[int(f[12]) or 0]
		if f[4] == "P" and fare and city and f[6] == S.Side() then S.OnCall("hh", sender, key, id, city, fare, clean(f[11], 40)) end
		return
	elseif kind == "G" then return S.OnCallGone("hh", key, id) end
	if channel ~= "WHISPER" then return end
	S.Log("hh from", sender .. ":", clean(text, 120))
	if kind == "O" then S.OnGateOffer(sender, key, id, int(f[6], 21600))
	elseif kind == "S" and STAGE[f[4]] then S.OnGateStage(key, id, STAGE[f[4]])
	elseif kind == "P" and int(f[4], 9) then S.OnGateLine(key, id, int(f[4], 9))
	elseif kind == "E" then S.OnGateFar(key, id, int(f[4], 21600))
	elseif kind == "A" then S.OnCallTaken(sender, key, id, int(f[4]))
	elseif kind == "D" then S.OnCallGone("hh", key, id)
	elseif kind == "L" then S.OnCallThrough(key, id)
	elseif kind == "X" then S.OnGateOff("hh", key, id, f[4]) S.OnCallOff("hh", key, id) end
end

---------------------------------------------------------------------------
-- Muber
---------------------------------------------------------------------------
S.Mu = {}
S.MU_MOST = 99900
local function gold(copper)
	return (("%.2f"):format(math.min(copper, S.MU_MOST) / 10000):gsub("0+$", ""):gsub("%.$", ""))
end
local function copper(s)
	local n = s and s:match("^[%d.]+$") and #s < 8 and tonumber(s)
	return n and math.floor(n * 10000 + .5) or nil
end
function S.Mu.Offer(price, cities)
	local o = {}
	for i, city in ipairs(cities) do o[i] = S.CITIES[city].code .. ":" .. gold(price) end
	return join("D", MU, S.Side(), "0", "1", clean(S.Try(rawget(_G, "GetZoneText")), 48), table.concat(o, ","))
end
function S.Mu.Over() return join("X", MU, S.Side(), "OFF") end
function S.Mu.Ask() return join("Q", MU, S.Side()) end
function S.Mu.Want(city, price) return join("R", MU, S.CITIES[city].code, gold(price), S.Side()) end
function S.Mu.Yes(city) return join("A", MU, S.CITIES[city].code) end
function S.Mu.No(city, why) return join("N", MU, S.CITIES[city].code, why) end
function S.Mu.Off(city) return join("C", MU, S.CITIES[city].code) end
function S.Mu.Done(city) return join("E", MU, S.CITIES[city].code) end

local function hearsMu(text, sender, key, channel)
	local f = split(text)
	local kind = f[1]
	if f[2] ~= MU or #text > 250 then return end
	if kind == "D" then
		if f[3] ~= S.Side() then return end
		local prices = {}
		for part in ((f[7] or "") .. ","):gmatch("(.-),") do
			local code, price = part:match("^(%u+):([%d.]+)$")
			local i, n = byCode[code or ""], copper(price)
			if i and n and S.CITIES[i].side == S.Side() then prices[i] = math.min(n, S.MU_MOST) end
		end
		return S.OnGate("mu", sender, key, next(prices) and prices, clean(f[6], 40), false, channel == "WHISPER" and 660 or 150)
	elseif kind == "X" or kind == "G" then return S.OnGate("mu", sender, key, nil)
	elseif kind == "Q" then if f[3] == S.Side() then S.OnWhoOpens("mu", sender, key, channel) end return end
	if channel ~= "WHISPER" then return end
	local city = byCode[f[3] or ""]
	if not city then return end
	S.Log("mu from", sender .. ":", clean(text, 120))
	if kind == "R" then
		local fare = copper(f[4])
		if fare and f[5] == S.Side() then S.OnCall("mu", sender, key, nil, city, fare) end
	elseif kind == "A" then S.OnGateYes(sender, key, city)
	elseif kind == "N" then S.OnGateNo(key, city)
	elseif kind == "C" then S.OnGateOff("mu", key, city) S.OnCallOff("mu", key, city)
	elseif kind == "E" then S.OnGateDone(key, city) end
end

-- Which of the two we speak: not the one whose own addon is turned on, for two answers to one request would confuse everybody
function S.StartPortalWire(app)
	wipe(S.links)
	if not S.Loaded("Hitchhiker") then S.NewLink({ id = "hh", prefix = "Hitchhiker", names = { "HitchhikerRides", "HitchhikerRides2", "HitchhikerRides3" }, hears = hears5 }) end
	if not S.Loaded("Muber") then S.NewLink({ id = "mu", prefix = "MUBER", names = { "MuberNet" }, hears = hearsMu }) end
	S.StartLinks(app)
end
