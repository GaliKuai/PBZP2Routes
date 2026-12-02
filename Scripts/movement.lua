-- Pure orchestration over reflected P2 properties. No game functions are called.
local M = {}
local Life=dofile(debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')..'lifecycle.lua')
local EPS = 0.00001
local function near(a,b) return type(a)=="number" and type(b)=="number" and math.abs(a-b)<=EPS end
local function valid(o)
    if o==nil then return false end
    local ok,v=pcall(function()return o:IsValid()end)
    return ok and v==true
end
local function unwrap(x)
    for _=1,3 do
        local ok,k=pcall(function()return x:type()end)
        if ok and (k=="RemoteUnrealParam" or k=="LocalUnrealParam") then x=x:get() else return x end
    end
    return x
end
local function path(o)
    assert(valid(o),"object unavailable")
    local n=o:GetFullName()
    return n:match("^[^ ]+ (.+)$") or n
end
local function basename(o) return path(o):match("[%.:]([^%.:]+)$") end
local function class_name(o) return (o:GetFullName() or ""):match("^([^ ]+) ") end

function M.new(plan,api)
    local self={plan=plan,api=api,ledger={},enabled=true,stats={applied=0,restored=0,conflicts=0,skipped=0},reported={}}
    function self:log_once(key,text)
        if not self.reported[key] then self.reported[key]=true;api.log(text) end
    end
    function self:identify(o)
        if not valid(o) or class_name(o)~="LGATimeline" then return nil end
        local p=path(o):gsub(":",".")
        if not p:match("%.Main$") then return nil end
        for _,profile in ipairs(plan.profiles)do
            local c=profile.ability_class
            if p:find("%."..c.."%.Main$") or p:find("%."..c.."_%d+%.Main$") then return profile end
        end
    end
    function self:operations(o,profile,restoring)
        local arr=o.Actions
        -- TArray indexing can grow Num in some UE4SS versions. Check before every access.
        assert(#arr==profile.expected_actions,"timeline shape changed")
        local ops={}
        local function add(read,write,old,new,label)
            local current=read()
            assert(type(current)=="number" and current==current,"invalid numeric field: "..label)
            if not restoring then assert(near(current,old) or near(current,new),"conflicting value: "..label)end
            ops[#ops+1]={read=read,write=write,old=near(current,old) and current or old,new=new,label=label}
        end
        for _,e in ipairs(profile.edits)do
            assert(e.index>=1 and e.index<=#arr,"array index outside Num")
            local row=unwrap(arr[e.index]);local action=unwrap(row.Action)
            assert(valid(action) and basename(action)==e.name and class_name(action)==e.action_class,"action identity changed: "..e.name)
            local owner=path(o):gsub(":",".").."."
            assert(path(action):gsub(":","."):sub(1,#owner)==owner,"action is not owned by target timeline")
            add(function()return row.StartTime end,function(v)row.StartTime=v end,e.old_start,e.new_start,e.name..".StartTime")
            add(function()return row.duration end,function(v)row.duration=v end,e.old_duration,e.new_duration,e.name..".duration")
            for _,f in ipairs(e.action_fields or {})do
                local retreatScale=profile.id=="P2_Buff"and e.action_class=="LGAAction_PlayMontage"and f.name=="AnimRootMotionTranslationScale"
                assert(f.name=="MaxSnapDistance"or f.name=="Focus Radius"or f.name=="ExplicitMaxRadius"or retreatScale,"action property outside movement scope")
                add(function()return action[f.name]end,function(v)action[f.name]=v end,f.old,f.new,e.name.."."..f.name)
            end
            if e.modifier_class then
                local modifier=unwrap(action.RootMotionModifier)
                assert(valid(modifier) and class_name(modifier)==e.modifier_class,"modifier class changed")
                local mp=path(modifier):gsub(":",".")
                -- Never change a shared modifier or a modifier outside the selected P2 timeline.
                local prefix=path(o):gsub(":",".").."."
                assert(mp:sub(1,#prefix)==prefix,"modifier is not P2-owned")
                if e.new_y~=nil then add(function()return modifier.AdditiveVector.Y end,function(v)modifier.AdditiveVector.Y=v end,e.old_y,e.new_y,e.name..".AdditiveVector.Y")end
            end
        end
        return ops
    end
    function self:apply(o)
        if not self.enabled then return false,"disabled" end
        local profile=self:identify(o);if not profile then return false,"out of scope" end
        local p=path(o);local address=o:GetAddress();local key=p.."@"..tostring(address)
        if self.ledger[key]and self.ledger[key].state=='recovery_pending'then
            self:restore(true)
            if self.ledger[key]then return false,'recovery pending'end
        elseif self.ledger[key]then return false,'already applied'end
        local ok,ops=pcall(function()return self:operations(o,profile)end)
        if not ok then self.stats.skipped=self.stats.skipped+1;self:log_once("preflight:"..key,"Skip "..profile.id..": "..tostring(ops));return false,"preflight" end
        local snapshots={};local written={}
        -- Snapshot all fields before any setter is called.
        for i,op in ipairs(ops)do snapshots[i]={old=op.old,new=op.new,label=op.label} end
        local applied,err=pcall(function()
            for i,op in ipairs(ops)do
                written[#written+1]=i
                op.write(op.new)
                assert(near(op.read(),op.new),"write verification failed: "..op.label)
            end
        end)
        if not applied then
            local rollback_failed=false
            for j=#written,1,-1 do
                local i=written[j]
                local restored=pcall(function()ops[i].write(snapshots[i].old);assert(near(ops[i].read(),snapshots[i].old))end)
                if not restored then rollback_failed=true end
            end
            self:log_once("write:"..key,"Write failed "..profile.id.."; rollback="..tostring(not rollback_failed)..": "..tostring(err))
            if rollback_failed then self.ledger[key]={path=p,address=address,object=o,profile=profile,snapshots=snapshots,state='recovery_pending'} end
            return false,"write failed"
        end
        self.ledger[key]={path=p,address=address,object=o,profile=profile,snapshots=snapshots,state='applied'}
        self.stats.applied=self.stats.applied+1
        self:log_once("applied:"..profile.id,"Applied "..profile.id.." (P2-only numeric movement edits; templates/instances verified)")
        return true
    end
    function self:prune(budget)
        self.pruneCursor=Life.prune(self.ledger,self.pruneCursor,function(r)
            local o=api.resolve(r.path,r)
            return valid(o)and o:GetAddress()==r.address and o or nil
        end,budget,function(key)
            for _,prefix in ipairs({'preflight:','write:','restoreconflict:'})do self.reported[prefix..key]=nil end
        end)
    end
    function self:restore(recoveryOnly)
        local pending=0
        for key,record in pairs(self.ledger)do
            if not recoveryOnly or record.state=='recovery_pending'then
            local checked=pcall(function()
            local o=api.resolve(record.path,record)
            if not valid(o) then self.ledger[key]=nil
            elseif o:GetAddress()~=record.address then self.ledger[key]=nil
            else
                local ok,ops=pcall(function()
                    -- Rebuild field accessors using current identities; accept our expected current values.
                    return self:operations(o,record.profile,true)
                end)
                if not ok then
                    self.stats.conflicts=self.stats.conflicts+1
                    self:log_once("restoreconflict:"..key,"Restore skipped conflicting timeline "..record.profile.id.."; restart game for a clean reset")
                    if record.state=='recovery_pending'then pending=pending+1 else self.ledger[key]=nil end
                else
                    local complete=true
                    for i=#ops,1,-1 do
                        local snap=record.snapshots[i]
                        local done=pcall(function()
                            local current=ops[i].read()
                            if near(current,snap.new) then ops[i].write(snap.old);assert(near(ops[i].read(),snap.old))
                            elseif not near(current,snap.old) then
                                self.stats.conflicts=self.stats.conflicts+1
                                self:log_once("fieldconflict:"..key..":"..i,"Restore retained externally changed field "..snap.label)
                            end
                        end)
                        if not done then complete=false end
                    end
                    if complete then self.stats.restored=self.stats.restored+1;self.ledger[key]=nil else pending=pending+1 end
                end
            end
            end)
            if not checked then pending=pending+1 end
            end
        end
        return pending
    end
    function self:set_enabled(enabled)
        self.enabled=enabled==true
        if not self.enabled then return self:restore() end
        return 0
    end
    function self:scan(list)
        if not self.enabled then return self:restore() end
        local applied=0
        for _,o in ipairs(list or {})do if self:apply(o)then applied=applied+1 end end
        return applied
    end
    return self
end
M.valid=valid
return M
