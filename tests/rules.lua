local ns = {}
assert(loadfile("ForeverRaidDice/Rules.lua"))("ForeverRaidDice", ns)
local M = ns.Rules
local b = M.bank()
local party = {Ana=true, Ben=true, Cy=true}
assert(M.award(b, "Onyxia", party, 100))
assert(not M.award(b, "Onyxia", party, 101))
assert(M.award(b, "Nefarian", party, 110))
assert(M.award(b, "Vael", party, 130))
assert(b.wallet.Ana == 3 and b.wallet.Cy == 3)
local r = assert(M.open(b, "Item", party))
assert(not M.open(b, "Other item", party))
local function fixed(...)
    local values, i = {...}, 0
    return function() i=i+1; return assert(values[i]) end
end
assert(not M.play(b,r.id,"Stranger",0,1,fixed()))
for _,n in ipairs({-1,1.5,4,math.huge,"2"}) do
    assert(not M.play(b,r.id,"Ana",0,n,fixed()))
end
assert(M.play(b,r.id,"Ana",0,2,fixed(31,86)))
assert(not M.play(b,r.id,"Ana",0,2,fixed()))
assert(M.play(b,r.id,"Ana",1,1,fixed(4)))
assert(r.players.Ana.best == 86 and b.wallet.Ana == 0)
assert(M.play(b,r.id,"Ben",0,1,fixed(55)))
assert(M.play(b,r.id,"Ben",1,1,fixed(86)))
assert(M.play(b,r.id,"Cy",0,0,fixed()))
assert(b.wallet.Cy==3 and r.players.Cy.passed)
assert(M.close(b, fixed(12,12,41,64)))
assert(r.winner=="Ben" and #r.ties==2 and b.wallet.Ben==1 and b.wallet.Cy==3)
assert(not M.close(b,fixed()))
local nextRound = assert(M.open(b, "Next", party))
assert(not M.play(b,r.id,"Cy",0,1,fixed()))
assert(M.close(b,fixed()) and not nextRound.winner)
assert(M.award(b, "Onyxia", party, 86400))
assert(b.wallet.Ana==1 and b.wallet.Cy==4)
print("PASS awards, carryover, validation, paid rerolls, retries, ties and empty drops")
