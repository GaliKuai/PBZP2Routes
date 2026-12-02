-- Release runtime: configure native P2 continuations and movement only.
local dir=debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')
local plan=dofile(dir..'plan.lua')
plan=dofile(dir..'configured_plan.lua').load(plan)
local N=dofile(dir..'native.lua')
local tags=dofile(dir..'tags.lua').new(plan,N)
local pursuit=dofile(dir..'pursuit.lua').new(plan.pursuit,N)
local cost=dofile(dir..'cost.lua').new(plan.cost,N)
local wave=dofile(dir..'wave.lua').new(plan.wave,N)
local execution=dofile(dir..'execution.lua').new(plan.execution,N)
local executionFault=false
local phase=dofile(dir..'phase.lua').new()
local function log(s)
    if not tostring(s):match('^Applied ')then print('[PBZP2Routes] '..tostring(s)..'\n')end
end
local movement=dofile(dir..'movement.lua').new(plan.movement,{resolve=N.timelineRef,log=log})
local running=true -- automatic startup; only a runtime fault stops processing
movement.enabled=true
local defs={};local classes={}
for _,d in ipairs(plan.definitions)do defs[d.id]=d;classes[d.class_name]=true end
local instances={};local lastClock;local refreshAt=0;local movementAt=0;local scope;local reportedError=false
local configured={};local soulMode;local discoverAt=0;local selectorState;local selectorApplied={}
local cleanupCursor;local selectorCursor;local recoveryStatus
local function targets(id)
    local a={};local def=defs[id]
    for _,r in ipairs(instances)do if r.class==def.class_name then a[#a+1]=r end end
    return a
end
local function configure(onlySources)
    local function once(r,kind,apply)
        local key=r.path..'@'..r.address..':'..kind
        if not configured[key]and apply()then configured[key]=r end
    end
    -- Publish selector tags last. No active ability tag container is ever edited.
    for _,prop in ipairs({'ActivationOwnedTags','ActivationBlockedTags','AbilityTags'})do
        for id,patch in pairs(plan.configuration)do
            local isSource=id=='P2_Buff'or id=='SWT_P2'
            local dynamicSelector=prop=='AbilityTags'and plan.selector_variants[id]
            if patch[prop]and not dynamicSelector and(not onlySources or isSource)then
                for _,r in ipairs(targets(id))do once(r,prop,function()return tags:apply(r,defs[id],prop,patch[prop])end)end
            end
        end
    end
    if not onlySources then for _,r in ipairs(targets('P2_BB'))do once(r,'pursuit',function()return pursuit:apply(r)end)end end
    if not onlySources then
        for _,r in ipairs(instances)do
            if plan.cost.abilities[r.class]then once(r,'cost',function()return cost:apply(r)end)end
            if plan.wave.profiles[r.class]then once(r,'wave',function()return wave:apply(r)end)end
        end
    end
end
local function configurePhase()
    local rows={}
    for _,r in ipairs(instances)do
        if not r.isDefault then
            local row=N.activation(r)
            if row then
                for _,d in ipairs(plan.definitions)do if d.class_name==r.class then row.id=d.id;break end end
                rows[#rows+1]=row
            end
        end
    end
    local state=phase:step(rows)
    if state~=selectorState then selectorState=state;selectorApplied={}end
    for id,variants in pairs(plan.selector_variants)do
        for _,r in ipairs(targets(id))do
            local key=r.path..'@'..r.address
            if not selectorApplied[key]and N.resolve(r)then
                local ok,err=tags:apply(r,defs[id],'AbilityTags',variants[state])
                assert(ok,'BBB route selector update failed: '..tostring(err))
                selectorApplied[key]=r
            end
        end
    end
end
local function configureMovement()
    local list={}
    for _,profile in ipairs(plan.movement.profiles)do
        for _,r in ipairs(instances)do
            if r.class==profile.ability_class then
                local o=N.timeline(r);if o then list[#list+1]=o end
            end
        end
    end
    movement:scan(list)
end
local function restore()
    local pending=0;local failures={}
    for _,entry in ipairs({{'tags',tags},{'movement',movement},{'pursuit',pursuit},{'cost',cost},{'wave',wave},{'execution',execution}})do
        local ok,result=pcall(function()return entry[2]:restore()end)
        if ok then pending=pending+(result or 0)else failures[#failures+1]=entry[1]end
    end
    local status=pending..' pending; module failures='..table.concat(failures,',')
    if recoveryStatus~=status then
        log('Recovery: '..status);recoveryStatus=status
    end
end
local function tick()
    if not running then restore();return end
    local now=N.clock()
    if lastClock and now<lastClock then refreshAt=0;movementAt=0;discoverAt=0;instances={};scope=nil;configured={};soulMode=nil;phase:reset();selectorApplied={}end
    lastClock=now
    if running and now>=discoverAt then
        discoverAt=now+0.25
        local c=N.playerComponent()
        if c then
            local current=N.path(c)..'@'..c:GetAddress()
            if scope~=current then scope=current;movementAt=0;refreshAt=0;configured={};soulMode=nil;phase:reset();selectorApplied={}end
            instances=N.instances(c,classes,16)
        else instances={};scope=nil end
        local mode=c~=nil and N.soul()==true
        if mode~=soulMode then soulMode=mode;configured={};refreshAt=0;phase:reset();selectorApplied={}end
        if not soulMode then tags:restore(true);cost:restore();wave:restore()end
        -- Optional execution extension fails independently of the accepted attack routes.
        local ok,err=pcall(function()
            if executionFault then execution:restore()
            else execution:update(soulMode and N.executionContext(plan.execution.weapon_path,plan.execution.weapon_tag)or nil)end
        end)
        if not ok and not executionFault then
            executionFault=true;pcall(function()execution:restore()end)
            log('Mixed executions stopped; attack routes remain active: '..tostring(err))
        end
    end
    if soulMode then configurePhase()end
    if now>=refreshAt then
        refreshAt=now+1
        cleanupCursor=N.prune(configured,cleanupCursor,8)
        selectorCursor=N.prune(selectorApplied,selectorCursor,8)
        tags:prune(8);pursuit:prune(8);movement:prune(8);cost:prune(8);wave:prune(8)
        movement:restore(true) -- Also recover timelines no longer in the current skill list.
        if running then configure(not soulMode)end
    end
    if running and now>=movementAt then
        movementAt=now+1;configureMovement()
    end
    if not running then restore()end
end
local function safe(fn)
    return function()
        local ok,err=pcall(fn)
        if not ok then
            running=false;movement.enabled=false;pcall(restore)
            if not reportedError then reportedError=true;log('Runtime error; new changes stopped, recovery will retry: '..tostring(err))end
        end
    end
end
LoopInGameThreadWithDelay(50,safe(tick))
log('starting '..plan.version..'; runtime registered')
