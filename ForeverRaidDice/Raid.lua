local _, ns = ...
local rules = ns.Rules
local prefix, guildPrefix = "FRDice2", "FRDiceGuild2"
local comm, serializer = LibStub("AceComm-3.0"), LibStub("AceSerializer-3.0")
comm:Embed(ns)
local events = CreateFrame("Frame")
local members, leader, bank, bankKey, snapshotDue, nextCheck = {}, nil, nil, nil, nil, 0
local guild,raidBooks,guildRosterNames
local practiceHost, practiceDue, dismissedTest, testSerial = nil,nil,nil,0
local startingPracticeDice=10
local previousRoute

local function nameKey(name, realm)
    if not name then return end
    if name:find("-", 1, true) then return name end
    if not realm or realm == "" then realm = GetNormalizedRealmName() end
    return name .. "-" .. realm
end

local function refresh(change)
    if ns.refresh then ns.refresh(change) end
end

function ns.notice(message)
    ns.message = message
    DEFAULT_CHAT_FRAME:AddMessage("|cffffc666Raid Dice|r  " .. message)
    refresh()
end

local function channel()
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid() then return "RAID" end
    if IsInGroup() then return "PARTY" end
end

function ns.lootGate()
    if ns.practice then return "Practice mode is active" end
    if not channel() then return "You are outside a party or raid" end
    if not UnitIsGroupLeader("player") then return "Waiting for the group leader ("..(leader or "unknown")..") to confirm loot" end
    if not bank then return "Leader bank is inactive. Click Start bank" end
end

local function send(kind, data)
    local route = channel()
    if route then ns:SendCommMessage(prefix, serializer:Serialize(kind, data), route) end
end

local function clearTest()
    practiceHost,practiceDue,ns.practice,ns.testPending=nil,nil,nil,nil
end

function ns.leaveTest()
    if not ns.practice then return end
    dismissedTest=ns.practice.key
    if practiceHost and ns.practice.route then send("testEnd",{key=dismissedTest}) end
    clearTest()
    refresh()
end

local function roster()
    local previous = leader
    leader, members = nil, {}
    local function add(unit)
        local key = nameKey(UnitFullName(unit))
        if key then
            members[key] = unit
            if UnitIsGroupLeader(unit) then leader = key end
        end
    end
    add("player")
    ns.me = nameKey(UnitFullName("player"))
    if IsInRaid() then
        for i=1,GetNumGroupMembers() do add("raid"..i) end
    else
        for i=1,GetNumGroupMembers()-1 do add("party"..i) end
    end
    ns.leader = leader
    local route=channel()
    local groupChanged=previousRoute~=route or previous~=leader
    previousRoute=route
    if previous~=leader or (ns.practice and ns.practice.route~=channel()) then
        clearTest()
        dismissedTest=nil
        refresh()
    end
    if groupChanged or not route then
        bank, bankKey, ns.hosting, ns.view, ns.pending, snapshotDue = nil,nil,false,nil,nil,nil
        nextCheck = 0
        if groupChanged then ns.clearPartyLoot("Group or leader changed") end
        refresh(groupChanged and route and "waiting" or nil)
    end
end

local function eligible()
    local list = {}
    local _,_,_,here = UnitPosition("player")
    for name, unit in pairs(members) do
        local _,_,_,there = UnitPosition(unit)
        if UnitIsConnected(unit) and (not here or not there or here == there) then list[name] = true end
    end
    return list
end

local function publishTest(change)
    if ns.practice.route then practiceDue=practiceDue or GetTime()+0.15 end
    refresh(change)
end

local function seedPlayer(test,name)
    if test.soloBook then test.soloBook:adjust(name,startingPracticeDice,"Starting practice dice") end
    test.wallet[name]=startingPracticeDice
end

local function newTest(raidId,soloOnly)
    roster()
    local route=channel()
    if route and (soloOnly or raidId) then return nil,"Choose a practice raid while solo." end
    if route and leader~=ns.me then return nil,"The group leader starts a shared test." end
    if ns.view and ns.view.round and not ns.view.round.closed then return nil,"Finish the live drop before starting a test." end
    if ns.practice and ns.practice.round and not ns.practice.round.closed then return nil,"Finish the current test first." end
    if raidId and not ns.testRaids[raidId] then return nil,"Choose a raid from the solo picker." end
    local test=rules.bank()
    testSerial=testSerial+1
    test.key=table.concat({"test",ns.me,time(),testSerial,math.random(1,999999)},"/")
    test.route=route
    test.raidId,test.raidName=ns.currentRaid()
    if raidId then test.raidId,test.raidName=raidId,ns.testRaids[raidId]
    elseif not route and not test.raidId and raidBooks and raidBooks.names[ns.bankRaidId] then
        test.raidId,test.raidName=ns.bankRaidId,raidBooks.names[ns.bankRaidId]
    end
    local players=eligible()
    if not next(players) then return nil,"No eligible players for the test." end
    if not route then ns.attachTestBook(test) end
    for name in pairs(players) do seedPlayer(test,name) end
    ns.practice,practiceHost,ns.testPending=test,true,nil
    return test
end

function ns.startSoloBank(raidId)
    local test,err=newTest(raidId,true)
    if not test then return nil,err end
    publishTest("testOpen")
    return true
end

local function testRoll(test,name,turn,count)
    local round=test.round
    local values,err=rules.play(test,round.id,name,turn,count,math.random)
    if values and #values>0 and test.soloBook then
        local kind=#round.players[name].rolls==1 and "roll" or "reroll"
        test.soloBook:record({[name]= -#values},kind,round.item,round)
    end
    return values,err
end

local function simTurn(test,index)
    local name=string.format("Sim Raider %02d",index)
    local p=test.round.players[name]
    p.simIndex=index
    testRoll(test,name,p.turn,math.min(test.wallet[name],math.random(1,3)))
    if test.wallet[name]>0 then testRoll(test,name,p.turn,math.min(test.wallet[name],math.random(1,2))) end
end

local function openTest(test,item)
    local round,err=rules.open(test,item,test.wallet)
    if not round then return nil,err end
    if test.soloBook then test.soloBook:bindDrop(round) end
    for index=1,test.simCount or 0 do simTurn(test,index) end
    publishTest("testOpen")
    return true
end

function ns.startTest(item,raidId)
    if type(item)~="string" or not item:find("%S") then return nil,"Choose an item link or name." end
    local test,err=newTest(raidId)
    if not test then return nil,err end
    return openTest(test,item)
end

function ns.openTestDrop(item)
    local test=ns.practice
    if not test or not test.soloBook or channel() then return nil,"Start a solo test bank first." end
    return openTest(test,item)
end

function ns.creditTestBoss(boss)
    local test=ns.practice
    if not test or not test.soloBook or channel() then return nil,"Start a solo test bank first." end
    local ok,err=rules.award(test,boss,test.wallet,time())
    if ok then
        local changes={}
        for name in pairs(test.wallet) do changes[name]=1 end
        test.soloBook:record(changes,"boss",boss)
        refresh("testAward")
    end
    return ok,err
end

local function playTest(name,request)
    local test=ns.practice
    if not practiceHost or request.key~=test.key then return nil,"The test drop changed." end
    if not test.round or test.round.id~=request.id then return nil,"The test drop changed." end
    local ok,err=testRoll(test,name,request.turn,request.count)
    if ok then publishTest("testPlayed") end
    return ok,err
end

function ns.addSimRaider(count)
    local test=ns.practice
    if not practiceHost or not test or test.route or channel() or (test.round and test.round.closed) then
        return nil,"Open a solo test to add a simulated raider."
    end
    if count==nil then count=1 end
    if type(count)~="number" or count~=math.floor(count) or count<1 or count>40 then
        return nil,"Enter a whole number from 1 to 40 simulated raiders."
    end
    local round=test.round
    local first=(test.simCount or 0)+1
    for index=first,first+count-1 do
        local name=string.format("Sim Raider %02d",index)
        seedPlayer(test,name)
        if round then
            round.players[name]=rules.newPlayer()
            simTurn(test,index)
        end
    end
    test.simCount=first+count-1
    refresh("testPlayed")
    return true
end

function ns.submitTest(count)
    local test=ns.practice
    local p=test and test.round and test.round.players[ns.me]
    if not p or test.round.closed then return nil,"No open test for this character." end
    if ns.testPending then return nil,"Waiting for the test roll." end
    if type(count)~="number" or count<0 or count~=math.floor(count) or count>test.wallet[ns.me] then
        return nil,"Choose a count within your practice balance."
    end
    local request={key=test.key,id=test.round.id,turn=p.turn,count=count}
    if practiceHost then return playTest(ns.me,request) end
    ns.testPending=GetTime()
    send("testPlay",request)
    refresh()
    return true
end

function ns.finishTest()
    if not practiceHost then return nil,"Only the test leader can finish this drop." end
    local ok,err=rules.close(ns.practice,math.random)
    if ok then
        if ns.practice.soloBook then ns.practice.soloBook:archiveDrop(ns.practice.round) end
        publishTest("testClose")
    end
    return ok,err
end

local function snapshot()
    local wallet = {}
    for name in pairs(members) do wallet[name] = bank.wallet[name] or 0 end
    if bank.round then
        for name in pairs(bank.round.players) do wallet[name] = bank.wallet[name] or 0 end
    end
    return {key=bankKey, scope=guild and guild.scope, guildName=ns.guildName, wallet=wallet,
        raidId=bank.raidId,raidName=bank.raidName,
        round=bank.round, lastBoss=bank.lastBoss, revision=bank.revision}
end

local function publish(change)
    ns.view = snapshot()
    refresh(change)
    snapshotDue = snapshotDue or GetTime() + 0.15
end

local function guildChanged()
    ns.guildFunds=guild.cash[ns.me] or 0
    if bank then
        -- Keep the drop revision independent from the guild's writer revisions.
        -- Only an actual balance change invalidates the current board snapshot.
        local dirty=false
        local book=raidBooks.get(bank.raidId)
        for name,n in pairs(book.cash) do
            if (bank.wallet[name] or 0)~=n then bank.wallet[name]=n; dirty=true end
        end
        if dirty then bank.revision=bank.revision+1; publish("wallet"); return end
    end
    refresh()
end

local function guildIdentity(unit)
    local name,_,_,realm=GetGuildInfo(unit)
    if not name then return end
    if not realm or realm=="" then realm=GetNormalizedRealmName() end
    return realm:gsub("%s","").."/"..name,name
end

local function officerPermission(name)
    local rank
    if name==ns.me then
        local _,_,index=GetGuildInfo("player")
        rank=index
    elseif GetNumGuildMembers and GetGuildRosterInfo then
        for i=1,GetNumGuildMembers() do
            local member,_,index=GetGuildRosterInfo(i)
            if nameKey(member)==name then rank=index; break end
        end
    end
    if type(rank)~="number" then return nil end
    if rank==0 then return true end
    if C_GuildInfo and C_GuildInfo.GuildControlGetRankFlags then
        local flags=C_GuildInfo.GuildControlGetRankFlags(rank+1)
        return flags and flags[4]==true -- Officer Chat Speak
    end
    return false
end

function ns.canAdjustDice()
    return guild and guildIdentity("player")==guild.scope and officerPermission(ns.me)
end

local function refreshGuild()
    if not ns.me or not ForeverRaidDiceDB then return end
    local scope,name=guildIdentity("player")
    if scope==(guild and guild.scope) then return end
    ns.clearPartyLoot("Guild changed")
    bank,bankKey,ns.hosting,ns.pending,ns.view,snapshotDue=nil,nil,false,nil,nil,nil
    guild,raidBooks,ns.guildName,ns.guildFunds,ns.guildSyncing,ns.historySyncing=nil,nil,name,nil,nil,nil
    ns.bankRaidId=nil
    ns.guildScope=scope
    guildRosterNames=nil
    nextCheck=0
    if scope then
        raidBooks=ns.newRaidBooks(ForeverRaidDiceDB,scope,ns.me,function(kind,payload)
            if guildIdentity("player")==scope then
                ns:SendCommMessage(guildPrefix,serializer:Serialize(scope,kind,payload),"GUILD")
            end
        end,guildChanged,officerPermission)
        guild=raidBooks.general
        guild:import(ForeverRaidDiceDB[ns.me.."/"..name])
        ns.guildFunds=guild.cash[ns.me] or 0
        ns.guildSyncing=true
        ns.requestGuildRoster()
        guild:query()
    end
    refresh()
end

local function hostKey()
    return ns.me.."/"..(guild and guild.scope or "(unguilded)")
end

local function sessionFor(id,name)
    local db=ForeverRaidDiceDB
    local key=hostKey()
    if id then key=key.."/raid/"..id end
    db.sessions=db.sessions or {}
    local sessions=guild and db.sessions or db
    local session=sessions[key]
    if not session then
        local legacy=guild and not id and db[ns.me.."/"..ns.guildName]
        if legacy then
            local _,copy=serializer:Deserialize(serializer:Serialize(legacy))
            session=copy
        else session=rules.bank() end
        sessions[key]=session
    end
    session.raidId,session.raidName=id,name
    if guild then
        local book=raidBooks.get(id,name)
        session.wallet={}
        for player,n in pairs(book.cash) do session.wallet[player]=n end
        if session.round and not session.round.closed then book:bindDrop(session.round) end
    end
    return session,key
end

function ns.start()
    roster()
    if not channel() or leader ~= ns.me then return nil, "The party or raid leader can start the bank." end
    refreshGuild()
    if ns.hosting then return true end
    if not guild and IsInGuild and IsInGuild() then return nil,"Waiting for your guild information." end
    local db=ForeverRaidDiceDB
    db.openRaidDice=db.openRaidDice or {}
    local pinned=db.openRaidDice[hostKey()]
    local id,name=ns.currentRaid()
    if pinned then id,name=pinned.id,pinned.name
    else
        local general=sessionFor(nil)
        if general.round and not general.round.closed then id,name=nil,nil end
    end
    bank,bankKey=sessionFor(id,name)
    if guild then
        local book=raidBooks.get(id)
        book.warmUntil=GetTime()+1.5
        book:query()
        bank.revision=bank.revision+1
    end
    ns.hosting=true
    if bank.round and not bank.round.closed then ns.leaveTest() end
    publish("start")
    return true
end

function ns.guildDirectory(id)
    local balances={}
    if not guild then return balances end
    local book=raidBooks.get(id or ns.bankRaidId)
    if not book then return balances end
    for name,amount in pairs(book.cash) do balances[name]=amount end
    balances[ns.me]=balances[ns.me] or 0
    if not guildRosterNames and GetNumGuildMembers and GetGuildRosterInfo then
        guildRosterNames={}
        for i=1,GetNumGuildMembers() do
            local name=GetGuildRosterInfo(i)
            local key=nameKey(name)
            if key then guildRosterNames[#guildRosterNames+1]=key end
        end
    end
    if guildRosterNames then
        for _,key in ipairs(guildRosterNames) do balances[key]=balances[key] or 0 end
    end
    return balances
end

function ns.guildActivity(name)
    if guild then return raidBooks.get(ns.bankRaidId):activity(name) end
    return {},0
end

function ns.guildAdjustments(officer,player)
    return ns.guildHistory(officer,player,true)
end

function ns.guildHistory(officer,player,adjustmentsOnly)
    if not guild then return {} end
    if not next(raidBooks.names) then return guild:history(officer,player,adjustmentsOnly) end
    local rows={}
    for id,book in pairs(raidBooks.books) do
        for _,e in ipairs(book:history(officer,player,adjustmentsOnly)) do
            if id~=0 then e.raidId,e.raidName=id,raidBooks.names[id] end
            rows[#rows+1]=e
        end
    end
    table.sort(rows,ns.GuildBank.newestFirst)
    return rows
end

function ns.dropResult(entry)
    if not guild or not entry.dropStream or not entry.dropSeq then return end
    local book=raidBooks.get(entry.raidId)
    local archived=book and book:dropResult(entry)
    if archived then return archived end
    local state=ns.view
    local r=state and state.raidId==entry.raidId and state.scope==guild.scope and state.round
    if r and r.dropStream==entry.dropStream and r.dropSeq==entry.dropSeq then return r end
end

function ns.adjustDice(name,amount,reason,scope,id)
    if not guild or scope~=guild.scope or guildIdentity("player")~=scope then
        return nil,"The guild changed. Open the adjustment again."
    end
    local book=raidBooks.get(id)
    if not book or type(name)~="string" or ns.guildDirectory(id or 0)[name]==nil then return nil,"Choose a player in this bank." end
    return book:adjust(name,amount,reason)
end

function ns.knownRaids()
    return raidBooks and raidBooks.names or {}
end

function ns.guildFundsFor(id)
    local book=raidBooks and raidBooks.get(id)
    return book and book.cash[ns.me] or 0
end

function ns.requestGuildRoster()
    if not guild then return end
    if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster()
    elseif GuildRoster then GuildRoster() end
end

function ns.award(boss, encounter)
    if not bank then return nil, "Start the leader's bank first." end
    roster()
    if not bank then return nil, "Group leadership changed." end
    local id,name=ns.currentRaid()
    local account,key=sessionFor(id,name)
    if not bank.round or bank.round.closed then bank,bankKey=account,key end
    local now = time()
    local encounterKey = encounter and ("#encounter:" .. encounter)
    if encounterKey and account.kills[encounterKey] and now-account.kills[encounterKey]<180 then
        return nil, "That encounter was already credited."
    end
    local list=eligible()
    local ok, err = rules.award(account, boss or "", list, now)
    if ok and encounterKey then account.kills[encounterKey]=now end
    if ok then
        if guild then
            local changes={}
            for name in pairs(list) do changes[name]=1 end
            raidBooks.get(id):record(changes,"boss",boss)
            ns.guildFunds=guild.cash[ns.me] or 0
        end
        publish("award")
    end
    return ok, err
end

function ns.open(item)
    if not bank then return nil, "Start the leader's bank first." end
    roster()
    if not bank then return nil, "Group leadership changed." end
    if not bank.round or bank.round.closed then bank,bankKey=sessionFor(ns.currentRaid()) end
    local round, err = rules.open(bank, item, eligible())
    if round then
        ns.leaveTest()
        ForeverRaidDiceDB.openRaidDice[hostKey()]={id=bank.raidId,name=bank.raidName}
        if guild then raidBooks.get(bank.raidId):bindDrop(round) end
        publish("open")
    end
    return round, err
end

function ns.finish()
    if not bank then return nil, "Only the hosting leader can finish a drop." end
    local ok, err = rules.close(bank, math.random)
    if ok then
        if guild then raidBooks.get(bank.raidId):archiveDrop(bank.round) end
        ForeverRaidDiceDB.openRaidDice[hostKey()]=nil
        publish("close")
    end
    return ok, err
end

local function spend(name, request)
    if request.key ~= bankKey or not members[name] then return nil, "Bank or group changed." end
    if request.raidId~=bank.raidId then return nil,"Update Raid Dice to use this raid's dice." end
    local book=guild and raidBooks.get(bank.raidId)
    if guild and type(request.count)=="number" and request.count>0 then
        if not book:ready() then return nil,"Guild balances are syncing. Try again shortly." end
        if (request.scope==guild.scope or guildIdentity(members[name])==guild.scope)
            and not book:agrees(name,request.proof) then
            book:query()
            return nil,"Your guild balance is syncing. Try again shortly."
        end
    end
    local values, err = rules.play(bank, request.id, name, request.turn, request.count, math.random)
    if not values then return nil, err end
    local receipt
    if guild and #values>0 then
        local kind=#bank.round.players[name].rolls==1 and "roll" or "reroll"
        receipt=book:record({[name]= -#values},kind,bank.round.item,bank.round)
        ns.guildFunds=guild.cash[ns.me] or 0
    end
    ns.view = snapshot()
    send("played", {key=bankKey, id=request.id, name=name, turn=request.turn,
        values=values, revision=bank.revision,scope=guild and guild.scope,raidId=bank.raidId,
        raidName=bank.raidName,receipt=not bank.raidId and receipt or nil,raidReceipt=bank.raidId and receipt})
    refresh("played")
    return true
end

function ns.submit(count)
    local state = ns.view
    local round = state and state.round
    local player = round and round.players[ns.me]
    if not player or round.closed then return nil, "No open drop for this character." end
    if ns.pending then return nil, "Waiting for the leader to confirm." end
    if type(count) ~= "number" or count ~= math.floor(count) or count < 0 or
        count > (state.wallet[ns.me] or 0) then return nil, "Choose a count within your balance." end
    local request = {key=state.key, id=round.id, turn=player.turn, count=count,raidId=state.raidId}
    if count>0 and guild and state.scope==guild.scope then
        local book=raidBooks.get(state.raidId,state.raidName)
        if not book or not book:ready() then return nil,"Guild balances are syncing. Try again shortly." end
        request.scope,request.proof=guild.scope,book:proof(ns.me)
    end
    if bank then return spend(ns.me, request) end
    ns.pending = GetTime()
    send("play", request)
    refresh()
    return true
end

local function query()
    local v = ns.view
    local test=ns.practice
    send("sync", {key=v and v.key, revision=v and v.revision,testKey=test and test.key or dismissedTest,
        testRevision=test and test.revision, dismissed=dismissedTest})
    nextCheck = GetTime()+15
end

function ns:OnCommReceived(tag, bytes, distribution, sender)
    if tag==guildPrefix then
        if distribution~="GUILD" or not guild then return end
        sender=nameKey(sender)
        if sender==ns.me then return end
        local ok,scope,kind,data=serializer:Deserialize(bytes)
        if ok and scope==guild.scope and type(data)=="table" then raidBooks.receive(kind,data,sender) end
        return
    end
    if tag ~= prefix or distribution ~= channel() then return end
    sender = nameKey(sender)
    if sender == ns.me or not members[sender] then return end
    local ok, kind, data = serializer:Deserialize(bytes)
    if not ok or type(data) ~= "table" then return end
    local test=ns.practice
    if kind=="testPlay" then
        if practiceHost and test.route==distribution and test.key==data.key then
            local accepted,err=playTest(sender,data)
            if not accepted then send("testReject",{who=sender,key=data.key,turn=data.turn,message=err}) end
        end
        return
    elseif kind=="sync" and ns.me==leader then
        if practiceHost and test.route==distribution and data.dismissed~=test.key and (data.testKey~=test.key or data.testRevision~=test.revision) then
            practiceDue=practiceDue or GetTime()+0.2
        elseif not test and data.testKey and data.testKey~=data.dismissed then send("testEnd",{key=data.testKey}) end
    end
    if not bank and sender ~= leader then return end
    if sender==leader and kind=="testState" then
        if data.key==dismissedTest or data.route~=distribution or (ns.view and ns.view.round and not ns.view.round.closed) then return end
        local opened=not test or test.key~=data.key
        if not opened and data.revision<=test.revision then return end
        local p=data.round.players[ns.me]
        local prior=test and test.round and test.round.players[ns.me]
        if opened or data.round.closed or not p or not prior or p.turn~=prior.turn then ns.testPending=nil end
        ns.practice=data
        refresh(opened and "testOpen" or "testPlayed")
        return
    elseif sender==leader and kind=="testEnd" then
        if test and test.key==data.key then clearTest(); refresh() end
        return
    elseif sender==leader and kind=="testReject" then
        if ns.testPending and data.who==ns.me and test.key==data.key and test.round.players[ns.me].turn==data.turn then
            ns.testPending=nil
            ns.notice(data.message)
            query()
        end
        return
    end
    if bank then
        if kind == "sync" then
            if data.key ~= bankKey or data.revision ~= bank.revision then
                snapshotDue = snapshotDue or GetTime()+0.2
            end
        elseif kind == "play" then
            local accepted, err = spend(sender, data)
            if not accepted then
                send("reject", {who=sender, key=data.key, id=data.id, turn=data.turn, message=err})
            end
        end
        return
    end
    local old = ns.view
    if kind == "state" then
        if old and data.key == old.key and data.revision < old.revision then return end
        local opened = data.round and (not old or old.key ~= data.key or not old.round or old.round.id ~= data.round.id)
        ns.view = data
        if guild and data.scope==guild.scope then raidBooks.get(data.raidId,data.raidName) end
        if data.round and not data.round.closed and ns.practice then ns.leaveTest()
        elseif ns.practice then opened=false end
        if ns.pending and data.round then
            local p = data.round.players[ns.me]
            local prior = old and old.round and old.round.players[ns.me]
            if opened or data.round.closed or not p or not prior or p.turn ~= prior.turn then ns.pending=nil end
        end
        if opened then ns.lootTrace("Received %s from banker %s (%s).",data.round.item,sender,data.round.closed and "finished roll" or "open roll") end
        refresh(opened and "open" or (not old and not data.round and not ns.practice and "waiting") or "state")
    elseif kind == "played" then
        local receipt=data.raidId and data.raidReceipt or data.receipt
        if guild and data.scope==guild.scope and type(receipt)=="table" and guildIdentity(members[sender])==guild.scope then
            local book=raidBooks.get(data.raidId,data.raidName)
            if book then book:receive("delta",receipt,sender) end
        end
        if old and old.key == data.key and data.revision <= old.revision then return end
        if not old or old.key ~= data.key or old.revision+1 ~= data.revision then query(); return end
        local i=0
        local accepted = rules.play(old, data.id, data.name, data.turn, #data.values, function()
            i=i+1
            return data.values[i]
        end)
        if not accepted then query(); return end
        if data.name == ns.me then ns.pending=nil end
        refresh("played")
    elseif kind == "reject" and data.who == ns.me and ns.pending and old and old.key == data.key then
        ns.pending=nil
        ns.notice(data.message)
        query()
    end
end

events:SetScript("OnUpdate", function()
    if not ns.me then return end
    local now = GetTime()
    if bank and not ns.practice and ns.retryPartyLoot(now) then refresh("loot") end
    if practiceHost and practiceDue and now>=practiceDue then
        practiceDue=nil
        if ns.practice.route and ns.practice.route==channel() then send("testState",ns.practice) end
    elseif ns.testPending and now-ns.testPending>8 then
        ns.testPending=nil
        ns.notice("Test roll confirmation timed out. Refreshing the board.")
        query()
    end
    if guild then
        local syncing,historySyncing=false,false
        for _,book in pairs(raidBooks.books) do
            book:tick()
            syncing=syncing or not book:ready()
            historySyncing=historySyncing or next(book.historyTarget)~=nil
        end
        if syncing~=ns.guildSyncing then ns.guildSyncing=syncing; refresh() end
        if historySyncing~=ns.historySyncing then
            ns.historySyncing=historySyncing
            if ns.refreshGuildTab then ns.refreshGuildTab() end
        end
    end
    if bank and snapshotDue and now >= snapshotDue then
        snapshotDue=nil
        send("state", snapshot())
    elseif not bank and leader and leader ~= ns.me then
        if ns.pending and now-ns.pending > 8 then
            ns.pending=nil
            ns.notice("No confirmation yet. Refreshing the board.")
            query()
        elseif now >= nextCheck then query() end
    end
end)

events:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then
        ForeverRaidDiceDB = ForeverRaidDiceDB or {}
        ns:RegisterComm(prefix)
        ns:RegisterComm(guildPrefix)
        roster()
        refreshGuild()
    elseif event=="PLAYER_GUILD_UPDATE" then
        refreshGuild()
    elseif event=="GUILD_ROSTER_UPDATE" then
        guildRosterNames=nil
        if raidBooks then
            for _,book in pairs(raidBooks.books) do
                if book.rankPending then book.rankPending=nil; book:query() end
            end
        end
        if ns.refreshGuildTab then ns.refreshGuildTab() end
    elseif event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
        roster()
        refreshGuild()
        if bank then
            if event=="PLAYER_ENTERING_WORLD" and (not bank.round or bank.round.closed) then
                bank,bankKey=sessionFor(ns.currentRaid())
            end
            publish("roster")
        end
    elseif event=="LOOT_READY" or event=="LOOT_OPENED" or event=="LOOT_CLOSED" or event=="START_LOOT_ROLL" then
        local reason=ns.lootGate()
        ns.traceLootEvent(event,(...),reason)
        if not reason and ns.partyLootEvent(event,...) then refresh("loot") end
    elseif bank then
        local encounter, boss, _, _, success = ...
        if event == "BOSS_KILL" or success == 1 then ns.award(boss, encounter) end
    end
end)
for _,event in ipairs({"PLAYER_LOGIN","PLAYER_GUILD_UPDATE","GUILD_ROSTER_UPDATE","PLAYER_ENTERING_WORLD","GROUP_ROSTER_UPDATE","ENCOUNTER_END","BOSS_KILL","LOOT_READY","LOOT_OPENED","LOOT_CLOSED","START_LOOT_ROLL"}) do
    events:RegisterEvent(event)
end
