local _,ns=...

ns.testRaids={[409]="Molten Core",[469]="Blackwing Lair"}
local ledger={guildName="Practice bank",raidColor=ns.raidColor}
ns.testLedger=ledger

local function active()
    return ns.practice and ns.practice.soloBook
end

function ns.attachTestBook(test)
    local function noop() end
    local book=ns.GuildBank.new({},test.key,ns.me,noop,noop,function() return true end)
    book.warmUntil=0
    test.soloBook=book
    ledger.me,ledger.guildScope,ledger.bankRaidId=ns.me,test.key,test.raidId
end

function ledger.guildDirectory()
    local book=active()
    return book and book.cash or {}
end

function ledger.guildActivity(name)
    local book=active()
    if book then return book:activity(name) end
    return {},0
end

function ledger.guildHistory(officer,player,onlyEdits)
    local book=active()
    if not book then return {} end
    return book:history(officer,player,onlyEdits)
end

function ledger.dropResult(entry)
    local book=active()
    if not book then return end
    local archived=book:dropResult(entry)
    if archived then return archived end
    local round=ns.practice.round
    if round and round.dropStream==entry.dropStream and round.dropSeq==entry.dropSeq then return round end
end

function ledger.canAdjustDice()
    return active()~=nil
end

function ledger.adjustDice(name,amount,reason,scope,id)
    local test=ns.practice
    local book=active()
    if not book or scope~=test.key or id~=test.raidId or test.wallet[name]==nil then
        return nil,"Open the adjustment in the current practice bank."
    end
    local ok,err=book:adjust(name,amount,reason)
    if ok then
        test.wallet[name]=book.cash[name]
        if ns.refresh then ns.refresh() end
    end
    return ok,err
end
