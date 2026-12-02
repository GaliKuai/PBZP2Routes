-- Only inactive P2 ability configurations are edited. GAS owns active tag counts.
local M={}
local Life=dofile(debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')..'lifecycle.lua')
local function same(a,b)
    if #a~=#b then return false end
    local seen={};for _,s in ipairs(a)do local k=s:lower();if seen[k]then return false end;seen[k]=true end
    for _,s in ipairs(b)do if not seen[s:lower()]then return false end end
    return true
end
M.same=same
function M.new(plan,api)
    local self={ledger={},stats={writes=0,restored=0,conflicts=0,pending=0,failures=0}}
    local function allowed(def,prop)
        if plan.configuration then
            local patch=plan.configuration[def.id]
            assert(patch and patch[prop],'property out of scope')
            local key=({ActivationOwnedTags='original_owned',ActivationBlockedTags='original_blocked',AbilityTags='original_ability'})[prop]
            assert(key,'property out of scope')
            local variants={assert(def[key]),patch[prop]}
            if prop=='AbilityTags'and plan.selector_variants and plan.selector_variants[def.id]then
                for _,v in pairs(plan.selector_variants[def.id])do variants[#variants+1]=v end
            end
            return variants
        end
        if prop=='ActivationBlockedTags'then local b={table.unpack(def.original_blocked)};b[#b+1]=plan.blocked_tag;return {def.original_blocked,b}end
        local a={def.original_owned}
        if def.id=='SWT_P2'or def.id=='P2_Buff'then a[#a+1]=plan.roles.source
        elseif def.id=='P2_BB'then a[#a+1]=plan.roles.bb
        elseif def.id=='P2_B'then a[#a+1]=plan.roles.b
        elseif def.id=='P2_AB'then a[#a+1]=plan.roles.ab end
        return a
    end
    function self:apply(ref,def,prop,names)
        if not plan.configuration then assert(prop=='ActivationOwnedTags'or(prop=='ActivationBlockedTags'and def.id=='P2_BBB'),'property out of scope')end
        local desiredAllowed=false;for _,v in ipairs(allowed(def,prop))do if same(names,v)then desiredAllowed=true end end
        assert(desiredAllowed,'unknown continuation role')
        local o=api.resolve(ref);if not o then return false,'unavailable'end
        assert(api.class(o)==def.class_name,'ability class changed')
        local current=api.read(o,prop)
        local valid=false;for _,v in ipairs(allowed(def,prop))do if same(current.tags,v)then valid=true end end
        local k=ref.path..'@'..ref.address..':'..prop
        if not valid then self.stats.conflicts=self.stats.conflicts+1;return false,'external tag conflict'end
        local key=({ActivationOwnedTags='original_owned',ActivationBlockedTags='original_blocked',AbilityTags='original_ability'})[prop]
        local original=def[key]
        local parents=def[key..'_parents']
        if not self.ledger[k]then self.ledger[k]={ref=ref,def=def,prop=prop,old=original,parents=parents,new=current.tags}end
        local r=self.ledger[k]
        local selector=prop=='AbilityTags'and plan.selector_variants and plan.selector_variants[def.id]
        if api.active(o)and not selector then return same(current.tags,names),'active ability configuration retained'end
        if same(current.tags,names)then r.new=names;return true end
        local ok,err=pcall(function()api.write(o,prop,names);assert(same(api.read(o,prop).tags,names),'tag write readback failed')end)
        if not ok then
            self.stats.failures=self.stats.failures+1
            local restored=pcall(function()api.write(o,prop,current.tags,current.parents);assert(same(api.read(o,prop).tags,current.tags))end)
            if not restored then r.partial=true else r.new=current.tags end
            return false,tostring(err)..'; rollback='..tostring(restored)
        end
        r.new=names;self.stats.writes=self.stats.writes+1;return true
    end
    function self:prune(budget)
        self.pruneCursor=Life.prune(self.ledger,self.pruneCursor,function(r)return api.resolve(r.ref)end,budget)
    end
    function self:restore(dynamicOnly)
        local pending=0
        for k,r in pairs(self.ledger)do
            local dynamic=r.prop=='ActivationOwnedTags'and(r.def.id=='P2_BB'or r.def.id=='P2_B'or r.def.id=='P2_AB')
            if plan.configuration then dynamic=r.def.id~='SWT_P2'and r.def.id~='P2_Buff'end
            if not dynamicOnly or dynamic then
                local checked=pcall(function()
                local o=api.resolve(r.ref)
                if not o then self.ledger[k]=nil
                elseif api.active(o)and not(r.prop=='AbilityTags'and plan.selector_variants and plan.selector_variants[r.def.id])then pending=pending+1
                else
                    local current=api.read(o,r.prop)
                    if same(current.tags,r.new)or(r.partial and #current.tags==0)then
                        local ok=pcall(function()api.write(o,r.prop,r.old,r.parents);assert(same(api.read(o,r.prop).tags,r.old))end)
                        if ok then self.stats.restored=self.stats.restored+1;self.ledger[k]=nil else pending=pending+1 end
                    elseif same(current.tags,r.old)then self.ledger[k]=nil
                    else self.stats.conflicts=self.stats.conflicts+1;self.ledger[k]=nil end
                end
                end)
                if not checked then pending=pending+1;self.stats.failures=self.stats.failures+1 end
            end
        end
        self.stats.pending=pending;return pending
    end
    return self
end
return M
