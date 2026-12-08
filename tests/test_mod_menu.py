"""Validate all menu settings and the actual startup integration (Lua 5.4)."""
from pathlib import Path
import argparse,json,subprocess,sys
parser=argparse.ArgumentParser();parser.add_argument('--runtime-path',type=Path);parser.add_argument('--repo',type=Path)
args=parser.parse_args()
if args.runtime_path:sys.path.insert(0,str(args.runtime_path.resolve()))
from lupa.lua54 import LuaRuntime
REPO=(args.repo or Path(__file__).resolve().parents[1]).resolve()
lua=LuaRuntime(unpack_returned_tuples=True)
load=lambda n:lua.execute((REPO/n).read_text('utf-8-sig'))
C=load('Scripts/config.lua');M=load('Scripts/mod_menu.lua')
cfg=C.load('missing',lambda p:None,lambda s:None)
fields=list(M.fields.values());expected=30 if M.id=='PBZHeiMoShang'else 13
count=0;cases=[]
def eq(a,b):
    global count
    count+=1
    assert (abs(a-b)<1e-8 if isinstance(a,(int,float))and not isinstance(a,bool)and isinstance(b,(int,float))else a==b),(a,b)
def fresh(text,base=None):
    settings=lua.table_from(dict((base or cfg).items()));logs=[]
    M.load(C,settings,'fixture',lambda p:text,logs.append)
    return settings,logs
def test(name,fn):fn();cases.append(name)
def defaults():
    eq(len(fields),expected);eq(set(C.schema.keys()),{m.key for m in fields})
    text=(REPO/'ModMenu'/(M.id+'.txt')).read_text('utf-8')
    settings,logs=fresh(text)
    for key,v in cfg.items():eq(settings[key],v)
    eq(any('accepted='+str(expected)+' rejected=0'in s for s in logs),True)
def ranges():
    for m in fields:
        r=C.schema[m.key]
        if r[2]=='boolean':
            for raw,b in [('On',True),('Off',False),('true',True),('false',False),('1',True),('0',False)]:
                eq(fresh(m.key+'='+raw)[0][m.key],not b if m.invert else b)
        elif r[2]=='enum':
            for v in r[3].split('|'):eq(fresh(m.key+'='+v)[0][m.key],v)
        else:
            for v in [r[2],r[3]]:
                shown=v*(m.scale or 1)+(m.offset or 0)
                eq(fresh(m.key+'='+format(shown,'.14g'))[0][m.key],v)
            for raw in ['NaN','1e999','0/0','0x10','1 trailing','"1"']:
                eq(fresh(m.key+'='+raw)[0][m.key],cfg[m.key])
            for v in [r[2]-1,r[3]+1]:
                shown=v*(m.scale or 1)+(m.offset or 0)
                eq(fresh(m.key+'='+str(shown))[0][m.key],cfg[m.key])
        eq(fresh(m.key+'=not-valid')[0][m.key],cfg[m.key])
def input_boundaries():
    key=fields[0].key
    for text in [None,'','; comment',key+'=1\n'+key.upper()+'=2','unexpected line', ' '*65537]:
        got,_=fresh(text)
        for k,v in cfg.items():eq(got[k],v)
    shown=cfg[key]*(fields[0].scale or 1)+(fields[0].offset or 0)
    got,_=fresh('\ufeff# comment\n'+key.upper()+'='+str(shown)+' ; inline\nunknown=99\n')
    eq(got[key],cfg[key])
def custom():
    if M.id=='PBZHeiMoShang':
        got,_=fresh('guardDamageMultiplier=75\nmanualRefund=80\nrebirthAllowWeaponSwitch=On\nmanualCostMode=percent\nrebirthMusicTrack=chihei_juebie\n')
        eq(got.guardDamageMultiplier,.25);eq(got.manualRefund,.8);eq(got.rebirthAllowWeaponSwitch,False)
        eq(got.manualCostMode,'percent');eq(got.rebirthMusicTrack,'chihei_juebie')
    else:
        got,_=fresh('costFactor=50\nretreatDistance=2.3\nbbMaxSnapDistance=9\n')
        eq(got.costFactor,.5);eq(got.retreatDistance,230);eq(got.bbMaxSnapDistance,900)
def startup():
    rt=LuaRuntime(unpack_returned_tuples=True);reads=[]
    rt.globals().SOURCE=lambda p:(REPO/'Scripts'/p.replace('\\','/').split('/')[-1]).read_text('utf-8-sig')
    def read(p):
        reads.append(p)
        if p.endswith('config.json'):return '{"mainSeconds":22,"costFactor":0.7}'
        return 'exitPhysicalMultiplier=2\nmainSeconds=31\n'if M.id=='PBZHeiMoShang'else'costFactor=50\nbbMaxSnapDistance=9\n'
    rt.globals().READ=read
    rt.execute('''dofile=function(p)return assert(load(SOURCE(p),'@'..p))()end
        io.open=function(p,mode)local s=READ(p);return {read=function(_,n)return s:sub(1,n)end,close=function()end}end''')
    if M.id=='PBZHeiMoShang':
        first=rt.execute("return dofile('/fixture/Scripts/balance_plan.lua')")
        eq(first.mainSeconds,31);eq(first.exitDamage['Damage.Attack.Target.PhysicalDamage'],2)
        rt.execute("local a=dofile('/fixture/Scripts/balance_plan.lua');local b=dofile('/fixture/Scripts/balance_plan.lua');assert(a==b)")
        eq(len(reads),2)
    else:
        plan=rt.execute("local m=dofile('/fixture/Scripts/configured_plan.lua');return m.load(dofile('/fixture/Scripts/plan.lua'))")
        eq(plan.cost.factor,.5);eq(len(reads),2)
        source=(REPO/'Scripts/main.lua').read_text('utf-8-sig');eq(source.count("configured_plan.lua').load(plan)"),1)
    eq(any('/../../../../../../ProjectPBZ/Content/Paks/~mods/'+M.id+'.txt'in p for p in reads),True)
def javascript():
    result=subprocess.run(['node',str(REPO/'tests/test_mod_menu.cjs')],capture_output=True,text=True,encoding='utf-8')
    assert result.returncode==0,result.stderr
    descriptor=json.loads(result.stdout);rows=[r for r in descriptor['settings']if'key'in r]
    eq(len(rows),expected)
    text='\n'.join(r['key']+'='+('On'if r['default']is True else'Off'if r['default']is False else str(r['default']))for r in rows)
    got,_=fresh(text)
    for key,v in cfg.items():eq(got[key],v)
for name,fn in [('all_fields_default_roundtrip',defaults),('all_ranges_types_choices',ranges),('file_boundaries_and_fallback',input_boundaries),('player_units_and_inverse_switch',custom),('production_startup_once_and_derived_plan',startup),('actual_js_registration_and_defaults',javascript)]:test(name,fn)
syntax=[]
for p in(REPO/'Scripts').glob('*.lua'):lua.execute('assert(load(...))',p.read_text('utf-8-sig'));syntax.append(p.name)
print(json.dumps(dict(passed=True,mod=M.id,fields=expected,cases=len(cases),assertions=count,syntax=len(syntax),results=cases),ensure_ascii=False))
