-- Bounded maintenance. A failed lookup is retried; a confirmed missing identity retires.
local M={}
function M.prune(ledger,cursor,resolve,budget,retire)
    if cursor and ledger[cursor]==nil then cursor=nil end
    for _=1,budget or 8 do
        local key,record=next(ledger,cursor)
        if not key then return nil end
        local ok,object=pcall(resolve,record)
        if ok and not object then
            ledger[key]=nil
            if retire then retire(key)end
        else cursor=key end
    end
    return cursor
end
return M
