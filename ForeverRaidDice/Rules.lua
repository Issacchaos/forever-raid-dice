local _, ns = ...
local M = {}
ns.Rules = M

function M.bank()
    return {wallet = {}, kills = {}, serial = 0, revision = 0}
end

function M.award(bank, boss, members, now)
    local key = boss:lower():match("^%s*(.-)%s*$")
    if key == "" or not next(members) then return nil, "No boss or eligible players." end
    if bank.kills[key] and now - bank.kills[key] < 180 then
        return nil, "That boss was credited in the last three minutes."
    end
    bank.kills[key] = now
    for name in pairs(members) do bank.wallet[name] = (bank.wallet[name] or 0) + 1 end
    bank.lastBoss = boss
    bank.revision = bank.revision + 1
    return true
end

function M.newPlayer()
    return {turn = 0, rolls = {}, best = 0}
end

function M.open(bank, item, members)
    if bank.round and not bank.round.closed then return nil, "Finish the current drop first." end
    if not item or item == "" or not next(members) then return nil, "Choose a drop and a group." end
    bank.serial = bank.serial + 1
    local round = {id = bank.serial, item = item, players = {}, ties = {}}
    for name in pairs(members) do
        round.players[name] = M.newPlayer()
    end
    bank.round = round
    bank.revision = bank.revision + 1
    return round
end

function M.play(bank, id, name, turn, count, die)
    local round = bank.round
    if not round or round.closed or round.id ~= id then return nil, "That drop is closed." end
    local player = round.players[name]
    if not player or player.turn ~= turn then return nil, "Selection is out of date." end
    if type(count) ~= "number" or count ~= math.floor(count) or count < 0 or
        count > (bank.wallet[name] or 0) then return nil, "Choose a count within your balance." end
    if count == 0 and (player.passed or player.best > 0) then return nil, "Already submitted." end
    local values = {}
    for i = 1, count do values[i] = die(1, 100) end
    bank.wallet[name] = (bank.wallet[name] or 0) - count
    player.turn = turn + 1
    player.passed = count == 0
    if count > 0 then
        player.rolls[#player.rolls + 1] = values
        for _, value in ipairs(values) do player.best = math.max(player.best, value) end
    end
    bank.revision = bank.revision + 1
    return values
end

local function leaders(names, score)
    local best, top = 0, {}
    for _, name in ipairs(names) do
        local value = score(name)
        if value > best then best, top = value, {} end
        if value == best and value > 0 then top[#top + 1] = name end
    end
    return top
end

function M.close(bank, die)
    local round = bank.round
    if not round or round.closed then return nil, "There is no open drop." end
    local names = {}
    for name in pairs(round.players) do names[#names + 1] = name end
    table.sort(names)
    names = leaders(names, function(name) return round.players[name].best end)
    while #names > 1 do
        local scores = {}
        names = leaders(names, function(name)
            scores[name] = die(1, 100)
            return scores[name]
        end)
        round.ties[#round.ties + 1] = scores
    end
    round.closed, round.winner = true, names[1]
    bank.revision = bank.revision + 1
    return true
end
