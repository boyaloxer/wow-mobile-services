-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- The hidden channel: joined while Services is open or you summon others, and left two minutes later. Offers are said there. A warlock says
-- hers only once in five minutes by herself, so who looks for a summon asks when they come in; and then seldom, because all of them answer.
local _, S = ...
local app = S.app
local STAY, SETTLE, SETTLED, TAKES, RETRY = 120, 15, 2, 4, 600 -- after the last use; after a login, so the game's own channels get their numbers first; after a /reload they have them; a join takes; all refused
local MOST = 17 -- the game allows 20 channels, and the player may want some
local ASK, ASK_FIRST, ASK_GAP = 300, 2, 60 -- while the page stays open; after joining; from one question to the next at least
local at, asked, tried, last -- which name we are on, when we asked, when we tried to join it, when it was last of use
local born, settle
function S.Reloaded() settle = SETTLED end
-- somebody else asked all of them: that answer is for us as well
function S.OthersAsked() asked = GetTime() end
function S.JustAsked() return asked ~= nil and GetTime() - asked < 10 end

local function indexOf(name)
	local id = GetChannelName(name)
	return type(id) == "number" and id > 0 and id or nil
end
local function room()
	local n = select("#", GetChannelList()) / 3 -- number, name and whether it is off, for each
	return n < MOST
end
function S.ChannelIndex() return at and tried and S.on and indexOf(S.ChannelName(at)) or nil end
function S.Say(text)
	local i = S.ChannelIndex()
	if not i then return false end
	S.Log("to all:", text)
	return app:SendRaw(S.PREFIX, text, "CHANNEL", i, S.Sent)
end
function S.HearsOthers() return S.heardOthers ~= nil and GetTime() - S.heardOthers < 180 and S.ChannelIndex() ~= nil end

-- in a fight the game lets no addon leave a channel: then it happens after it
local later = {}
function S.Leave(name)
	if not name or not indexOf(name) or not LeaveChannelByName then return end
	if S.Try(rawget(_G, "InCombatLockdown")) then later[name] = true else LeaveChannelByName(name) end
end
local function leaveNow()
	if not next(later) or S.Try(rawget(_G, "InCombatLockdown")) then return end
	for name in pairs(later) do
		later[name] = nil
		local again = tried and at and S.ChannelName(at) == name -- joined anew meanwhile
		for _, l in pairs(S.links or {}) do again = again or l.tried and l.at and l.names[l.at] == name end
		if not again then S.Leave(name) end
	end
end
local function drop()
	S.Leave(at and S.ChannelName(at))
	S.on, tried = false, nil
end
function S.LeaveChannel() drop() at = nil end
-- the game says no to a name (full, a password, a ban): the next one
local function onward()
	S.Log("not let into", S.ChannelName(at or 1) or "?")
	drop()
	at = (at or 0) + 1
	if not S.ChannelName(at) then at, S.barred = nil, GetTime() + RETRY end
end

function S.TickChannel()
	local t = GetTime()
	leaveNow()
	if S.open or S.driving or S.delivering or S.ride and not S.ride.over or S.OrderOn() then last = t end
	if not last or t - last > STAY then
		if S.on or tried then S.Log("left the channel") S.LeaveChannel() end
		return
	end
	if S.on then
		if not indexOf(S.ChannelName(at)) then S.on, tried = false, nil -- the player left it, or a loading screen did
		elseif S.Looking() and t - S.on >= ASK_FIRST and (not asked or t - asked > (asked < S.on and ASK_GAP or ASK)) then
			asked = t
			S.Say(S.Pack("Q", 0))
		end
		return
	end
	if t - born < settle or S.barred and t < S.barred or S.Try(rawget(_G, "InCombatLockdown")) then return end
	if not tried then
		at = at or 1
		local join = JoinTemporaryChannel or JoinChannelByName
		if not S.ChannelName(at) or not join then return end
		if not room() then
			if not S.crowded then S.crowded = true S.Log("no channel joined: the player has nearly all the game allows") end
			return
		end
		tried = t
		join(S.ChannelName(at))
	elseif t - tried >= 1 and indexOf(S.ChannelName(at)) then S.on = t S.Log("joined", S.ChannelName(at)) S.JoinedChannel()
	elseif t - tried > TAKES then onward() end
end

function S.StartChannel(app)
	at, asked, tried, last, born, settle, S.on, S.barred, S.heardOthers, S.crowded = nil, nil, nil, nil, GetTime(), SETTLE, false, nil, nil, nil
	app:RegisterEvent("CHAT_MSG_CHANNEL_NOTICE", function(kind, _, _, _, _, _, _, _, name)
		kind, name = S.Read(kind), S.Read(name)
		local ours = at and S.ChannelName(at)
		if not (ours and type(name) == "string" and name:lower():find(ours:lower(), 1, true)) then return end
		if kind == "NOT_ALLOWED_IN_CHANNEL" or kind == "BANNED" or kind == "WRONG_PASSWORD" then onward() end
	end)
end

local add = rawget(_G, "ChatFrame_AddMessageEventFilter")
if add then
	-- joining and leaving it isn't news for the chat window
	add("CHAT_MSG_CHANNEL_NOTICE", function(_, _, _, _, _, _, _, _, _, _, name)
		name = S.Read(name)
		return type(name) == "string" and S.on ~= nil and name:find("Wuber", 1, true) ~= nil
	end)
	-- a whisper the player never wrote got to nobody: that player is offline, or on another kind of realm
	add("CHAT_MSG_SYSTEM", function(_, _, text)
		text = S.Read(text)
		local form = rawget(_G, "ERR_CHAT_PLAYER_NOT_FOUND_S")
		if not (form and type(text) == "string") then return false end
		for key, w in pairs(S.whispered) do
			if GetTime() - w.at < 10 and (text == form:format(w.name) or text == form:format(S.Name(w.name))) then
				S.Unreached(key)
				return true
			end
		end
		return false
	end)
end
