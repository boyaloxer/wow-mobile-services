-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- What all services have in common: how the player hears of something, pays, and is asked.
-- How it goes is told in one place, on the page. A notification comes only while that page isn't on the screen, and a card only when there is something
-- to press.
local _, S = ...
local app = S.app

function S.Seen(screen) return app:IsOpen() and app:CurrentScreen() == screen end
function S.Tell(screen, title, text, urgent) if not S.Seen(screen) then app:Notify({ title = title, text = text, screen = screen, urgent = urgent }) end end

-- Opens the trade with who gets the gold. The game lets no addon put gold in: that, and the last word, is the player's
function S.Pay(name, key, copper)
	local target = S.UnitFull("target")
	local unit, open = S.UnitOf(key) or target and S.Key(target) == key and "target", rawget(_G, "InitiateTrade")
	if not unit or not open then return app:Alert({ title = "Click on " .. name, text = ("Click them in the game so they're your target. Then press Pay again, and put in %s."):format(S.Money(copper)) }) end
	S.Log("opening the trade with", name)
	open(unit)
end
-- A click beside the phone doesn't put it away while there is something to click in the game for what is on the page
function S.Hold()
	if not app.KeepOpen then return end
	local o, g = S.order, S.gate
	local on = S.RideOn() or o and not o.over and o.near or S.GateOn() and (g.stage == "here" or g.stage == "open" or g.net == "mu" and g.stage == "coming")
	for _, j in ipairs(S.jobs or {}) do on = on or j.stage ~= "new" and j.stage ~= "accepted" end
	for _, c in ipairs(S.calls or {}) do on = on or c.stage == "open" or c.stage == "coming" and S.UnitOf(c.key) end
	app:KeepOpen(on and true or false)
end

---------------------------------------------------------------------------
-- Requests to the player: one card at a time, wherever they are
---------------------------------------------------------------------------
function S.Gain(copper) return copper == 0 and "It's for free." or ("You get %s."):format(S.Money(copper)) end
-- o: { screen, title, text, picture, ends = time(), alive(), yes(), no() }
local queue = {}
function S.NextRequest()
	while queue[1] and not queue[1].alive() do table.remove(queue, 1) end
	local o = queue[1]
	if not o or not app.Prompt or app:Prompting() then return end
	table.remove(queue, 1)
	app:Prompt({ title = o.title, text = o.text, picture = o.picture, alive = o.alive,
		note = function() local s = o.ends - time() return s > 0 and ("%d s"):format(s) or "" end,
		pressed = function(yes) if yes then o.yes() else o.no() end end,
		gone = function() app:After(.3, S.NextRequest) end })
end
function S.Request(o)
	if not app.Prompting then return S.Tell(o.screen, o.title, o.text, true) end -- an older phone
	queue[#queue + 1] = o
	S.NextRequest()
end

---------------------------------------------------------------------------
-- What the player did for somebody, when it is over: what came in for it, and their stars
---------------------------------------------------------------------------
local KEPT, MOST = 600, 3
S.past = {}
function S.Past(screen) S.past[screen] = S.past[screen] or {} return S.past[screen] end
-- got: the gold that came in, price: what was agreed. said: what stands there when nothing came in
function S.Finished(screen, id, name, got, price, said, picture)
	local l, text = S.Past(screen), got and got > 0 and ("%s paid you %s."):format(name, S.Money(got)) or said
	table.insert(l, 1, { past = true, id = id, name = name, got = got, text = text, at = time(), picture = picture })
	l[MOST + 1] = nil
	S.Tell(screen, got and got > 0 and ("%s paid you %s"):format(name, S.Money(got)) or "Done", got and got > 0 and "That's done." or said)
end
function S.Starred(screen, id, name, n)
	local stars = ("%d %s"):format(n, n == 1 and "star" or "stars")
	for _, p in ipairs(S.Past(screen)) do if p.id == id then p.stars = stars end end
	if not S.Seen(screen) then app:Notify({ title = ("%d of 5 stars"):format(n), text = "From " .. name .. ".", screen = screen, silent = true }) end
	S.Changed()
end
function S.Forget(screen, p) local l = S.Past(screen) for i, x in ipairs(l) do if x == p then table.remove(l, i) break end end S.Changed() end
function S.TickFlow()
	for _, l in pairs(S.past) do for i = #l, 1, -1 do if time() - l[i].at > KEPT then table.remove(l, i) end end end
	S.NextRequest()
	S.Hold()
end
