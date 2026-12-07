local _,ns=...
local queue={}
ns.lootQueue=queue
local recent,rollRetries={},{}
local window,retrySlots,windowNumber=false,nil,0

function ns.clearPartyLoot()
    for i=#queue,1,-1 do queue[i]=nil end
    recent,rollRetries,window,retrySlots={},{},false,nil
end

-- A group roll and a loot slot can describe the same physical copy. Pair
-- them one to one, retaining separate slots and roll IDs for duplicate items.
local function offer(link,kind,key)
    if type(link)~="string" or not link:find("|Hitem:",1,true) then return end
    local now=GetTime()
    for i=#recent,1,-1 do
        if now-recent[i].at>180 then table.remove(recent,i) end
    end
    for _,entry in ipairs(recent) do if entry[kind]==key then return end end
    for _,entry in ipairs(recent) do
        if entry.link==link and not entry[kind] and now-entry.at<=10 then
            entry[kind]=key
            return
        end
    end
    local entry={link=link,at=now,[kind]=key}
    recent[#recent+1]=entry
    queue[#queue+1]=entry
    return true
end

local function scanSlots()
    local added,missing=false,false
    for slot=1,GetNumLootItems() do
        if not LootSlotHasItem or LootSlotHasItem(slot) then
            local link=GetLootSlotLink(slot)
            if link then
                local _,_,_,fourth,fifth=GetLootSlotInfo(slot)
                local quality=type(fifth)=="number" and fifth or fourth
                if type(quality)~="number" or quality>=(GetLootThreshold and GetLootThreshold() or 2) then
                    local guid=GetLootSourceInfo and GetLootSourceInfo(slot)
                    local key=(guid or ("window"..windowNumber)).."/"..slot.."/"..link
                    added=offer(link,"slot",key) or added
                end
            else missing=true end
        end
    end
    return added,missing
end

function ns.partyLootEvent(event,id)
    if event=="LOOT_CLOSED" then window,retrySlots=false,nil; return end
    if event=="START_LOOT_ROLL" then
        local link=GetLootRollItemLink and GetLootRollItemLink(id)
        if link then return offer(link,"roll",id) end
        if GetLootRollItemLink and id then rollRetries[id]=GetTime()+2 end
        return
    end
    if not window then window=true; windowNumber=windowNumber+1 end
    local added,missing=scanSlots()
    if missing then retrySlots={untilTime=GetTime()+2,nextScan=GetTime()+.15} end
    return added
end

function ns.retryPartyLoot(now)
    local added=false
    if retrySlots and now>=retrySlots.nextScan then
        local missing
        added,missing=scanSlots()
        if missing and now<retrySlots.untilTime then retrySlots.nextScan=now+.15 else retrySlots=nil end
    end
    for id,deadline in pairs(rollRetries) do
        local link=GetLootRollItemLink(id)
        if link or now>=deadline then
            rollRetries[id]=nil
            if link then added=offer(link,"roll",id) or added end
        end
    end
    return added
end

function ns.dismissLoot(entry)
    for i,candidate in ipairs(queue) do
        if candidate==entry then table.remove(queue,i); return end
    end
end

function ns.openLoot(entry)
    for _,candidate in ipairs(queue) do
        if entry==candidate then
            local ok,err=ns.open(entry.link)
            if ok then ns.dismissLoot(entry); if ns.refresh then ns.refresh() end end
            return ok,err
        end
    end
    return nil,"The loot selection has changed."
end
