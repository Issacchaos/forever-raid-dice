local _,ns=...

function ns.currentRaid()
    if not GetInstanceInfo then return end
    local name,kind,_,_,_,_,_,id=GetInstanceInfo()
    if kind=="raid" and type(id)=="number" and id>0 and name and name~="" then return id,name end
end

local colors={
    [409]={1,.39,.23}, [469]={.69,.49,1}, [249]={.35,.78,1},
    [309]={.31,.85,.46}, [509]={1,.76,.26}, [531]={.32,.88,.82}, [533]={.54,.72,1}
}
function ns.raidColor(id)
    if not id or id==0 then return .39,.91,.80 end
    if colors[id] then return unpack(colors[id]) end
    local hue=(id*.61803398875)%1
    local function channel(shift)
        return .38+.62*math.max(0,math.min(1,math.abs((hue*6+shift)%6-3)-1))
    end
    colors[id]={channel(0),channel(4),channel(2)}
    return unpack(colors[id])
end

-- The guild's original book remains General. Each instance map has its own
-- replicated book, including its balance proofs, officer log and drop archive.
function ns.newRaidBooks(db,scope,me,send,changed,officer)
    db.raidNames=db.raidNames or {}
    db.raidNames[scope]=db.raidNames[scope] or {}
    local names=db.raidNames[scope]
    local books={}
    local function get(id,name)
        if not id or id==0 then return books[0] end
        if type(id)~="number" or id<1 or id>2147483647 or id~=math.floor(id) then return end
        if not names[id] then
            if type(name)~="string" or #name>200 or not name:find("%S") or name:find("[%c|]") then return end
            names[id]=name
        end
        if not books[id] then
            books[id]=ns.GuildBank.new(db,scope.."\031raid/"..id,me,function(kind,data)
                send("raidBook",{id=id,name=names[id],kind=kind,data=data})
            end,changed,officer)
        end
        return books[id]
    end
    books[0]=ns.GuildBank.new(db,scope,me,function(kind,data)
        if kind=="digest" then data.raids=names end
        send(kind,data)
    end,changed,officer)
    for id in pairs(names) do get(id) end
    local function receive(kind,data,sender)
        if kind=="raidBook" then
            if not data.id or data.id==0 or type(data.data)~="table" then return end
            local book=get(data.id,data.name)
            if book then book:receive(data.kind,data.data,sender) end
        else
            if kind=="digest" and type(data.raids)=="table" then
                for id,name in pairs(data.raids) do get(id,name) end
                for id,book in pairs(books) do
                    if id~=0 and not data.raids[id] then book.nextDigest=math.min(book.nextDigest,GetTime()+.3) end
                end
            end
            books[0]:receive(kind,data,sender)
        end
    end
    return {general=books[0],books=books,names=names,get=get,receive=receive}
end
