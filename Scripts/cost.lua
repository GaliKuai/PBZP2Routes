-- Fixed baseline values, never repeatedly multiply an already patched cost.
local Life=dofile(debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')..'lifecycle.lua')
local M={}
local function near(a,b)return type(a)=='number'and math.abs(a-b)<0.000001 end
function M.new(plan,api)
    assert(type(plan.factor)=='number'and plan.factor==plan.factor and plan.factor>=0 and plan.factor<=3,'unexpected cost factor')
    local self={ledger={}}
    function self:apply(ref)
        local o=api.resolve(ref);if not o then return false end
        local fields=assert(plan.abilities[api.class(o)],'cost class outside whitelist')
        local current={};local ready=true
        for i,f in ipairs(fields)do
            assert(f.property=='Shachi Cost'or f.property=='Shachi Cost Mul'or f.property=='Shachi Cost Min','cost field outside whitelist')
            assert(near(f.new,f.old*plan.factor),'cost baseline changed')
            current[i]=o[f.property]
            if not near(current[i],f.old)and not near(current[i],f.new)then return false,'external cost conflict'end
            if not near(current[i],f.new)then ready=false end
        end
        local key=ref.path..'@'..ref.address
        if ready then self.ledger[key]=ref;return true end
        if api.active(o)then return false,'active ability'end
        self.ledger[key]=ref
        local ok=pcall(function()
            for _,f in ipairs(fields)do o[f.property]=f.new;assert(near(o[f.property],f.new),'cost readback failed')end
        end)
        if not ok then
            for i,f in ipairs(fields)do pcall(function()o[f.property]=current[i]end)end
            return false,'cost transaction failed'
        end
        return true
    end
    function self:prune(budget)
        self.cursor=Life.prune(self.ledger,self.cursor,api.resolve,budget)
    end
    function self:restore()
        local pending=0
        for key,ref in pairs(self.ledger)do
            local done=false
            local ok=pcall(function()
                local o=api.resolve(ref)
                if not o then done=true;return end
                if api.active(o)then return end
                local fields=plan.abilities[api.class(o)]
                if not fields then done=true;return end
                local retry=false
                for _,f in ipairs(fields)do
                    if near(o[f.property],f.new)then
                        local success=pcall(function()o[f.property]=f.old;assert(near(o[f.property],f.old))end)
                        if not success then retry=true end
                    end -- Preserve fields changed by another mod.
                end
                done=not retry
            end)
            if ok and done then self.ledger[key]=nil else pending=pending+1 end
        end
        return pending
    end
    return self
end
return M
