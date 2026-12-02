local N={}
local Life=dofile(debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')..'lifecycle.lua')
function N.valid(o)local ok,v=pcall(function()return o:IsValid()end);return ok and v==true end
function N.unwrap(x)local ok,k=pcall(function()return x:type()end);if ok and(k=='RemoteUnrealParam'or k=='LocalUnrealParam')then return x:get()end;return x end
function N.text(x)if type(x)=='string'then return x end;return x:ToString()end
function N.path(o)if N.valid(o)then return o:GetFullName():match('^[^ ]+ (.+)$')end end
function N.find(p)
    local o=StaticFindObject(p);if N.valid(o)then return o end
    local pre,sub=p:match('^(.-%.[^%.:]+)%.(.+)$');if pre then o=StaticFindObject(pre..':'..sub);if N.valid(o)then return o end end
end
function N.ref(o)return {path=assert(N.path(o)),address=o:GetAddress(),object=o}end
function N.resolve(r)
    local o=r.object
    -- A retired identity must never trigger a global path search after unequip/GC.
    if N.valid(o)and o:GetAddress()==r.address and N.path(o)==r.path then return o end
end
function N.timeline(ref)
    local ability=N.resolve(ref);if not ability then return end
    -- The outer is already loaded. Never resolve a missing weapon package by name.
    local outer=ref.isDefault and ability:GetClass()or ability
    local o=StaticFindObject(nil,outer,'Main',false)
    if N.valid(o)then return o end
end
function N.timelineRef(_,record)
    local o=record.object
    if N.valid(o)and o:GetAddress()==record.address and N.path(o)==record.path then return o end
end
function N.prune(ledger,cursor,budget)return Life.prune(ledger,cursor,N.resolve,budget)end
function N.class(o)return N.text(o:GetClass():GetFName())end
function N.active(o)return o.bIsActive==true end
function N.waveTag(action,value)
    local tags=action.ActivationRequirements.RequireTags.GameplayTags
    assert(#tags==1,'wave requirement shape changed')
    local tag=N.unwrap(tags[1])
    if value then tag.TagName=FName(value)end
    return N.text(tag.TagName)
end
function N.activation(ref)
    local o=N.resolve(ref);if not o or ref.isDefault then return end
    return {key=ref.path..'@'..ref.address,count=o.ActivationCount,active=o.bIsActive==true}
end
function N.read(o,prop)
    local c=o[prop];local out={tags={},parents={}}
    for _,pair in ipairs({{'GameplayTags','tags'},{'ParentTags','parents'}})do
        local a=c[pair[1]];for i=1,#a do out[pair[2]][i]=N.text(N.unwrap(a[i]).TagName)end
    end
    return out
end
local function parents(names)
    local a,seen={},{}
    for _,name in ipairs(names)do local p=name:match('^(.*)%.[^.]+$')
        while p do if not seen[p]then a[#a+1]=p;seen[p]=true end;p=p:match('^(.*)%.[^.]+$')end
    end
    return a
end
function N.write(o,prop,names,parentNames)
    local c=o[prop]
    for _,pair in ipairs({{'GameplayTags',names},{'ParentTags',parentNames or parents(names)}})do
        local a=c[pair[1]];a:Empty()
        for i,s in ipairs(pair[2])do assert(#a==i-1,'tag append index');a[i]={TagName=FName(s)};assert(#a==i,'tag append failed')end
    end
end
local localPlayer
function N.pc()
    if not N.valid(localPlayer)then local gi=require('UEHelpers').GetGameInstance();if not N.valid(gi)or #gi.LocalPlayers<1 then return end;localPlayer=gi.LocalPlayers[1]end
    local pc=localPlayer.PlayerController;if N.valid(pc)then return pc end
end
function N.clock()local pc=N.pc();if not pc then return 0 end;return N.find('/Script/Engine.Default__GameplayStatics'):GetRealTimeSeconds(pc)end
function N.hasPawnTag(pawn,name)
    if not N.valid(pawn)or type(name)~='string'or name==''then return false end
    local fn=N.find('/Script/GameplayTags.GameplayTagAssetInterface:HasMatchingGameplayTag')
    return fn and fn(pawn,{TagName=FName(name)})==true or false
end
function N.soul()
    local pc=N.pc()
    return pc and N.hasPawnTag(pc.Pawn,'CharacterState.AbilityState.LuanYing.SnapSoul')or false
end
function N.playerComponent()
    local pc=N.pc();if not pc or not N.valid(pc.Pawn)then return end
    local c=pc.Pawn:GetComponentByClass(N.find('/Script/SGameInputSystem.AbilityInputComponent'))
    if N.valid(c)and N.valid(c.AbilitySystem)then return c end
end
function N.executionBusy(component)return component.CurrentExecutionInfo.StartTime>=0 end
function N.executionRestoreBusy(component)
    if component and N.executionBusy(component)then return true end
    -- Weapon configs are shared assets. An old/dead pawn's cleanup must also
    -- wait for a current pawn's execution, even if the old component is gone.
    local pc=N.pc();if not pc or not N.valid(pc.Pawn)then return true end
    local cls=N.find('/Script/PBZCombatAsset.PBZExecutionComponent')
    if not cls then return true end
    local current=pc.Pawn:GetComponentByClass(cls)
    if not N.valid(current)then return true end
    return N.executionBusy(current)
end
function N.unregisterExecutions(component,config)
    component:UnregisterExecutionAnims(config)
end
function N.registerExecutions(component,config,weaponTag)
    assert(type(weaponTag)=='string'and weaponTag~='','execution registration equip tag missing')
    -- This also runs during restore AFTER a weapon switch. The engine may have
    -- already removed this source, so never put the off-hand sword back into
    -- the character-wide pool just because its asset rows were restored.
    N.unregisterExecutions(component,config)
    local current=N.executionContext(N.path(config),weaponTag)
    if not current or current.component:GetAddress()~=component:GetAddress()
        or current.config:GetAddress()~=config:GetAddress()then return false end
    component:RegisterExecutionAnims(config,config.ExecutionAnims,0)
    return true
end
function N.executionContext(expected,weaponTag)
    local pc=N.pc();if not pc or not N.valid(pc.Pawn)then return end
    -- SnapSoul can outlive a weapon switch. Owning the sword in another slot is
    -- insufficient: its existing Weapon Equip Tag must be present on the pawn.
    if not N.hasPawnTag(pc.Pawn,weaponTag)then return end
    local ecClass=N.find('/Script/PBZCombatAsset.PBZExecutionComponent')
    local wcClass=N.find('/Script/SGameCombatSystem.CharacterWeaponsComponent')
    if not ecClass or not wcClass then return end
    local ec=pc.Pawn:GetComponentByClass(ecClass);local wc=pc.Pawn:GetComponentByClass(wcClass)
    if not N.valid(ec)or not N.valid(wc)then return end
    local config
    wc.RuntimeWeaponData:ForEach(function(key,value)
        local tag=N.unwrap(key);local slot=N.unwrap(value)
        -- Observed runtime slot name, not a generic scan of every slot. A
        -- matching config in another slot must never authorize this source.
        if N.text(tag.TagName)~='Weapon.Slot.Main'then return end
        local index=wc:GetCurrentWeaponIndex({TagName=FName(N.text(tag.TagName))},false)
        if index>=0 and index<#slot.Weapons then
            local data=N.unwrap(slot.Weapons[index+1]);local candidate=data.WeaponConfig
            if N.path(candidate)==expected then config=candidate end
        end
    end)
    if config then return {component=ec,config=config}end
end
local discovery
function N.instances(c,allowedClasses,budget)
    local items=c.AbilitySystem.ActivatableAbilities.Items
    local address=c:GetAddress()
    if not discovery or discovery.address~=address then
        discovery={address=address,count=#items,cursor=1,out={},next={},seen={}}
    end
    local s=discovery
    -- Count churn must not restart the prefix on every callback.
    s.count=#items
    if s.cursor>#items then s.cursor=1 end
    if #items==0 then s.out={};s.next={};s.seen={};return {}end
    -- Bound reflected work per callback. Unrelated skills never enumerate instances
    -- or build full object paths. Refresh passes also discover late-created instances.
    for _=1,math.min(budget or 16,#items)do
        local spec=N.unwrap(items[s.cursor]);local ability=N.unwrap(spec.Ability)
        if N.valid(ability)and allowedClasses[N.class(ability)]then
            local default=ability:GetClass():GetCDO()
            if N.valid(default)then
                local r=N.ref(default);r.class=N.class(default);r.isDefault=true
                local key=r.path..'@'..r.address
                if not s.seen[key]then s.seen[key]=true;s.next[#s.next+1]=r end
            end
            for _,field in ipairs({'NonReplicatedInstances','ReplicatedInstances'})do
                local a=spec[field]
                for j=1,#a do
                    local o=N.unwrap(a[j])
                    if N.valid(o)then
                        local cls=N.class(o)
                        if allowedClasses[cls]then
                            local r=N.ref(o);r.class=cls
                            local key=r.path..'@'..r.address
                            if not s.seen[key]then s.seen[key]=true;s.next[#s.next+1]=r end
                        end
                    end
                end
            end
        end
        s.cursor=s.cursor+1
        if s.cursor>#items then s.out=s.next;s.next={};s.seen={};s.cursor=1;break end
    end
    -- Include discoveries immediately, without waiting for the end of a large pass.
    local out,seen={},{}
    for _,list in ipairs({s.out,s.next})do for _,r in ipairs(list)do
        local key=r.path..'@'..r.address
        if not seen[key]then out[#out+1]=r;seen[key]=true end
    end end
    return out
end
return N
