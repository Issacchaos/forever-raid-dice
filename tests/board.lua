local _, ns = "ForeverRaidDice", {}
local widgets, methods = {}, {}
local noop = function() end
local mt = {__index=function(_, key) return methods[key] or noop end}
function CreateFrame(kind,name,parent)
    local frame=setmetatable({kind=kind,parent=parent,scripts={},text="",shown=true},mt)
    widgets[#widgets+1]=frame
    if name then _G[name]=frame end
    return frame
end
function methods:CreateFontString() return CreateFrame("text",nil,self) end
function methods:CreateTexture() return CreateFrame("texture",nil,self) end
function methods:SetText(v) self.text=tostring(v) end
function methods:GetText() return self.text end
function methods:SetScript(k,f) self.scripts[k]=f end
function methods:Show() self.shown=true end
function methods:Hide() self.shown=false end
function methods:IsShown() return self.shown end
function methods:IsVisible()
    local parent=rawget(self,"parent")
    return self.shown and (not parent or parent:IsVisible())
end
function methods:GetWidth() return 960 end
function methods:GetHeight() return 700 end
function methods:GetFrameLevel() return 1 end
function methods:SetRotation(v) self.rotation=v end
UIParent=CreateFrame("frame")
GameFontNormal={GetFont=function() return "font",12 end}
UISpecialFrames, SlashCmdList={},{}
local now=0
GetTime=function() return now end
ns.me="Tester-Realm"
local hooks,shift,grouped,chatActive={},true,false,false
ChatEdit_InsertLink=noop
HandleModifiedItemClick,SetItemRef=noop,noop
ChatFrameUtil={InsertLink=noop,GetActiveWindow=function() return chatActive end}
IsModifiedClick=function(action) return action=="CHATLINK" and shift end
IsInGroup=function() return grouped end
hooksecurefunc=function(name,fn,method)
    if method then assert(name==ChatFrameUtil); hooks[fn]=method else hooks[name]=fn end
end
assert(loadfile("ForeverRaidDice/Rules.lua"))("ForeverRaidDice",ns)
assert(loadfile("ForeverRaidDice/RaidDice.lua"))("ForeverRaidDice",ns)
assert(loadfile("ForeverRaidDice/SoloPractice.lua"))("ForeverRaidDice",ns)
assert(loadfile("ForeverRaidDice/PartyLoot.lua"))("ForeverRaidDice",ns)
assert(loadfile("ForeverRaidDice/BankTab.lua"))("ForeverRaidDice",ns)
assert(loadfile("ForeverRaidDice/Board.lua"))("ForeverRaidDice",ns)
SlashCmdList.FOREVERRAIDDICE("demo")
local frame=ForeverRaidDiceBoard
assert(frame:IsShown() and frame.scripts.OnUpdate)
local function findText(value)
    for _,w in ipairs(widgets) do if w.text==value and w:IsVisible() then return w end end
end
local function click(label)
    local button=assert(findText(label),label)
    assert(button.scripts.OnClick)(button)
end
for i=1,120 do now=now+.05; frame.scripts.OnUpdate(frame,.05) end
click("Roll dice")
for i=1,120 do now=now+.05; frame.scripts.OnUpdate(frame,.05) end
assert(findText("Reroll"))
click("Reroll")
local moving=false
for i=1,120 do
    now=now+.05; frame.scripts.OnUpdate(frame,.05)
    for _,w in ipairs(widgets) do if type(w.rotation)=="number" and math.abs(w.rotation)>.01 then moving=true end end
end
assert(moving,"die faces should tumble")
click("Finish drop")
click("Replay")
assert(ns.view==nil,"demo must leave the live bank alone")
print("PASS board demo, selection, paid reroll, moving dice, finish and replay")
ns.guildName="Test Guild"
local directory={["Tester-Realm"]=3,["Alt-Realm"]=0}
ns.guildDirectory=function() return directory end
ns.guildActivity=function(name)
    if name=="Tester-Realm" then return {{kind="boss",label="Onyxia",amount=1,at=100}},2 end
    return {},0
end
date=os.date
click("Guild Bank")
assert(findText("Onyxia") and findText("Unitemized balance"))
assert(not findText("Pass"))
local alt=assert(findText("Alt-Realm")).parent
alt.scripts.OnClick(alt)
assert(findText("No recorded dice activity.") and not findText("Onyxia"))
local entries={}
for i=1,18 do entries[i]={kind="roll",label="Loot "..i,at=i,amount=-1} end
ns.guildActivity=function() return entries,0 end
for i=1,18 do directory["Recruit"..i.."-Realm"]=0 end
ns.refreshGuildTab()
assert(findText("1 / 3") and findText("1 / 2"))
local search=assert(findText("Search characters")).parent
search:SetText("Recruit18")
search.scripts.OnTextChanged(search)
assert(findText("Recruit18-Realm") and not findText("Alt-Realm"))
local arrows={}
for _,w in ipairs(widgets) do if w.text==">" and w:IsVisible() then arrows[#arrows+1]=w end end
arrows[2].scripts.OnClick(arrows[2])
assert(findText("Loot 9") and not findText("Loot 1"))
click("Raid Rolls")
assert(findText("Pass") and not findText("Loot 9"))
SlashCmdList.FOREVERRAIDDICE("bank")
assert(findText("Loot 9"))
print("PASS guild ledger tab, selected activity and direct command")
assert(not findText("Adjust dice"))
ns.guildScope="Realm/Test Guild"
ns.canAdjustDice=function() return true end
local received
ns.adjustDice=function(player,amount,reason,scope)
    received={player,amount,reason,scope}
    return true
end
ns.refreshGuildTab()
click("Adjust dice")
local fields={}
for _,w in ipairs(widgets) do
    if w.kind=="EditBox" and w:IsVisible() and w~=search then fields[#fields+1]=w end
end
assert(#fields==2)
fields[1]:SetText("2")
fields[2]:SetText("Repairing an extra charge")
click("Add dice")
assert(received[1]=="Tester-Realm" and received[2]==2 and received[3]=="Repairing an extra charge" and received[4]==ns.guildScope)
assert(not findText("Remove dice"))
click("Adjust dice")
fields[1]:SetText("1")
fields[2]:SetText("Duplicate award")
click("Remove dice")
assert(received[2]==-1 and received[3]=="Duplicate award")
ns.guildActivity=function() return {{kind="adjust",label="Duplicate award",actor="Officer-Realm",amount=-1,at=100}},0 end
ns.refreshGuildTab()
assert(findText("Duplicate award"))
local foundActor=false
for _,w in ipairs(widgets) do
    if w:IsVisible() and w.text:find("Officer%-Realm") then foundActor=true end
end
assert(foundActor)
print("PASS officer controls, signed submissions, pinned recipient and visible audit attribution")
local audit={}
for i=1,17 do audit[i]={kind="adjust",player="Alt-Realm",actor="Mira-Realm",amount=i,at=100-i,label="Adjustment "..i} end
ns.guildHistory=function(officer,player,adjustmentsOnly)
    if (officer~="" and officer~="Mira") or (player~="" and player~="Alt") then return {} end
    if adjustmentsOnly or officer~="" then return audit end
    local mixed={{kind="boss",player="Alt-Realm",amount=1,at=101,label="Onyxia credit"}}
    for _,e in ipairs(audit) do mixed[#mixed+1]=e end
    return mixed
end
ns.canAdjustDice=function() return false end
click("Guild history")
assert(findText("Adjustment 1") and not findText("Adjust dice") and findText("1 / 3"))
assert(findText("Onyxia credit"))
click("Adjustments only")
assert(not findText("Onyxia credit") and findText("Adjustment 1"))
local function setFilter(field,value)
    field:SetText(value)
    field.scripts.OnTextChanged(field)
end
local officerField=assert(findText("Any officer")).parent
local playerField=assert(findText("Any player")).parent
click(">")
assert(findText("Adjustment 9"))
setFilter(officerField,"Mira")
assert(findText("Adjustment 1") and findText("1 / 3"))
setFilter(playerField,"absent")
assert(not findText("Adjustment 1") and findText("No adjustments match these filters."))
click("Clear filters")
assert(officerField:GetText()=="" and playerField:GetText()=="" and findText("Onyxia credit"))
setFilter(playerField,"Alt")
click("Balances")
assert(not findText("Adjustment 1") and findText("Duplicate award"))
click("Guild history")
assert(playerField:GetText()=="Alt")
ns.guildScope="Realm/Second"
ns.guildHistory=function() return {} end
ns.refreshGuildTab()
assert(playerField:GetText()=="" and findText("No guild activity recorded."))
print("PASS guild history navigation, member access, paging, filter reset and empty states")

local drop={kind="result",label="Test amulet",dropStream="writer/drops",dropSeq=1,player="Alt-Realm",at=100}
local legacy={kind="roll",label="Older amulet",player="Alt-Realm",at=90,amount=-1}
ns.guildHistory=function() return {drop,legacy} end
ns.dropResult=function(e)
    if e.dropSeq then return {closed=true,winner="Alt-Realm",players={
        ["Alt-Realm"]={best=94,rolls={{23,94},{12}}},
        ["Other-Realm"]={best=94,rolls={{94}}},
        ["Pass-Realm"]={best=0,rolls={},passed=true}},ties={{["Alt-Realm"]=75,["Other-Realm"]=28}}} end
end
ns.refreshGuildTab()
local function clickDrop(label)
    local row=assert(findText(label)).parent
    assert(row.scripts.OnClick)(row)
end
clickDrop("Test amulet")
assert(findText("Roll winner  ·  Alt-Realm") and findText("23, 94") and findText("Reroll 1") and findText("12"))
assert(findText("Tiebreak 1") and findText("75") and findText("Passed"))
click("Back to history")
clickDrop("Older amulet")
assert(findText("Individual dice and the winner were not saved for this entry."))
click("Back to history")
assert(findText("Test amulet"))
print("PASS clickable drop detail, all roll batches, pass, tiebreak, roll winner and legacy entry")

local chosen
ns.startTest=function(item)
    chosen=item
    local bank=ns.Rules.bank()
    bank.key="custom-test"
    bank.wallet[ns.me]=10
    ns.Rules.open(bank,item,{[ns.me]=true})
    ns.practice=bank
    ns.refresh("testOpen")
    return true
end
ns.leaveTest=function() ns.practice=nil; ns.refresh() end
ns.submitTest=function(n)
    local bank=ns.practice
    local ok=ns.Rules.play(bank,bank.round.id,ns.me,bank.round.players[ns.me].turn,n,function() return 83 end)
    ns.refresh("testPlayed")
    return ok
end
ns.finishTest=function() local ok=ns.Rules.close(ns.practice,math.random); ns.refresh("testClose"); return ok end
local loot="|Hitem:123:0|h[Picked item]|h"
GetNumLootItems=function() return 2 end
GetLootSlotLink=function(i) if i==2 then return loot end end
SlashCmdList.FOREVERRAIDDICE("test")
click("Next loot item")
click("Confirm")
assert(chosen==loot and findText("Test mode  ·  practice dice"))
click("Roll dice")
click("Reroll")
click("Finish drop")
for i=1,120 do frame.scripts.OnUpdate(frame,.05) end
assert(findText("Tester wins with 83") and findText("8 dice saved"))
click("Leave test")
click("Test drop")
methods.HasFocus=function() return false end
hooks.ChatEdit_InsertLink("|Hitem:456:0|h[Linked item]|h")
click("Confirm")
assert(chosen=="|Hitem:456:0|h[Linked item]|h")
click("Leave test")
SlashCmdList.FOREVERRAIDDICE("test Any item name")
assert(chosen=="Any item name" and ns.view==nil)
local added
ns.addSimRaider=function(n) added=n; return true end
local function batchField()
    for _,w in ipairs(widgets) do
        if w.kind=="EditBox" and w:IsVisible() and w.scripts.OnEnterPressed then return w end
    end
end
local field=assert(batchField(),"solo test needs a batch size field")
assert(field:GetText()=="1")
field:SetText("39")
click("Add raiders")
assert(added==39)
field:SetText("40")
field.scripts.OnEnterPressed(field)
assert(added==40)
ns.practice.route="PARTY"
ns.refresh()
assert(not findText("Add raiders") and not field:IsVisible())
ns.practice.route=nil
click("Finish drop")
assert(not findText("Add raiders") and not field:IsVisible())
print("PASS custom test dialog, loot slots, shift-click, slash command, practice controls and winner")

click("Leave test")
local linked="|cffa335ee|Hitem:17078:0:0:0|h[Sapphiron Drape]|h|r"
hooks.HandleModifiedItemClick(linked)
assert(findText("Confirm") and findText(linked) and not ns.practice)
hooks.InsertLink(loot)
hooks.SetItemRef("item:123:0",loot,"LeftButton")
click("Confirm")
assert(chosen==loot)
hooks.HandleModifiedItemClick(linked)
assert(not findText("Confirm") and ns.practice.round.item==loot)
click("Leave test")
ns.hosting,grouped=true,true
local opened
ns.open=function(link) opened=link; return true end
hooks.SetItemRef("item:17078",linked,"LeftButton")
assert(findText("Confirm") and not opened)
click("Confirm")
assert(opened==linked)
shift=false
hooks.HandleModifiedItemClick(loot)
assert(not findText("Confirm"))
shift=true
hooks.InsertLink("|Hspell:1|h[Spell]|h")
chatActive=true
hooks.ChatEdit_InsertLink(loot)
assert(not findText("Confirm"))
chatActive=false
ns.hosting=false
hooks.HandleModifiedItemClick(loot)
assert(not findText("Confirm"),"group members cannot prepare other players' drops")
grouped=false
SlashCmdList.FOREVERRAIDDICE("boss")
hooks.HandleModifiedItemClick(loot)
assert(not findText(loot))
click("Cancel")
click("Guild Bank")
hooks.HandleModifiedItemClick(loot)
click("Raid Rolls")
assert(not findText("Confirm"))
frame:Hide()
hooks.HandleModifiedItemClick(loot)
frame:Show()
assert(not findText("Confirm"))
print("PASS Shift-click from roll board, replacement, live and test confirmation, chat priority and tab scope")

local boardRows={}
for _,w in ipairs(widgets) do if rawget(w,"dice") then boardRows[#boardRows+1]=w end end
local function settle(n)
    for _=1,n do frame.scripts.OnUpdate(frame,1.1) end
end
local function addScores(name,...)
    local values={...}
    local p=ns.view.round.players[name]
    p.rolls[#p.rolls+1]=values
    for _,value in ipairs(values) do p.best=math.max(p.best,value) end
    ns.refresh("played")
end
local live=ns.Rules.bank()
live.key="ranked"
ns.view=live
ns.Rules.open(live,"Ranked drop",{Ana=true,Zed=true})
ns.refresh("open")
addScores("Ana",62,20)
addScores("Zed",71)
settle(2)
assert(boardRows[1].name.text=="Zed","current leader must be the first raider")
addScores("Ana",99,4)
settle(1)
assert(boardRows[1].name.text=="Ana" and boardRows[1].best.text=="99")
assert(not boardRows[3]:IsVisible(),"each raider must occupy exactly one row")
assert(boardRows[1].dice[1].number.text=="62" and boardRows[1].dice[3].number.text=="99")
addScores("Ana",1,2,3,4,5,6,7,8)
settle(2)
local top=boardRows[1]
assert(top.dice[7].number.text=="8")
top.prevDice.scripts.OnClick(top.prevDice)
assert(top.dice[1].number.text=="62")
addScores("Zed",99)
settle(1)
live.round.closed,live.round.winner=true,"Zed"
live.round.ties={{Ana=1,Zed=100}}
ns.refresh("close")
settle(2)
assert(boardRows[1].name.text=="Zed" and boardRows[1].best.text=="99" and not boardRows[3]:IsVisible())
print("PASS live leader changes, one row per raider, horizontal dice history and tiebreak winner")

ns.view.raidId,ns.view.raidName=409,"Molten Core"
ns.knownRaids=function() return {[409]="Molten Core",[469]="Blackwing Lair"} end
ns.guildFundsFor=function(id) return id==409 and 7 or 3 end
ns.refresh()
local named=false
for _,w in ipairs(widgets) do
    if w:IsVisible() and w.text:find("Molten Core dice",1,true) then named=true end
end
assert(named)
click("Guild Bank")
click("Balances")
assert(findText("Molten Core dice") and findText("7 dice saved"))
click("›")
assert(findText("Blackwing Lair dice") and findText("3 dice saved"))
local first={ns.raidColor(409)}
local other={ns.raidColor(469)}
assert(first[1]~=other[1] or first[2]~=other[2] or first[3]~=other[3])
print("PASS colored raid labels, current wallet and guild bank currency selection")

ns.view,ns.hosting,ns.practice=nil,false,nil
local picked
ns.startSoloBank=function(id) picked=id; return true end
SlashCmdList.FOREVERRAIDDICE("test")
click("Blackwing Lair")
click("Start test bank")
assert(picked==469)
SlashCmdList.FOREVERRAIDDICE("test")
click("Molten Core")
ns.startTest=function(value,id) chosen,picked=value,id; return true end
hooks.HandleModifiedItemClick(loot)
click("Confirm")
assert(chosen==loot and picked==409)
grouped=true
SlashCmdList.FOREVERRAIDDICE("test")
assert(not findText("Start test bank") and not findText("Blackwing Lair"))
click("Cancel")
print("PASS solo raid picker routes the selected currency to a bank or linked drop")

frame:Hide()
ns.refresh("waiting")
assert(frame:IsShown() and findText("Waiting for a drop"))
frame:Hide()
ns.refresh("state")
assert(not frame:IsShown(),"routine sync must respect a dismissed waiting board")
ns.hosting=true
ns.lootQueue={{link=loot},{link=linked}}
local confirmed
ns.openLoot=function(entry) confirmed=entry; return true end
ns.refresh("loot")
assert(frame:IsShown() and findText("Party loot · Confirm an item to open it for rolls"))
click("Next loot item")
click("Confirm")
assert(confirmed==ns.lootQueue[2])
print("PASS visible party waiting board and banker confirmation from cached loot choices")

local commandArg
ns.debugCommand=function(arg) commandArg=arg end
SlashCmdList.FOREVERRAIDDICE("debug status")
assert(commandArg=="status","debug command must be reachable from chat")
local traces={}
ForeverRaidDiceDB={lootDebug=true}
DEFAULT_CHAT_FRAME={AddMessage=function(_,line) traces[#traces+1]=line end}
ns.refresh("loot")
assert(table.concat(traces):find("Showing banker preview",1,true))
ns.refresh("loot")
assert(table.concat(traces):find("dialog is already open",1,true))
click("Cancel")
ns.view=live
live.round.closed=false
ns.refresh("loot")
assert(table.concat(traces):find("active roll",1,true))
print("PASS slash debug command and preview shown or deferred explanations")
