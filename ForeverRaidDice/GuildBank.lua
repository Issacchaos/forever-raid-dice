local _, ns = ...
local Guild = {}
Guild.__index = Guild
ns.GuildBank = Guild

local function integer(n)
    return type(n)=="number" and math.abs(n)<2^52 and n==math.floor(n)
end

local function officerWriter(id)
    return id:match("^([^@]+)@officer/")
end

local function validReason(reason)
    return type(reason)=="string" and #reason<=200 and reason:find("%S") and not reason:find("%c")
end

-- Each banking installation writes its own component. Only revisions of that
-- component replace each other; contributions from different leaders add up.
function Guild.new(db, scope, me, transmit, changed, officerCheck)
    db.guildBooks=db.guildBooks or {}
    local book=db.guildBooks[scope] or {streams={}, writers={}}
    db.guildBooks[scope]=book
    book.wanted=book.wanted or {}
    book.history=book.history or {}
    local self=setmetatable({book=book, scope=scope, me=me, send=transmit,officerCheck=officerCheck,
        changed=changed, cash={}, wanted=book.wanted, offers={}, historyOffers={}, historyTarget={},
        nextDigest=0, warmUntil=GetTime()+1.5},Guild)
    for _,stream in pairs(book.streams) do
        for name,amount in pairs(stream.net) do self.cash[name]=(self.cash[name] or 0)+amount end
    end
    return self
end

function Guild:merge(id, version, net, full)
    if type(id)~="string" or not integer(version) or version<1 or type(net)~="table" then return end
    local old=self.book.streams[id]
    local previous=old and old.version or 0
    if previous>=version then return end
    if not full and previous+1~=version then
        self:missing(id,version)
        return
    end
    for name,amount in pairs(net) do
        if type(name)~="string" or not integer(amount) then return end
    end
    local oldNet=old and old.net or {}
    if full then
        for name,amount in pairs(oldNet) do self.cash[name]=self.cash[name]-amount end
        oldNet={}
    end
    for name,amount in pairs(net) do
        self.cash[name]=(self.cash[name] or 0)+amount-(oldNet[name] or 0)
        oldNet[name]=amount
    end
    self.book.streams[id]={version=version,net=oldNet}
    if (self.wanted[id] or 0)<=version then self.wanted[id]=nil end
    return true
end

function Guild:import(legacy)
    local id="legacy/"..self.me
    if legacy and not self.book.streams[id] and self:merge(id,1,legacy.wallet,true) then
        self:offer(id)
    end
end

-- The history cursor is separate from the balance revision. Older addons can
-- relay a balance without its explanation, which an updated peer fills later.
local function resultStream(id)
    return id:sub(-6)=="/drops"
end

local function dieValue(n)
    return integer(n) and n>=1 and n<=100
end

local function validResult(id,seq,e)
    local r=e.round
    if e.kind~="result" or type(r)~="table" or r.closed~=true or r.item~=e.label
        or r.dropStream~=id or r.dropSeq~=seq or next(e.changes)
        or type(r.players)~="table" or not next(r.players) or type(r.ties)~="table" then return false end
    local top=0
    for name,p in pairs(r.players) do
        if type(name)~="string" or type(p)~="table" or type(p.rolls)~="table" then return false end
        local best=0
        for _,batch in ipairs(p.rolls) do
            if type(batch)~="table" or #batch==0 then return false end
            for _,v in ipairs(batch) do
                if not dieValue(v) then return false end
                best=math.max(best,v)
            end
        end
        if best~=p.best then return false end
        top=math.max(top,best)
    end
    for _,scores in ipairs(r.ties) do
        if type(scores)~="table" then return false end
        for name,v in pairs(scores) do if not r.players[name] or not dieValue(v) then return false end end
    end
    if top==0 then return r.winner==nil end
    return type(r.winner)=="string" and r.players[r.winner] and r.players[r.winner].best==top
end

local function storeEvent(self,id,seq,event)
    if type(id)~="string" or not integer(seq) or seq<1 or type(event)~="table" then return end
    local stream=self.book.history[id]
    if stream and stream.rows[seq] then return end
    if type(event.label)~="string" or type(event.changes)~="table"
        or not integer(event.at) or event.at<0 or event.at>4102444800 then return end
    if resultStream(id) then
        if not validResult(id,seq,event) then return end
    elseif not next(event.changes) or (event.kind~="boss" and event.kind~="roll" and event.kind~="reroll") then return end
    for name,n in pairs(event.changes) do
        if type(name)~="string" or not integer(n) then return end
        if (event.kind=="boss" and n~=1) or (event.kind~="boss" and n>=0) then return end
    end
    if not stream then stream={head=0,rows={}}; self.book.history[id]=stream end
    stream.rows[seq]=event
    while stream.rows[stream.head+1] do stream.head=stream.head+1 end
    self.lastActivity,self.guildRows=nil,nil
    return true
end

local function newestFirst(a,b)
    if a.at~=b.at then return a.at>b.at end
    if (a.kind=="result")~=(b.kind=="result") then return a.kind=="result" end
    if a.id~=b.id then return a.id<b.id end
    if a.seq~=b.seq then return a.seq>b.seq end
    return (a.player or "")<(b.player or "")
end

Guild.newestFirst=newestFirst

function Guild:adjustments(officer,player)
    if not self.adjustmentRows then
        local rows={}
        for id,s in pairs(self.book.streams) do
            if s.edits then
                local actor=officerWriter(id)
                for seq,e in ipairs(s.edits) do
                    rows[#rows+1]={at=e.at,label=e.reason,kind="adjust",amount=e.amount,
                        player=e.player,actor=actor,id=id,seq=seq}
                end
            end
        end
        table.sort(rows,newestFirst)
        self.adjustmentRows=rows
    end
    officer=(officer or ""):match("^%s*(.-)%s*$"):lower()
    player=(player or ""):match("^%s*(.-)%s*$"):lower()
    if officer=="" and player=="" then return self.adjustmentRows end
    local matches={}
    for _,e in ipairs(self.adjustmentRows) do
        if e.actor:lower():find(officer,1,true) and e.player:lower():find(player,1,true) then
            matches[#matches+1]=e
        end
    end
    return matches
end

local function raidEntry(id,seq,e,player,amount)
    return {at=e.at,label=e.label,kind=e.kind,amount=amount,id=id,seq=seq,player=player,
        dropStream=e.dropStream,dropSeq=e.dropSeq}
end

function Guild:history(officer,player,adjustmentsOnly)
    if adjustmentsOnly or (officer and officer:find("%S")) then
        return self:adjustments(officer,player)
    end
    if not self.guildRows then
        local rows={}
        for _,e in ipairs(self:adjustments()) do rows[#rows+1]=e end
        for id,stream in pairs(self.book.history) do
            for seq,e in pairs(stream.rows) do
                if e.kind=="result" then
                    rows[#rows+1]={at=e.at,label=e.label,kind=e.kind,id=id,seq=seq,player=e.round.winner,
                        dropStream=id,dropSeq=seq}
                end
                for name,amount in pairs(e.changes) do
                    rows[#rows+1]=raidEntry(id,seq,e,name,amount)
                end
            end
        end
        table.sort(rows,newestFirst)
        self.guildRows=rows
    end
    player=(player or ""):match("^%s*(.-)%s*$"):lower()
    if player=="" then return self.guildRows end
    local matches={}
    for _,e in ipairs(self.guildRows) do
        if e.kind=="result" then
            local r=self:dropResult(e)
            for name in pairs(r.players) do
                if name:lower():find(player,1,true) then matches[#matches+1]=e; break end
            end
        elseif e.player:lower():find(player,1,true) then matches[#matches+1]=e end
    end
    return matches
end

function Guild:activity(name)
    if self.lastActivity and self.lastActivity.name==name then
        local cached=self.lastActivity
        return cached.rows,(self.cash[name] or 0)-cached.total
    end
    local rows={}
    local total=0
    for id,stream in pairs(self.book.history) do
        for seq,e in pairs(stream.rows) do
            local amount=e.changes[name]
            if amount then
                rows[#rows+1]=raidEntry(id,seq,e,name,amount)
                total=total+amount
            end
        end
    end
    for _,e in ipairs(self:adjustments()) do
        if e.player==name then
            rows[#rows+1]=e
            total=total+e.amount
        end
    end
    table.sort(rows,newestFirst)
    self.lastActivity={name=name,rows=rows,total=total}
    return rows,(self.cash[name] or 0)-total
end

-- A page includes the reasoning and signed amounts behind its balance.
-- Bound each snapshot, and keep officer activity outside the 1.2 roll-history
-- cursor so older readers can still follow later boss and loot entries.
local pageSize=16
function Guild:mergeEdits(data)
    local version,edits=data.version,data.edits
    if not integer(version) or version<1 or version>pageSize or type(edits)~="table"
        or #edits~=version or type(data.net)~="table" then return end
    local old=self.book.streams[data.id]
    if old and (old.version>version or old.version==version and old.edits) then return end
    local totals={}
    for i=1,version do
        local e=edits[i]
        if type(e)~="table" or type(e.player)~="string" or not integer(e.amount) or e.amount==0
            or not validReason(e.reason) or not integer(e.at) or e.at<0 or e.at>4102444800 then return end
        local prior=old and old.edits and old.edits[i]
        if prior and (prior.player~=e.player or prior.amount~=e.amount or prior.reason~=e.reason or prior.at~=e.at) then return end
        totals[e.player]=(totals[e.player] or 0)+e.amount
    end
    for name,n in pairs(totals) do if data.net[name]~=n then return end end
    for name,n in pairs(data.net) do if totals[name]~=n or not integer(n) then return end end
    if not old or old.version<version then
        if not self:merge(data.id,version,totals,true) then return end
    else
        -- A 1.2 client may already have saved this exact balance without reasons.
        for name,n in pairs(old.net) do if totals[name]~=n then return end end
        for name,n in pairs(totals) do if old.net[name]~=n then return end end
    end
    self.book.streams[data.id].edits=edits
    self.adjustmentRows,self.guildRows=nil,nil
    if (self.wanted[data.id] or 0)<=version then self.wanted[data.id]=nil end
    self.lastActivity=nil
    return true
end

function Guild:adjust(name,amount,reason)
    if not self.officerCheck or not self.officerCheck(self.me) then return nil,"Only guild officers can adjust dice." end
    if not self:ready() then return nil,"Guild balances are syncing. Try again shortly." end
    if not integer(amount) or amount==0 then return nil,"Enter a positive whole number of dice." end
    if type(reason)=="string" then reason=reason:match("^%s*(.-)%s*$") end
    if not validReason(reason) then return nil,"Enter a single-line reason of up to 200 bytes." end
    local after=(self.cash[name] or 0)+amount
    if amount<0 and after<0 then return nil,"That deduction exceeds the available dice." end
    if not integer(after) then return nil,"That amount is too large." end
    self.book.officerPages=self.book.officerPages or {}
    local id=self.book.officerPages[self.me]
    local old=id and self.book.streams[id]
    if not old or not old.edits or old.version==pageSize then
        id=self.me.."@officer/"..time().."."..math.random(1,99999999)
        old=nil
    end
    local edits,net={},{}
    if old then
        for i,e in ipairs(old.edits) do edits[i]=e end
        for player,n in pairs(old.net) do net[player]=n end
    end
    edits[#edits+1]={player=name,amount=amount,reason=reason,at=math.floor(GetServerTime and GetServerTime() or time())}
    net[name]=(net[name] or 0)+amount
    local data={id=id,version=#edits,net=net,edits=edits}
    if not self:mergeEdits(data) then return nil,"Could not record this adjustment." end
    self.book.officerPages[self.me]=id
    self.send("delta",data)
    self.changed()
    return true
end

function Guild:trackHistory(id,target)
    local stream=self.book.history[id]
    local head=stream and stream.head or 0
    target=math.max(target,self.historyTarget[id] or 0)
    if target<=head then self.historyTarget[id]=nil; return end
    if not self.historyTarget[id] then self.nextDigest=math.min(self.nextDigest,GetTime()+1) end
    self.historyTarget[id]=target
end

function Guild:writerId()
    local id=self.book.writers[self.me]
    if not id then
        id=self.me.."@"..time().."."..math.random(1,99999999)
        self.book.writers[self.me]=id
    end
    return id
end

function Guild:bindDrop(round)
    if round.dropStream then return end
    round.dropStream=self:writerId().."/drops"
    local stream=self.book.history[round.dropStream]
    round.dropSeq=(stream and stream.head or 0)+1
end

function Guild:dropResult(entry)
    local stream=self.book.history[entry.dropStream]
    local event=stream and stream.rows[entry.dropSeq]
    return event and event.round
end

function Guild:archiveDrop(round)
    self:bindDrop(round)
    local event={kind="result",at=math.floor(GetServerTime and GetServerTime() or time()),
        label=round.item,changes={},round=round}
    if storeEvent(self,round.dropStream,round.dropSeq,event) then
        self.send("drops",{id=round.dropStream,first=round.dropSeq,rows={event}})
    end
end

function Guild:record(changes,kind,label,round)
    local id=self:writerId()
    local old=self.book.streams[id]
    local version=old and old.version+1 or 1
    local net={}
    for name,delta in pairs(changes) do net[name]=(old and old.net[name] or 0)+delta end
    self:merge(id,version,net,false)
    local receipt={id=id,version=version,net=net}
    if kind then
        local stream=self.book.history[id]
        receipt.seq=(stream and stream.head or 0)+1
        receipt.event={kind=kind,label=label,changes=changes,at=math.floor(GetServerTime and GetServerTime() or time())}
        if round then receipt.event.dropStream,receipt.event.dropSeq=round.dropStream,round.dropSeq end
        storeEvent(self,id,receipt.seq,receipt.event)
    end
    self.send("delta",receipt)
    return receipt
end

-- A participant and banker compare their view before a paid submission.
function Guild:proof(name)
    local proof={}
    for id,stream in pairs(self.book.streams) do
        local amount=stream.net[name]
        if amount and amount~=0 then proof[id]=amount end
    end
    return proof
end

function Guild:agrees(name,proof)
    if type(proof)~="table" then return false end
    local own=self:proof(name)
    for id,n in pairs(own) do if proof[id]~=n then return false end end
    for id,n in pairs(proof) do if own[id]~=n then return false end end
    return true
end

function Guild:ready()
    return GetTime()>=self.warmUntil and not next(self.wanted)
end

function Guild:query()
    local versions={}
    for id,stream in pairs(self.book.streams) do
        if not officerWriter(id) or stream.edits then versions[id]=stream.version end
    end
    local heads,drops={},{}
    for id,s in pairs(self.book.history) do
        if resultStream(id) then drops[id]=s.head else heads[id]=s.head end
    end
    self.send("digest",{versions=versions,history=heads,drops=drops})
    self.nextDigest=GetTime()+((next(self.wanted) or next(self.historyTarget)) and 4 or 100+math.random(0,25))
end

function Guild:missing(id,version)
    if (self.wanted[id] or 0)>=version then return end
    self.wanted[id]=version
    self.nextDigest=math.min(self.nextDigest,GetTime()+.3)
end

function Guild:offer(id)
    if not self.offers[id] then self.offers[id]=GetTime()+.2+math.random()*.6 end
end

function Guild:tick()
    local now=GetTime()
    if now>=self.nextDigest then self:query() end
    for id,due in pairs(self.offers) do
        if now>=due then
            self.offers[id]=nil
            local s=self.book.streams[id]
            self.send("full",{id=id,version=s.version,net=s.net,edits=s.edits})
        end
    end
    for id,offer in pairs(self.historyOffers) do
        if now>=offer.due then
            local stream=self.book.history[id]
            local rows={}
            local first=offer.first
            local isDrop=resultStream(id)
            local last=isDrop and first or math.min(first+15,stream.head)
            for i=first,last do rows[#rows+1]=stream.rows[i] end
            self.send(isDrop and "drops" or "history",{id=id,first=first,rows=rows})
            offer.first=first+#rows
            offer.due=now+.8
            if offer.first>stream.head then self.historyOffers[id]=nil end
            break
        end
    end
end

function Guild:receive(kind,data,sender)
    if kind=="digest" and type(data.versions)=="table" then
        for id,version in pairs(data.versions) do
            if type(id)~="string" or not integer(version) or version<1 then return end
        end
        for id,s in pairs(self.book.streams) do
            if s.version>(data.versions[id] or 0) then self:offer(id) end
        end
        for id,v in pairs(data.versions) do
            local s=self.book.streams[id]
            if not s or s.version<v then self:missing(id,v) end
        end
        for _,field in ipairs({"history","drops"}) do
          local heads=data[field]
          if type(heads)=="table" then
            for id,head in pairs(heads) do
                if type(id)~="string" or not integer(head) or head<0 then return end
                if resultStream(id)==(field=="drops") then self:trackHistory(id,head) end
            end
            for id,s in pairs(self.book.history) do
                local first=(heads[id] or 0)+1
                if resultStream(id)==(field=="drops") and first<=s.head then
                    local offer=self.historyOffers[id]
                    if offer then offer.first=math.min(first,offer.first)
                    else self.historyOffers[id]={first=first,due=GetTime()+.2+math.random()*.5} end
                end
            end
          end
        end
    elseif kind=="history" or kind=="drops" then
        if type(data.id)~="string" or not integer(data.first) or data.first<1
            or resultStream(data.id)~=(kind=="drops") or type(data.rows)~="table" or #data.rows>16 then return end
        local updated=false
        for i,e in ipairs(data.rows) do
            if storeEvent(self,data.id,data.first+i-1,e) then updated=true end
        end
        local last=data.first+#data.rows-1
        self:trackHistory(data.id,last)
        local offer=self.historyOffers[data.id]
        local stream=self.book.history[data.id]
        if offer and stream and stream.head>=last and data.first<=offer.first and offer.first<=last then
            offer.first=last+1
            if offer.first>stream.head then self.historyOffers[data.id]=nil end
        end
        if updated then self.changed() end
    elseif kind=="full" or kind=="delta" then
        if type(data.id)~="string" or not integer(data.version) then return end
        if kind=="delta" and data.id:match("^([^@]+)@")~=sender then return end
        local actor=officerWriter(data.id)
        if actor then
            -- A fresh write must come from its officer. Historical copies may be
            -- relayed by the guildmates who received them before a rank change.
            if sender==actor then
                local permitted=self.officerCheck and self.officerCheck(sender)
                if permitted==nil then self.rankPending=true end
                if not permitted then return end
            end
            if not data.edits then
                local old=self.book.streams[data.id]
                if not old or not old.edits or old.version<data.version then self:missing(data.id,data.version) end
                return
            end
            if self:mergeEdits(data) then self.changed() end
            local s=self.book.streams[data.id]
            if kind=="full" and s and s.edits and s.version==data.version then self.offers[data.id]=nil end
            return
        end
        local updated=self:merge(data.id,data.version,data.net,kind=="full")
        if kind=="delta" and data.event and storeEvent(self,data.id,data.seq,data.event) then
            updated=true
            self:trackHistory(data.id,data.seq)
        end
        local localStream=self.book.streams[data.id]
        if kind=="full" and localStream and data.version==localStream.version then self.offers[data.id]=nil end
        if updated then self.changed() end
    end
end
