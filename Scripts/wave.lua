-- Ordinary B/BB/BBB already own sword-wave actions and GE_LuanYing_YingHen.
-- Bridge only their single Buff requirement to BuffP2; no projectile/timing writes.
local Life=dofile(debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')..'lifecycle.lua')
local M={}
function M.new(plan,api)
    assert(plan.old_tag=='CharacterState.AbilityState.LuanYing.Buff')
    assert(plan.new_tag=='CharacterState.AbilityState.LuanYing.BuffP2')
    local self={ledger={}}
    function self:apply(ref)
        local ability=api.resolve(ref);if not ability or api.active(ability)then return false end
        local profile=assert(plan.profiles[api.class(ability)],'wave class outside whitelist')
        local timeline=api.timeline(ref);if not timeline then return false end
        assert(#timeline.Actions==profile.expected_actions,'wave timeline shape changed')
        local actions={}
        for _,edit in ipairs(profile.edits)do
            assert(edit.index>=1 and edit.index<=#timeline.Actions,'wave index out of bounds')
            local a=api.unwrap(api.unwrap(timeline.Actions[edit.index]).Action)
            assert(api.valid(a)and api.class(a)=='GAA_DelayDeflectProjectileBullet_C','wave action class changed')
            assert(api.path(a):gsub(':','.')==api.path(timeline):gsub(':','.')..'.'..edit.name,'wave action ownership changed')
            assert(api.path(a['Bullet Data'])==edit.bullet_path,'wave projectile changed')
            local req=a.ActivationRequirements
            assert(#req.IgnoreTags.GameplayTags==0 and #req.TagQuery.QueryTokenStream==0,'external wave condition')
            local tag=api.waveTag(a)
            if tag~=plan.old_tag and tag~=plan.new_tag then return false,'external wave requirement'end
            actions[#actions+1]=a
        end
        -- All four fields retain identical parent chains, so only FName is replaced.
        for _,a in ipairs(actions)do
            local ar=api.ref(a);local key=ar.path..'@'..ar.address
            self.ledger[key]={action=ar,ability=ref}
            if api.waveTag(a)~=plan.new_tag then
                local ok=pcall(function()assert(api.waveTag(a,plan.new_tag)==plan.new_tag,'wave write readback failed')end)
                if not ok then
                    self:restore();return false,'wave write failed'
                end
            end
        end
        return true
    end
    function self:prune(budget)
        self.cursor=Life.prune(self.ledger,self.cursor,function(r)return api.resolve(r.action)end,budget)
    end
    function self:restore()
        local pending=0
        for key,r in pairs(self.ledger)do
            local done=false
            local ok=pcall(function()
                local a=api.resolve(r.action);local ability=api.resolve(r.ability)
                if not a then done=true;return end
                if ability and api.active(ability)then return end
                local tag=api.waveTag(a)
                if tag==plan.new_tag then assert(api.waveTag(a,plan.old_tag)==plan.old_tag,'wave restore failed')end
                done=true -- Preserve a requirement changed by another mod.
            end)
            if ok and done then self.ledger[key]=nil else pending=pending+1 end
        end
        return pending
    end
    return self
end
return M
