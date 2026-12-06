local ns={}
assert(loadfile("ForeverRaidDice/GuildBank.lua"))("ForeverRaidDice",ns)
local clock=100
GetTime=function() return clock end
time=GetTime
local function book(name,db)
    return ns.GuildBank.new(db or {},"Realm/Test",name,function() end,function() end)
end
local db={}
local leader=book("Ana-Realm",db)
local replica=book("Ben-Realm")
local who="Cy-Realm"
leader:record({[who]=5})
leader:record({[who]=-3})
local id=leader.book.writers["Ana-Realm"]
local late={id=id,version=2,net={[who]=2}}
clock=110
replica:receive("delta",late,"Ana-Realm")
assert(not replica:ready() and not replica.cash[who],"missing delta must trigger a snapshot request")
replica:receive("full",late,"OfflineBankerReplica-Realm")
assert(replica:ready() and replica.cash[who]==2)
replica:receive("delta",{id=id,version=1,net={[who]=5}},"Ana-Realm")
replica:receive("full",late,"Other-Realm")
assert(replica.cash[who]==2,"reordered and duplicated updates should preserve the debit")
replica:record({[who]=-1})
local bid=replica.book.writers["Ben-Realm"]
leader:receive("full",{id=bid,version=1,net={[who]=-1}},"Relay-Realm")
assert(leader.cash[who]==1 and leader:agrees(who,replica:proof(who)))
assert(not leader:agrees(who,{[id]=2}),"stale participant cannot authorize spending")
local restored=book("Ana-Realm",db)
assert(restored.cash[who]==1 and restored:agrees(who,replica:proof(who)))
print("PASS reordered and duplicate guild traffic, missing revisions, relay, independent writers and reload")

local packets={}
local archive=ns.GuildBank.new({},"Realm/Test","Historian-Realm",function(k,p)
    packets[#packets+1]={kind=k,data=p}
end,function() end)
assert(#archive:history()==0)
for i=1,40 do archive:record({[who]=1},"boss","Boss "..i) end
assert(#archive:history()==40,"local boss credits invalidate the open guild history")
local archiveId=archive.book.writers["Historian-Realm"]
local cachedDB={}
local lateViewer=book("Late-Realm",cachedDB)
-- A balance-only replica already synced the wallet and two live receipts
-- arrived in reverse order. Historical backfill must still work.
lateViewer:receive("full",{id=archiveId,version=40,net={[who]=40}},"OldClient-Realm")
assert(#lateViewer:history()==0,"balance-only snapshots must not fabricate guild activity")
for _,i in ipairs({40,39,40}) do lateViewer:receive("delta",packets[i].data,"Historian-Realm") end
assert(#lateViewer:history()==2,"live receipts update a cached guild history once")
archive:receive("digest",{versions={[archiveId]=40},history={[archiveId]=0}},"Late-Realm")
packets={}
for i=1,6 do clock=clock+1; archive:tick() end
local pages=0
for i=#packets,1,-1 do
    local p=packets[i]
    if p.kind=="history" then
        pages=pages+1
        assert(#p.data.rows<=16)
        lateViewer:receive("history",p.data,"Guildmate-Realm")
        lateViewer:receive("history",p.data,"Guildmate-Realm")
    end
end
local entries,carry=book("Late-Realm",cachedDB):activity(who)
assert(pages==3 and #entries==40 and carry==0 and lateViewer.cash[who]==40)
assert(entries[1].label=="Boss 40" and entries[40].label=="Boss 1")
assert(not next(lateViewer.historyTarget))
local timeline=lateViewer:history(nil,"cy")
assert(#timeline==40 and timeline[1].label=="Boss 40" and timeline[40].label=="Boss 1")
assert(#book("Late-Realm",cachedDB):history()==40,"saved raid events appear after reload")
print("PASS multi-page activity catch-up, duplicate receipts, balance-only peers, reverse delivery and reload")

local function officerCheck(name) return name=="Clerk-Realm" end
local packets={}
local admin=ns.GuildBank.new({},"Realm/Test","Clerk-Realm",function(_,p) packets[#packets+1]=p end,function() end,officerCheck)
local saved={}
local watch=ns.GuildBank.new(saved,"Realm/Test","Watcher-Realm",function() end,function() end,officerCheck)
clock=clock+3
for i=1,18 do assert(admin:adjust(who,1,"Credit "..i)) end
local first,last=packets[16],packets[18]
assert(first.id~=last.id and first.version==16 and last.version==2)
watch:receive("delta",first,"Member-Realm")
assert(not watch.cash[who],"only a writer can send its own live adjustment")
local forged={id="Member-Realm@officer/test",version=first.version,net=first.net,edits=first.edits}
for _,kind in ipairs({"delta","full"}) do watch:receive(kind,forged,"Member-Realm") end
assert(not watch.cash[who],"a non-officer cannot originate an officer page")
watch:receive("full",{id=first.id,version=16,net={[who]=90},edits=first.edits},"Peer-Realm")
assert(not watch.cash[who],"net and audited changes must agree")
watch:receive("full",last,"Peer-Realm")
watch:receive("delta",first,"Clerk-Realm")
watch:receive("delta",packets[2],"Clerk-Realm")
watch:receive("full",first,"Peer-Realm")
local recovered=ns.GuildBank.new(saved,"Realm/Test","Watcher-Realm",function() end,function() end,officerCheck)
local rows,unitemized=recovered:activity(who)
assert(recovered.cash[who]==18 and #rows==18 and unitemized==0)
-- 1.2 can relay the net without audit metadata. Filling the gap must
-- recover the reasons without applying the same credit a second time.
local legacy=book("Older-Realm")
legacy:merge(last.id,last.version,last.net,true)
assert(#legacy:adjustments()==0,"a balance without an audit has no guild history row")
legacy:receive("full",last,"Peer-Realm")
local upgraded,gap=legacy:activity(who)
assert(#upgraded==2 and gap==0 and legacy.cash[who]==2)
assert(#legacy:adjustments()==2,"late audit metadata refreshes the guild view")
local historical=recovered:adjustments("Clerk",who)
assert(#historical==18,"existing 1.3 pages survive reload and duplicate receipts")
local keys={}
for _,entry in ipairs(historical) do
    local key=entry.id.."/"..entry.seq
    assert(not keys[key] and entry.player==who and entry.actor=="Clerk-Realm")
    keys[key]=true
end
print("PASS adjustment origin, reason/net validation, page rollover, duplicate delivery and upgrade backfill")
