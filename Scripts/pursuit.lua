-- The ability-level selector radius is separate from the BB timeline's Snap.
local M={}
local Life=dofile(debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')..'lifecycle.lua')
local function near(a,b)return type(a)=='number'and math.abs(a-b)<0.00001 end
function M.new(plan,api)
    assert(plan.ability_class=='GA_Hun_LuanYing_P2_BB_C'and plan.property=='Focus Radius','pursuit scope changed')
    local self={ledger={},stats={applied=0,restored=0,pending=0,conflicts=0,failures=0}}
    function self:apply(ref)
        local o=api.resolve(ref);if not o then return false end
        assert(api.class(o)==plan.ability_class,'pursuit class changed')
        local value=o[plan.property]
        if not near(value,plan.old)and not near(value,plan.new)then self.stats.conflicts=self.stats.conflicts+1;return false end
        local key=ref.path..'@'..ref.address
        self.ledger[key]=ref -- includes configured active instances inherited from CDO
        if near(value,plan.new)then self.stats.pending=0;return true end
        if api.active(o)then self.stats.pending=1;return false end
        local ok=pcall(function()o[plan.property]=plan.new;assert(near(o[plan.property],plan.new),'pursuit readback failed')end)
        if not ok then self.stats.failures=self.stats.failures+1;pcall(function()o[plan.property]=value end);return false end
        self.stats.pending=0;self.stats.applied=self.stats.applied+1;return true
    end
    function self:prune(budget)
        self.pruneCursor=Life.prune(self.ledger,self.pruneCursor,api.resolve,budget)
    end
    function self:restore()
        local pending=0
        for key,ref in pairs(self.ledger)do
            local checked=pcall(function()
            local o=api.resolve(ref)
            if not o then self.ledger[key]=nil
            elseif api.class(o)~=plan.ability_class then self.stats.conflicts=self.stats.conflicts+1;self.ledger[key]=nil
            elseif api.active(o)then pending=pending+1
            else
                local value=o[plan.property]
                if near(value,plan.new)then
                    local ok=pcall(function()o[plan.property]=plan.old;assert(near(o[plan.property],plan.old))end)
                    if ok then self.ledger[key]=nil;self.stats.restored=self.stats.restored+1 else pending=pending+1 end
                else
                    if not near(value,plan.old)then self.stats.conflicts=self.stats.conflicts+1 end
                    self.ledger[key]=nil
                end
            end
            end)
            if not checked then pending=pending+1;self.stats.failures=self.stats.failures+1 end
        end
        self.stats.pending=pending;return pending
    end
    return self
end
return M
