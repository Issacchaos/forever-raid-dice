local _, ns = ...
local rules = ns.Rules
local gold, mint, white, muted = {1,.78,.39}, {.39,.91,.80}, {.94,.96,.95}, {.62,.71,.73}
local baseFont = STANDARD_TEXT_FONT or GameFontNormal:GetFont()
local function box(parent, x,y,w,h, r,g,b,a)
    local t=parent:CreateTexture(nil,"BACKGROUND")
    t:SetPoint("TOPLEFT",x,-y)
    t:SetSize(w,h)
    t:SetColorTexture(r,g,b,a or 1)
    return t
end
local function label(parent,x,y,w,h,size,color,align)
    local f=parent:CreateFontString(nil,"OVERLAY")
    f:SetPoint("TOPLEFT",x,-y)
    f:SetSize(w,h)
    f:SetFont(baseFont,size,"")
    f:SetTextColor(unpack(color))
    f:SetJustifyH(align or "LEFT")
    f:SetWordWrap(false)
    return f
end
local function button(parent,text,x,y,w,action)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetPoint("TOPLEFT",x,-y)
    b:SetSize(w,26)
    b:SetText(text)
    b:SetScript("OnClick",action)
    return b
end
local function edit(parent,x,y,w)
    local e=CreateFrame("EditBox",nil,parent,"InputBoxTemplate")
    e:SetPoint("TOPLEFT",x,-y)
    e:SetSize(w,26)
    e:SetAutoFocus(false)
    e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    return e
end
local function enabled(widget,ok)
    if ok then widget:Enable() else widget:Disable() end
end
local function visible(widget,ok)
    if ok then widget:Show() else widget:Hide() end
end

local width,height = 680,595
local board=CreateFrame("Frame","ForeverRaidDiceBoard",UIParent)
board:SetSize(width,height)
board:SetPoint("CENTER")
board:SetFrameStrata("DIALOG")
board:SetClampedToScreen(true)
board:SetMovable(true)
board:EnableMouse(true)
board:RegisterForDrag("LeftButton")
board:SetScript("OnDragStart",function(f) f:StartMoving() end)
board:SetScript("OnDragStop",function(f) f:StopMovingOrSizing() end)
table.insert(UISpecialFrames,"ForeverRaidDiceBoard")
board:Hide()
box(board,0,0,width,height,.32,.38,.38)
box(board,1,1,width-2,height-2,.038,.064,.075)
box(board,1,1,width-2,4,.78,.59,.29)
label(board,22,13,290,31,24,gold):SetText("Raid Dice")
local bankLabel=label(board,23,43,460,18,12,muted)
local walletLabel=label(board,464,18,153,28,18,mint,"RIGHT")
button(board,"X",632,18,30,function() board:Hide() end)
local rollPane=CreateFrame("Frame",nil,board)
rollPane:SetAllPoints(board)
local bankUI={box=box,label=label,edit=edit,button=button,
    enabled=enabled,visible=visible,gold=gold,mint=mint,white=white,muted=muted}
local bankPane,drawBank=ns.createBankTab(board,bankUI)
local ledgerPane,drawLedger
local function soloBank() return ns.practice and ns.practice.soloBook end
local showingBank=false
local selectTab
local rollsTab=button(board,"Raid Rolls",201,18,98,function() selectTab(false) end)
local bankTab=button(board,"Guild Bank",305,18,106,function() selectTab(true) end)
selectTab=function(toBank)
    showingBank=toBank
    if toBank and not soloBank() and ns.bankRaidId==nil and ns.knownRaids then
        local id=ns.view and ns.view.raidId or ns.currentRaid()
        if id and ns.knownRaids()[id] then ns.bankRaidId=id end
    end
    visible(rollPane,not toBank)
    visible(bankPane,toBank and not soloBank())
    if ledgerPane then visible(ledgerPane,toBank and soloBank()) end
    enabled(rollsTab,toBank)
    enabled(bankTab,not toBank)
    if toBank and not soloBank() and ns.requestGuildRoster then ns.requestGuildRoster() end
    if ns.refresh then ns.refresh() end
end
enabled(rollsTab,false)
function ns.refreshGuildTab()
    if not showingBank or not board:IsShown() then return end
    if soloBank() then
        if not ledgerPane then ledgerPane,drawLedger=ns.createBankTab(board,bankUI,ns.testLedger) end
        bankPane:Hide()
        ledgerPane:Show()
        drawLedger()
    else
        if ledgerPane then ledgerPane:Hide() end
        bankPane:Show()
        drawBank()
    end
end
box(rollPane,16,73,648,66,.08,.13,.145)
box(rollPane,16,73,3,66,.33,.75,.65)
local itemLabel=label(rollPane,31,79,608,31,19,white)
local status=label(rollPane,31,110,608,21,13,mint)
local itemHover=CreateFrame("Frame",nil,rollPane)
itemHover:SetPoint("TOPLEFT",30,-77)
itemHover:SetSize(610,33)
itemHover:EnableMouse(true)
local demo
local function state() return demo or ns.practice or ns.view end
itemHover:SetScript("OnEnter",function(self)
    local v=state()
    local item=v and v.round and v.round.item
    if item and item:find("|Hitem:",1,true) then
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(item)
        GameTooltip:Show()
    end
end)
itemHover:SetScript("OnLeave",function() GameTooltip:Hide() end)
label(rollPane,25,146,150,22,11,muted):SetText("RAIDER")
label(rollPane,210,146,255,22,11,muted):SetText("D100 ROLLS")
label(rollPane,599,146,52,22,11,muted,"RIGHT"):SetText("BEST")

local pageSize, perLine=6,7
local slots,lines,seen,waiting,queued={}, {}, {}, {}, {}
local shownBest,byKey,displayNames={},{},{}
local diceOffset,lastBatch={},{}
local head,offset,active,elapsed,roundKey=1,0,nil,0,nil
local paint
local function pageDice(row,step)
    local line=row.raider
    if not line then return end
    diceOffset[line.name]=math.max(0,math.min(#line.dice-perLine,(diceOffset[line.name] or 0)+step))
    paint()
end
for i=1,pageSize do
    local row=CreateFrame("Frame",nil,rollPane)
    row:SetPoint("TOPLEFT",16,-(172+(i-1)*45))
    row:SetSize(648,43)
    box(row,0,0,648,43,.064,.10,.112)
    row.name=label(row,10,2,155,22,14,white)
    row.subtitle=label(row,10,23,155,16,11,muted)
    row.best=label(row,568,4,65,33,21,gold,"RIGHT")
    row.prevDice=button(row,"<",167,8,24,function() pageDice(row,-perLine) end)
    row.nextDice=button(row,">",535,8,24,function() pageDice(row,perLine) end)
    row.dice={}
    for j=1,perLine do
        local x=193+(j-1)*49
        local face=row:CreateTexture(nil,"ARTWORK")
        face:SetPoint("TOPLEFT",x,-1)
        face:SetSize(42,42)
        face:SetTexture("Interface\\AddOns\\ForeverRaidDice\\Die")
        row.dice[j]={face=face,number=label(row,x,1,42,39,13,white,"CENTER")}
        local hover=CreateFrame("Frame",nil,row)
        hover:SetPoint("TOPLEFT",x,-1)
        hover:SetSize(42,42)
        hover:EnableMouse(true)
        hover:SetScript("OnEnter",function(self)
            local die=row.raider and row.raider.dice[(diceOffset[row.raider.name] or 0)+j]
            if die then
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                GameTooltip:SetText(die.batch.caption)
                GameTooltip:Show()
            end
        end)
        hover:SetScript("OnLeave",function() GameTooltip:Hide() end)
    end
    slots[i]=row
end
local page=label(rollPane,23,446,127,24,12,muted)
local function scroll(by)
    offset=math.max(0,math.min(math.max(0,#lines-pageSize),offset+by))
end
button(rollPane,"<",446,446,35,function() scroll(1-pageSize); paint() end)
button(rollPane,">",484,446,35,function() scroll(pageSize-1); paint() end)
rollPane:EnableMouseWheel(true)
rollPane:SetScript("OnMouseWheel",function(_,delta) scroll(-delta*2); paint() end)
local replay
button(rollPane,"Replay",540,446,120,function() replay() end)
box(rollPane,16,480,648,1,.19,.26,.27)
label(rollPane,24,492,76,24,14,white):SetText("Spend")
local count=edit(rollPane,97,491,60)
count:SetNumeric(true)
count:SetText("1")
local note=label(rollPane,24,522,628,20,12,muted)
local function report(ok,err)
    if not ok and err then note:SetText(err) end
end
local simLabel=label(rollPane,157,446,116,26,12,white)
simLabel:SetText("Sim raiders (1–40)")
local simCount=edit(rollPane,277,446,47)
simCount:SetNumeric(true)
simCount:SetText("1")
local function addBatch()
    simCount:ClearFocus()
    report(ns.addSimRaider(tonumber(simCount:GetText()) or 0))
end
simCount:SetScript("OnEnterPressed",addBatch)
local addSim=button(rollPane,"Add raiders",334,446,98,addBatch)
simLabel:Hide()
simCount:Hide()
addSim:Hide()
local function selectDice(n)
    count:ClearFocus()
    if demo then
        local p=demo.round.players[ns.me]
        local ok,err=rules.play(demo,demo.round.id,ns.me,p.turn,n,math.random)
        ns.refresh("played")
        report(ok,err)
    elseif ns.practice then report(ns.submitTest(n))
    else report(ns.submit(n)) end
end
local roll=button(rollPane,"Roll dice",172,491,111,function() selectDice(tonumber(count:GetText())) end)
local pass=button(rollPane,"Pass",293,491,70,function() selectDice(0) end)
local max=button(rollPane,"All",376,491,54,function()
    local v=state()
    count:SetText(tostring(v and v.wallet[ns.me] or 0))
end)
local finish=button(rollPane,"Finish drop",535,491,125,function()
    if demo then report(rules.close(demo,math.random)); ns.refresh("close")
    elseif ns.practice then report(ns.finishTest())
    else report(ns.finish()) end
end)
local controls=label(rollPane,23,552,86,26,11,muted)
controls:SetText("BANKER")
local dialog,showDialog
local currentLoot
local host=button(rollPane,"Start bank",106,552,108,function()
    if not IsInGroup() then showDialog("test") else report(ns.start()) end
end)
local open=button(rollPane,"Open drop",222,552,105,function() showDialog(soloBank() and "practiceDrop" or "open") end)
local credit=button(rollPane,"Credit boss",335,552,115,function() showDialog(soloBank() and "practiceBoss" or "boss") end)
local function previewLoot()
    local entry=ns.lootQueue and ns.lootQueue[1]
    if not entry then return end
    showDialog("loot",entry.link)
    currentLoot=entry
    ns.lootTrace("Showing banker preview for %s.",entry.link)
end
local lootButton=button(rollPane,"Loot",454,552,78,previewLoot)
lootButton:Hide()
local startDemo
local demoButton=button(rollPane,"Test drop",535,552,125,function()
    if demo then demo=nil; ns.refresh("return")
    elseif ns.practice then ns.leaveTest()
    else showDialog("test") end
end)

dialog=CreateFrame("Frame",nil,rollPane)
dialog:SetPoint("CENTER")
dialog:SetSize(470,142)
dialog:SetFrameLevel(board:GetFrameLevel()+12)
dialog:EnableMouse(true)
box(dialog,0,0,470,142,.37,.45,.44)
box(dialog,1,1,468,140,.07,.105,.12)
local prompt=label(dialog,17,8,438,27,15,gold)
local input=edit(dialog,21,49,426)
local mode,index
local picker=CreateFrame("Frame",nil,dialog)
picker:SetPoint("TOPLEFT",0,-140)
picker:SetSize(470,83)
picker:EnableMouse(true)
box(picker,0,0,470,83,.37,.45,.44)
box(picker,1,0,468,82,.07,.105,.12)
label(picker,16,5,80,26,13,gold):SetText("Solo raid")
local picked,choices=nil,{}
local function pick(id)
    picked=id
    for key,b in pairs(choices) do enabled(b,key~=(id or 0)) end
end
choices[0]=button(picker,"Auto",99,5,66,function() pick(nil) end)
choices[409]=button(picker,ns.testRaids[409],170,5,122,function() pick(409) end)
choices[469]=button(picker,ns.testRaids[469],297,5,154,function() pick(469) end)
button(picker,"Start test bank",299,44,152,function()
    local ok,err=ns.startSoloBank(picked)
    if ok then dialog:Hide() else prompt:SetText(err) end
end)
label(picker,16,43,275,28,12,muted):SetText("Start with a bank, or confirm an item above.")
local nextLoot=button(dialog,"Next loot item",15,94,130,function()
    if mode=="loot" then
        if #ns.lootQueue>0 then
            index=index%#ns.lootQueue+1
            currentLoot=ns.lootQueue[index]
            input:SetText(currentLoot.link)
        end
        return
    end
    local items={}
    for i=1,GetNumLootItems() do
        local link=GetLootSlotLink(i)
        if link then items[#items+1]=link end
    end
    if #items==0 then prompt:SetText("Open the boss loot window or enter an item name."); return end
    index=index%#items+1
    input:SetText(items[index])
end)
local skipLoot=button(dialog,"Skip item",153,94,91,function()
    if currentLoot then ns.lootTrace("Banker skipped %s.",currentLoot.link) end
    ns.dismissLoot(currentLoot)
    dialog:Hide()
    ns.refresh("loot")
end)
local function confirm()
    local value=input:GetText():match("^%s*(.-)%s*$")
    if value=="" then return end
    local ok,err
    if mode=="loot" and currentLoot and value==currentLoot.link then ok,err=ns.openLoot(currentLoot)
    elseif mode=="test" then ok,err=ns.startTest(value,picked)
    elseif mode=="practiceDrop" then ok,err=ns.openTestDrop(value)
    elseif mode=="practiceBoss" then ok,err=ns.creditTestBoss(value)
    elseif mode=="boss" then ok,err=ns.award(value) else ok,err=ns.open(value) end
    if ok then dialog:Hide() else prompt:SetText(err) end
end
button(dialog,"Cancel",259,94,83,function() dialog:Hide() end)
button(dialog,"Confirm",349,94,103,confirm)
input:SetScript("OnEnterPressed",confirm)
dialog:Hide()
showDialog=function(action,link)
    mode,index,currentLoot=action,action=="loot" and 1 or 0,nil
    local isBoss=action=="boss" or action=="practiceBoss"
    pick(nil)
    visible(picker,action=="test" and not IsInGroup())
    prompt:SetText((action=="test" or action=="practiceDrop") and "Test drop · Shift-click an item or enter its name" or
        action=="practiceBoss" and "Practice bank · Enter the boss name to award one die each" or
        action=="loot" and "Party loot · Confirm an item to open it for rolls" or
        action=="open" and "Open live drop · Shift-click an item or enter its name" or "Credit one die for this boss")
    visible(nextLoot,not isBoss)
    visible(skipLoot,action=="loot")
    input:SetText(link or "")
    dialog:Show()
    input:SetFocus()
end
local function nextDropMode()
    local v=state()
    if demo or not ns.me or (v and v.round and not v.round.closed) then return end
    if soloBank() then return "practiceDrop" end
    if ns.hosting and not ns.practice then return "open" end
    if not IsInGroup() or ns.me==ns.leader then return "test" end
end
local function pickLinkedItem(link)
    if not rollPane:IsVisible() or not IsModifiedClick("CHATLINK") then return end
    if type(link)~="string" or not link:match("|Hitem:%d+[^|]*|h.-|h") then return end
    local activeChat=ChatFrameUtil and ChatFrameUtil.GetActiveWindow or ChatEdit_GetActiveWindow
    if activeChat and activeChat() then return end
    if dialog:IsVisible() then
        if mode~="boss" and mode~="practiceBoss" and input:GetText()~=link then input:SetText(link) end
    else
        local action=nextDropMode()
        if action then showDialog(action,link) end
    end
end
if hooksecurefunc then
    if HandleModifiedItemClick then hooksecurefunc("HandleModifiedItemClick",pickLinkedItem) end
    if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink",pickLinkedItem) end
    if ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil,"InsertLink",pickLinkedItem) end
    if SetItemRef then hooksecurefunc("SetItemRef",function(_,text) pickLinkedItem(text) end) end
end

local function addBatch(line,caption,values,id,tie)
    for first=1,#values,perLine do
        local key=line.name.."/"..id.."/"..first
        local batch={name=line.name,key=key,caption=caption,tie=tie,start=#line.dice+1,best=0}
        byKey[key]=batch
        for j=first,math.min(#values,first+perLine-1) do
            line.dice[#line.dice+1]={value=values[j],batch=batch}
            batch.best=math.max(batch.best,values[j])
        end
        batch.finish=#line.dice
        if not seen[key] and not waiting[key] then
            queued[#queued+1]=key
            waiting[key]=true
        end
    end
end

local function rankRaiders(r)
    local winner=r.closed and not active and head>#queued and r.winner
    table.sort(lines,function(a,b)
        if a.name==b.name then return false end
        if a.name==winner or b.name==winner then return a.name==winner end
        local x,y=shownBest[a.name] or 0,shownBest[b.name] or 0
        if x~=y then return x>y end
        return a.order<b.order
    end)
end

local function rebuild()
    lines,byKey,displayNames={},{},{}
    local v=state()
    local r=v and v.round
    local key=r and (v.key..":"..r.id)
    if key~=roundKey then
        roundKey,offset,seen,waiting,queued,head,active=key,0,{},{},{},1,nil
        shownBest,diceOffset,lastBatch={},{},{}
    end
    if not r then return end
    local names,counts={},{}
    for name in pairs(r.players) do
        names[#names+1]=name
        local short=name:match("^[^-]+")
        counts[short]=(counts[short] or 0)+1
    end
    if v.simCount then
        table.sort(names,function(a,b)
            return (r.players[a].simIndex or 0)<(r.players[b].simIndex or 0)
        end)
    else table.sort(names) end
    local byName={}
    for i,name in ipairs(names) do
        local short=name:match("^[^-]+")
        displayNames[name]=counts[short]==1 and short or name
        local p=r.players[name]
        local line={name=name,order=i,dice={},idle=p.passed and "Passed" or "Choosing dice"}
        lines[i],byName[name]=line,line
        for batch,values in ipairs(p.rolls) do
            addBatch(line,batch==1 and "Initial roll" or ("Reroll "..(batch-1)),values,batch)
        end
    end
    for i,scores in ipairs(r.ties) do
        for _,name in ipairs(names) do
            if scores[name] then addBatch(byName[name],"Free tiebreak "..i,{scores[name]},"T"..i,true) end
        end
    end
    rankRaiders(r)
    scroll(0)
end

local function drawRow(row,line)
    row.raider=line
    row.name:SetText(displayNames[line.name])
    local start=diceOffset[line.name] or 0
    local current=byKey[active]
    local caption=current and current.name==line.name and current.caption or lastBatch[line.name]
    local total=#line.dice
    if total>perLine then
        caption=(caption or "Dice").." · "..(start+1).."–"..math.min(start+perLine,total).." of "..total
    end
    row.subtitle:SetText(caption or (total>0 and "Waiting to roll" or line.idle))
    visible(row.prevDice,total>perLine)
    visible(row.nextDice,total>perLine)
    enabled(row.prevDice,start>0)
    enabled(row.nextDice,start+perLine<total)
    local best=shownBest[line.name]
    row.best:SetText(best or (total>0 and "…" or "—"))
    for j,d in ipairs(row.dice) do
        local index=start+j
        local die=line.dice[index]
        visible(d.face,die)
        visible(d.number,die)
        if die then
            local batch,value=die.batch,die.value
            local playing=batch.key==active
            local hidden=waiting[batch.key] and not playing
            local progress=playing and math.max(0, math.min(1,(elapsed-(index-batch.start)*.055)/.65)) or 1
            local moving=playing and progress<1
            local angle=moving and math.sin(progress*13+j)*.67*(1-progress) or 0
            local shown=value
            if moving then shown=(math.floor(elapsed*24)*17+j*23+index)%100+1
            elseif hidden then shown="·" end
            local tint=(moving or hidden) and muted or ((value==best and not batch.tie) and gold or mint)
            local id=state().raidId
            if id and not hidden then d.face:SetVertexColor(ns.raidColor(id))
            else d.face:SetVertexColor(unpack(tint)) end
            d.number:SetTextColor(unpack(id and value==best and not moving and not hidden and not batch.tie and gold or white))
            d.face:SetRotation(angle)
            d.number:SetText(shown)
        end
    end
end

paint=function()
    local v=state()
    local r=v and v.round
    for i,row in ipairs(slots) do
        local line=lines[i==1 and 1 or offset+i]
        visible(row,line)
        if line then drawRow(row,line) end
    end
    page:SetText(#lines>0 and (#lines..(#lines==1 and " raider" or " raiders")) or "")
    if r and r.closed then
        if active or head<=#queued then status:SetText("Drop closed  ·  revealing dice")
        elseif r.winner then
            local suffix=#r.ties>0 and ("  ·  tiebreak "..r.ties[#r.ties][r.winner]) or ""
            status:SetText(displayNames[r.winner].." wins with "..r.players[r.winner].best..suffix)
        else status:SetText("Drop closed  ·  no rolls submitted") end
    elseif r and lines[1] and shownBest[lines[1].name] then
        local leader=lines[1].name
        local best=shownBest[leader]
        if lines[2] and shownBest[lines[2].name]==best then status:SetText("Tied for the lead at "..best)
        else status:SetText(displayNames[leader].." leads with "..best) end
    elseif r then status:SetText("Open for rolls  ·  highest d100 wins")
    end
end

replay=function()
    seen,waiting,queued,head,active={},{},{},1,nil
    shownBest,diceOffset,lastBatch={},{},{}
    offset=0
    rebuild()
    paint()
end
board:SetScript("OnUpdate",function(_,dt)
    if showingBank then return end
    if not active and head<=#queued then
        active,elapsed=queued[head],0
        head=head+1
        local batch=byKey[active]
        diceOffset[batch.name]=math.max(0,batch.finish-perLine)
        for i,line in ipairs(lines) do
            if line.name==batch.name then
                if i>1 and (i<=offset+1 or i>offset+pageSize) then
                    offset=math.min(i-2,math.max(0,#lines-pageSize))
                end
                break
            end
        end
    end
    if active then
        elapsed=elapsed+dt
        if elapsed>=1.03 then
            local batch=byKey[active]
            if not batch.tie then shownBest[batch.name]=math.max(shownBest[batch.name] or 0,batch.best) end
            lastBatch[batch.name]=batch.caption
            waiting[active],seen[active],active=nil,true,nil
            if head>#queued then queued,head={},1 end
            rankRaiders(state().round)
        end
        paint()
    end
end)

function ns.refresh(change)
    if change=="waiting" or change=="start" then
        demo=nil
        dialog:Hide()
        if showingBank then selectTab(false) end
        board:Show()
    end
    if change=="open" or change=="testOpen" then
        demo=nil
        dialog:Hide()
        count:SetText("1")
        if showingBank then selectTab(false) end
        board:Show()
    end
    local v=state()
    local r=v and v.round
    local lootCount=ns.lootQueue and #ns.lootQueue or 0
    local mayPreview=ns.hosting and not ns.practice and not demo and (not r or r.closed) and lootCount>0
    visible(lootButton,mayPreview)
    if mayPreview then
        lootButton:SetText("Loot ("..lootCount..")")
        if (change=="loot" or change=="close") and not dialog:IsVisible() then
            if showingBank then selectTab(false) end
            board:Show()
            previewLoot()
        elseif change=="loot" then
            ns.lootTrace("Preview deferred because a dialog is already open. Use the Loot button to review queued items.")
        end
    elseif change=="loot" and lootCount>0 then
        if demo then ns.lootTrace("Preview deferred while the demo is active.")
        elseif r and not r.closed then ns.lootTrace("Preview deferred until the active roll finishes.") end
    elseif mode=="loot" and dialog:IsVisible() and not ns.hosting then dialog:Hide() end
    bankTab:SetText(soloBank() and "Test ledger" or "Guild Bank")
    if showingBank then
        if soloBank() then
            bankLabel:SetText("Practice ledger  ·  "..(ns.practice.raidName or "General").." dice")
            walletLabel:SetTextColor(ns.raidColor(ns.practice.raidId))
            walletLabel:SetText((ns.practice.wallet[ns.me] or 0).." dice saved")
            ns.refreshGuildTab()
            return
        end
        local raid=ns.knownRaids and ns.knownRaids()[ns.bankRaidId]
        bankLabel:SetText((ns.guildName or "Guild Bank").."  ·  "..(raid or "General").." dice")
        walletLabel:SetTextColor(ns.raidColor(ns.bankRaidId))
        local n=ns.guildFundsFor and ns.guildFundsFor(ns.bankRaidId) or ns.guildFunds or 0
        walletLabel:SetText(n..(n==1 and " die saved" or " dice saved"))
        ns.refreshGuildTab()
        return
    end
    local mine=r and r.players[ns.me]
    local funds=v and (v.wallet[ns.me] or 0) or ns.guildFunds or 0
    local practice=not demo and ns.practice
    local pending=(practice and ns.testPending) or (not practice and not demo and ns.pending)
    local canPlay=mine and not r.closed and not pending
    local guildName=v and v.guildName or (not v and ns.guildName)
    local owner=guildName and (guildName.." guild bank") or "Raid bank"
    local currency=v and v.raidName
    bankLabel:SetText(demo and "Practice bank" or practice and ("Test mode  ·  "..(currency or "practice").." dice") or
        (owner.."  ·  "..(currency or "General").." dice"))
    walletLabel:SetTextColor(ns.raidColor(v and v.raidId))
    walletLabel:SetText(funds..(funds==1 and " die saved" or " dice saved"))
    itemLabel:SetText(r and r.item or "Waiting for a drop")
    if not r then
        status:SetText(v and "Bank open  ·  waiting for loot" or
            (ns.me and ns.me==ns.leader and "Click Start bank to host party rolls" or "Waiting for the group leader to start the bank"))
    elseif not r.closed then status:SetText("Open for rolls  ·  highest d100 wins") end
    roll:SetText(mine and mine.best>0 and "Reroll" or "Roll dice")
    enabled(roll,canPlay and funds>0)
    enabled(max,canPlay and funds>0)
    enabled(pass,canPlay and mine.best==0 and not mine.passed)
    enabled(finish,(demo or practice and (not practice.route or ns.me==ns.leader) or not practice and ns.hosting) and r and not r.closed)
    local canBank=not demo and (soloBank() or (not practice and ns.hosting))
    enabled(host,not practice and not demo and not ns.hosting and ns.me and (not IsInGroup() or ns.leader==ns.me))
    enabled(open,canBank and (not r or r.closed))
    enabled(credit,canBank)
    local soloTest=practice and not practice.route and (not r or not r.closed)
    visible(simLabel,soloTest)
    visible(simCount,soloTest)
    visible(addSim,soloTest)
    demoButton:SetText(demo and "Leave demo" or practice and "Leave test" or "Test drop")
    if pending then note:SetText("Waiting for the banker to confirm your selection…")
    elseif soloBank() then note:SetText("Practice bank  ·  Credit a boss, open a drop, or view balances and history in Test ledger.")
    elseif practice then note:SetText("Test mode uses 10 practice dice per player. Guild balances and history stay separate.")
    elseif demo then note:SetText("Practice dice  ·  spend freely here. Your raid balance is separate.")
    elseif ns.guildSyncing then note:SetText("Syncing balances with online guildmates…")
    elseif v and v.lastBoss then note:SetText("Last boss credited  ·  "..v.lastBoss)
    elseif nextDropMode()=="open" then note:SetText("Shift-click an item to prepare the next live drop.")
    elseif nextDropMode()=="test" then note:SetText("Shift-click an item to prepare a test drop.")
    else note:SetText("Earn one die per boss. Passing keeps your dice for another drop.") end
    rebuild()
    paint()
end

startDemo=function()
    demo=rules.bank()
    demo.key="practice"
    local party={[ns.me]=true,["Fenwick-Practice"]=true,["Mira-Practice"]=true}
    for name in pairs(party) do demo.wallet[name]=6 end
    local r=rules.open(demo,"Practice drop  ·  Onyxia's Tooth Pendant",party)
    rules.play(demo,r.id,"Fenwick-Practice",0,3,math.random)
    rules.play(demo,r.id,"Mira-Practice",0,2,math.random)
    rules.play(demo,r.id,"Mira-Practice",1,1,math.random)
    count:SetText("1")
    board:Show()
    ns.refresh("demo")
    replay()
end
board:SetScript("OnShow",function()
    board:SetScale(math.min(1,(UIParent:GetWidth()-16)/width,(UIParent:GetHeight()-16)/height))
    ns.refresh()
end)
SLASH_FOREVERRAIDDICE1="/frd"
SLASH_FOREVERRAIDDICE2="/raiddice"
SlashCmdList.FOREVERRAIDDICE=function(message)
    local cmd,arg=message:match("^%s*(%S*)%s*(.-)%s*$")
    cmd=cmd:lower()
    if cmd=="debug" then ns.debugCommand(arg)
    elseif cmd=="bank" then board:Show(); selectTab(true)
    elseif cmd=="test" then
        demo=nil
        selectTab(false)
        board:Show()
        if arg=="" then showDialog("test") else report(ns.startTest(arg)) end
    elseif cmd=="demo" then selectTab(false); startDemo()
    elseif cmd=="host" or cmd=="boss" or cmd=="open" or cmd=="close" then
        demo=nil
        selectTab(false)
        board:Show()
        if cmd=="host" and soloBank() then ns.refresh()
        elseif cmd=="host" and not IsInGroup() then showDialog("test")
        elseif cmd=="host" then report(ns.start())
        elseif cmd=="close" then
            if ns.practice then report(ns.finishTest()) else report(ns.finish()) end
        elseif soloBank() then
            if arg=="" then showDialog(cmd=="boss" and "practiceBoss" or "practiceDrop")
            elseif cmd=="open" then report(ns.openTestDrop(arg))
            else report(ns.creditTestBoss(arg)) end
        elseif arg=="" then showDialog(cmd)
        elseif cmd=="open" then report(ns.open(arg))
        else report(ns.award(arg)) end
    elseif cmd=="" then visible(board,not board:IsShown())
    else ns.notice("/frd, /frd debug [on|off|status], /frd bank, /frd test [item], /frd demo, /frd host, /frd boss <name>, /frd open <item>, /frd close") end
end
