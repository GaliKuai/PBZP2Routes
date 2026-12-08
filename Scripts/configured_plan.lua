-- Build one startup plan from immutable native baselines. Never scale live values.
local dir=debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')
local Config=dofile(dir..'config.lua')
local M={}
local function copy(v)
    if type(v)~='table'then return v end
    local result={};for k,x in pairs(v)do result[k]=copy(x)end;return result
end
function M.apply(base,settings)
    local p=copy(base)
    for key,r in pairs(Config.schema)do
        local v=settings[key]
        assert(type(v)=='number'and v==v and math.abs(v)<math.huge and v>=r[2]and v<=r[3],'invalid setting: '..key)
    end
    local function change(key,fn)if settings[key]~=Config.schema[key][1]then fn(settings[key])end end
    change('costFactor',function(v)
        p.cost.factor=v
        for _,rows in pairs(p.cost.abilities)do for _,f in ipairs(rows)do f.new=f.old*v end end
    end)
    local retreat,bb
    for _,profile in ipairs(p.movement.profiles)do
        if profile.id=='P2_Buff'then retreat=profile elseif profile.id=='P2_BB'then bb=profile end
    end
    assert(retreat and bb,'movement profiles missing')
    local function edit(profile,name)
        for _,e in ipairs(profile.edits)do if e.name==name then return e end end
        error('movement action missing: '..name)
    end
    local function field(e,name,value)
        for _,f in ipairs(e.action_fields or{})do if f.name==name then f.new=value;return end end
        error('movement field missing: '..name)
    end
    local back=edit(retreat,'LGAAction_MotionWarping_0')
    change('retreatDistance',function(v)back.new_y=-v end)
    change('retreatStart',function(v)back.new_start=v end)
    change('retreatDuration',function(v)back.new_duration=v end)
    change('retreatRootScale',function(v)field(edit(retreat,'LGAAction_PlayMontage_1'),'AnimRootMotionTranslationScale',v)end)
    change('bbFocusRadius',function(v)p.pursuit.new=v end)
    change('bbMaxSnapDistance',function(v)field(edit(bb,'GAAction_ActionPhase_C_0'),'MaxSnapDistance',v)end)
    local snap=edit(bb,'GAAction_Snap_C_0')
    change('bbSnapFocusRadius',function(v)field(snap,'Focus Radius',v)end)
    change('bbSnapMaxRadius',function(v)field(snap,'ExplicitMaxRadius',v)end)
    change('bbSnapStart',function(v)snap.new_start=v end)
    change('bbSnapDuration',function(v)snap.new_duration=v end)
    for _,name in ipairs({'LGAAction_MotionWarping_0','LGAAction_MotionWarping_1'})do
        local warp=edit(bb,name)
        change('bbWarpStart',function(v)warp.new_start=v end)
        change('bbWarpDuration',function(v)warp.new_duration=v end)
    end
    return p
end
function M.load(base,reader,log)
    local settings=Config.load(dir..'../config.json',reader,log)
    dofile(dir..'mod_menu.lua').load(Config,settings,dir..'../../../../../../ProjectPBZ/Content/Paks/~mods/PBZP2Routes.txt',nil,log)
    return M.apply(base,settings)
end
return M
