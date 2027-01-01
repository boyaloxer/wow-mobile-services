-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- Services: players who do something for others. Summons from warlocks, food, water and portals from mages.
--   Wire.lua: every message that is spoken with other players' Wuber. Channel.lua: the hidden channel they meet on.
--   Asking.lua: finding who summons where. Ride.lua: being summoned. Drive.lua: summoning others.
--   Food.lua: ordering food and water. Deliver.lua: bringing it. Portal.lua: getting a portal. PortalOpen.lua: opening one for others.
--   PortalWire.lua: every message spoken with players' Hitchhiker and Muber. Link.lua: the hidden channels of those two.
--   Flow.lua: what they share: telling the player, paying, requests to the player, and what came in.
--   HomeScreen.lua, Screens.lua, FoodScreens.lua, PortalScreens.lua: what you see. Log.lua: what happened.
local _, S = ...
local AT = "Interface\\AddOns\\WoWMobile_Services\\"
S.USE_THAT = "Your addon Wuber is on, and it does the same. With both working, players would be asked twice, so this app leaves that to Wuber until it is off."

local app = WoWMobile:RegisterApp({
	id = "services", name = "Services", icon = AT .. "icon", mark = AT .. "mark", marks = true, color = { .66, .25, .18 },
	version = "0.20", author = "boyaloxer", tablet = true,
	onInit = function(app)
		S.standDown = S.Loaded("Wuber") -- it does all this itself: two answers to one request would confuse everybody
		S.StartLog(app)
		S.StartPortalWire(app)
		S.StartRide(app)
		S.StartDrive(app)
		S.StartFood(app)
		S.StartDeliver(app)
		S.StartGate(app)
		S.StartOpen(app)
		local bar = { { screen = "main", label = "Services", glyph = "grid" } } -- only those who can offer something get one at the bottom
		if S.IsWarlock() and not S.standDown then bar[2] = { screen = "drive", label = "Offer", mark = AT .. "icons\\summons_mark", marks = true } end
		if S.IsMage() then
			if not S.standDown then bar[2] = { screen = "deliver", label = "Deliver", mark = AT .. "icons\\food_mark", marks = true } end
			bar[#bar + 1] = { screen = "gate", label = "Portals", mark = AT .. "icons\\portals_mark", marks = true }
		end
		if bar[2] then app:SetTabs(bar) end
		function S.TurnOff() -- the button of the notice
			if InCombatLockdown() then return app:Alert({ title = "You're in a fight", text = "Press it again when it's over." }) end
			local off = C_AddOns and C_AddOns.DisableAddOn or rawget(_G, "DisableAddOn")
			if off then off("Wuber") end
			if C_UI and C_UI.Reload then C_UI.Reload() else ReloadUI() end
		end
		app:RegisterEvent("PLAYER_ENTERING_WORLD", function(login, reload) if login then S.FreshLogin() elseif reload and not S.standDown then S.Reloaded() end end)
		app:RegisterEvent("TRADE_ACCEPT_UPDATE", S.TradeSeen)
		app:RegisterEvent("TRADE_SHOW", function() S.trade, S.trading = nil, true S.Changed() end)
		app:RegisterEvent("TRADE_CLOSED", function() S.trading = nil S.Changed() end)
		app:RegisterEvent("UI_INFO_MESSAGE", function(_, text) if S.Read(text) == rawget(_G, "ERR_TRADE_COMPLETE") then S.TradeDone() end end)
		app:Every(1, function()
			if not S.standDown then S.TickChannel() S.TickAsking() S.TickRide() S.TickDrive() S.TickFood() S.TickDeliver() end
			S.TickPortals()
			S.TickFlow()
			S.Changed()
		end)
		app:RegisterEvent("PARTY_INVITE_REQUEST", function(name) app:After(0, function() S.InviteAsked(name) end) end)
		if S.standDown then return end -- Wuber doesn't do portals, so those stay
		S.StartChannel(app)
		app:UsePrefix(S.PREFIX, S.Heard)
		-- (the game builds its window in the same moment: ours comes right after)
		app:RegisterEvent("CONFIRM_SUMMON", function() app:After(0, S.SummonAsked) end)
		app:RegisterEvent("GROUP_ROSTER_UPDATE", function() S.RideGroup() S.DriveGroup() S.Changed() end)
	end,
	onOpen = function() S.open = true if not S.standDown then S.TickChannel() end end,
	onClose = function() S.open, S.closed = false, GetTime() end,
	onStop = function()
		S.StopOpening() S.LeaveLinks()
		if not S.standDown then S.StopDrive() S.StopDelivering() S.LeaveChannel() end
	end,
})
S.app = app

function S.Loaded(name)
	local f = C_AddOns and C_AddOns.IsAddOnLoaded or rawget(_G, "IsAddOnLoaded")
	return f ~= nil and f(name) and true or false
end
-- The game hides some values from addons at times. Those are nothing to us.
function S.Read(v)
	local hidden = rawget(_G, "issecretvalue")
	if hidden and hidden(v) then return nil end
	return v
end
-- A function of the game that may not be there, or may refuse: its first result, readable, or nil
function S.Try(f, ...)
	if not f then return nil end
	local ok, v = pcall(f, ...)
	if ok then return S.Read(v) end
end

-- Players have two names, and the game writes them as "Ana Bell", "Ana-Bell" and "Ana Bell-TheirRealm7". -> "Ana Bell"
function S.Name(name)
	local both = name:match("^(%S+ %S+)%-.+$")
	if both then return both end
	if name:find(" ", 1, true) then return name end
	local base, tail = name:match("^(.+)%-([^%-]+)$")
	if not base then return name end
	if tail:find("%d") then return S.Name(base) end -- a realm
	return base .. " " .. tail
end
function S.Key(name) return S.Name(name):lower() end
function S.UnitFull(unit)
	local first, last = UnitName(unit)
	first, last = S.Read(first), S.Read(last)
	if not first or first == "" then return nil end
	return last and last ~= "" and first .. " " .. last or first
end
-- the unit in our party with this key, or nil
function S.UnitOf(key)
	for i = 1, 4 do
		local n = S.Try(UnitExists, "party" .. i) and S.UnitFull("party" .. i)
		if n and S.Key(n) == key then return "party" .. i end
	end
end

function S.Money(copper)
	if copper <= 0 then return "Free" end
	local g, s, c = math.floor(copper / 10000), math.floor(copper % 10000 / 100), copper % 100
	local o = {}
	if g > 0 then o[#o + 1] = g .. "g" end
	if s > 0 then o[#o + 1] = s .. "s" end
	if c > 0 then o[#o + 1] = c .. "c" end
	return table.concat(o, " ")
end
-- "1g 50s", "80s", "2" (gold), "free" -> copper, or nil
function S.ReadMoney(text)
	text = text:lower():gsub("%s", "")
	if text == "free" then return 0 end
	if text:match("^%d+$") then return #text < 5 and tonumber(text) * 10000 or nil end
	local sum, rest = 0, text:gsub("(%d+)([gs])", "")
	if rest ~= "" or text == "" or #text > 8 then return nil end
	for n, u in text:gmatch("(%d+)([gs])") do sum = sum + tonumber(n) * (u == "g" and 10000 or 100) end
	return sum
end

-- Where we stand: the map's number, the place on it (0 to 1), and the zone's name
function S.Place()
	if not C_Map then return nil end
	local id = S.Try(C_Map.GetBestMapForUnit, "player")
	local m = id and S.Try(C_Map.GetMapInfo, id)
	if not m then return nil end
	local p = S.Try(C_Map.GetPlayerMapPosition, id, "player")
	local x, y
	if p and p.GetXY then x, y = p:GetXY() x, y = S.Read(x), S.Read(y) end
	return id, x, y, m.name
end

-- Gold that changes hands in the game's trade window. The player trades; we only look.
-- how many of the six places hold something, or nil when the game won't say
local function things(f)
	if not f then return nil end
	local n = 0
	for i = 1, 6 do
		local ok, name = pcall(f, i)
		if not ok or name ~= nil and S.Read(name) == nil then return nil end
		if name and name ~= "" then n = n + 1 end
	end
	return n
end
function S.TradeSeen()
	local who = S.UnitFull("NPC")
	if not who then return end
	S.trade = { key = S.Key(who), got = tonumber(S.Try(GetTargetTradeMoney)) or 0, gave = tonumber(S.Try(GetPlayerTradeMoney)) or 0,
		ours = things(rawget(_G, "GetTradePlayerItemInfo")), theirs = things(rawget(_G, "GetTradeTargetItemInfo")) }
end
function S.TradeDone()
	local t = S.trade
	S.trade = nil
	if not t then return end
	S.Log("traded with", t.key, "| got", t.got, "| gave", t.gave)
	S.RideTrade(t) S.DriveTrade(t) S.OrderTrade(t) S.TaskTrade(t) S.GateTrade(t) S.CallTrade(t)
end

-- the one line at the top of the phone: a summon goes before a portal, and that before an order
function S.ShowLive()
	local r, o = S.ride, S.order
	if r and not r.over then app:SetLive({ left = S.RideWord(r), screen = "summons" })
	elseif S.GateOn() then app:SetLive({ left = S.GateWord(S.gate), screen = "portals" })
	elseif o and not o.over then app:SetLive({ left = S.OrderWord(o), screen = "food" })
	else app:ClearLive() end
	S.Hold()
end
function S.Changed()
	if S.GateOn() and not S.RideOn() then S.ShowLive() end -- (being in their group changes what comes next)
	if S.RedrawHome then S.RedrawHome() end
	if S.Redraw then S.Redraw() end
	if S.RedrawDrive then S.RedrawDrive() end
	if S.RedrawFood then S.RedrawFood() end
	if S.RedrawDeliver then S.RedrawDeliver() end
	if S.RedrawPortals then S.RedrawPortals() end
	if S.RedrawGate then S.RedrawGate() end
end
