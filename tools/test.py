# Copyright (C) 2026 boyaloxer
# SPDX-License-Identifier: GPL-2.0-only
"""Checks of Services, in the phone's simulated WoW. python3 tools/test.py [folder]: with a folder, screenshots go there.
It needs the phone's repository (wow-mobile) beside this one, or its place in WOWMOBILE."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE)
PHONE = os.environ.get("WOWMOBILE") or os.path.join(ROOT, "..", "wow-mobile")
sys.path.insert(0, os.path.join(PHONE, "tools", "sim"))
import sim
from sim import Sim
sim.PLACES["WoWMobile_Services"] = ROOT
OUT = sys.argv[1] if len(sys.argv) > 1 else None; done = 0
def check(s, what, code="true"):
    global done
    assert s.lua.eval(code), f"FAILED: {what}   ({code})\nride: {s.lua.eval('S.ride and S.ride.stage')} {s.lua.eval('S.ride and S.ride.text')}\nout: {s.lua.eval('X.dump()')}\n" + "\n".join(s.errors())
    assert not s.errors(), f"FAILED: {what}: Lua errors\n" + "\n".join(s.errors())
    done += 1; print("ok  ", what)
WORLD = """WoWMobileDB={phone={welcomed=true,logins=9}}
X={party={},near={},loaded={},joined={},shut={},left=0,invites={},class='MAGE',map=1413,others=0,wall=1000000,lead=true,tab={}}
time=function(t) if t then return os.time(t) end return X.wall+math.floor(SIM.t) end
C_AddOns={IsAddOnLoaded=function(n) return X.loaded[n] or false end}
C_Map={GetBestMapForUnit=function() return X.map end,GetMapInfo=function(id) return ({[1413]={mapType=3,name='The Barrens'},[1446]={mapType=3,name='Tanaris'}})[id] end,GetPlayerMapPosition=function() return {GetXY=function() return .6234,.3711 end} end}
local pn=function(u) return tonumber(u:match('^party(%d)$') or 0) end
function UnitExists(u) return X.party[pn(u)]~=nil end
local own=UnitName function UnitName(u) if u=='target' then u='party1' end local n=u and (u=='NPC' and X.trader or X.party[pn(u)]) if n then return n:match('^(%S+) ?(.*)$') end if u and u~='player' then return nil end return own(u) end
function UnitClass() return X.class,X.class end function UnitIsDeadOrGhost() return false end function IsInInstance() return X.inst or false,'none' end
function UnitIsGroupLeader() return X.lead end function UnitIsVisible(u) return X.near[X.party[pn(u)]] or false end function GetGuildInfo() end
C_PartyInfo={InviteUnit=function(n) X.invites[#X.invites+1]=n end}
function JoinTemporaryChannel(n) X.tab[#X.tab+1]=n if not X.shut[n] then X.joined[n]=5 end end
function LeaveChannelByName(n) X.joined[n]=nil X.left=X.left+1 end
function GetChannelName(n) return X.joined[n] or 0 end
function GetChannelList() local o={} for i=1,X.others*3 do o[i]=i end return unpack(o) end
function GetTargetTradeMoney() return X.got or 0 end function GetPlayerTradeMoney() return X.gave or 0 end
ERR_TRADE_COMPLETE='Trade complete.' ERR_CHAT_PLAYER_NOT_FOUND_S="No player named '%s' is currently playing."
X.filters={} function ChatFrame_AddMessageEventFilter(e,f) X.filters[e]=f end
function out(kind,chan) local o={} for _,m in ipairs(SIM.sent) do if m[1]=='WUBER' and (not kind or m[2]:match('^(%u+)~')==kind) and (not chan or m[3]==chan) then o[#o+1]=m end end return o end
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
def new(more="", open_="main"):
    s = T(saved=WORLD + more, addons=AD); s.extra = WORLD + more; s.do("SIM.fire('PLAYER_ENTERING_WORLD',true,false) SIM.go(20) A=P.apps.services")
    if open_: s.do(f"P.Phone.OpenApp('services') SIM.go(4) if '{open_}'~='main' then A:Open('{open_}') SIM.go(1) end")
    return s
def shot(s, n):
    cut = list(s.lua.eval("(function() local o={} for _,f in ipairs(SIM.all) do if f:IsVisible() then for _,r in ipairs(f.regions) do if r.kind=='FontString' and r.shown then r.cut=nil r:Lines() if r.cut then o[#o+1]=r.text end end end end end return o end)()").values())
    assert not cut, f"FAILED: cut off on {n}: {cut}"
    if OUT: s.shot(n, OUT)

# names and money
s = new(open_=None); check(s, "a player's name in all the ways the game writes it", "S.Name('Ana Bell')=='Ana Bell' and S.Name('Ana-Bell')=='Ana Bell' and S.Name('Ana Bell-CAMWOWEU4Realm7')=='Ana Bell' and S.Name('Ana-Bell-Realm7')=='Ana Bell' and S.Name('Jean-Luc Picard-Realm7')=='Jean-Luc Picard' and S.Name('Dan-Realm7')=='Dan'")
check(s, "prices as people write them", "S.ReadMoney('1g 50s')==15000 and S.ReadMoney('80s')==8000 and S.ReadMoney('2')==20000 and S.ReadMoney('x')==nil and S.ReadMoney('')==nil and S.ReadMoney('5 s g')==nil and S.Money(15000)=='1g 50s'")

# the channel
check(s, "nothing is joined or sent while nobody uses it", "#X.tab==0 and #out()==0")
s = new(); check(s, "open: the alliance's channel, and it says it is looking", "X.tab[1]=='WuberRideA' and #X.tab==1 and S.on and SIM.find('Nobody offers a summon yet. Offers appear here as they are heard.')"); shot(s, "1-empty")
s.do("SIM.go(8)"); check(s, "when nobody is heard it asks once", "#out('Q','CHANNEL')==1 and last('Q')[2]=='Q~1~0' and last('Q')[4]==5"); s.do("SIM.go(200)"); check(s, "and not again soon", "#out('Q')==1")
s.do("P.Phone.GoHome(true) SIM.go(60)"); check(s, "it stays a little after closing", "X.joined.WuberRideA"); s.do("SIM.go(70)"); check(s, "then leaves", "not X.joined.WuberRideA and X.left==1")
s = new("SIM.faction='Horde' "); check(s, "the horde has its own", "X.tab[1]=='WuberRideH'")
s = new("X.shut.WuberRideA=true "); s.do("SIM.go(6)"); check(s, "one that lets nobody in: the next", "X.tab[2]=='WuberLiftA' and S.on"); s.do("SIM.fire('CHAT_MSG_CHANNEL_NOTICE','NOT_ALLOWED_IN_CHANNEL','','','5. WuberLiftA','','',0,5,'WuberLiftA') SIM.go(4)"); check(s, "also when the game says no afterwards", "X.tab[3]=='WuberRoadA' and S.on")
s = new("for _,w in ipairs({'Ride','Lift','Road','Trip','Fare','Route'}) do X.shut['Wuber'..w..'A']=true end "); s.do("SIM.go(60)"); check(s, "all shut: it says so and rests", "#X.tab==6 and not S.on and SIM.find(\"The channel didn't let us in. Trying again later.\")")
s = new("X.others=17 "); check(s, "no channel is taken when the player has nearly all", "#X.tab==0")
s = new("X.loaded.Wuber=true X.class='WARLOCK' "); s.do("offer('Bea Dark','Tanaris',10000) hear('R~1~abcdef~The Barrens~10000~0','Ana Bell') S.SetDriving(true) SIM.go(20)"); check(s, "with Wuber on it stays off the network altogether", "#X.tab==0 and #out()==0 and not S.driving and not next(S.offers)")
s = new("X.loaded.Wuber=true "); check(s, "and the page says to use that one, with nothing to look for", "SIM.find('Use Wuber') and SIM.find(S.USE_THAT) and SIM.find('Log') and not A.screens.main.body.input:IsVisible() and not SIM.find('Looking for warlocks.')"); shot(s, "2-wuber")
s = new("X.others=17 "); s.do("SIM.go(20)"); check(s, "the log says why no channel was joined, once", "(function() local n=0 for _,l in ipairs(A.db.log) do if l:find('no channel joined') then n=n+1 end end return n==1 end)()")

# being summoned
RIDE = "offer('Bea Dark','Tanaris',15000,'open',nil,'A',4,2) offer('Cy Elm','Winterspring',8000) offer('Di Fox','Ratchet',6000,'busy') SIM.go(.5) "
s = new(); s.do(RIDE + "offer('Evil Orc','Orgrimmar',9000,'open',nil,'H') offer('Cheap One','Tanaris',10) offer('Off Duty','Tanaris',9000,'paused') SIM.go(1)"); check(s, "offers: the cheapest first, who is busy last, not the other side, no joke prices", "#S.Offers()==3 and S.Offers()[1].name=='Cy Elm' and S.Offers()[3].name=='Di Fox' and SIM.find('1g 50s') and SIM.find('Bea Dark, 2 waiting') and SIM.find('Di Fox, busy') and #out('Q')==0"); shot(s, "3-offers")
s.do("A.screens.main.body.input:SetText('tana') SIM.go(.2)"); check(s, "where to: only those", "#S.Offers('tana')==1 and SIM.find('Tanaris') and not SIM.find('Winterspring')"); s.do("SIM.press('Tanaris') SIM.go(.5)"); check(s, "a press says what it costs before anything is sent", "SIM.find('Ask') and #out('R')==0"); shot(s, "4-ask")
s.do("SIM.press('Ask') SIM.go(.5)"); check(s, "the request, in the words Wuber knows", "last('R')[2]=='R~1~'..S.ride.id..'~Tanaris~15000~0' and last('R')[4]=='Bea Dark' and #S.ride.id==6 and S.ride.stage=='asking'")
s.do("SIM.go(9)"); check(s, "asked once more after 8 s", "#out('R')==2"); s.do("SIM.go(5)"); check(s, "and no more", "#out('R')==2"); s.do("hear('A~1~'..S.ride.id..'~15000~5','Evil Orc')"); check(s, "somebody else's yes is none", "S.ride.stage=='asking'")
s.do("hear('A~1~'..S.ride.id..'~99000~5','Bea Dark-CAMWOWEU4Realm7')"); check(s, "yes, and never for more than agreed", "S.ride.stage=='accepted' and S.ride.price==15000"); s.do("hear('P~1~'..S.ride.id..'~2~180','Bea Dark') SIM.go(.5)"); check(s, "a place in the line", "SIM.find(\"Accepted. You're number 2 in line.\")")
s.do("say('invited') SIM.go(.5)"); check(s, "invited", "SIM.find(\"They invite you. Press Accept in the game's window.\")"); s.do("group('Bea Dark') SIM.go(5)"); check(s, "in the group", "S.ride.stage=='group'"); shot(s, "5-group")
s.do("say('summoning') SIM.go(.2) say('failed') SIM.go(.2)"); check(s, "a summon that didn't work goes back a step", "S.ride.stage=='group' and S.ride.failed"); s.do("say('summoning') say('portal') say('invited') SIM.go(5)"); check(s, "a late message doesn't turn it back", "S.ride.stage=='summoning'")
s.do("say('arrived','~Zed Pay') SIM.go(6)"); check(s, "there: what to pay, and whom", "SIM.find(\"You're there. Trade 1g 50s to Zed Pay.\")"); shot(s, "6-pay")
s.do("X.trader='Other Guy' X.gave=15000 SIM.fire('TRADE_SHOW') SIM.fire('TRADE_ACCEPT_UPDATE',1,1) SIM.fire('UI_INFO_MESSAGE',1,'Trade complete.')"); check(s, "gold to somebody else pays for nothing", "S.RideOn()"); s.do("X.trader='Zed Pay' SIM.fire('TRADE_ACCEPT_UPDATE',1,1) SIM.fire('UI_INFO_MESSAGE',1,'Trade complete.') SIM.go(.5)"); check(s, "gold to the right one ends it", "S.ride.over and S.ride.good and A.charDB.ride==nil"); shot(s, "7-done")
s.do("S.RateRide(5) S.RateRide(1)"); check(s, "stars, once", "#out('T')==1 and last('T')[2]=='T~1~'..S.ride.id..'~5'"); s.do("SIM.press('Close') SIM.go(.3)"); check(s, "and the list is back", "S.ride==nil and SIM.find('Tanaris')")

s = new(); s.do(RIDE + "S.AskRide(S.offers['bea dark']) SIM.go(45)"); check(s, "no answer in 40 s: it tells them never mind", "S.ride.over and last('C')[4]=='Bea Dark' and S.ride.text:find('answer')"); s.do("hear('A~1~'..S.ride.id..'~15000~5','Bea Dark')"); check(s, "and a yes that comes too late as well", "#out('C')==2")
for why, words in (("busy", "is busy right now."), ("price", "asks more by now."), ("nonsense", "can't summon you now.")):
    s = new(); s.do(RIDE + f"S.AskRide(S.offers['bea dark']) SIM.go(1) hear('N~1~'..S.ride.id..'~{why}','Bea Dark') SIM.go(.5)"); check(s, "no: " + why, f"S.ride.over and S.ride.text:find(\"{words}\",1,true)")
s = new(); s.do(RIDE + "S.AskRide(S.offers['bea dark']) SIM.go(1)"); check(s, "a whisper that reaches nobody isn't shown, and takes them off the list", "X.filters.CHAT_MSG_SYSTEM(nil,nil,\"No player named 'Bea Dark' is currently playing.\")==true and S.ride.over and not S.offers['bea dark']"); s.do("offer('Bea Dark','Tanaris',15000)"); check(s, "also when the channel names them again", "not S.offers['bea dark']"); s.do("offer('Bea Dark','Tanaris',15000,'open','WHISPER')"); check(s, "until they whisper", "S.offers['bea dark']")
check(s, "other people's lines stay", "X.filters.CHAT_MSG_SYSTEM(nil,nil,\"No player named 'Zoe' is currently playing.\")==false")
s = new(); s.do(RIDE + "group('Friend') S.AskRide(S.offers['bea dark']) SIM.go(.5)"); check(s, "in a group no request goes out", "S.ride==nil and #out('R')==0 and SIM.find('Leave your group first: the warlock has to invite you.')"); s.do("group() S.AskRide(S.offers['di fox'])"); check(s, "nor to who is busy", "S.ride==nil")
s = new(); s.do(RIDE + "S.AskRide(S.offers['bea dark']) hear('A~1~'..S.ride.id..'~12000~5','Bea Dark') SIM.go(1)"); s2 = s.reload(); s2.do("SIM.go(1)"); check(s2, "a /reload goes on with it, at the lower price", "S.ride and S.ride.stage=='accepted' and S.ride.price==12000 and S.ride.key=='bea dark'"); s2.do("group('Bea Dark') group() SIM.go(.5)"); check(s2, "out of the group is the end of it", "S.ride.over and last('C')")
s = new(); s.do(RIDE + "S.AskRide(S.offers['bea dark']) hear('A~1~'..S.ride.id..'~15000~5','Bea Dark') SIM.go(2) SIM.press('Cancel')"); check(s, "cancelled", "last('C')[2]=='C~1~'..S.ride.id and S.ride.over"); s.do("SIM.press('Close')")
s = new(); s.do(RIDE + "hear('X~1','Bea Dark','CHANNEL')"); check(s, "an offer that is over is gone", "not S.offers['bea dark'] and S.offers['cy elm']"); s.do("SIM.go(601)"); check(s, "and one nobody repeats, too", "not next(S.offers)")
s = new(); s.do(RIDE + "S.AskRide(S.offers['bea dark']) hear('A~1~'..S.ride.id..'~15000~5','Bea Dark') say('gift') group('Bea Dark') say('arrived') SIM.go(.5)"); check(s, "a gift costs nothing", "S.ride.over and S.ride.good and S.ride.price==0")
s = new(); s.do("hear('D~1~|cffff0000Ev|Hil~1~1~1~9000','Bad Guy') hear('D~1','Bad Guy') hear('D','X Y') hear('','X Y') hear('S~1','X Y') hear('A~1~abc','X Y') hear('D~2~Tanaris~1~1~1~9000~~open','New One') hear('D~1~Tanaris~1~1~1~9000~~open~1~4~A','Guild Mate','GUILD') hear('N~1~abcdef~busy','X Y') SIM.go(1)"); check(s, "rubbish, codes and other versions do no harm", "(function() for k,d in pairs(S.offers) do if d.place:find('|') then return false end end return not S.offers['new one'] and not S.offers['guild mate'] end)()")
s = new(open_=None); s.do("A.db.known={['Bea Dark']={at=time()-100,side='A'},['Old One']={at=time()-90000,side='A'},['Evil Orc']={at=time(),side='H'}} P.Phone.OpenApp('services') SIM.go(4)"); check(s, "warlocks of the last day are asked by whisper", "#out('Q','WHISPER')==1 and last('Q')[4]=='Bea Dark'")

# the log
s = new(); s.do(RIDE + "local f=C_ChatInfo.SendAddonMessage C_ChatInfo.SendAddonMessage=function(...) f(...) return 9 end S.AskRide(S.offers['bea dark']) hear('N~1~'..S.ride.id..'~busy','Bea Dark') SIM.go(1) all=table.concat(A.db.log,'\\n')")
check(s, "the log tells the whole story", "not SIM.find('Use Wuber') and all:find('started: Services 0.2',1,true) and all:find('joined WuberRideA',1,true) and all:find('offer from Bea Dark: Tanaris 1g 50s open',1,true) and all:find('to Bea Dark: R~1~',1,true) and all:find('refused a message: 9',1,true) and all:find('from Bea Dark: N~1~',1,true) and all:find('ride over: Bea Dark is busy',1,true)")
s.do("SIM.press('Close') SIM.go(.3) SIM.press('Log') SIM.go(1)"); check(s, "and has a page", "A:CurrentScreen()=='log'"); shot(s, "11-log")
s.do("for i=1,400 do S.Log('line',i) end"); check(s, "it doesn't grow without end", "#A.db.log==300")

# summoning others
W = "X.class='WARLOCK' "; ON = "S.SetDriving(true) SIM.go(6) "; ASK = "hear('R~1~abcdef~The Barrens~10000~0~12~2.9.33','Ana Bell-CAMWOWEU4Realm7') "
s = new(open_="main"); check(s, "only warlocks can offer", "A.tabs==nil and not S.driving"); s.do("S.SetDriving(true)" + ASK + "SIM.go(2)"); check(s, "nobody else answers requests", "not S.driving and #out('N')==0 and #S.jobs==0")
s = new(W, "drive"); shot(s, "8-off"); s.do(ON); check(s, "an offer, field by field as Wuber reads it", "last('D')[2]=='D~1~The Barrens~1413~623~371~10000~~open~1~4~A~~~0~0~Proudmoore~1' and last('D')[3]=='CHANNEL' and #out('D')==1")
s.do("SIM.go(60)"); check(s, "not repeated for nothing", "#out('D')==1"); s.do("SIM.go(70)"); check(s, "but before others forget it", "#out('D')==2"); s.do("X.map=1446 SIM.go(8)"); check(s, "somewhere else: said at once", "#out('D')==3 and last('D')[2]:find('^D~1~Tanaris')")
s.do("SIM.go(30) for i=1,5 do hear('Q~1~~~~~~~2.9.33~a1b2','Rider '..i,'CHANNEL') end SIM.go(10)"); check(s, "many questions on the channel, one answer", "#out('D')==4"); s.do("hear('Q~1~1','Ana Bell') hear('Q~1~1','Ana Bell') SIM.go(2)"); check(s, "a whispered one is whispered back, once", "#out('D','WHISPER')==1 and last('D')[4]=='Ana Bell'")
s.do("X.map=1413 SIM.go(8)" + ASK + "SIM.go(1)"); check(s, "a request waits for the player", "#S.jobs==1 and #X.invites==0 and #out('A')==0 and A.badge==1"); shot(s, "9-request")
s.do("SIM.press('Wants a summon') SIM.go(.5) SIM.press('Accept') SIM.go(1)"); check(s, "accept: yes, the invite, and where it stands", "last('A')[2]=='A~1~abcdef~10000~5' and X.invites[1]=='Ana Bell-CAMWOWEU4Realm7' and last('S')[2]=='S~1~abcdef~invited' and A.badge==0"); s.do(ASK + "SIM.go(1)"); check(s, "asked again: the same yes, no second invite", "#out('A')==2 and #X.invites==1")
s.do("group('Ana Bell') SIM.go(1) SIM.fire('UNIT_SPELLCAST_CHANNEL_START','player','x',5) SIM.go(.2)"); check(s, "another spell says nothing", "S.jobs[1].stage=='group'"); s.do("SIM.fire('UNIT_SPELLCAST_CHANNEL_START','player','x',698) SIM.go(1)"); check(s, "the ritual, on them, does", "last('S')[2]=='S~1~abcdef~summoning'"); shot(s, "10-summoning")
s.do("SIM.go(5)"); check(s, "not here yet", "S.jobs[1].stage=='summoning'"); s.do("X.near['Ana Bell']=true SIM.go(2)"); check(s, "here", "last('S')[2]=='S~1~abcdef~arrived'"); s.do("X.trader='Ana Bell' X.got=4000 SIM.fire('TRADE_ACCEPT_UPDATE',1,1) SIM.fire('UI_INFO_MESSAGE',1,'Trade complete.')"); check(s, "too little isn't paid", "#S.jobs==1"); s.do("X.got=10000 SIM.fire('TRADE_ACCEPT_UPDATE',1,1) SIM.fire('UI_INFO_MESSAGE',1,'Trade complete.') SIM.go(2)"); check(s, "paid: done", "last('S')[2]=='S~1~abcdef~paid' and #S.jobs==0")
s.do("local f=A.Notify A.Notify=function(self,o) X.told=o.title f(self,o) end hear('T~1~abcdef~1','Zed Zed')"); check(s, "stars from a stranger don't count", "X.told==nil"); s.do("hear('T~1~abcdef~5','Ana Bell') SIM.go(1)"); check(s, "those of the passenger do", "X.told=='5 of 5 stars'")
s.do("S.SetDriving(false) SIM.go(2)"); check(s, "off: said on the channel", "last('X')[2]=='X~1' and last('X')[3]=='CHANNEL'"); s.do("hear('R~1~ghijkl~The Barrens~10000~0','Bo Crow') SIM.go(1)"); check(s, "and to who still asks", "last('N')[2]=='N~1~ghijkl~closed'")
s = new(W, "drive"); s.do(ON + "hear('R~1~abcdef~The Barrens~5000~0','Ana Bell') SIM.go(1)"); check(s, "less than the price: no", "last('N')[2]=='N~1~abcdef~price' and #S.jobs==0"); s.do("S.SetPrice(20000) SIM.go(6)" + ASK); check(s, "the price of a moment ago still counts", "#S.jobs==1 and last('D')[2]:find('~20000~')"); check(s, "nothing below the lowest", "S.SetPrice(4999)==false and S.SetPrice(nil)==false")
s.do("SIM.go(35)"); check(s, "no answer from the player is a no after 30 s", "last('N')[2]=='N~1~abcdef~busy' and #S.jobs==0")
s = new(W, "drive"); s.do(ON + "for i,n in ipairs({'aaaaaa','bbbbbb','cccccc','dddddd','eeeeee','ffffff'}) do hear('R~1~'..n..'~The Barrens~10000~0','Rider '..n) S.AcceptJob(S.jobs[i]) end SIM.go(14)"); check(s, "four seats: the others wait in line and know it", "#X.invites==4 and last('P')[2]=='P~1~ffffff~2~180' and #out('P')==2"); s.do("hear('C~1~aaaaaa','Rider aaaaaa') SIM.go(1) S.DriveGroup() SIM.go(4)"); check(s, "one cancels: the next is invited", "#X.invites==5 and X.invites[5]=='Rider eeeeee' and last('P')[2]=='P~1~ffffff~1~90'")
s = new(W, "drive"); s.do(ON + ASK + "S.AcceptJob(S.jobs[1]) SIM.go(62)"); check(s, "an invite nobody takes runs out", "#S.jobs==0 and last('N')[2]=='N~1~abcdef~invite'")
s = new(W, "drive"); s.do(ON + "X.lead=false group('Friend') SIM.go(6)"); check(s, "in somebody else's group the offer pauses", "last('D')[2]:find('~paused~') and SIM.find(\"Paused: only a group's leader can invite.\")")
s = new(W, "drive"); s.do(ON + ASK + "S.AcceptJob(S.jobs[1]) SIM.go(2)"); s2 = s.reload(); check(s2, "a /reload keeps the passengers", "S.driving and #S.jobs==1 and S.jobs[1].stage=='invited'"); s2.extra = s.extra; s3 = s2.reload(login=True); check(s3, "a new login doesn't go on offering", "not S.driving")
s = new(W, "drive"); s.do(ON + "P.SetEnabled(A,false) SIM.go(3)"); check(s, "switched off: it says goodbye and leaves the channel", "not X.joined.WuberRideA and last('X')"); s.do("n=#out()" + " " + ASK + "SIM.go(130)"); check(s, "and nothing at all happens after", "#out()==n and #S.jobs==0")
print(done, "checks")
