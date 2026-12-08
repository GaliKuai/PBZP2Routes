-- Startup-only, bounded JSON configuration. No game hooks, writes or polling.
-- Numeric entries are {default,min,max}; switch entries are {default,'boolean'}.
local M={}
M.schema={
    costFactor={.8,0,3},
    retreatRootScale={1.2,0,3},retreatDistance={180,0,3000},
    retreatStart={.32,0,1},retreatDuration={.58,.01,1.5},
    bbFocusRadius={1500,0,10000},bbMaxSnapDistance={800,0,10000},
    bbSnapFocusRadius={1500,0,10000},bbSnapMaxRadius={1500,0,10000},
    bbSnapStart={.18,0,1},bbSnapDuration={.42,.01,1.5},
    bbWarpStart={.182,0,1},bbWarpDuration={.418,.01,1.5},
}
local MAX_BYTES=65536
-- Parse JSON as data only. Objects, arrays and wrong-typed values are parsed so
-- one bad setting can fall back without discarding other valid settings.
local function decode(text)
    local i,n=1,#text
    local function fail()error('invalid JSON near byte '..i,0)end
    local function ws()while i<=n and text:sub(i,i):match('[ \t\r\n]')do i=i+1 end end
    local function stringValue()
        if text:sub(i,i)~='"'then fail()end;i=i+1
        local out={}
        while i<=n do
            local c=text:sub(i,i);i=i+1
            if c=='"'then return table.concat(out)end
            if c=='\\'then
                local e=text:sub(i,i);i=i+1
                local escapes={['"']='"',['\\']='\\',['/']='/',b='\b',f='\f',n='\n',r='\r',t='\t'}
                if escapes[e]then c=escapes[e]
                elseif e=='u'then
                    local function hex()
                        local h=text:sub(i,i+3);if #h~=4 or not h:match('^%x%x%x%x$')then fail()end
                        i=i+4;return tonumber(h,16)
                    end
                    local code=hex()
                    if code>=0xD800 and code<=0xDBFF then
                        if text:sub(i,i+1)~='\\u'then fail()end;i=i+2
                        local low=hex();if low<0xDC00 or low>0xDFFF then fail()end
                        code=0x10000+(code-0xD800)*0x400+low-0xDC00
                    elseif code>=0xDC00 and code<=0xDFFF then fail()end
                    c=utf8.char(code)
                else fail()end
            elseif c:byte()<32 then fail()end
            out[#out+1]=c
        end
        fail()
    end
    local value
    value=function(depth)
        if depth>16 then fail()end;ws();local c=text:sub(i,i)
        if c=='{'or c=='['then
            local object=c=='{';local close=object and'}'or']';i=i+1;ws()
            local result,seen={},{}
            if text:sub(i,i)==close then i=i+1;return result,object and'object'or'array'end
            while true do
                local key=#result+1
                if object then ws();key=stringValue();ws();if seen[key]or text:sub(i,i)~=':'then fail()end;seen[key]=true;i=i+1 end
                local v,kind=value(depth+1)
                -- Preserve null as a non-number sentinel for field validation.
                result[key]=kind=='null'and{}or v
                ws();local separator=text:sub(i,i);i=i+1
                if separator==close then break end
                if separator~=','then fail()end
            end
            return result,object and'object'or'array'
        end
        if c=='"'then return stringValue(),'string'end
        for literal,v in pairs({['true']=true,['false']=false,['null']='null'})do
            if text:sub(i,i+#literal-1)==literal then i=i+#literal;return v,literal=='null'and'null'or'boolean'end
        end
        local start=i
        if c=='-'then i=i+1 end
        if text:sub(i,i)=='0'then i=i+1
        elseif text:sub(i,i):match('[1-9]')then repeat i=i+1 until not text:sub(i,i):match('%d')
        else fail()end
        if text:sub(i,i)=='.'then
            i=i+1;if not text:sub(i,i):match('%d')then fail()end
            repeat i=i+1 until not text:sub(i,i):match('%d')
        end
        if text:sub(i,i):match('[eE]')then
            i=i+1;if text:sub(i,i):match('[+-]')then i=i+1 end
            if not text:sub(i,i):match('%d')then fail()end
            repeat i=i+1 until not text:sub(i,i):match('%d')
        end
        local number=tonumber(text:sub(start,i-1));if not number then fail()end
        return number,'number'
    end
    if text:sub(1,3)=='\239\187\191'then i=4 end
    local root,kind=value(0);ws();if i<=n then fail()end
    if kind~='object'then error('config root must be a JSON object',0)end
    return root
end
local function read(path)
    local f=io.open(path,'rb');if not f then return end
    local ok,data=pcall(function()return f:read(MAX_BYTES+1)end);f:close()
    if not ok then error('config file read failed',0)end
    return data
end
M.readText=read -- bounded, read-only text input shared with Mod Menu
function M.load(path,reader,log)
    log=log or function(message)print('[PBZP2Routes] CONFIG '..message..'\n')end
    local settings={};for key,r in pairs(M.schema)do settings[key]=r[1]end
    local ok,data=pcall(reader or read,path)
    if not ok or data==nil then log('unavailable; defaults used: '..path);return settings end
    if type(data)~='string'or #data>MAX_BYTES then log('file exceeds 64 KiB or is unreadable; defaults used');return settings end
    local parsed,values=pcall(decode,data)
    if not parsed then log(tostring(values)..'; defaults used');return settings end
    local accepted,rejected,unknown=0,0,0
    for key,r in pairs(M.schema)do
        local v=values[key]
        if v~=nil then
            if r[2]=='boolean'then
                if type(v)=='boolean'then
                    settings[key]=v;accepted=accepted+1
                else
                    rejected=rejected+1
                    log(key..' must be true or false; default '..tostring(r[1])..' used')
                end
            elseif type(v)=='number'and v==v and math.abs(v)<math.huge and v>=r[2]and v<=r[3]then
                settings[key]=v;accepted=accepted+1
            else
                rejected=rejected+1
                log(key..' must be a finite number in ['..r[2]..', '..r[3]..']; default '..r[1]..' used')
            end
        end
    end
    for key in pairs(values)do if not M.schema[key]then unknown=unknown+1 end end
    if unknown>0 then log(unknown..' unknown setting(s) ignored; see config guide')end
    log('loaded once: '..path..'; accepted='..accepted..' rejected='..rejected..'; changes require game restart')
    return settings
end
return M
