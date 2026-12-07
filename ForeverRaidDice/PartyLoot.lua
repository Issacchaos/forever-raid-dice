local _,ns=...
local queue={}
ns.lootQueue=queue
local recent,rollRetries={},{}
local window,retrySlots,windowNumber=false,nil,0

local function debugLine(format,...)
    DEFAULT_CHAT_FRAME:AddMessage("|cff75cfffRaid Dice debug|r  "..string.format(format,...))
end

function ns.lootTrace(format,...)
    if ForeverRaidDiceDB and ForeverRaidDiceDB.lootDebug then debugLine(format,...) end
end

local eventCount=0
function ns.debugCommand(arg)
    local db=ForeverRaidDiceDB
    arg=arg:lower()
    if arg=="" then arg=db.lootDebug and "off" or "on" end
    if arg=="on" or arg=="off" then
        if arg=="on" and not db.lootDebug then eventCount=0 end
        db.lootDebug=arg=="on"
    elseif arg~="status" then
        debugLine("Use /frd debug [on|off|status].")
        return
    end
    debugLine("Loot debug %s. %s. Loot events observed this session while enabled: %d. Queued: %d.",
        db.lootDebug and "ON" or "OFF",ns.lootGate() or "Banker ready",eventCount,#queue)
end

function ns.traceLootEvent(event,id,reason)
    if not ForeverRaidDiceDB or not ForeverRaidDiceDB.lootDebug then return end
    eventCount=eventCount+1
    local detail=event=="START_LOOT_ROLL" and (" (roll "..tostring(id)..")") or ""
    debugLine("%s%s — %s.",event,detail,reason or "processing as banker")
end

function ns.clearPartyLoot(reason)
    if #queue>0 then ns.lootTrace("Cleared %d queued item(s). %s.",#queue,reason) end
    for i=#queue,1,-1 do queue[i]=nil end
    recent,rollRetries,window,retrySlots={},{},false,nil
end

-- A group roll and a loot slot can describe the same physical copy. Pair
-- them one to one, retaining separate slots and roll IDs for duplicate items.
local function offer(link,kind,key,retry)
    if type(link)~="string" or not link:find("|Hitem:",1,true) then
        if not retry then ns.lootTrace("Skipped %s with a non-item link.",kind) end
        return
    end
    local now=GetTime()
    for i=#recent,1,-1 do
        if now-recent[i].at>180 then table.remove(recent,i) end
    end
    for _,entry in ipairs(recent) do
        if entry[kind]==key then
            if not retry then ns.lootTrace("Skipped %s from %s (already seen).",link,kind) end
            return
        end
    end
    for _,entry in ipairs(recent) do
        if entry.link==link and not entry[kind] and now-entry.at<=10 then
            entry[kind]=key
            ns.lootTrace("Skipped duplicate %s (matched %s to an earlier event).",link,kind)
            return
        end
    end
    local entry={link=link,at=now,[kind]=key}
    recent[#recent+1]=entry
    queue[#queue+1]=entry
    ns.lootTrace("Queued %s from %s. Pending items: %d.",link,kind,#queue)
    return true
end

local function scanSlots(previousMissing)
    local added,missing=false,nil
    local slots=GetNumLootItems()
    if not previousMissing then ns.lootTrace("Loot window contains %d slot(s).",slots) end
    for slot=1,slots do
        local repeated=previousMissing and not previousMissing[slot]
        if not LootSlotHasItem or LootSlotHasItem(slot) then
            local link=GetLootSlotLink(slot)
            if link then
                local _,_,_,fourth,fifth=GetLootSlotInfo(slot)
                local quality=type(fifth)=="number" and fifth or fourth
                local threshold=GetLootThreshold and GetLootThreshold() or 2
                if type(quality)~="number" or quality>=threshold then
                    local guid=GetLootSourceInfo and GetLootSourceInfo(slot)
                    local key=(guid or ("window"..windowNumber)).."/"..slot.."/"..link
                    added=offer(link,"slot",key,repeated) or added
                elseif not repeated then
                    ns.lootTrace("Skipped %s (quality %d below threshold %d).",link,quality,threshold)
                end
            else
                missing=missing or {}
                missing[slot]=true
                if not previousMissing then ns.lootTrace("Slot %d has no item link yet. Retrying.",slot) end
            end
        elseif not repeated then ns.lootTrace("Skipped slot %d (no item).",slot) end
    end
    return added,missing
end

function ns.partyLootEvent(event,id)
    if event=="LOOT_CLOSED" then
        if retrySlots then ns.lootTrace("Loot window closed before all item links were available.") end
        window,retrySlots=false,nil
        return
    end
    if event=="START_LOOT_ROLL" then
        local link=id and GetLootRollItemLink and GetLootRollItemLink(id)
        if link then return offer(link,"roll",id) end
        if GetLootRollItemLink and id then
            rollRetries[id]=GetTime()+2
            ns.lootTrace("No link yet for roll %s. Retrying.",tostring(id))
        else ns.lootTrace("Cannot look up the group roll (missing roll ID or loot API).") end
        return
    end
    if not window then window=true; windowNumber=windowNumber+1 end
    local added,missing=scanSlots()
    retrySlots=missing and {slots=missing,untilTime=GetTime()+2,nextScan=GetTime()+.15}
    return added
end

function ns.retryPartyLoot(now)
    local added=false
    if retrySlots and now>=retrySlots.nextScan then
        local missing
        added,missing=scanSlots(retrySlots.slots)
        if missing and now>=retrySlots.untilTime then ns.lootTrace("Item link lookup timed out for the remaining loot slots.") end
        if missing and now<retrySlots.untilTime then
            retrySlots.slots=missing
            retrySlots.nextScan=now+.15
        else retrySlots=nil end
    end
    for id,deadline in pairs(rollRetries) do
        local link=GetLootRollItemLink(id)
        if link or now>=deadline then
            rollRetries[id]=nil
            if link then added=offer(link,"roll",id) or added
            else ns.lootTrace("Item link lookup timed out for roll %s.",tostring(id)) end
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
            if ok then
                ns.lootTrace("Banker confirmed %s for a party roll.",entry.link)
                ns.dismissLoot(entry)
                if ns.refresh then ns.refresh() end
            else ns.lootTrace("Could not open %s: %s",entry.link,tostring(err)) end
            return ok,err
        end
    end
    return nil,"The loot selection has changed."
end
