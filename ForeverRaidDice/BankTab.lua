local _, ns=...
local kinds={boss="Boss credit",roll="Loot roll",reroll="Paid reroll",adjust="Officer adjustment",result="Drop result"}

local function makePager(panel,ui,x,w,turn)
    local prev=ui.button(panel,"<",x,433,33,function() turn(-1) end)
    local text=ui.label(panel,x+35,433,w-70,26,12,ui.muted,"CENTER")
    local nextButton=ui.button(panel,">",x+w-33,433,33,function() turn(1) end)
    return function(page,pages)
        text:SetText(page.." / "..pages)
        ui.enabled(prev,page>1)
        ui.enabled(nextButton,page<pages)
    end
end

local function createBalances(parent,ui,data)
    local panel=CreateFrame("Frame",nil,parent)
    panel:SetPoint("TOPLEFT",0,-34)
    panel:SetSize(648,472)
    local selected,scope,memberPage,historyPage=nil,nil,1,1
    local memberRows,activityRows={},{}
    local draw
    local gold,mint,white,muted=ui.gold,ui.mint,ui.white,ui.muted
    ui.box(panel,0,0,225,472,.064,.10,.112)
    ui.box(panel,234,0,414,472,.064,.10,.112)
    ui.label(panel,12,7,160,21,13,gold):SetText("Characters")
    ui.label(panel,165,7,48,21,12,muted,"RIGHT"):SetText("Dice")
    local search=ui.edit(panel,17,33,193)
    local hint=ui.label(search,3,0,176,26,12,muted)
    hint:SetText("Search characters")
    search:SetScript("OnTextChanged",function()
        ui.visible(hint,search:GetText()=="")
        memberPage=1
        if draw then draw() end
    end)
    local who=ui.label(panel,246,7,288,28,18,gold)
    local balance=ui.label(panel,537,7,98,28,16,mint,"RIGHT")
    local summary=ui.label(panel,246,40,275,19,12,muted)
    local message=ui.label(panel,246,91,388,26,13,muted)
    local dialog=CreateFrame("Frame",nil,panel)
    dialog:SetPoint("CENTER")
    dialog:SetSize(440,218)
    dialog:SetFrameLevel(panel:GetFrameLevel()+15)
    dialog:EnableMouse(true)
    ui.box(dialog,0,0,440,218,.35,.45,.43)
    ui.box(dialog,1,1,438,216,.055,.09,.10)
    local heading=ui.label(dialog,15,9,410,28,17,gold)
    ui.label(dialog,16,49,120,24,13,white):SetText("Number of dice")
    local quantity=ui.edit(dialog,153,48,93)
    quantity:SetNumeric(true)
    ui.label(dialog,16,84,200,20,13,white):SetText("Reason for the change")
    local reason=ui.edit(dialog,21,107,396)
    reason:SetMaxBytes(200)
    local feedback=ui.label(dialog,16,136,407,37,12,muted)
    feedback:SetWordWrap(true)
    local recipient,draftScope,draftRaid
    local function dismiss()
        recipient,draftScope=nil,nil
        quantity:ClearFocus()
        reason:ClearFocus()
        dialog:Hide()
    end
    local function submit(sign)
        if not recipient then return end
        local n=tonumber(quantity:GetText():match("^%s*(%d+)%s*$") or "")
        if not n or n<1 then feedback:SetText("Enter a positive whole number of dice."); return end
        if draftRaid~=data.bankRaidId then dismiss(); return end
        local ok,err=data.adjustDice(recipient,n*sign,reason:GetText(),draftScope,draftRaid)
        if not ok then feedback:SetText(err); return end
        dismiss()
        historyPage=1
        draw()
    end
    ui.button(dialog,"Add dice",16,178,113,function() submit(1) end)
    ui.button(dialog,"Remove dice",137,178,128,function() submit(-1) end)
    ui.button(dialog,"Cancel",323,178,100,dismiss)
    dialog:Hide()
    panel:SetScript("OnHide",dismiss)
    local adjust=ui.button(panel,"Adjust dice",524,36,112,function()
        if not selected or not data.canAdjustDice or not data.canAdjustDice() then return end
        recipient,draftScope,draftRaid=selected,data.guildScope,data.bankRaidId
        heading:SetText("Adjust dice for "..recipient)
        quantity:SetText("")
        reason:SetText("")
        local name=draftRaid and data.knownRaids and data.knownRaids()[draftRaid]
        feedback:SetText(name and ("Adjusting "..name.." dice. Your character and reason will be recorded.")
            or "The player’s history will show your character and reason.")
        dialog:Show()
        quantity:SetFocus()
    end)
    local memberCount,historyCount=12,8
    for i=1,memberCount do
        local b=CreateFrame("Button",nil,panel)
        b:SetPoint("TOPLEFT",5,-(69+(i-1)*29))
        b:SetSize(215,28)
        b.selected=ui.box(b,0,0,215,28,.13,.23,.24)
        b.name=ui.label(b,6,0,165,28,12,white)
        b.coins=ui.label(b,171,0,36,28,14,mint,"RIGHT")
        b:SetHighlightTexture("Interface/QuestFrame/UI-QuestTitleHighlight")
        b:SetScript("OnClick",function(self)
            selected=self.character
            historyPage=1
            draw()
        end)
        memberRows[i]=b
    end
    for i=1,historyCount do
        local row=CreateFrame("Frame",nil,panel)
        row:SetSize(402,41)
        row:SetPoint("TOPLEFT",240,-(72+(i-1)*43))
        ui.box(row,0,0,402,41,.079,.123,.135)
        row.title=ui.label(row,7,2,321,22,14,white)
        row.detail=ui.label(row,7,23,382,17,11,muted)
        row.amount=ui.label(row,329,4,65,26,16,mint,"RIGHT")
        row:EnableMouse(true)
        row:SetScript("OnEnter",function(self)
            if not self.entry then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            if self.entry.kind=="adjust" then
                GameTooltip:SetText("Officer adjustment")
                GameTooltip:AddLine(self.entry.actor,1,.8,.4)
                GameTooltip:AddLine((self.entry.label:gsub("|","||")),1,1,1,true)
                GameTooltip:Show()
                return
            end
            local link=self.entry.label:match("(|Hitem:[^|]+|h.-|h)")
            if link then GameTooltip:SetHyperlink(link)
            else GameTooltip:SetText(self.entry.label) end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave",function() GameTooltip:Hide() end)
        activityRows[i]=row
    end
    local memberPager=makePager(panel,ui,10,205,function(by) memberPage=memberPage+by; draw() end)
    local activityPager=makePager(panel,ui,249,383,function(by) historyPage=historyPage+by; draw() end)

    draw=function()
        if not data.guildDirectory then return end
        if scope~=data.guildScope then
            scope,selected,memberPage,historyPage=data.guildScope,nil,1,1
            if search:GetText()~="" then search:SetText("") end
        end
        local funds=data.guildDirectory()
        local names={}
        local filter=search:GetText():lower()
        for name in pairs(funds) do
            if name:lower():find(filter,1,true) then names[#names+1]=name end
        end
        table.sort(names,function(a,b)
            if funds[a]~=funds[b] then return funds[a]>funds[b] end
            return a<b
        end)
        if not selected or funds[selected]==nil or not selected:lower():find(filter,1,true) then
            selected=(funds[data.me] and data.me:lower():find(filter,1,true)) and data.me or names[1]
            historyPage=1
            for i,name in ipairs(names) do
                if name==selected then memberPage=math.ceil(i/memberCount); break end
            end
        end
        local pages=math.max(1,math.ceil(#names/memberCount))
        memberPage=math.max(1,math.min(memberPage,pages))
        memberPager(memberPage,pages)
        for i,row in ipairs(memberRows) do
            local name=names[(memberPage-1)*memberCount+i]
            ui.visible(row,name)
            if name then
                row.character=name
                row.name:SetText(name)
                row.coins:SetText(funds[name])
                ui.visible(row.selected,name==selected)
            end
        end
        who:SetText(selected or (data.guildName or "Guild Bank"))
        local allowed=selected and data.canAdjustDice and data.canAdjustDice()
        ui.visible(adjust,allowed)
        if recipient and (not allowed or recipient~=selected or draftScope~=data.guildScope or draftRaid~=data.bankRaidId) then dismiss() end
        balance:SetText(selected and (funds[selected]..(funds[selected]==1 and " die" or " dice")) or "")
        summary:SetText((data.guildSyncing or data.historySyncing) and "Syncing guild records…" or "Dice activity  ·  newest first")
        local rows,remainder={},0
        if selected then rows,remainder=data.guildActivity(selected) end
        local rowCount=#rows+(remainder~=0 and 1 or 0)
        local total=math.max(1,math.ceil(rowCount/historyCount))
        historyPage=math.max(1,math.min(historyPage,total))
        activityPager(historyPage,total)
        message:SetText(not data.guildName and "Join a guild to view its dice bank." or
            (not selected and "No matching characters." or "No recorded dice activity."))
        ui.visible(message,rowCount==0)
        for i,row in ipairs(activityRows) do
            local index=(historyPage-1)*historyCount+i
            local e=rows[index]
            if remainder~=0 and index==rowCount then e={label="Unitemized balance",amount=remainder} end
            ui.visible(row,e)
            row.entry=e
            if e then
                row.title:SetText(e.kind=="adjust" and (e.label:gsub("|","||")) or e.label)
                row.amount:SetText(string.format("%+d",e.amount))
                row.amount:SetTextColor(unpack(e.amount>0 and mint or gold))
                local caption=e.kind=="adjust" and ("Officer  ·  "..e.actor) or kinds[e.kind]
                row.detail:SetText(e.kind and (caption.."  ·  "..date("%Y-%m-%d %H:%M",e.at))
                    or "Balance without a recorded boss or drop")
            end
        end
    end
    panel:Hide()
    return panel,draw
end

local function createDropDetails(parent,ui,back)
    local panel=CreateFrame("Frame",nil,parent)
    panel:SetPoint("TOPLEFT")
    panel:SetSize(648,472)
    ui.box(panel,0,0,648,472,.064,.10,.112)
    local title=ui.label(panel,12,7,474,28,18,ui.gold)
    ui.button(panel,"Back to history",504,9,132,back)
    local outcome=ui.label(panel,12,42,622,23,15,ui.mint)
    ui.label(panel,13,76,176,19,11,ui.muted):SetText("PLAYER")
    ui.label(panel,203,76,104,19,11,ui.muted):SetText("SELECTION")
    ui.label(panel,316,76,245,19,11,ui.muted):SetText("D100 RESULTS")
    ui.label(panel,576,76,57,19,11,ui.muted,"RIGHT"):SetText("BEST")
    local slots,lines,page={}, {},1
    local pageSize=9
    for i=1,pageSize do
        local row=CreateFrame("Frame",nil,panel)
        row:SetPoint("TOPLEFT",6,-(101+(i-1)*36))
        row:SetSize(636,34)
        ui.box(row,0,0,636,34,.079,.123,.135)
        row.name=ui.label(row,7,0,180,34,12,ui.white)
        row.stage=ui.label(row,197,0,110,34,12,ui.muted)
        row.faces=ui.label(row,310,0,257,34,14,ui.white)
        row.best=ui.label(row,570,0,57,34,15,ui.gold,"RIGHT")
        slots[i]=row
    end
    local paint
    local pager=makePager(panel,ui,438,196,function(by) page=page+by; paint() end)
    paint=function()
        local pages=math.max(1,math.ceil(#lines/pageSize))
        page=math.max(1,math.min(page,pages))
        pager(page,pages)
        for i,row in ipairs(slots) do
            local line=lines[(page-1)*pageSize+i]
            ui.visible(row,line)
            if line then
                row.name:SetText(line.name)
                row.stage:SetText(line.stage)
                row.faces:SetText(line.faces or "—")
                row.best:SetText(line.best)
            end
        end
    end
    local function display(entry,round,firstPage)
        lines={}
        if firstPage then page=1 end
        title:SetText(entry.raidName and (entry.raidName.."  ·  "..entry.label) or entry.label)
        if not round then
            outcome:SetText(entry.dropStream and "Waiting for the banker’s final results to sync."
                or "Individual dice and the winner were not saved for this entry.")
        else
            outcome:SetText(not round.closed and "Rolling is open" or
                (round.winner and ("Roll winner  ·  "..round.winner) or "No winner  ·  no dice rolled"))
            local names={}
            for name in pairs(round.players) do names[#names+1]=name end
            table.sort(names,function(a,b)
                local x,y=round.players[a].best,round.players[b].best
                if x~=y then return x>y end
                return a<b
            end)
            for _,name in ipairs(names) do
                local p=round.players[name]
                if #p.rolls==0 then
                    lines[#lines+1]={name=name,stage=p.passed and "Passed" or (round.closed and "No submission" or "Choosing dice"),best="—"}
                end
                for n,batch in ipairs(p.rolls) do
                    local stage=n==1 and "Initial roll" or ("Reroll "..(n-1))
                    for first=1,#batch,7 do
                        lines[#lines+1]={name=name,stage=stage,best=p.best,
                            faces=table.concat(batch,", ",first,math.min(first+6,#batch))}
                    end
                end
            end
            for i,scores in ipairs(round.ties) do
                for _,name in ipairs(names) do
                    if scores[name] then
                        lines[#lines+1]={name=name,stage="Tiebreak "..i,faces=scores[name],best=round.players[name].best}
                    end
                end
            end
        end
        paint()
    end
    panel:Hide()
    return panel,display
end

local function createGuildHistory(parent,ui,data)
    local root=CreateFrame("Frame",nil,parent)
    root:SetPoint("TOPLEFT",0,-34)
    root:SetSize(648,472)
    local panel=CreateFrame("Frame",nil,root)
    panel:SetAllPoints(root)
    ui.box(panel,0,0,648,472,.064,.10,.112)
    local page,scope,draw=1,nil,nil
    local selected
    local details,display=createDropDetails(root,ui,function()
        selected=nil
        draw()
    end)
    local resetting=false
    local adjustmentsOnly=false
    local function mode(only)
        adjustmentsOnly=only
        page=1
        draw()
    end
    ui.label(panel,12,4,194,18,12,ui.gold):SetText("Show")
    local allButton=ui.button(panel,"All activity",10,25,87,function() mode(false) end)
    local adjustButton=ui.button(panel,"Adjustments only",100,25,125,function() mode(true) end)
    local function filter(x,title,placeholder)
        ui.label(panel,x,4,136,18,12,ui.gold):SetText(title)
        local field=ui.edit(panel,x+4,25,134)
        local hint=ui.label(field,3,0,124,26,12,ui.muted)
        hint:SetText(placeholder)
        field:SetScript("OnTextChanged",function()
            ui.visible(hint,field:GetText()=="")
            if not resetting then page=1; draw() end
        end)
        return field
    end
    local officer=filter(238,"Officer","Any officer")
    local player=filter(385,"Player","Any player")
    local function clear()
        resetting=true
        officer:SetText("")
        player:SetText("")
        resetting=false
        adjustmentsOnly=false
        page=1
    end
    local clearButton=ui.button(panel,"Clear filters",535,25,102,function() clear(); draw() end)
    ui.label(panel,13,58,160,18,11,ui.muted):SetText("ACTIVITY")
    ui.label(panel,192,58,160,18,11,ui.muted):SetText("PLAYER")
    ui.label(panel,379,58,60,18,11,ui.muted,"RIGHT"):SetText("DICE")
    ui.label(panel,463,58,170,18,11,ui.muted,"RIGHT"):SetText("WHEN")
    local pageSize,rows=8,{}
    for i=1,pageSize do
        local row=CreateFrame("Button",nil,panel)
        row:SetPoint("TOPLEFT",6,-(80+(i-1)*43))
        row:SetSize(636,41)
        ui.box(row,0,0,636,41,.079,.123,.135)
        row.activityType=ui.label(row,7,2,172,18,13,ui.white)
        row.player=ui.label(row,186,2,178,18,13,ui.white)
        row.amount=ui.label(row,365,2,68,18,14,ui.mint,"RIGHT")
        row.when=ui.label(row,444,2,183,18,12,ui.muted,"RIGHT")
        row.subject=ui.label(row,7,21,420,18,12,ui.muted)
        row.officer=ui.label(row,432,21,195,18,12,ui.muted,"RIGHT")
        row:EnableMouse(true)
        row:SetScript("OnClick",function(self)
            local e=self.entry
            if e and (e.kind=="roll" or e.kind=="reroll" or e.kind=="result") then
                selected=e
                panel:Hide()
                details:Show()
                display(e,data.dropResult(e),true)
            end
        end)
        row:SetScript("OnEnter",function(self)
            local e=self.entry
            if not e then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            local link=(e.kind=="roll" or e.kind=="reroll" or e.kind=="result") and e.label:match("(|Hitem:[^|]+|h.-|h)")
            if link then GameTooltip:SetHyperlink(link)
            else
                GameTooltip:SetText(kinds[e.kind].."  ·  "..(e.player or "No winner"))
                if e.actor then GameTooltip:AddLine("By "..e.actor,1,.8,.4) end
                GameTooltip:AddLine((e.label:gsub("|","||")),1,1,1,true)
            end
            if e.raidName then GameTooltip:AddLine(e.raidName.." dice",data.raidColor(e.raidId)) end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave",function() GameTooltip:Hide() end)
        rows[i]=row
    end
    local empty=ui.label(panel,12,100,624,26,13,ui.muted,"CENTER")
    local count=ui.label(panel,12,433,394,26,12,ui.muted)
    local pager=makePager(panel,ui,439,195,function(by) page=page+by; draw() end)
    draw=function()
        if scope~=data.guildScope then scope=data.guildScope; selected=nil; clear() end
        ui.visible(panel,not selected)
        ui.visible(details,selected)
        if selected then display(selected,data.dropResult(selected)); return end
        local a,b=officer:GetText(),player:GetText()
        local filtered=a:find("%S") or b:find("%S")
        ui.enabled(allButton,adjustmentsOnly)
        ui.enabled(adjustButton,not adjustmentsOnly)
        ui.enabled(clearButton,adjustmentsOnly or a~="" or b~="")
        local entries=data.guildHistory(a,b,adjustmentsOnly)
        local pages=math.max(1,math.ceil(#entries/pageSize))
        page=math.max(1,math.min(page,pages))
        pager(page,pages)
        local onlyEdits=adjustmentsOnly or a:find("%S")
        local unit=onlyEdits and (#entries==1 and " adjustment" or " adjustments") or (#entries==1 and " entry" or " entries")
        local summary=#entries..unit
        if data.guildSyncing or data.historySyncing then summary=summary.."  ·  syncing guild records…" end
        count:SetText(summary)
        empty:SetText(not data.guildName and "Join a guild to view its history." or
            (filtered and (onlyEdits and "No adjustments match these filters." or "No activity matches these filters.") or
            (adjustmentsOnly and "No officer adjustments recorded." or "No guild activity recorded.")))
        ui.visible(empty,#entries==0)
        for i,row in ipairs(rows) do
            local e=entries[(page-1)*pageSize+i]
            row.entry=e
            ui.visible(row,e)
            if e then
                row.activityType:SetText(kinds[e.kind])
                local drop=e.kind=="roll" or e.kind=="reroll" or e.kind=="result"
                row.officer:SetText(drop and (e.dropStream and "View rolls ›" or "Roll details ›") or
                    (e.actor and ("By "..e.actor) or ""))
                row.officer:SetTextColor(unpack(drop and ui.mint or ui.muted))
                row.player:SetText(e.player or "No winner")
                row.amount:SetText(e.amount and string.format("%+d",e.amount) or "—")
                row.amount:SetTextColor(unpack(not e.amount and ui.muted or (e.amount>0 and ui.mint or ui.gold)))
                row.when:SetText(date("%Y-%m-%d %H:%M",e.at))
                local subject=e.kind=="adjust" and (e.label:gsub("|","||")) or e.label
                row.subject:SetText(e.raidName and (e.raidName.."  ·  "..subject) or subject)
                row.activityType:SetTextColor(unpack(e.raidId and {data.raidColor(e.raidId)} or ui.white))
            end
        end
    end
    root:Hide()
    return root,draw
end

function ns.createBankTab(parent,ui,source)
    local data=source or ns
    local root=CreateFrame("Frame",nil,parent)
    root:SetPoint("TOPLEFT",16,-73)
    root:SetSize(648,506)
    local balances,drawBalances=createBalances(root,ui,data)
    local history,drawHistory=createGuildHistory(root,ui,data)
    local showingHistory=false
    local choose
    local balancesTab=ui.button(root,"Balances",0,0,110,function() choose(false) end)
    local historyTab=ui.button(root,source and "Test history" or "Guild history",116,0,130,function() choose(true) end)
    local function cycle(dir)
        local raids=data.knownRaids()
        local ids={0}
        for id in pairs(raids) do ids[#ids+1]=id end
        table.sort(ids)
        local current=data.bankRaidId or 0
        for i,id in ipairs(ids) do
            if id==current then data.bankRaidId=ids[(i-1+dir)%#ids+1]; break end
        end
        data.refresh()
    end
    local previous=ui.button(root,"‹",283,0,33,function() cycle(-1) end)
    local currency=ui.label(root,320,0,287,26,14,ui.mint,"CENTER")
    local following=ui.button(root,"›",612,0,33,function() cycle(1) end)
    local function draw()
        local raids=data.knownRaids and data.knownRaids() or {}
        local available=not showingHistory and next(raids)~=nil
        ui.visible(previous,available)
        ui.visible(following,available)
        ui.visible(currency,available)
        if available then
            currency:SetText((raids[data.bankRaidId] or "General").." dice")
            currency:SetTextColor(data.raidColor(data.bankRaidId))
        end
        if showingHistory then drawHistory() else drawBalances() end
    end
    choose=function(showHistory)
        showingHistory=showHistory
        ui.visible(balances,not showHistory)
        ui.visible(history,showHistory)
        ui.enabled(balancesTab,showHistory)
        ui.enabled(historyTab,not showHistory)
        draw()
    end
    balances:Show()
    ui.enabled(balancesTab,false)
    root:Hide()
    return root,draw
end
