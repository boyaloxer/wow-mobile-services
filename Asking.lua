-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- Who summons where: looking for one place in the list, and asking warlocks by whisper. The channel doesn't carry everybody: the realms split
-- it, and some are on another one of its names. So those of the last days are asked too, and those others tell us of. One whisper a second.
local _, S = ...
local app = S.app
local REMEMBER, LATELY = 259200, 86400 -- a warlock is known this long; asked without a place in mind when heard within a day
local FIRST = 6                        -- at once when the app opens; then one a second on the page Summons, which is all the game lets through
local AGAIN = 300                      -- one warlock is asked once in this time

-- what players write for a place, when its name has no such letters in it
local SHORT = {
	dm = "diremaul deadmines", dme = "diremaul", dmw = "diremaul", dmn = "diremaul", vc = "deadmines", brm = "blackrockmountain", brd = "blackrockmountain", brs = "blackrockmountain",
	ubrs = "blackrockmountain", lbrs = "blackrockmountain", mc = "blackrockmountain", bwl = "blackrockmountain", zf = "zulfarrak", zg = "zulgurub", aq = "ahnqiraj silithus cenarionhold",
	sm = "scarletmonastery", sw = "stormwind", ["if"] = "ironforge", tb = "thunderbluff", uc = "undercity", bb = "bootybay", sfk = "shadowfangkeep", rfk = "razorfenkraul",
	rfd = "razorfendowns", bfd = "blackfathomdeeps", st = "templeofatalhakkar sunkentemple", epl = "easternplaguelands", wpl = "westernplaguelands", lhc = "lightshopechapel",
	stv = "stranglethorn", ony = "onyxia", onyxia = "dustwallow theramore", naxx = "easternplaguelands lightshopechapel", wc = "wailingcaverns",
}
local function bare(s) return (s:lower():gsub("[%s'%-%.,]", "")) end
-- whether a place is the one somebody writes of: "dire maul", "diremaul" and "dm" alike
function S.Goes(place, text)
	place, text = bare(place), bare(text)
	if place:find(text, 1, true) then return true end
	for name in (SHORT[text] or ""):gmatch("%S+") do if place:find(name, 1, true) then return true end end
	return false
end

local told, askedAt, hope -- names others gave us; key -> when; when somebody was asked who may well go there
function S.Looking() return S.open and app:CurrentScreen() == "summons" and not S.driving and not S.RideOn() end
local function fit(name)
	local key = S.Key(name)
	return not S.offers[key] and not S.IsAway(key) and not (askedAt[key] and GetTime() - askedAt[key] < AGAIN)
end
local function ask(name, likely)
	askedAt[S.Key(name)] = GetTime()
	if likely then hope = GetTime() end
	S.Whisper(name, "Q", 0)
end
-- who to ask next, and whether an answer is likely: who was last at the place that is looked for, then who others tell of, then who was heard last
local function nextOne()
	local best, rank
	for name, k in pairs(app.db.known or {}) do
		local age = time() - k.at
		if age > REMEMBER then app.db.known[name] = nil
		elseif k.side == S.Side() and fit(name) then
			local there = S.want and k.place and S.Goes(k.place, S.want)
			local r = there and age or age < LATELY and REMEMBER + 1 + age
			if r and (not rank or r < rank) then best, rank = name, r end
		end
	end
	if rank and rank <= REMEMBER then return best, true end
	while told[1] do
		local name = table.remove(told, 1)
		if fit(name) then return name, true end
	end
	return best
end
-- a whisper's answer may name others who summon: they are asked themselves
function S.OnNames(names)
	if not S.open then return end
	local me = S.UnitFull("player")
	for i = 1, math.min(8, #names) do
		local n = names[i]
		if #n > 2 and #n <= 50 and not n:find("[%d%c|~/\\:;,%.%(%)]") and n:find("^%S+ ?%S*$") and not (me and S.Key(n) == S.Key(me)) and #told < 24 then told[#told + 1] = n end
	end
end
function S.AskFirst()
	if not S.open or S.driving or S.RideOn() then return end
	for _ = 1, FIRST do
		local name, likely = nextOne()
		if not name then return end
		ask(name, likely)
	end
end
function S.TickAsking()
	if not S.Looking() or not (S.on or S.barred or S.crowded) then return end
	local name, likely = nextOne()
	if name then ask(name, likely) end
end
-- whether answers may still be on their way
function S.Asking() return S.JustAsked() or hope ~= nil and GetTime() - hope < 5 end
function S.StartAsking() told, askedAt, hope, S.want = {}, {}, nil, nil end
