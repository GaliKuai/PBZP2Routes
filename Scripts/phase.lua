-- Select the tail only after ordinary BBB actually activates; no BB repeat counter.
local M={}
function M.new()
    local self={seen={},tail=false}
    function self:reset()self.seen={};self.tail=false end
    function self:step(rows)
        local seen={};local reset=false;local bbb=false
        for _,r in ipairs(rows)do
            local old=self.seen[r.key]
            local changed=old and r.count and old.count and r.count>old.count
            local entered=r.active and(not old or not old.active)
            if changed or entered then
                if r.id=='BBB'then bbb=true
                elseif r.id=='P2_Buff'or r.id=='SWT_P2'or r.id=='P2_BB'or r.id=='B'or r.id=='P2_AB'then reset=true end
            end
            seen[r.key]={count=r.count,active=r.active}
        end
        self.seen=seen
        if reset then self.tail=false end
        if bbb then self.tail=true end
        return self.tail and 'tail'or 'entry'
    end
    return self
end
return M
