-- Two isolated WoW clients with a group-message bus and a controllable clock.
local clients, traffic, clock, multipart = {}, {}, 100, 0
local dropGuildFor
local groups, guilds = {Ana={"Ana","Ben"},Ben={"Ana","Ben"}}, {}
local ranks={Dia=2,Cy=0}
local function client(name,saved)
    local env = setmetatable({}, {__index=_G})
    env._G = env
    local ns, frame, receiver = {}, nil, nil
    local function unitName(unit)
        if unit=="player" then return name end
        local group=groups[name] or {}
        local index=0
        for _,member in ipairs(group) do
            if member~=name then index=index+1; if unit=="party"..index then return member end end
        end
    end
    env.UnitFullName = function(unit) return unitName(unit), "Realm" end
    env.UnitIsGroupLeader = function(unit) return groups[name] and unitName(unit)==groups[name][1] end
    env.GetNormalizedRealmName = function() return "Realm" end
    env.GetNumGroupMembers = function() return #(groups[name] or {}) end
    env.IsInRaid = function() return false end
    env.IsInGroup = function() return groups[name]~=nil end
    env.UnitIsConnected = function() return true end
    env.UnitPosition = function() return 4,5,6,409 end
    env.UnitInRaid = function() return false end
    env.GetGuildInfo = function() return guilds[name] or "Guild","Rank",ranks[name] or 4 end
    env.C_GuildInfo={GuildControlGetRankFlags=function(order) return {[4]=order==3} end}
    local roster={"OfflineCrafter","Dia","Ben","Cy"}
    env.GetNumGuildMembers=function() return #roster end
    env.GetGuildRosterInfo=function(i) return roster[i].."-Realm","Rank",ranks[roster[i]] or 4 end
    env.ForeverRaidDiceDB=saved
    env.time = function() return clock end
    env.GetTime = env.time
    env.DEFAULT_CHAT_FRAME = {AddMessage=function() end}
    env.SlashCmdList = {}
    env.CreateFrame = function(_,label)
        local f={RegisterEvent=function() end,UnregisterAllEvents=function() end,
            SetScript=function(self,k,v) self[k]=v end}
        if label=="AceComm30Frame" then receiver=f else frame=f end
        return f
    end
    env.C_ChatInfo={RegisterAddonMessagePrefix=function() end}
    env.Ambiguate=function(sender) return sender end
    env.securecallfunction=function(fn,...) return fn(...) end
    env.ChatThrottleLib={SendAddonMessage=function(_,priority,prefix,bytes,channel,to)
        assert(#bytes<=255)
        if bytes:byte()==1 then multipart=multipart+1 end
        traffic[#traffic+1]={name.."-Realm",prefix,bytes,channel,to}
    end}
    local function loadLua(file)
        setfenv(assert(loadfile("ForeverRaidDice/"..file)),env)("ForeverRaidDice",ns)
    end
    loadLua("Libs/LibStub.lua")
    loadLua("Libs/CallbackHandler-1.0.lua")
    loadLua("Libs/AceSerializer-3.0.lua")
    loadLua("Libs/AceComm-3.0.lua")
    loadLua("Rules.lua")
    loadLua("GuildBank.lua")
    loadLua("RaidDice.lua")
    loadLua("SoloPractice.lua")
    loadLua("PartyLoot.lua")
    loadLua("Raid.lua")
    clients[name.."-Realm"]={ns=ns,frame=frame,env=env,receiver=receiver}
    frame:OnEvent("PLAYER_LOGIN")
    return ns, frame
end
local function pump()
    for _=1,8 do
        clock=clock+0.3
        for _,c in pairs(clients) do if c.frame.OnUpdate then c.frame:OnUpdate(0.3) end end
        local pending=traffic
        traffic={}
        for _,m in ipairs(pending) do
            for full,c in pairs(clients) do
                local source=m[1]:match("^[^-]+")
                local target=full:match("^[^-]+")
                local routed=m[4]=="GUILD" and guilds[source]==guilds[target] or
                    m[4]=="PARTY" and groups[source] and groups[target] and groups[source][1]==groups[target][1]
                if routed and not (m[4]=="GUILD" and target==dropGuildFor) and (not m[5] or m[5]==full) then
                    c.receiver:OnEvent("CHAT_MSG_ADDON",m[2],m[3],m[4],m[1])
                end
            end
        end
    end
end
local host, event = client("Ana")
local guest = client("Ben")
local item="|cffa335ee|Hitem:17078:0:0:0|h[Sapphiron Drape]|h|r"
assert(not guest.startTest(item))
assert(host.startTest(item))
pump()
assert(guest.practice.round.item==item and guest.practice.wallet[guest.me]==10)
assert(guest.submitTest(3))
traffic[#traffic+1]=traffic[#traffic]
pump()
local previousBest=guest.practice.round.players[guest.me].best
assert(guest.practice.wallet[guest.me]==7 and guest.submitTest(2))
pump()
assert(guest.practice.round.players[guest.me].best>=previousBest and host.practice.wallet[guest.me]==5)
guest=client("Ben")
pump()
assert(#guest.practice.round.players[guest.me].rolls==2)
assert(host.submitTest(0) and host.finishTest())
pump()
assert(guest.practice.round.winner==guest.me and guest.practice.round.players[host.me].passed)
assert(not host.view and not guest.view and #guest.guildHistory()==0 and guest.guildFunds==0)
guest.leaveTest()
clock=clock+20
pump()
assert(not guest.practice,"a dismissed test stays dismissed")
assert(host.startTest("Second practice item"))
pump()
assert(guest.practice.round.item=="Second practice item")
host.leaveTest()
pump()
assert(not guest.practice)
local solo=client("Solo")
assert(solo.startTest("An arbitrary green item") and solo.submitTest(10) and solo.finishTest())
assert(solo.practice.round.winner==solo.me and solo.guildFunds==0)
solo.leaveTest()
assert(solo.startTest(item))
assert(solo.addSimRaider,"solo tests need an action to add a simulated raider")
assert(solo.addSimRaider(39) and solo.practice.simCount==39,"one selection fills the other 39 raid slots")
for _,bad in ipairs({0,-1,1.5,41,""}) do
    assert(not solo.addSimRaider(bad) and solo.practice.simCount==39,"invalid batch must leave the roster alone")
end
assert(solo.addSimRaider())
local simCount,highest=0,0
for name,player in pairs(solo.practice.round.players) do
    if name~=solo.me then
        simCount=simCount+1
        local first,reroll=unpack(player.rolls)
        assert(player.turn==2 and #first>=1 and #reroll>=1)
        assert(solo.practice.wallet[name]==10-#first-#reroll)
        local best=0
        for _,batch in ipairs(player.rolls) do
            for _,die in ipairs(batch) do assert(die>=1 and die<=100); best=math.max(best,die) end
        end
        assert(player.best==best)
        highest=math.max(highest,best)
    end
end
assert(simCount==40 and solo.practice.round.item==item and solo.practice.wallet[solo.me]==10)
assert(solo.finishTest() and solo.practice.round.players[solo.practice.round.winner].best==highest)
assert(not solo.addSimRaider() and solo.guildFunds==0 and #solo.guildHistory()==0)
assert(solo.startTest("Fresh solo test") and next(solo.practice.round.players)==solo.me and not next(solo.practice.round.players,solo.me))
solo.leaveTest()
assert(not solo.addSimRaider())
assert(solo.startSoloBank,"solo mode needs a start-bank action outside a raid")
local before=#traffic
assert(solo.startSoloBank(409))
assert(solo.practice.raidName=="Molten Core" and not solo.practice.round)
assert(solo.addSimRaider(2) and solo.creditTestBoss("Garr"))
assert(not solo.creditTestBoss("Garr"))
local ledger=solo.testLedger
local sim="Sim Raider 01"
assert(ledger.guildDirectory()[sim]==11 and solo.practice.wallet[solo.me]==11)
assert(solo.openTestDrop("Fire ring") and solo.submitTest(2) and solo.submitTest(1))
assert(solo.finishTest())
local firstRound=solo.practice.round
local balance=ledger.guildDirectory()[sim]
assert(balance==solo.practice.wallet[sim] and balance<11)
assert(ledger.adjustDice(sim,3,"Standby",ledger.guildScope,409))
assert(solo.openTestDrop("Second fire ring") and solo.finishTest())
local kinds={}
for _,e in ipairs(ledger.guildHistory()) do
    kinds[e.kind]=true
    if e.label=="Fire ring" then assert(ledger.dropResult(e)==firstRound) end
end
assert(kinds.boss and kinds.roll and kinds.reroll and kinds.adjust and kinds.result)
assert(#traffic==before and #solo.guildHistory()==0 and solo.guildFunds==0 and not next(solo.knownRaids()))
solo.leaveTest()
assert(solo.startTest("Dragon ring",469))
assert(solo.practice.raidName=="Blackwing Lair" and solo.practice.wallet[solo.me]==10)
assert(not ledger.guildDirectory()[sim])
solo.leaveTest()
assert(not host.startSoloBank(409) and not host.startTest("Spoofed raid",469))
print("PASS anywhere raid selection, practice boss credits, roster carryover, ledger adjustments and archived drops; no guild or network writes")
clients["Solo-Realm"]=nil
print("PASS linked group test, solo test, duplicate selection, reroll, reconnect, winner and guild bank isolation")
assert(host.start())
assert(host.startTest("Replaced by live loot"))
assert(not host.addSimRaider(),"shared tests must use the real roster")
pump()
event:OnEvent("ENCOUNTER_END",1,"Boss One",1,2,1)
event:OnEvent("BOSS_KILL",1,"Boss One")
event:OnEvent("ENCOUNTER_END",2,"Boss Two",1,2,1)
event:OnEvent("ENCOUNTER_END",3,"Wipe",1,2,0)
assert(host.open("Sample drop"))
assert(not host.startTest("Interrupted test"))
pump()
local who="Ben-Realm"
assert(guest.view.wallet[who]==2 and guest.view.round.item=="Sample drop")
assert(not host.practice and not guest.practice,"opening a live drop ends practice")
assert(guest.submit(1))
-- Duplicate delivery must never spend a second die.
traffic[#traffic+1]=traffic[#traffic]
pump()
assert(guest.view.wallet[who]==1)
local first=guest.view.round.players[who].best
assert(guest.submit(1))
pump()
assert(guest.view.round.players[who].best>=first and guest.view.wallet[who]==0)
local expectedRolls=guest.view.round.players[who].rolls
local openEntry=guest.guildActivity(who)[1]
assert(openEntry.dropStream and openEntry.dropSeq and guest.dropResult(openEntry).players[who].best>=first)
assert(host.finish())
pump()
assert(guest.view.round.winner==who and guest.view.round.closed)
assert(host.open("Second drop"))
pump()
assert(guest.view.wallet["Ana-Realm"]==2 and guest.view.round.id==2)
-- A reconnecting spectator receives the bank and the full current roll history.
local rejoined=client("Ben")
pump()
assert(rejoined.view.round.item=="Second drop" and rejoined.view.wallet[who]==0)
-- A leader reload must keep the paid history and carryover in SavedVariables.
local saved=clients["Ana-Realm"].env.ForeverRaidDiceDB
local resumed, freshEvent=client("Ana",saved)
assert(resumed.start())
assert(resumed.view.round.id==2 and resumed.view.wallet["Ana-Realm"]==2)
freshEvent:OnEvent("ENCOUNTER_END",9,"Renamed encounter",1,2,1)
freshEvent:OnEvent("BOSS_KILL",9,"Localized alias")
pump()
assert(rejoined.view.wallet[who]==1,"two names for one event must award once")
assert(multipart>0,"exercise real multipart addon messages")
print("PASS two clients, multipart messages, boss events, duplicate spends, rerolls, winner, reconnect and reload")

-- A guildmate outside the raid gets a replica, then becomes the only seed.
local observer=client("Cy")
for i=1,4 do pump() end
local function checkFirstRaid(viewer)
    local entries,opening=viewer.guildActivity(who)
    assert(#entries==5 and opening==0,"five distinct, fully described changes")
    local totals={}
    for _,e in ipairs(entries) do totals[e.kind.."/"..e.label]=(totals[e.kind.."/"..e.label] or 0)+e.amount end
    assert(totals["boss/Boss One"]==1 and totals["boss/Boss Two"]==1 and totals["boss/Renamed encounter"]==1)
    assert(totals["roll/Sample drop"]==-1 and totals["reroll/Sample drop"]==-1)
end
checkFirstRaid(observer)
local firstRaid=observer.guildHistory()
assert(#firstRaid==9 and #observer.guildHistory(nil,nil,true)==0)
assert(#observer.guildHistory(nil,who)==6)
local kinds={}
for _,row in ipairs(firstRaid) do
    assert(row.player and not row.actor)
    kinds[row.kind]=(kinds[row.kind] or 0)+1
    if row.kind=="result" or row.kind=="roll" or row.kind=="reroll" then
        local result=assert(observer.dropResult(row))
        assert(result.closed and result.winner==who and result.players["Ana-Realm"])
        assert(result.players[who].rolls[1][1]==expectedRolls[1][1] and result.players[who].rolls[2][1]==expectedRolls[2][1])
    end
    if row.kind~="result" then assert(row.amount==(row.kind=="boss" and 1 or -1)) end
end
assert(kinds.boss==6 and kinds.roll==1 and kinds.reroll==1)
local replica=clients["Cy-Realm"].env.ForeverRaidDiceDB
clients={}
groups={Dia={"Dia","Ben"},Ben={"Dia","Ben"}}
client("Cy",replica)
local nextHost=client("Dia")
local nextGuest=client("Ben")
assert(nextHost.start())
for i=1,4 do pump() end
assert(nextHost.view.wallet[who]==1,"new host must see Ben's net balance from a non-raiding replica")
checkFirstRaid(nextHost)
assert(nextHost.dropResult(openEntry).winner==who,"results must survive an offline banker and peer reload")
assert(nextHost.open("Guild handoff"))
pump()
dropGuildFor="Ben"
assert(nextGuest.submit(1))
pump()
assert(nextHost.view.wallet[who]==0 and nextGuest.view.wallet[who]==0)
assert(nextGuest.guildFunds==0,"a confirmed spend must reach the player's guild copy through the raid board too")
local newest=nextGuest.guildActivity(who)
assert(#newest==6 and newest[1].label=="Guild handoff" and newest[1].amount==-1)
dropGuildFor=nil
assert(nextHost.finish())
-- Independent raid leaders can award at the same time.
groups.Fay={"Fay","Ana"}; groups.Ana=groups.Fay
local other=client("Fay")
client("Ana",saved)
assert(other.start())
for i=1,4 do pump() end
assert(other.view.wallet["Ana-Realm"]==3)
assert(other.award("Split A"))
assert(nextHost.award("Split B"))
for i=1,4 do pump() end
assert(other.view.wallet["Ana-Realm"]==4 and nextHost.view.wallet[who]==1)
-- A legacy leader with a separate old bank adds their original balance once.
local original={["Eli-Realm/Guild"]={wallet={[who]=6,["Away-Realm"]=9},kills={},serial=0,revision=8}}
client("Eli",original)
for i=1,4 do pump() end
assert(nextHost.view.wallet[who]==7,"import should add one original leader's remaining balance")
client("Eli",original)
for i=1,4 do pump() end
assert(nextHost.view.wallet[who]==7,"relogging must not import the old bank twice")
local _,opening=nextHost.guildActivity(who)
assert(opening==6,"legacy carryover must stay distinct from recorded transactions")
local directory=nextHost.guildDirectory()
assert(directory["Away-Realm"]==9 and directory[who]==7)
assert(directory["OfflineCrafter-Realm"]==0,"show offline guildmates with no prior transactions")
-- Join the second raid with fresh clients from an unrelated guild.
groups.Ivy={"Ivy","Jay"}; groups.Jay=groups.Ivy
guilds.Ivy="Other"; guilds.Jay="Other"
local isolated=client("Ivy")
client("Jay")
assert(isolated.start())
assert(isolated.award("Foreign boss"))
for i=1,4 do pump() end
assert(isolated.guildFunds==1 and nextHost.guildFunds==1)
assert(isolated.view.scope~=nextHost.view.scope)
assert(isolated.view.wallet[who]==nil)
local foreignBook=clients["Ivy-Realm"].env.ForeverRaidDiceDB.guildBooks
assert(foreignBook["Realm/Guild"]==nil)
-- Unguilded characters keep their original local raid bank.
groups.Kit={"Kit","Leo"}; groups.Leo=groups.Kit
local solo=client("Kit")
clients["Kit-Realm"].env.GetGuildInfo=function() return nil end
clients["Kit-Realm"].frame:OnEvent("PLAYER_GUILD_UPDATE")
assert(solo.start() and solo.award("Local boss"))
assert(solo.view.scope==nil and solo.view.wallet["Kit-Realm"]==1)
print("PASS offline founder, non-raiding replica, new leader spends, concurrent raids and legacy migration")

local officer=nextHost
local target="OfflineCrafter-Realm"
local scope=officer.guildScope
assert(officer.canAdjustDice() and not nextGuest.canAdjustDice())
assert(not nextGuest.adjustDice(target,3,"test",scope))
assert(not officer.adjustDice(target,3,"  ",scope))
assert(not officer.adjustDice(target,1.5,"fraction",scope))
assert(not officer.adjustDice(target,-1,"too many",scope))
assert(not officer.adjustDice(target,1,"wrong guild","Realm/Other"))
assert(not officer.adjustDice("Unknown-Realm",1,"wrong player",scope))
assert(officer.adjustDice(target,5,"  Bench credit  ",scope))
pump()
assert(officer.adjustDice(target,-2,"Corrected attendance",scope))
pump()
local function verifyAdjustments(client)
    local rows,gap=client.guildActivity(target)
    assert(client.guildDirectory()[target]==3 and gap==0 and #rows==2)
    assert(rows[1].actor=="Dia-Realm" and rows[1].label=="Corrected attendance" and rows[1].amount==-2)
    assert(rows[2].kind=="adjust" and rows[2].label=="Bench credit" and rows[2].amount==5)
end
verifyAdjustments(nextGuest)
ranks.Dia=4
assert(not officer.adjustDice(target,1,"After demotion",scope))
clients["Dia-Realm"]=nil
local lateReader=client("Mo")
for i=1,6 do pump() end
verifyAdjustments(lateReader)
assert(isolated.guildDirectory()[target]==0)
print("PASS officer permission, required reason, offline recipient, demotion, deductions and read-through-replica audit")
local all=lateReader.guildAdjustments()
assert(#all==2 and all[1].player==target and all[1].amount==-2 and all[1].actor=="Dia-Realm")
assert(#isolated.guildAdjustments()==0 and #solo.guildAdjustments()==0)
local cy=clients["Cy-Realm"].ns
assert(cy.adjustDice(who,2,"Late sign-in",cy.guildScope))
pump()
assert(cy.adjustDice(target,1,"Standby",cy.guildScope))
pump()
assert(#lateReader.guildAdjustments()==4,"new adjustments refresh an already viewed guild log")
assert(#lateReader.guildAdjustments(" dIa ","")==2)
assert(#lateReader.guildAdjustments("","offlineCRAFT")==3)
local both=lateReader.guildAdjustments("cy-r","offLINE")
assert(#both==1 and both[1].label=="Standby" and both[1].at>0)
assert(#lateReader.guildAdjustments("Cy","%")==0)
assert(#lateReader.guildAdjustments("dia","ben")==0)
assert(not lateReader.canAdjustDice(),"ordinary members can read the entire guild history")
print("PASS guild-wide adjustment history, offline relay, combined filters, live updates and guild isolation")
local mixed=lateReader.guildHistory()
assert(#mixed>4 and #lateReader.guildHistory(nil,nil,true)==4)
assert(#lateReader.guildHistory(" dIa ","offline")==2 and #lateReader.guildHistory("cy","ben",true)==1)
local seen={}
for i,row in ipairs(mixed) do
    local key=row.id.."/"..row.seq.."/"..(row.player or "")
    assert(not seen[key] and (i==1 or mixed[i-1].at>=row.at))
    seen[key]=true
end
assert(#solo.guildHistory()==0)
print("PASS mixed guild history, per-player boss awards, distinct initial roll and reroll, officer-only filter")
-- The two copies have the same label, with a different winner on each.
assert(nextHost.open("Sample drop"))
pump()
assert(nextHost.submit(1))
assert(nextHost.finish())
pump()
local copies={}
for _,e in ipairs(lateReader.guildHistory()) do
    if e.kind=="result" and e.label=="Sample drop" then copies[#copies+1]=assert(lateReader.dropResult(e)) end
end
assert(#copies==2 and copies[1].winner=="Dia-Realm" and copies[2].winner==who)
assert(nextHost.open("Passed drop"))
assert(nextHost.submit(0))
assert(nextHost.finish())
pump()
local none=assert(lateReader.dropResult(lateReader.guildHistory()[1]))
assert(not none.winner and none.players["Dia-Realm"].passed and #none.players[who].rolls==0)
print("PASS exact drop drilldown, archived dice, repeated items, offline relay and no-winner result")

local raidID,raidName=409,"Molten Core"
local function instance() return raidName,"raid",1,"Normal",40,nil,nil,raidID end
clients,guilds={},{}
groups={Dia={"Dia","Ben"},Ben={"Dia","Ben"}}
ranks.Dia=0
nextHost,nextGuest,lateReader=client("Dia"),client("Ben"),client("Reader")
assert(nextHost.start() and nextHost.award("Legacy world boss"))
clients["Dia-Realm"].env.GetInstanceInfo=instance
clients[who].env.GetInstanceInfo=instance
assert(nextHost.award("Garr",4501))
assert(nextHost.open("Fire ring"))
pump()
assert(nextHost.view.raidId==409 and nextGuest.view.raidName=="Molten Core","the drop must use its raid wallet")
assert(nextGuest.view.wallet[who]==1 and nextGuest.submit(1))
pump()
assert(nextHost.finish())
raidID,raidName=469,"Blackwing Lair"
assert(nextHost.open("Dragon ring"))
pump()
assert(nextGuest.view.wallet[who]==0 and not nextGuest.submit(1))
assert(nextHost.award("Razorgore",4502))
pump()
assert(nextGuest.view.wallet[who]==1)
assert(nextHost.finish())
raidID,raidName=409,"Molten Core"
assert(nextHost.open("Another fire ring"))
pump()
assert(nextGuest.view.wallet[who]==0)
assert(nextHost.finish())
for i=1,4 do pump() end
local raidHistory=lateReader.guildHistory()
local kindsByRaid={}
for _,e in ipairs(raidHistory) do
    if e.raidId then
        kindsByRaid[e.raidId..e.kind]=true
        if e.kind=="result" then assert(lateReader.dropResult(e).item==e.label) end
    end
end
assert(kindsByRaid["409boss"] and kindsByRaid["409roll"] and kindsByRaid["469boss"])
assert(nextHost.guildDirectory(469)[who]==1 and nextHost.guildDirectory(409)[who]==0)
assert(nextHost.adjustDice(who,2,"Standby in Blackwing Lair",nextHost.guildScope,469))
pump()
assert(lateReader.guildDirectory(469)[who]==3 and lateReader.guildDirectory(409)[who]==0)
assert(nextGuest.guildDirectory(0)[who]==nextGuest.guildFunds)
print("PASS separate raid wallets, tagged credits, scoped spends, raid officer adjustments, replicated history and results")
raidID,raidName=469,"Blackwing Lair"
assert(nextHost.open("Pinned to Blackwing"))
local savedHost=clients["Dia-Realm"].env.ForeverRaidDiceDB
nextHost=client("Dia",savedHost)
clients["Dia-Realm"].env.GetInstanceInfo=instance
raidID,raidName=409,"Molten Core"
assert(nextHost.start() and nextHost.view.raidId==469 and nextHost.view.round.item=="Pinned to Blackwing")
assert(nextHost.award("Geddon",4511))
pump()
assert(nextGuest.view.raidId==469 and nextGuest.view.wallet[who]==3)
assert(nextGuest.submit(2))
pump()
assert(nextHost.finish())
for i=1,4 do pump() end
local seed=clients["Reader-Realm"].env.ForeverRaidDiceDB
clients={}
groups={New={"New","Ben"},Ben={"New","Ben"}}
client("Reader",seed)
local newHost=client("New")
clients["New-Realm"].env.GetInstanceInfo=instance
local newGuest=client("Ben")
assert(newHost.start())
for i=1,8 do pump() end
assert(newHost.guildDirectory(469)[who]==1 and newHost.guildDirectory(409)[who]==1)
assert(newHost.open("New lockout") and newHost.view.wallet[who]==1)
pump()
assert(newGuest.submit(1))
pump()
assert(newHost.view.wallet[who]==0 and newHost.guildDirectory(469)[who]==1)
assert(newHost.guildDirectory(0)[who]==1)
print("PASS raid drop pinned through reload and zoning, late discovery and new leader across lockouts")

clients,guilds,groups={},{},{}
local standby,standbyFrame=client("Waiting")
local banker,bankerFrame=client("Banker")
local changes={}
standby.refresh=function(change) if change then changes[#changes+1]=change end end
groups.Waiting={"Banker","Waiting"}; groups.Banker=groups.Waiting
standbyFrame:OnEvent("GROUP_ROSTER_UPDATE")
assert(changes[#changes]=="waiting","joining a party must surface the idle board")
bankerFrame:OnEvent("GROUP_ROSTER_UPDATE")
standbyFrame:OnEvent("GROUP_ROSTER_UPDATE")
local waitingCount=#changes
standbyFrame:OnEvent("GROUP_ROSTER_UPDATE")
assert(#changes==waitingCount)
assert(banker.start())
pump()
assert(changes[waitingCount+1]=="waiting" and standby.view and not standby.view.round)
local hostEnv=clients["Banker-Realm"].env
local second="|Hitem:321:0|h[Second party drop]|h"
hostEnv.GetNumLootItems=function() return 3 end
hostEnv.LootSlotHasItem=function(i) return i~=1 end
hostEnv.GetLootSlotLink=function(i) if i==2 then return item elseif i==3 then return second end end
hostEnv.GetLootSlotInfo=function() return "icon","item",1,nil,3 end
hostEnv.GetLootThreshold=function() return 2 end
hostEnv.GetLootRollItemLink=function() return item end
bankerFrame:OnEvent("LOOT_READY")
bankerFrame:OnEvent("LOOT_OPENED")
bankerFrame:OnEvent("START_LOOT_ROLL",47)
bankerFrame:OnEvent("LOOT_CLOSED")
assert(#banker.lootQueue==2 and not banker.view.round)
assert(banker.openLoot(banker.lootQueue[1]))
pump()
assert(standby.view.round.item==item and changes[#changes]=="open" and #banker.lootQueue==1)
assert(banker.finish() and banker.openLoot(banker.lootQueue[1]))
pump()
assert(standby.view.round.item==second and #banker.lootQueue==0)
hostEnv.GetLootRollItemLink=function() end
bankerFrame:OnEvent("START_LOOT_ROLL",48)
assert(#banker.lootQueue==0)
hostEnv.GetLootRollItemLink=function() return second end
bankerFrame:OnUpdate(.1)
bankerFrame:OnEvent("START_LOOT_ROLL",49)
bankerFrame:OnEvent("START_LOOT_ROLL",50)
assert(#banker.lootQueue==2,"one roll pairs with the earlier loot slot and both additional copies stay queued")
groups.Banker={"Waiting","Banker"}
groups.Waiting=groups.Banker
bankerFrame:OnEvent("GROUP_ROSTER_UPDATE")
assert(not banker.hosting and #banker.lootQueue==0)
print("PASS party waiting transition, banker discovery, cached loot items, duplicate signals and confirmed party drops")

do
    clients,guilds,groups={},{},{}
    local leader,frame=client("DebugLead")
    local env=clients["DebugLead-Realm"].env
    local messages={}
    env.DEFAULT_CHAT_FRAME.AddMessage=function(_,s) messages[#messages+1]=s end
    local function saw(s)
        assert(table.concat(messages," "):find(s,1,true),"missing debug message: "..s)
    end
    frame:OnEvent("LOOT_READY")
    assert(#messages==0,"loot diagnostics must default to off")
    assert(leader.debugCommand,"the party loot debug toggle must be available")
    leader.debugCommand("on")
    frame:OnEvent("LOOT_OPENED")
    saw("LOOT_OPENED"); saw("outside a party")
    groups.DebugLead={"DebugLead","DebugMember"}; groups.DebugMember=groups.DebugLead
    frame:OnEvent("GROUP_ROSTER_UPDATE")
    frame:OnEvent("LOOT_READY")
    saw("Start bank")
    local member,memberFrame=client("DebugMember")
    local other=clients["DebugMember-Realm"].env
    local memberMessages={}
    other.DEFAULT_CHAT_FRAME.AddMessage=function(_,s) memberMessages[#memberMessages+1]=s end
    member.debugCommand("on")
    memberFrame:OnEvent("LOOT_READY")
    assert(table.concat(memberMessages):find("DebugLead",1,true))
    assert(leader.start())
    env.GetNumLootItems=function() return 3 end
    env.GetLootSlotLink=function(slot) return slot==1 and item or slot==2 and second end
    env.GetLootSlotInfo=function(slot) return nil,nil,nil,nil,slot==2 and 1 or 3 end
    env.GetLootThreshold=function() return 2 end
    env.GetLootRollItemLink=function(id) if id==7 then return item end end
    frame:OnEvent("LOOT_READY")
    frame:OnEvent("LOOT_OPENED")
    frame:OnEvent("START_LOOT_ROLL",7)
    frame:OnEvent("START_LOOT_ROLL",8)
    clock=clock+3; frame:OnUpdate(3)
    frame:OnEvent("LOOT_CLOSED")
    saw("Queued"); saw("quality 1 below threshold 2"); saw("already seen")
    saw("matched"); saw("Slot 3"); saw("timed out"); saw("roll 8"); saw("LOOT_CLOSED")
    assert(#leader.lootQueue==1)
    assert(leader.openLoot(leader.lootQueue[1]))
    pump()
    assert(member.view.round.item==item and table.concat(memberMessages):find(item,1,true))
    messages={}
    env.GetNumLootItems=function() return 1 end
    env.GetLootSlotLink=function() end
    frame:OnEvent("LOOT_READY")
    env.GetLootSlotLink=function() return second end
    env.GetLootSlotInfo=function() return nil,nil,nil,nil,0 end
    clock=clock+.2; frame:OnUpdate(.2)
    saw("quality 0 below threshold 2")
    env.GetLootSlotLink=function() end
    frame:OnEvent("LOOT_READY")
    env.GetLootSlotLink=function() return second end
    frame:OnEvent("LOOT_OPENED"); frame:OnEvent("LOOT_CLOSED")
    assert(not table.concat(messages):find("closed before",1,true),"resolved slots must clear pending retries")
    local saved=env.ForeverRaidDiceDB
    leader,frame=client("DebugLead",saved)
    env=clients["DebugLead-Realm"].env
    env.DEFAULT_CHAT_FRAME.AddMessage=function(_,s) messages[#messages+1]=s end
    messages={}
    frame:OnEvent("LOOT_READY"); saw("LOOT_READY")
    leader.debugCommand("")
    messages={}
    frame:OnEvent("LOOT_READY")
    assert(#messages==0,"disabling debug must silence later events")
end
print("PASS local loot debug toggle, persistence, role gates, slot filters, duplicate signals, retries and member receipt")
