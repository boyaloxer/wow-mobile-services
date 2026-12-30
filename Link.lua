-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- The hidden channels of other addons than Wuber: joined while they are of use, left two minutes later.
-- The game has been seen to take messages for such a channel and deliver them to nobody. It brings one's own back when it does deliver, so when
-- nothing comes back in six seconds the channel is mute, and what was for all is whispered to those who are in it. One message in ten minutes tries
-- the channel again.
-- S.links[id] = { id, prefix, names, hears(text, sender, key, channel), on, index of the name, mute, waiting, members }
local _, S = ...
local app = S.app
local STAY, SETTLE, TAKES, RETRY, ECHO, RETEST = 120, 15, 4, 600, 6, 600
local MOST, FRESH, PEOPLE, HELD = 17, 60, 15, 10 -- channels at most; a member list is good this long; whispered to at most; messages kept to send again
S.links = {}

local function indexOf(name)
	local id = GetChannelName(name)
	return type(id) == "number" and id > 0 and id or nil
end
local function nameOf(l) return l.at and l.names[l.at] end
function S.NewLink(l) S.links[l.id] = l return l end
function S.Linked(id) local l = S.links[id] return l and l.on and true or false end

---------------------------------------------------------------------------
-- Who is in it
---------------------------------------------------------------------------
-- the channel's place in the game's own list, and how many are in it
local function place(l)
	local count, info = rawget(_G, "GetNumDisplayChannels"), rawget(_G, "GetChannelDisplayInfo")
	for i = 1, info and tonumber(S.Try(count)) or 0 do
		local ok, name, header, _, _, n = pcall(info, i)
		name = ok and S.Read(name)
		if type(name) == "string" and not S.Read(header) and name:lower() == nameOf(l):lower() then return i, tonumber(S.Read(n)) or 0 end
	end
end
-- The game only tells who is in a channel that is picked in its channel window. What the player had picked there is put back.
local function askWho(l)
	l.askedWho = GetTime()
	local i, pick = place(l), rawget(_G, "SetSelectedDisplayChannel")
	if not i or not pick then return end
	local had = tonumber(S.Try(rawget(_G, "GetSelectedDisplayChannel")))
	S.Try(pick, i)
	if had and had > 0 and had ~= i then app:After(1, function() S.Try(pick, had) end) end
end
local function readWho(l)
	local i, n = place(l)
	local get, me = C_ChatInfo and C_ChatInfo.GetChannelRosterInfo, S.UnitFull("player")
	l.members, l.membersAt = {}, GetTime()
	if not i or not get then return end
	for k = 1, n do
		local who = S.Try(get, i, k)
		if type(who) == "string" and who ~= "" and S.Key(who) ~= (me and S.Key(me)) then l.members[#l.members + 1] = who end
	end
	S.Log(l.id, "has", #l.members, "others in it")
end

---------------------------------------------------------------------------
-- Sending
---------------------------------------------------------------------------
function S.Post(id, to, text)
	S.whispered[S.Key(to)] = { name = to, at = GetTime() }
	S.Log(id, "to", to .. ":", text)
	return app:SendRaw(S.links[id].prefix, text, "WHISPER", to, S.Sent)
end
local function toChannel(l, text)
	app:SendRaw(l.prefix, text, "CHANNEL", indexOf(nameOf(l)), S.Sent)
end
-- to all who are in it -> false when we aren't
function S.SayOn(id, text)
	local l = S.links[id]
	if not l or not l.on or not indexOf(nameOf(l)) then return false end
	S.Log(id, "to all:", text)
	local t = GetTime()
	if l.mute then
		l.held[#l.held + 1] = text
		if #l.held > HELD then table.remove(l.held, 1) end
		if t - l.muteAt < RETEST then return true end
		l.muteAt = t
	else
		if not l.waiting then l.waiting, l.unheard = t, {} end
		l.unheard[#l.unheard + 1] = text
	end
	toChannel(l, text)
	return true
end
-- what is held goes out by whisper, once it is known to whom
local function whisperHeld(l)
	if not l.held[1] then return end
	local t = GetTime()
	if not l.membersAt or t - l.membersAt > FRESH then
		if not l.askedWho or t - l.askedWho > 5 then return askWho(l) end
		if t - l.askedWho < 1 then return end
		readWho(l)
	end
	for _, text in ipairs(l.held) do
		for i = 1, math.min(#l.members, PEOPLE) do S.Post(l.id, l.members[i], text) end
	end
	l.held = {}
end
local function heard(l, text, sender, channel)
	if channel ~= "CHANNEL" and channel ~= "WHISPER" then return end
	local key, me = S.Key(sender), S.UnitFull("player")
	if me and key == S.Key(me) then
		if channel == "CHANNEL" then
			if l.mute then S.Log(l.id, "delivers again") end
			l.waiting, l.unheard, l.mute, l.held = nil, nil, false, {}
		end
		return
	end
	l.hears(text, sender, key, channel)
end

---------------------------------------------------------------------------
-- Joining and leaving
---------------------------------------------------------------------------
local function drop(l)
	local name = nameOf(l)
	if name and indexOf(name) and LeaveChannelByName then LeaveChannelByName(name) end
	l.on, l.tried, l.waiting, l.unheard, l.mute, l.held, l.members, l.membersAt, l.askedWho = nil, nil, nil, nil, false, {}, {}, nil, nil
end
local function onward(l)
	S.Log("not let into", nameOf(l) or "?")
	drop(l)
	l.at = (l.at or 0) + 1
	if not nameOf(l) then l.at, l.barred = nil, GetTime() + RETRY end
end
local function tick(l, wanted)
	local t = GetTime()
	if wanted then l.last = t end
	if not l.last or t - l.last > STAY then
		if l.on or l.tried then S.Log("left", nameOf(l)) drop(l) l.at = nil end
		return
	end
	if l.on then
		if not indexOf(nameOf(l)) then return drop(l) end
		if l.waiting and t - l.waiting > ECHO then
			S.Log(l.id, "is mute: whispering instead")
			l.mute, l.muteAt, l.held, l.waiting, l.unheard = true, t, l.unheard, nil, nil
		end
		return whisperHeld(l)
	end
	if t - l.born < SETTLE or l.barred and t < l.barred or S.Try(rawget(_G, "InCombatLockdown")) then return end
	if not l.tried then
		l.at = l.at or 1
		local join = JoinTemporaryChannel or JoinChannelByName
		if not join or select("#", GetChannelList()) / 3 >= MOST then return end
		l.tried = t
		join(nameOf(l))
	elseif t - l.tried >= 1 and indexOf(nameOf(l)) then
		l.on = t
		S.Log("joined", nameOf(l))
		if l.joined then l.joined() end
	elseif t - l.tried > TAKES then onward(l) end
end
function S.TickLinks(wanted)
	for k, w in pairs(S.whispered) do if GetTime() - w.at > 10 then S.whispered[k] = nil end end
	for _, l in pairs(S.links) do tick(l, wanted) end
end
function S.LeaveLinks() for _, l in pairs(S.links) do drop(l) l.at = nil end end
function S.StartLinks(app)
	for _, l in pairs(S.links) do
		l.at, l.last, l.barred, l.born = nil, nil, nil, GetTime()
		l.on, l.tried, l.waiting, l.unheard, l.mute, l.held, l.members, l.membersAt, l.askedWho = nil, nil, nil, nil, false, {}, {}, nil, nil
		app:UsePrefix(l.prefix, function(text, sender, channel) heard(l, text, sender, channel) end)
	end
	app:RegisterEvent("CHAT_MSG_CHANNEL_NOTICE", function(kind, _, _, _, _, _, _, _, name)
		kind, name = S.Read(kind), S.Read(name)
		if type(name) ~= "string" or kind ~= "NOT_ALLOWED_IN_CHANNEL" and kind ~= "BANNED" and kind ~= "WRONG_PASSWORD" then return end
		for _, l in pairs(S.links) do
			if nameOf(l) and name:lower():find(nameOf(l):lower(), 1, true) then
				if kind == "NOT_ALLOWED_IN_CHANNEL" and l.waiting then l.waiting = -1000 else onward(l) end -- we are in, but it takes nothing from us
			end
		end
	end)
end

local add = rawget(_G, "ChatFrame_AddMessageEventFilter")
if add then
	add("CHAT_MSG_CHANNEL_NOTICE", function(_, _, _, _, _, _, _, _, _, _, name)
		name = S.Read(name)
		if type(name) ~= "string" then return false end
		for _, l in pairs(S.links) do
			if l.born and (l.on or l.tried) and nameOf(l) and name:find(nameOf(l), 1, true) then return true end
		end
		return false
	end)
end
