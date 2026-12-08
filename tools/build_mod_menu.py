from pathlib import Path
import argparse,json,sys,hashlib
p=argparse.ArgumentParser();p.add_argument('--runtime-path');a=p.parse_args()
if a.runtime_path:sys.path.insert(0,a.runtime_path)
from lupa.lua54 import LuaRuntime
lua=LuaRuntime(unpack_returned_tuples=True)
def generate(repo,name):
    cfg=lua.execute((repo/'Scripts/config.lua').read_text('utf-8-sig'))
    menu=lua.execute((repo/'Scripts/mod_menu.lua').read_text('utf-8'))
    rows=[];defaults=[];last=None
    for m in menu.fields.values():
        r=cfg.schema[m.key]
        if m.group!=last:rows.append(dict(type='heading',label=m.group));last=m.group
        row=dict(key=m.key,label=m.label,help=m.help+' 保存后完全退出并重启游戏生效。')
        if r[2]=='boolean':
            value=not r[1]if m.invert else r[1];row.update(type='toggle',default=value)
            text='On'if value else'Off'
        elif r[2]=='enum':
            choices=r[3].split('|');choice_labels=['固定点数','最大杀气百分比']if m.key=='manualCostMode'else['赤黑传承','赤黑诀别']
            row.update(type='choice',default=r[1],options=[dict(value=v,label=l)for v,l in zip(choices,choice_labels)]);text=r[1]
        else:
            conv=lambda v:round(v*(m.scale or 1)+(m.offset or 0),10)
            lo,hi=sorted([conv(r[2]),conv(r[3])]);value=conv(r[1])
            row.update(type='number',default=value,min=lo,max=hi,step=m.step,slider=False);text=f'{value:g}'
        if m.key in ('manualCostFixed','manualCostPercent'):
            row.update(enabledWhen=dict(key='manualCostMode',equals='fixed'if m.key=='manualCostFixed'else'percent'),disabledReason='选择对应的杀气费用模式后可调整。')
        rows.append(row);defaults.append(m.key+'='+text)
    expected=30 if name=='PBZHeiMoShang'else 13
    assert len(defaults)==expected and set(cfg.schema.keys())=={m.key for m in menu.fields.values()}
    title='黑魔伤'if name=='PBZHeiMoShang'else'乱莺剑'
    descriptor=dict(id=name,file=name+'.txt',store='mods',version='2.1.0',title=title+' · 配置（重启生效）',
        description='全部选项均在游戏启动时读取。保存后完全退出并重启游戏生效；返回标题、读档或换图不会应用新值。',settings=rows)
    js='''"use strict";
// Generated from Scripts/config.lua and Scripts/mod_menu.lua.
const descriptor = %s;
let lastReminder = -Infinity;
descriptor.onChange = function () {
    const active = globalThis.PBZModsMenu, now = Date.now();
    if (active && typeof active.toast === "function" && now-lastReminder >= 3000) {
        lastReminder=now;active.toast("%s：配置需要保存并重启游戏后生效。");
    }
};
const menu=globalThis.PBZModsMenu || (globalThis.PBZModsMenu=[]);
if (typeof menu.register === "function") {
    const result=menu.register(descriptor);
    if (!result || !result.ok) throw new Error("%s menu registration failed");
} else menu.push(descriptor);
exports.stop=function(){const active=globalThis.PBZModsMenu;if(active&&typeof active.unregister==='function')active.unregister(descriptor.id);};
'''%(json.dumps(descriptor,ensure_ascii=False,indent=2),title,name)
    dest=repo/'ModMenu'/name;dest.mkdir(parents=True,exist_ok=True)
    # Canonical LF bytes match Git blobs and the release ZIP.
    (dest/'main.js').write_text(js,encoding='utf-8',newline='\n')
    fields=[]
    for m in menu.fields.values():
        r=cfg.schema[m.key]
        f=dict(key=m.key,default=r[1],type='boolean' if r[2]=='boolean' else 'enum' if r[2]=='enum' else 'number',scale=m.scale or 1,offset=m.offset or 0,invert=bool(m.invert))
        if f['type']=='enum':f['options']=r[3].split('|')
        elif f['type']=='number':f.update(min=r[2],max=r[3])
        fields.append(f)
    (repo/'ModMenu/install-schema.json').write_text(json.dumps(dict(id=name,pluginSha256=hashlib.sha256(js.encode('utf-8')).hexdigest(),fields=fields),ensure_ascii=False,indent=2)+'\n',encoding='utf-8',newline='\n')
    (repo/'ModMenu'/(name+'.txt')).write_text('; '+name+' settings. Save and restart the game to apply.\n'+'\n'.join(defaults)+'\n',encoding='utf-8')
repo=Path(__file__).resolve().parents[1]
name=lua.execute((repo/'Scripts/mod_menu.lua').read_text('utf-8')).id
generate(repo,name)
