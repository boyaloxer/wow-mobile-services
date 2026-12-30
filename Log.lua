-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- What Services did and what the game said to it, for when something doesn't work: the last 300 lines, shown on the page Log. The game writes
-- them to WTF/Account/.../SavedVariables/WoWMobile.lua at a /reload or logout. They stay on this computer.
local _, S = ...
local MOST = 300
local last

function S.Log(...)
	local log = S.app.db and S.app.db.log
	if not log then return end
	local o = {}
	for i = 1, select("#", ...) do o[i] = tostring((select(i, ...))) end
	local text = table.concat(o, " ")
	if text == last and log[#log] then -- the same again: a number, not a line
		local line, n = log[#log]:match("^(.*) %(x(%d+)%)$")
		log[#log] = ("%s (x%d)"):format(line or log[#log], (tonumber(n) or 1) + 1)
	else
		log[#log + 1], last = date("%m-%d %H:%M:%S ") .. text, text
		while #log > MOST do table.remove(log, 1) end
	end
	if S.RedrawLog then S.RedrawLog() end
end
function S.StartLog(app)
	app.db.log, last = app.db.log or {}, nil
	local get = C_AddOns and C_AddOns.GetAddOnMetadata
	S.Log("-- started: Services", app.version or "?", "phone", S.Try(get, "WoWMobile", "Version") or "?", "game", S.Try(GetBuildInfo) or "?", "Wuber", S.standDown and "ON" or "off")
	for _, e in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
		app:RegisterEvent(e, function(addon, what)
			addon = S.Read(addon)
			if type(addon) == "string" and addon:find("^WoWMobile") then S.Log("the game blocked", addon, S.Read(what) or "?") end
		end)
	end
end
