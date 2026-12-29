-- 即时界面只保留最近一帧的命中区域。事件在到达时配对，按顺序交给控件。
local Context = {}
Context.__index = Context
Context.layer = {canvas=100, panel=200, toolbar=300, popup=400, menu=500, modal=700}

function Context.new()
    return setmetatable({items={}, queue={},pool={}}, Context)
end

function Context:blur()
    if self.text then self.blurTarget=self.text end
    self.text=nil
end

function Context:cancel()
    self.focusPoint=nil
    self:blur()
    self.pressed, self.focused, self.hovered = nil, nil, nil
    self.queue = {}
    if self.popup then self:close() end
end

function Context:begin(scope)
    if scope ~= self.scope then self:cancel() end
    self.scope = scope
    self.textSeen=false
    -- 按住的记录保留到释放，其余命中对象复用并解除业务闭包引用。
    for i=#self.items,1,-1 do
        local item=self.items[i]
        if item~=self.pressed then
            item.id,item.action,item.drag=nil,nil,nil
            self.pool[#self.pool+1]=item
        end
        self.items[i]=nil
    end
end

function Context:finish()
    self.focusPoint=nil
    if not self.textSeen then self.text=nil end
    self.blurTarget=nil
    -- 隐藏或已销毁的控件不得在再次出现时触发旧操作。
    for i=#self.queue,1,-1 do self.queue[i]=nil end
end

function Context:add(id,x,y,w,h,layer,action,drag)
    local item=table.remove(self.pool) or {}
    item.id,item.x,item.y,item.w,item.h=id,x,y,w,h
    item.layer,item.action,item.drag=layer or self.layer.panel,action,drag
    self.items[#self.items+1]=item
    return item
end

function Context:hit(x,y)
    local best
    for i=#self.items,1,-1 do
        local b = self.items[i]
        if (not best or b.layer > best.layer) and x>=b.x and x<b.x+b.w and y>=b.y and y<b.y+b.h then
            best=b
        end
    end
    return best
end

function Context:press(x,y)
    local b=self:hit(x,y)
    self.pressed=b
    self.focused=b and b.id
    if b and b.drag then b.drag(x,y) end
    return b~=nil
end

function Context:release(x,y,count)
    local b=self.pressed
    self.pressed=nil
    if not b then return false end
    local current=self:hit(x,y)
    if b.drag then b.drag(x,y)
    elseif current and current.id==b.id then
        if current.action then current.action(count or 1)
        else self.queue[#self.queue+1]=b.id end
    end
    return true
end

function Context:take(id)
    for i,key in ipairs(self.queue) do
        if key==id then table.remove(self.queue,i); return true end
    end
    return false
end

function Context:close()
    local p=self.popup
    self.popup=nil
    if p and p.onClose then p.onClose() end
end

return Context
