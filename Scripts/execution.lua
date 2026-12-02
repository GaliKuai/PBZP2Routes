-- Change paired candidates only while idle. Let native selection validate the target.
local M={}
local function equal(a,b)
    if #a~=#b then return false end
    local seen={};for _,v in ipairs(a)do seen[v]=true end
    for _,v in ipairs(b)do if not seen[v]then return false end end
    return true
end
function M.new(plan,api,random)
    assert(type(plan.weapon_tag)=='string'and plan.weapon_tag~='','execution weapon equip tag missing')
    random=random or math.random
    local self={record=nil}
    local function tags(c)return api.read({value=c},'value').tags end
    local function write(c,names)api.write({value=c},'value',names)end
    local function row(config,i)assert(i>=1 and i<=#config.ExecutionAnims);return api.unwrap(config.ExecutionAnims[i])end
    local function read(r)
        return {executor=api.path(r.ExecutionAbility),target=api.path(r.ExecutedAbility),
            required=tags(r.ExecutorRequiredTags),ignored=tags(r.ExecutorIgnoredTags)}
    end
    local function same(a,b)return a.executor==b.executor and a.target==b.target and equal(a.required,b.required)and equal(a.ignored,b.ignored)end
    local function assign(r,pair,required,ignored)
        -- Pair is validated before either pointer is written; both change in one game-thread callback.
        r.ExecutionAbility=pair.executor;r.ExecutedAbility=pair.target
        write(r.ExecutorRequiredTags,required);write(r.ExecutorIgnoredTags,ignored)
    end
    local function valid(r,entry)
        return api.text(r.Channel)==entry.channel and api.text(r.ExecutionType.TagName)==entry.type
            and equal(tags(r.TargetRequiredTags),entry.target_required)and equal(tags(r.TargetIgnoredTags),entry.target_ignored)
            and r.bRequiresNavigation==entry.navigation and r.bRequiresEquippedWeapon==entry.equipped
            and api.text(r.ContinuousExecutionTargetingType.TagName)==entry.continuous
    end
    function self:restore()
        local record=self.record;if not record then return 0 end
        record.recovering=true
        local config=api.resolve(record.config);local component=api.resolve(record.component)
        if not config then self.record=nil;return 0 end
        if (api.executionRestoreBusy and api.executionRestoreBusy(component))
            or(component and api.executionBusy(component))then record.wasBusy=true;return 1 end
        local ok=pcall(function()
            -- Fail closed: a partial restore must never leave a newly registered
            -- row with an incomplete required-tag list. Keep the ledger to retry.
            if component then api.unregisterExecutions(component,config)end
            assert(#config.ExecutionAnims==plan.expected_entries,'execution entries changed')
            for _,i in ipairs(plan.indices)do
                local r=row(config,i);local original=plan.entries[i]
                local current=read(r)
                local applied=record.applied[i]
                local owned=record.dirty[i]or same(current,applied)or same(current,original)
                if owned then
                    assign(r,record.pairs[i],original.required,original.ignored)
                    assert(same(read(r),original),'execution restore readback failed')
                    record.dirty[i]=nil
                end
                -- A foreign complete row is preserved as one unit. Only an
                -- interrupted local transaction authorizes repairing a prefix.
            end
            -- Restore the asset rows, but re-register only for the current weapon.
            if component then
                local registered=api.registerExecutions(component,config,plan.weapon_tag)
                assert(type(registered)=='boolean','execution registration result unavailable')
            end
        end)
        if ok then self.record=nil;return 0 end
        return 1
    end
    function self:update(ctx)
        if self.record and self.record.recovering then
            return self:restore() -- Do not restore and re-apply in the same tick.
        end
        if not ctx then return self:restore()end
        local key=api.path(ctx.component)..'@'..ctx.component:GetAddress()..'/'..ctx.config:GetAddress()
        if self.record and self.record.key~=key then if self:restore()~=0 then return end end
        if api.executionBusy(ctx.component)then
            if self.record then self.record.wasBusy=true end
            return
        end
        if self.record and not self.record.wasBusy then return end
        local record=self.record
        if not record then
            assert(api.path(ctx.config)==plan.weapon_path and #ctx.config.ExecutionAnims==plan.expected_entries,'execution config identity changed')
            record={key=key,component=api.ref(ctx.component),config=api.ref(ctx.config),pairs={},applied={},dirty={}}
            for i,entry in ipairs(plan.entries)do
                local r=row(ctx.config,i)
                assert(valid(r,entry)and same(read(r),entry),'unexpected original execution entry')
                record.pairs[i]={executor=r.ExecutionAbility,target=r.ExecutedAbility}
                assert(api.valid(r.ExecutionAbility)and api.valid(r.ExecutedAbility),'execution pair unavailable')
                record.applied[i]=read(r)
            end
            self.record=record
        else
            for i,entry in ipairs(plan.entries)do assert(valid(row(ctx.config,i),entry)and same(read(row(ctx.config,i)),record.applied[i]),'external execution entry change')end
        end
        local order={table.unpack(plan.indices)}
        for i=#order,2,-1 do local j=random(i);assert(j>=1 and j<=i);order[i],order[j]=order[j],order[i]end
        local registered
        local ok,err=pcall(function()
            for n,i in ipairs(plan.indices)do
                local pair=record.pairs[order[n]]
                record.applied[i]={executor=api.path(pair.executor),target=api.path(pair.target),required={plan.soul_tag,plan.weapon_tag},ignored={}}
            end
            for n,i in ipairs(plan.indices)do
                local pair=record.pairs[order[n]];local r=row(ctx.config,i)
                -- Original far row is untouched; near rows share the validated same target checks.
                -- Native entry filtering must reject other weapons immediately,
                -- including the interval before polling restores the registration.
                record.dirty[i]=true
                assign(r,pair,{plan.soul_tag,plan.weapon_tag},{})
                assert(same(read(r),record.applied[i]),'execution entry readback failed')
            end
            registered=api.registerExecutions(ctx.component,ctx.config,plan.weapon_tag)
            assert(type(registered)=='boolean','execution registration result unavailable')
        end)
        if not ok then self:restore();error('execution candidate registration failed: '..tostring(err))end
        if not registered then self:restore();return end
        record.dirty={}
        record.wasBusy=false;record.order=order
    end
    return self
end
return M
