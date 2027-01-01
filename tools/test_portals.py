# Copyright (C) 2026 boyaloxer
# SPDX-License-Identifier: GPL-2.0-only
"""Portals in a simulated game: python3 tools/test_portals.py [folder for pictures]. Mages and riders here speak as Hitchhiker (5) and Muber (3) do."""
import kit
from kit import check, shot, done
MORE = """X.nextid=5
local info=C_Map.GetMapInfo C_Map.GetMapInfo=function(id) local n=({[1453]='Stormwind City',[1455]='Ironforge',[1457]='Darnassus',[1454]='Orgrimmar',[1458]='Undercity',[1456]='Thunder Bluff'})[id] return n and {mapType=3,name=n} or info(id) end
function JoinTemporaryChannel(n) X.tab[#X.tab+1]=n if not X.shut[n] then X.nextid=X.nextid+1 X.joined[n]=X.nextid end end
function ownfull() local a,b=UnitName('player') return (b and b~='' and a..' '..b or a)..'-CAMWOWEU4Realm7' end
-- the game brings one's own message back when the channel delivers
C_ChatInfo.SendAddonMessage=function(p,t,c,to) SIM.sent[#SIM.sent+1]={p,t,c,to} if c=='CHANNEL' and p~='WUBER' and not X.mute then SIM.fire('CHAT_MSG_ADDON',p,t,c,ownfull()) end return 0 end
X.roster={'Mia Frost','Zed Zed'}
function GetNumDisplayChannels() return X.mute and 1 or 0 end function GetChannelDisplayInfo() return 'HitchhikerRides',false,false,6,#X.roster end
function GetSelectedDisplayChannel() return 3 end function SetSelectedDisplayChannel(i) X.picked=(X.picked or '')..i end
C_ChatInfo.GetChannelRosterInfo=function(i,k) return X.roster[k] end
function sent(p,kind,chan) local o={} for _,m in ipairs(SIM.sent) do local k=p=='MUBER' and m[2]:match('^(%u)~') or m[2]:match('^5~(%u)~') if m[1]==p and (not kind or k==kind) and (not chan or m[3]==chan) then o[#o+1]=m end end return o end
function H(kind) return #sent('Hitchhiker',kind) end function M(kind) return #sent('MUBER',kind) end
function lastH(kind) local o=sent('Hitchhiker',kind) return o[#o] or {} end function lastM(kind) local o=sent('MUBER',kind) return o[#o] or {} end
function X.dump() local o={} for _,m in ipairs(SIM.sent) do o[#o+1]=table.concat({m[1],m[2],m[3],tostring(m[4])},' | ') end return table.concat(o,'\\n') end
function hh(text,from,ch) SIM.fire('CHAT_MSG_ADDON','Hitchhiker','5~'..text,ch or 'WHISPER',from..'-CAMWOWEU4Realm7') end
function mu(text,from,ch) SIM.fire('CHAT_MSG_ADDON','MUBER',text,ch or 'WHISPER',from..'-CAMWOWEU4Realm7') end
function duty(from,price,cities,ahead,side) hh('H~0~P~'..(side or 'A')..'~60~'..(ahead or 0)..'~0~'..price..'~0~0~'..(cities or 'abc')..'~55~0~1413~512~300~Ratchet, The Barrens~12',from,'CHANNEL') end
function beacon(from,list,zone,side) mu('D~3~'..(side or 'A')..'~0.23~1~'..(zone or 'Ironforge')..'~'..list,from,'CHANNEL') end
"""
def new(more="", open_="portals"): return kit.new(MORE + more, open_)
MAGES = "duty('Mia Frost',6000) beacon('Bo Crow','SW:0.5,IF:1') SIM.go(1) "
# --- asking ---
s = new(open_=None); check(s, "nothing is joined or said before the player looks", "next(X.joined)==nil and #SIM.sent==0")
s = new(open_="main"); check(s, "nor on the first page", "not X.joined.MuberNet and not X.joined.HitchhikerRides and SIM.find('Portals')"); shot(s, "40-home")
s = new(); s.do("SIM.go(6)"); check(s, "the page joins both networks", "X.joined.MuberNet and X.joined.HitchhikerRides and S.Linked('hh') and S.Linked('mu')")
check(s, "and asks each once who is there", "lastH('Q')[2]=='5~Q~0' and lastM('Q')[2]=='Q~3~A' and H('Q')==1 and M('Q')==1"); shot(s, "41-nobody")
s.do(MAGES); check(s, "both networks' mages in one list, the cheapest first", "#S.GatesTo(1)==2 and S.GatesTo(1)[1].name=='Bo Crow' and S.GatesTo(1)[2].name=='Mia Frost'"); shot(s, "42-list")
s.do("duty('Cheap Mage',10) SIM.go(.1)"); check(s, "Hitchhiker's floor of 30 silver holds", "S.gates['hhcheap mage'].prices[1]==3000")
s.do("duty('Orc Mage',4000,'def',0,'H') beacon('Troll Mage','ORG:1','Orgrimmar','H') SIM.go(.1)"); check(s, "the other side's mages aren't listed", "not S.gates['hhorc mage'] and not S.gates['mutroll mage']")
s.do("duty('Bo Crow',9000) SIM.go(.1)"); check(s, "somebody on both networks is there once, at the lower price", "(function() local n=0 for _,g in ipairs(S.GatesTo(1)) do if g.key=='bo crow' then n=n+1 assert(g.prices[1]==5000) end end return n end)()==1")
s.do("hh('H~0~~A~60~0~0~0~0~0~~00~0~0~0~0~~0','Mia Frost','CHANNEL') mu('X~3~A~OFF','Bo Crow','CHANNEL') SIM.go(.1)"); check(s, "off duty: gone from the list", "not S.gates['hhmia frost'] and not S.gates['mubo crow']")
s.do("for _,t in ipairs({'','5','R~5','H~0','H~0~P','O~~~','~~~~','S~x~nonsense','R~abc~P~x~A','H~0~P~A~x~y~z~9999999999999'}) do hh(t,'Bad Man','CHANNEL') hh(t,'Bad Man') mu(t,'Bad Man') end for _,t in ipairs({'D','D~3','D~3~A','D~3~A~~~~SW:..','D~3~A~~~~SW:','R~3','A~3~XX','N~3','D~2~A~1~1~x~SW:1'}) do mu(t,'Bad Man','CHANNEL') mu(t,'Bad Man') end SIM.go(1)"); check(s, "broken messages do nothing", "not S.gates['mubad man'] and not S.gates['hhbad man']")
s = new(); s.do("SIM.go(6)" + MAGES + "SIM.go(160)"); check(s, "a mage gone quiet leaves the list: Muber's after 150 s", "#S.GatesTo(1)==1"); s.do("SIM.go(150)"); check(s, "Hitchhiker's after 300 s", "#S.GatesTo(1)==0")
check(s, "looking on asks again, seldom", "H('Q')==3 or H('Q')==4"); s.do("A:Back() SIM.go(125)"); check(s, "both channels are left when nobody needs them", "not X.joined.MuberNet and not X.joined.HitchhikerRides")
# one picked mage at Hitchhiker
s = new(); s.do("SIM.go(6)" + MAGES + "SIM.press('Mia Frost') SIM.go(.5)"); check(s, "a press says what happens", "SIM.find('Portal to Stormwind') and SIM.find(\"Mia Frost will come and open it for 60s. They'll see which place you're in. OK?\")"); shot(s, "43-ask")
s.do("SIM.press('OK') SIM.go(.5) id=S.gate.id"); check(s, "asking one: only that one hears it", "lastH('R')[3]=='WHISPER' and lastH('R')[4]:find('Mia') and M('R')==0")
check(s, "as Hitchhiker reads it, with the place in words only", "lastH('R')[2]=='5~R~'..id..'~P~6000~A~60~0~0~0~Theramore Isle, Dustwallow Marsh~1453~500~500~Stormwind'"); shot(s, "44-asking")
s.do("hh('O~'..id..'~A~60~240~1413~500~500~Ratchet','Zed Zed') SIM.go(.5)"); check(s, "an offer from somebody else is turned down", "S.gate.stage=='asking' and lastH('D')[4]:find('Zed')")
s.do("hh('O~'..id..'~A~60~240~1413~500~500~Ratchet','Mia Frost') SIM.go(.5)"); check(s, "their offer is taken", "S.gate.stage=='coming' and lastH('A')[2]=='5~A~'..id..'~6000' and H('G')==0"); shot(s, "45-coming")
s.do("hh('S~'..id..'~arrived','Mia Frost') SIM.go(.5)"); check(s, "here", "S.gate.stage=='here'"); s.do("hh('S~'..id..'~riding','Zed Zed') SIM.go(.5)"); check(s, "a stranger can't say it's open", "S.gate.stage=='here'")
s.do("hh('S~'..id..'~riding','Mia Frost') SIM.go(.5)"); check(s, "open: pay first", "S.gate.stage=='open' and SIM.find('The portal is open. Pay, then step through.') and SIM.find('Pay 60s') and P.live.left=='Time to pay'"); shot(s, "46-open")
s.do("X.gave=6000 trade('Mia Frost') SIM.go(.5)"); check(s, "paid", "S.gate.paid==6000"); s.do("X.map=1453 SIM.go(1.5)"); check(s, "through: the mage hears it", "S.gate.over and S.gate.good and lastH('L')[2]=='5~L~'..id"); shot(s, "47-there")
# one picked mage at Muber
s = new(); s.do("SIM.go(6)" + MAGES + "SIM.press('Bo Crow') SIM.go(.5) SIM.press('OK') SIM.go(.5)"); check(s, "asking one at Muber", "lastM('R')[2]=='R~3~SW~0.5~A' and lastM('R')[3]=='WHISPER' and H('R')==0")
s.do("mu('A~3~SW','Zed Zed') SIM.go(.2)"); check(s, "a yes from a stranger is none", "S.gate.stage=='asking'"); s.do("mu('A~3~SW','Bo Crow') SIM.go(.5)"); check(s, "yes: go to them", "S.gate.stage=='coming' and S.gate.place=='Ironforge' and SIM.find('Bo Crow said yes. A group invite is coming.') and P.live.left=='Invite incoming'"); shot(s, "48-muber")
s.do("mu('E~3~SW','Bo Crow') SIM.go(.5)"); check(s, "done", "S.gate.over and S.gate.good")
s = new(); s.do("SIM.go(6)" + MAGES + "S.AskGate(1,5000,S.GatesTo(1)[1]) SIM.go(1) mu('N~3~SW~Busy','Bo Crow') SIM.go(.5)"); check(s, "no", "S.gate.over and not S.gate.good")
s = new(); s.do("SIM.go(6)" + MAGES + "S.AskGate(1,5000,S.GatesTo(1)[1]) SIM.go(63)"); check(s, "no answer: taken back after a minute", "S.gate.over and lastM('C')[2]=='C~3~SW'")
s = new("InitiateTrade=function(u) X.asked=u end "); s.do("SIM.go(6)" + MAGES + "S.AskGate(1,5000,S.GatesTo(1)[1]) SIM.go(1) mu('A~3~SW','Bo Crow') SIM.go(.5) group('Bo Crow') SIM.go(.5)"); check(s, "in their group: where to go, and Pay", "SIM.find('Go to Bo Crow in Ironforge. They open the portal there.') and P.live.left=='Go to the mage' and not SIM.find('Pay 50s')"); s.do("X.near['Bo Crow']=true SIM.go(1.5)"); check(s, "at the mage: Pay", "SIM.find('Pay 50s')"); s.do("SIM.press('Pay 50s') X.gave=2000 trade('Bo Crow') SIM.fire('TRADE_CLOSED') SIM.go(.5)"); check(s, "half of it: the rest", "X.asked=='party1' and SIM.find('Pay 30s')")
s = new(); s.do("SIM.go(6)" + MAGES + "S.AskGate(1,6000,S.GatesTo(1)[2]) SIM.go(.5) id=S.gate.id P.Phone.Hide() SIM.go(1) hh('O~'..id..'~A~60~240~1413~500~500~Ratchet','Mia Frost') SIM.go(.5)"); check(s, "with the phone away: on the way", "#P.notes==1 and P.notes[1].title=='Mia Frost is on the way'"); s.do("hh('S~'..id..'~arrived','Mia Frost') SIM.go(.5) hh('S~'..id..'~riding','Mia Frost') SIM.go(.5)"); check(s, "and here, once", "#P.notes==2 and P.notes[1].title=='Mia Frost is here'")
# everybody
ALL = "SIM.go(6)" + MAGES + "beacon('Dear Mage','SW:3') beacon('Cy Low','SW:0.55') SIM.go(.5) S.AskGate(1,6000) SIM.go(.5) id=S.gate.id "
s = new(); s.do(ALL); check(s, "all: Hitchhiker's hear it, and one at a time at Muber, the cheapest first", "lastH('R')[3]=='CHANNEL' and M('R')==1 and lastM('R')[4]:find('Bo Crow')")
s.do("mu('N~3~SW~Busy','Bo Crow') SIM.go(.5)"); check(s, "a no: the next one", "M('R')==2 and lastM('R')[4]:find('Cy Low') and lastM('R')[2]=='R~3~SW~0.55~A'")
s.do("hh('O~'..id..'~A~60~60~0~0~0~x','Mia Frost') SIM.go(.5)"); check(s, "one yes ends it everywhere else", "S.gate.stage=='coming' and lastM('C')[4]:find('Cy Low') and lastH('G')[2]=='5~G~'..id..'~taken' and lastH('G')[3]=='CHANNEL'")
s.do("mu('A~3~SW','Cy Low') SIM.go(.5)"); check(s, "a yes that crossed changes nothing, and the player hears of it", "S.gate.name=='Mia Frost' and S.gate.late"); s.do("hh('O~'..id..'~A~60~60~0~0~0~x','Late Mage') SIM.go(.5)"); check(s, "a second offer is turned down", "lastH('D')[4]:find('Late Mage')")
s = new(); s.do(ALL + "mu('A~3~SW','Bo Crow') SIM.go(.5)"); check(s, "the other way round", "S.gate.net=='mu' and S.gate.fare==5000 and lastH('G')[2]:find('taken')"); s.do("hh('O~'..id..'~A~60~60~0~0~0~x','Mia Frost') SIM.go(.5)"); check(s, "and Hitchhiker's mage gets a no", "S.gate.net=='mu' and lastH('D')[4]:find('Mia') and H('A')==0")
s = new(); s.do(ALL + "SIM.go(42)"); check(s, "no answer at Muber: taken back, then the next", "M('R')==2 and M('C')==1"); s.do("SIM.go(45)"); check(s, "the request again, seldom; nobody dearer is asked", "H('R')==2 and M('R')==2 and M('C')==2")
s.do("SIM.go(220)"); check(s, "five minutes, then it's over", "S.gate.over and lastH('G')[2]:find('expired')")
s = new(); s.do(ALL + "hh('O~'..id..'~A~60~60~0~0~0~x','Mia Frost') SIM.go(.5) hh('X~'..id..'~busy','Mia Frost') SIM.go(2)"); check(s, "a mage who gave up on us: on with looking", "S.gate.stage=='asking' and H('R')==2")
s = new(); s.do(ALL + "S.CancelGate() SIM.go(.5)"); check(s, "cancel tells both", "S.gate.over and lastH('G')[2]:find('cancelled') and M('C')==1"); s.do("SIM.go(60)"); check(s, "and nothing more goes out", "H('R')==1 and M('R')==1")
s = new(); s.do(ALL + "hh('O~'..id..'~A~60~60~0~0~0~x','Mia Frost') SIM.go(1)"); s2 = s.reload(); s2.do("SIM.go(20)"); check(s2, "a /reload keeps it", "S.gate and S.gate.stage=='coming' and S.gate.name=='Mia Frost'")
s = new(); s.do("SIM.go(6) SIM.press('Ask all mages') SIM.go(1)"); shot(s, "49-all"); s.do("SIM.press('Ask') SIM.go(1)"); check(s, "the page for all", "A:CurrentScreen()=='portals' and S.gate.fare==5000 and lastH('R')[2]:find('~P~5000~')")
s = new("X.loaded.Muber=true "); s.do("SIM.go(6) S.AskGate(1,1000) SIM.go(1)"); check(s, "Muber itself turned on: we leave that network to it", "not X.joined.MuberNet and X.joined.HitchhikerRides and M()==0"); check(s, "and less than 30 silver is refused then", "not S.GateOn()")
s = new("X.loaded.Muber=true X.loaded.Hitchhiker=true "); s.do("SIM.go(6)"); check(s, "both on: the page says to use them", "not X.joined.MuberNet and not X.joined.HitchhikerRides and SIM.find(S.WhyNoGate(1,0))"); shot(s, "50-both-on")
s = new("X.loaded.Wuber=true ", "main"); check(s, "with Wuber on, portals still work, and only those", "SIM.find('Portals') and not SIM.find('Summons')"); shot(s, "51-wuber-on"); s.do("SIM.press('Portals') SIM.go(6)" + MAGES); check(s, "really", "#S.GatesTo(1)==2 and #out()==0")
s = new("SIM.faction='Horde' "); s.do("SIM.go(6) beacon('Troll Mage','ORG:1','Orgrimmar','H') SIM.go(.5)"); check(s, "the Horde has its own cities", "#S.GatesTo(4)==1 and lastM('Q')[2]=='Q~3~H'"); shot(s, "52-horde")
s = new("X.shut.HitchhikerRides=true "); s.do("SIM.go(12)"); check(s, "a channel that is shut: the next name", "X.joined.HitchhikerRides2 and S.Linked('hh')")
s = new("X.others=17 "); s.do("SIM.go(10)"); check(s, "no room for more channels: none is joined", "not X.joined.MuberNet and not X.joined.HitchhikerRides")
s = new("X.mute=true "); s.do("SIM.go(14)"); check(s, "a mute channel: whispered to those in it, and the player's pick is put back", "S.links.hh.mute and #sent('Hitchhiker','Q','WHISPER')==2 and X.picked:sub(-1)=='3'")
s.do("n=#sent('Hitchhiker','R','CHANNEL') S.AskGate(1,6000) SIM.go(3)"); check(s, "requests too", "#sent('Hitchhiker','R','WHISPER')==2 and #sent('Hitchhiker','R','CHANNEL')==n")
s = new(); s.do("SIM.go(6)" + MAGES + "S.AskGate(1,6000,S.gates['hhmia frost']) SIM.go(.5) X.filters.CHAT_MSG_SYSTEM(nil,nil,\"No player named 'Mia Frost-CAMWOWEU4Realm7' is currently playing.\") SIM.go(.5)"); check(s, "offline: said at once", "S.gate.over and not S.gates['hhmia frost']")
# --- opening ---
W = "X.class='MAGE' X.bags[17032]=5 X.spells[10059]=true X.spells[11416]=true "
s = new("X.class='MAGE' X.bags[17032]=5 ", "gate"); s.do("SIM.go(6) S.StartOpening() SIM.go(1)"); check(s, "no portal spell, no offer", "not S.opening")
s = new(W, "gate"); s.do("SIM.go(6)"); check(s, "mages have a page for it, and looking at it joins nothing", "not X.joined.MuberNet and not X.joined.HitchhikerRides and #A.tabs==3 and SIM.find('5 in your bags')"); shot(s, "53-mage")
ON = "S.StartOpening() SIM.go(8) "
s.do(ON); check(s, "on: said on both, with what they know", "lastM('D')[2]=='D~3~A~0~1~Dustwallow Marsh~SW:0.5,IF:0.5' and lastH('H')[2]=='5~H~0~P~A~60~0~0~5000~0~0~ab~00~0~1413~623~371~Theramore Isle, Dustwallow Marsh~0'")
s.do("SIM.go(119)"); check(s, "again every minute or two", "M('D')==2 or M('D')==3"); s.do("n=M('D') m=H('H') mu('Q~3~A','Ana Bell','CHANNEL') hh('Q~0','Ana Bell','CHANNEL') hh('Q~0','Ana Bell','CHANNEL') SIM.go(4)"); check(s, "who asks gets a whisper", "#sent('MUBER','D','WHISPER')==1 and #sent('Hitchhiker','H','WHISPER')==1")
s.do("hh('R~abcd1234~P~4000~A~30~0~0~0~Ratchet~1453~500~500~Stormwind','Low Bid','CHANNEL') hh('R~abcd1235~P~9000~A~30~0~0~0~Ratchet~1457~500~500~Darnassus','Far Off','CHANNEL') hh('R~abcd1236~C~9000~A~30~0~0~0~Ratchet~1453~500~500~Stormwind','Car Man','CHANNEL') SIM.go(1)"); check(s, "too low, a city we don't know, a ride: not shown", "#S.calls==0")
RIDER = "hh('R~abcd1234~P~6000~A~30~0~0~0~Ratchet, The Barrens~1453~500~500~Stormwind','Ana Bell','CHANNEL') SIM.go(.5) "
s.do(RIDER); check(s, "a request waits for the player", "#S.calls==1 and H('O')==0 and A.badge==1"); shot(s, "54-request")
check(s, "asked on a card", "SIM.find('Ana Bell wants a portal to Stormwind. You go to them at Ratchet, The Barrens. You get 60s. Accept?')"); s.do("SIM.press('Accept') SIM.go(.5)"); check(s, "accept: an offer", "lastH('O')[2]:find('^5~O~abcd1234~A~60~~1413~623~371~') and #X.invites==0")
s.do("hh('A~abcd1234~6000','Ana Bell') SIM.go(.5)"); check(s, "taken: the invite", "S.calls[1].stage=='coming' and X.invites[1]=='Ana Bell-CAMWOWEU4Realm7'"); shot(s, "56-taken")
s.do("group('Ana Bell') SIM.fire('UNIT_SPELLCAST_SUCCEEDED','player','x',11416) SIM.go(.5)"); check(s, "another portal isn't theirs", "S.calls[1].stage=='coming'"); s.do("SIM.fire('UNIT_SPELLCAST_SUCCEEDED','player','x',10059) SIM.go(.5)"); check(s, "the portal stands, and they hear it", "S.calls[1].stage=='open' and lastH('S')[2]=='5~S~abcd1234~riding'")
s.do("X.got=6000 X.gave=0 trade('Ana Bell') hh('L~abcd1234','Ana Bell') SIM.go(.5)"); check(s, "through and paid: done", "#S.calls==0")
s.do("mu('R~3~SW~0.5~A','Rob Roy') SIM.go(.5)"); check(s, "a request from Muber", "#S.calls==1 and S.calls[1].fare==5000"); s.do("mu('R~3~SW~0.5~A','Rob Roy') SIM.go(.5)"); check(s, "the same again is the same", "#S.calls==1"); s.do("S.AcceptCall(S.calls[1]) SIM.go(.5)"); check(s, "yes, and the invite at once", "lastM('A')[2]=='A~3~SW' and #X.invites==2"); s.do("S.CallOpen(S.calls[1]) S.CallDone(S.calls[1]) SIM.go(.5)"); check(s, "done", "lastM('E')[2]=='E~3~SW' and #S.calls==0")
s.do("mu('R~3~IF~0.2~A','Rob Roy') SIM.go(.5)"); check(s, "less than the price at Muber: no", "lastM('N')[2]=='N~3~IF~Other' and #S.calls==0"); s.do("mu('R~3~IF~0.5~A','Rob Roy') SIM.go(.5) mu('C~3~IF','Rob Roy') SIM.go(.5)"); check(s, "taken back", "#S.calls==0")
s.do(RIDER.replace("abcd1234", "zzzz1111") + "S.DropCall(S.calls[1]) SIM.go(.5) " + RIDER.replace("abcd1234", "zzzz1111")); check(s, "declined stays declined, and is said to nobody", "#S.calls==0 and H('X')==0")
s.do(RIDER.replace("abcd1234", "zzzz2222") + "hh('G~zzzz2222~taken','Ana Bell','CHANNEL') SIM.go(.5)"); check(s, "taken by another mage: gone", "#S.calls==0")
s.do("X.bags[17032]=0 SIM.go(12)"); check(s, "no runes: paused, and said once", "S.opening and lastM()[2]=='X~3~A~OFF' and lastH('H')[2]:find('^5~H~0~~A')"); shot(s, "57-no-runes"); s.do("n=M('X') SIM.go(130)"); check(s, "only once", "M('X')==n")
s.do("X.bags[17032]=2 SIM.go(12)"); check(s, "back with runes", "lastM()[2]:find('^D~')"); s.do("S.StopOpening() SIM.go(1)"); check(s, "off: said on both", "lastM()[2]=='X~3~A~OFF' and lastH('H')[2]:find('^5~H~0~~A')"); s.do("SIM.go(130)"); check(s, "and the channels are left", "not X.joined.MuberNet and not X.joined.HitchhikerRides")
s = new(W, "gate"); s.do(ON + "mu('R~3~SW~0.5~A','Rob Roy') SIM.go(.5) S.AcceptCall(S.calls[1]) SIM.go(1)"); s2 = s.reload(); check(s2, "a /reload keeps offer and requests", "S.opening and #S.calls==1"); s2.extra = s.extra; s3 = s2.reload(login=True); check(s3, "a new login doesn't offer by itself", "not S.opening")
s = new(W, "gate"); s.do(ON + "P.SetEnabled(A,false) SIM.go(3)"); check(s, "switched off: goodbye, and both channels left", "not X.joined.MuberNet and lastM()[2]=='X~3~A~OFF'")
# two of us: what one says, the other understands
s = new(W, "gate"); s.do("SIM.go(6) S.SetGatePrice(30000) S.StartOpening() SIM.go(8) hhm=lastH('H')[2]:sub(3) mum=lastM('D')[2]")
s2 = new(); s2.do(f"SIM.go(6) hh([[{s.lua.eval('hhm')}]],'Our Mage','CHANNEL') mu([[{s.lua.eval('mum')}]],'Our Mage','CHANNEL') SIM.go(.5)"); check(s2, "our own mages and riders find each other", "#S.GatesTo(1)==1 and S.GatesTo(1)[1].prices[1]==30000 and #S.GatesTo(3)==0")
s2.do("S.AskGate(1,30000,S.GatesTo(1)[1]) SIM.go(.5)"); s.do(f"hh([[{s2.lua.eval('lastH([[R]])[2]:sub(3)')}]],'Our Rider') SIM.go(.5)"); check(s, "and ask each other", "#S.calls==1 and S.calls[1].fare==30000")
print(done[0], "checks")
