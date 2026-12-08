-- Startup-only Mod Menu text overlay. No hooks, native calls, writes or polling.
local M={id="PBZP2Routes",fields={{key="costFactor",label="杀气消耗（原费用%）",group="杀气费用",help="填写80表示原生费用的80%；0免费，100原生。",scale=100,step=5},{key="retreatRootScale",label="鸣剑动画位移倍率",group="鸣剑后撤",help="只调整鸣剑原动画根运动位移。",scale=1,step=0.1},{key="retreatDistance",label="额外后撤补偿（米）",group="鸣剑后撤",help="以米设置；碰撞、原生目标资格及动作规则仍保留。",scale=0.01,step=0.1},{key="retreatStart",label="后撤补偿开始",group="鸣剑后撤",help="秒；相对鸣剑动作开始。",scale=1,step=0.05},{key="retreatDuration",label="后撤补偿时长",group="鸣剑后撤",help="秒；不改变鸣剑动画总长度。",scale=1,step=0.05},{key="bbFocusRadius",label="技能索敌范围（米）",group="追击范围",help="以米设置；碰撞、原生目标资格及动作规则仍保留。",scale=0.01,step=0.1},{key="bbMaxSnapDistance",label="最大追击距离（米）",group="追击范围",help="以米设置；碰撞、原生目标资格及动作规则仍保留。",scale=0.01,step=0.1},{key="bbSnapFocusRadius",label="追击节点索敌范围（米）",group="追击范围",help="以米设置；碰撞、原生目标资格及动作规则仍保留。",scale=0.01,step=0.1},{key="bbSnapMaxRadius",label="追击节点最大范围（米）",group="追击范围",help="以米设置；碰撞、原生目标资格及动作规则仍保留。",scale=0.01,step=0.1},{key="bbSnapStart",label="追击节点开始",group="追击时序",help="秒；相对 P2_BB 动作开始。",scale=1,step=0.05},{key="bbSnapDuration",label="追击节点时长",group="追击时序",help="秒。",scale=1,step=0.05},{key="bbWarpStart",label="追击位移开始",group="追击时序",help="秒；两处原生位移修正节点同步。",scale=1,step=0.05},{key="bbWarpDuration",label="追击位移时长",group="追击时序",help="秒；两处位移修正节点同步，不改变动画速度。",scale=1,step=0.05}}}

local MAX_BYTES=65536
function M.load(Config,settings,path,reader,log)
    log=log or function(s)print('['..M.id..'] MOD MENU '..s..'\n')end
    local ok,data=pcall(reader or Config.readText,path)
    if ok and data==nil then return settings end
    if not ok or type(data)~='string'or #data>MAX_BYTES then log('unreadable or too large; JSON retained');return settings end
    local lookup,seen,values={},{},{}
    for _,m in ipairs(M.fields)do lookup[m.key:lower()]=m end
    data=data:gsub('^\239\187\191','')
    for line in (data..'\n'):gmatch('(.-)\n')do
        line=line:gsub('[;#].*$','')
        local key,value=line:match('^%s*([%w_]+)%s*=%s*(.-)%s*$')
        if key then
            local m=lookup[key:lower()]
            if m then
                if seen[m.key]then log('duplicate '..m.key..'; JSON retained');return settings end
                seen[m.key]=true;values[m.key]=value
            end
        elseif line:match('%S')then log('invalid line; JSON retained');return settings end
    end
    local accepted,rejected=0,0
    for _,m in ipairs(M.fields)do
        local r,value=assert(Config.schema[m.key]),values[m.key]
        if value~=nil then
            local v
            if r[2]=='boolean'then
                local word=value:lower()
                if word=='on'or word=='true'or word=='1'or word=='yes'then v=true
                elseif word=='off'or word=='false'or word=='0'or word=='no'then v=false end
                if v~=nil and m.invert then v=not v end
            elseif r[2]=='enum'then
                for option in r[3]:gmatch('[^|]+')do if value==option then v=value end end
            elseif value:match('^[+-]?%d*%.?%d+[eE]?[+-]?%d*$')then
                local n=tonumber(value)
                if n and n==n and math.abs(n)<math.huge then
                    v=(n-(m.offset or 0))/(m.scale or 1)
                    if v<r[2]-1e-9 or v>r[3]+1e-9 then v=nil
                    else v=math.max(r[2],math.min(r[3],v))end
                end
            end
            if v~=nil then settings[m.key]=v;accepted=accepted+1
            else rejected=rejected+1;log(m.key..' invalid; JSON value retained')end
        end
    end
    log('loaded once: accepted='..accepted..' rejected='..rejected..'; save and restart the game to apply changes')
    return settings
end
return M
