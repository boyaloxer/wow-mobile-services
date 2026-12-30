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
-- The version stays empty: that is Wuber's own, and we aren't Wuber.
local _, S = ...
local app = S.app
S.PREFIX = "WUBER"
local WORDS = { "Ride", "Lift", "Road", "Trip", "Fare", "Route" } -- the channels, in the order they are tried
function S.Side()
	local f = S.Try(UnitFactionGroup, "player")
	return f == "Horde" and "H" or f == "Alliance" and "A" or nil
end
function S.ChannelName(i) return S.Side() and WORDS[i] and "Wuber" .. WORDS[i] .. S.Side() end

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
	S.Log("to", to .. ":", text)
	return app:SendRaw(S.PREFIX, text, "WHISPER", to, S.Sent)
end
function S.Whisper(to, ...) return post(to, S.Pack(...)) end
function S.WhisperOffer(to, o) return post(to, S.PackOffer(o)) end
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
	return { place = words(f[1], 40), map = int(f[2]), price = int(f[5]), state = STATE[f[7]] and f[7] or "paused", seats = int(f[9], 40), side = f[10], waiting = int(f[13], 40) or 0 }
end

function S.Heard(text, sender, channel)
	if channel ~= "CHANNEL" and channel ~= "WHISPER" then return end -- guild and party carry only questions, for others to pass on
	local f = {}
	for x in (text .. "~"):gmatch("(.-)~") do f[#f + 1] = x end
	local kind, proto = table.remove(f, 1), table.remove(f, 1)
	if proto ~= "1" then return end
	local key, me = S.Key(sender), S.UnitFull("player")
	if me and key == S.Key(me) then return end -- the channel brings our own back
	if channel == "CHANNEL" then S.heardOthers = GetTime() end
	if kind == "D" then return S.OnOffer(sender, key, readOffer(f), channel) end
	if kind == "X" then return S.OnOfferGone(key) end
	if kind == "Q" then return S.OnQuestion(sender, key, channel) end
	if channel ~= "WHISPER" then return end
	S.Log("from", sender .. ":", (words(text, 120)))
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
