# Copyright (C) 2026 boyaloxer
# SPDX-License-Identifier: GPL-2.0-only
"""What the three tests share: the phone's simulated WoW with a world for this app in it.
It needs the phone's repository (wow-mobile) beside this one, or its place in WOWMOBILE."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE)
PHONE = os.environ.get("WOWMOBILE") or os.path.join(ROOT, "..", "wow-mobile")
sys.path.insert(0, os.path.join(PHONE, "tools", "sim"))
import sim
from sim import Sim
sim.PLACES["WoWMobile_Services"] = ROOT
OUT = sys.argv[1] if len(sys.argv) > 1 else None; done = [0]
def check(s, what, code="true"):
    if os.environ.get("GOON") and (not s.lua.eval(code) or s.errors()): return print("FAILED:", what, "|", code, s.errors()) # all failures in one go
    assert s.lua.eval(code), f"FAILED: {what}   ({code})\nride: {s.lua.eval('S.ride and S.ride.stage')} {s.lua.eval('S.ride and S.ride.text')}\nout: {s.lua.eval('X.dump()')}\n" + "\n".join(s.errors())
    assert not s.errors(), f"FAILED: {what}: Lua errors\n" + "\n".join(s.errors())
    done[0] += 1; print("ok  ", what)
WORLD = """WoWMobileDB={phone={welcomed=true,logins=9}}
X={party={},near={},loaded={},joined={},shut={},left=0,invites={},class='ROGUE',level=60,bags={},spells={},afk=false,map=1413,others=0,wall=1000000,lead=true,tab={}}
time=function(t) if t then return os.time(t) end return X.wall+math.floor(SIM.t) end
C_AddOns={IsAddOnLoaded=function(n) return X.loaded[n] or false end}
C_Map={GetBestMapForUnit=function() return X.map end,GetMapInfo=function(id) return ({[1413]={mapType=3,name='The Barrens'},[1446]={mapType=3,name='Tanaris'}})[id] end,GetPlayerMapPosition=function() return {GetXY=function() return .6234,.3711 end} end}
local pn=function(u) return tonumber(u:match('^party(%d)$') or 0) end
function UnitExists(u) return X.party[pn(u)]~=nil end
local own=UnitName function UnitName(u) if u=='target' then u='party1' end local n=u and (u=='NPC' and X.trader or X.party[pn(u)]) if n then return n:match('^(%S+) ?(.*)$') end if u and u~='player' then return nil end return own(u) end
function UnitClass() return X.class,X.class end function UnitIsDeadOrGhost() return false end function IsInInstance() return X.inst or false,'none' end
function UnitIsGroupLeader() return X.lead end function UnitIsVisible(u) return X.near[X.party[pn(u)]] or false end function GetGuildInfo() end
C_PartyInfo={InviteUnit=function(n) X.invites[#X.invites+1]=n end}
function JoinTemporaryChannel(n) X.tab[#X.tab+1]=n if not X.shut[n] then local i=5 for _,k in pairs(X.joined) do if k>=i then i=k+1 end end X.joined[n]=i end end
function LeaveChannelByName(n) X.joined[n]=nil X.left=X.left+1 end
function GetChannelName(n) return X.joined[n] or 0 end
function GetChannelList() local o={} for i=1,X.others*3 do o[i]=i end return unpack(o) end
function GetTargetTradeMoney() return X.got or 0 end function GetPlayerTradeMoney() return X.gave or 0 end
ERR_TRADE_COMPLETE='Trade complete.' ERR_CHAT_PLAYER_NOT_FOUND_S="No player named '%s' is currently playing."
X.names={[8078]='Conjured Sparkling Water',[8076]='Conjured Cinnamon Roll'}
function UnitLevel() return X.level end function UnitIsAFK() return X.afk end function IsResting() return false end function IsPlayerSpell(id) return X.spells[id] or false end
C_Item={GetItemCount=function(id) return X.bags[id] or 0 end,GetItemInfo=function(id) return X.names[id] end}
function CreateVector2D(x,y) return {x=x,y=y,GetXY=function(s) return s.x,s.y end} end
C_Map.GetWorldPosFromMapPos=function(m,p) return m==1446 and 0 or 1,CreateVector2D(p.x*1000,p.y*1000) end
function GetTradeTargetItemInfo(i) return X.theirs and X.theirs[i] end function GetTradePlayerItemInfo(i) return X.ours and X.ours[i] end
function trade(who) X.trader=who SIM.fire('TRADE_SHOW') SIM.fire('TRADE_ACCEPT_UPDATE',1,0) SIM.fire('UI_INFO_MESSAGE',1,'Trade complete.') end
-- a mage's offer as Wuber 2.9 sends it
function mage(from,fee,more,ch) hear('E~1~e1~1~A~'..(more or '40~0~5000~1413~3~74~64~0~N60'):gsub('5000',fee),from,ch or 'CHANNEL') end
function food(sub,more,from) hear('O~1~'..sub..'~e1~'..S.order.id..(more or ''),from or 'Mia Frost-CAMWOWEU4Realm7') end
do local send=C_ChatInfo.SendAddonMessage C_ChatInfo.SendAddonMessage=function(p,t,c,to,...) local r=send(p,t,c,to,...) if p=='WUBER' and c=='CHANNEL' and not X.silent then local a,b=UnitName('player') C_Timer.After(.1,function() SIM.fire('CHAT_MSG_ADDON',p,t,c,a..(b and b~='' and ' '..b or '')) end) end return r end end
X.filters={} X.ear=6 function ChatFrame_AddMessageEventFilter(e,f) X.filters[e]=f end
function out(kind,chan) local o={} for _,m in ipairs(SIM.sent) do if m[1]=='WUBER' and not (m[3]=='CHANNEL' and m[4]==X.ear) and (not kind or m[2]:match('^(%u+)~')==kind) and (not chan or m[3]==chan) then o[#o+1]=m end end return o end
function last(kind) local o=out(kind) return o[#o] end
function X.dump() local o={} for _,m in ipairs(out()) do o[#o+1]=table.concat({m[2],m[3],tostring(m[4])},' | ') end return table.concat(o,'\\n') end
function hear(text,from,ch) SIM.fire('CHAT_MSG_ADDON','WUBER',text,ch or 'WHISPER',from) end
-- an offer as Wuber 2.9 sends it, with all it adds at the end
function offer(from,place,price,state,ch,side,seats,waiting) hear('D~1~'..place..'~1446~512~289~'..price..'~Best Rides~'..(state or 'open')..'~1~'..(seats or 4)..'~'..(side or 'A')..'~2.9.33~g~'..(waiting or 0)..'~1~CAMWOW EU4 Realm 7~1~~~1~~85~120~~~~4711~1~~B~3~~B6939',from,ch or 'CHANNEL') end
function group(...) X.party={...} SIM.group=#X.party>0 SIM.fire('GROUP_ROSTER_UPDATE') end
function say(stage,more) hear('S~1~'..S.ride.id..'~'..stage..(more or ''),'Bea Dark-CAMWOWEU4Realm7') end
"""
AD = ("WoWMobile", "WoWMobile_Services")
class T(Sim):
    def load(self, addon): # the app's own table is what the checks look into
        if addon != "WoWMobile_Services": return super().load(addon)
        run = self.lua.eval("function(src, name, addon, ns) assert(loadstring(src, name))(addon, ns) end"); S = self.lua.globals().S = self.lua.table()
        for f in [l.strip() for l in open(f"{ROOT}/{addon}.toc")]:
            if f.endswith(".lua"): run(open(f"{ROOT}/{f}", encoding="utf8").read(), f"@{addon}/{f}", addon, S)
        self.lua.execute(f"SIM.fire('ADDON_LOADED', '{addon}')")
sim.Sim = T # what a /reload makes, too
def new(more="", open_="summons"):
    s = T(saved=WORLD + more, addons=AD); s.extra = WORLD + more; s.do("SIM.fire('PLAYER_ENTERING_WORLD',true,false) SIM.go(20) A=P.apps.services")
    if open_: s.do(f"P.Phone.OpenApp('services') SIM.go(4) if '{open_}'~='main' then A:Open('{open_}') SIM.go(1) end")
    return s
def shot(s, n, **k):
    cut = list(s.lua.eval("(function() local o={} for _,f in ipairs(SIM.all) do if f:IsVisible() then for _,r in ipairs(f.regions) do if r.kind=='FontString' and r.shown then r.cut=nil r:Lines() if r.cut then o[#o+1]=r.text end end end end end return o end)()").values())
    assert not cut, f"FAILED: cut off on {n}: {cut}"
    if OUT: s.shot(n, OUT, **k)
