-- 所有弹层在根视口最后绘制，先于底层窗口接收输入。
local ctx = require 'src.ui.controls'
local layout = require 'src.ui.layout'
local overlay = {}
local pad=6

function overlay.show(p)
    ctx:close()
    ctx.pressed=nil
    p.first=1
    p.row=p.row or 30
    ctx.popup=p
    overlay.place(p)
end

function overlay.place(p)
    local bounds = p.fixed or layout.popup(p.anchor,p.width or p.anchor.w,
        #p.items*p.row+2*pad,WINDOW.w,WINDOW.h)
    p.bounds=bounds
    p.visible=math.max(1,math.floor((bounds.h-2*pad)/p.row))
    p.first=math.max(1,math.min(p.first,#p.items-p.visible+1))
    p.seen=true
end

local function indexAt(p,x,y)
    local b=p.bounds
    if x<b.x or x>=b.x+b.w or y<b.y or y>=b.y+b.h then return end
    local top=y-b.y-pad
    if p.fixed then
        for i,item in ipairs(p.items) do
            if top>=item.top and top<item.top+p.row then return i end
        end
    elseif top>=0 and top<p.visible*p.row then
        local i=p.first+math.floor(top/p.row)
        if i<=#p.items then return i end
    end
    return false
end

function overlay.press(x,y,button)
    local p=ctx.popup
    if not p then return false end
    local i=indexAt(p,x,y)
    if i==nil or button~=1 then
        if p.menu and y<p.anchor.h and x>=0 and x<p.menu and button==1 then return false end
        ctx:close()
        -- 标题之间可直接切换，右键菜单允许重新定位。
        if p.fixed and button==2 then return false end
    else
        p.down=i
    end
    return true
end

function overlay.release(x,y)
    local p=ctx.popup
    if not p then return end
    local i=p.down
    p.down=nil
    if i and i==indexAt(p,x,y) and not (p.disabled and p.disabled(i)) then
        if not p.multi then ctx:close() end
        p.choose(i)
    end
end

function overlay.wheel(dy)
    local p=ctx.popup
    if not p then return false end
    if dy~=0 then
        p.first=p.first+(dy>0 and -1 or 1)*3
        overlay.place(p)
    end
    return true
end

function overlay.key(key)
    local p=ctx.popup
    if not p then return false end
    if key=='escape' then ctx:close(); return true end
    if p.fixed then return false end
    if key=='down' or key=='up' then
        p.cursor=math.max(1,math.min(#p.items,(p.cursor or (key=='up' and #p.items+1 or 0))+(key=='up' and -1 or 1)))
        p.first=math.max(1,math.min(p.cursor,math.max(p.first,p.cursor-p.visible+1)))
    elseif (key=='return' or key=='kpenter') and p.cursor then
        if not (p.disabled and p.disabled(p.cursor)) then
            if not p.multi then ctx:close() end
            p.choose(p.cursor)
        end
    end
    return true
end

function overlay.draw()
    local p=ctx.popup
    if not p then return end
    local draw=require 'src.objects.workspace'
    local c,b=draw.colors,p.bounds
    love.graphics.push('all')
    draw.box(c.edge,b.x,b.y,b.w,b.h,8)
    draw.box(c.panel,b.x+1,b.y+1,b.w-2,b.h-2,7)
    draw.clip(b.x+1,b.y+1,b.w-2,b.h-2)
    local hover=indexAt(p,mouse.x,mouse.y)
    for i=p.first,p.fixed and #p.items or math.min(#p.items,p.first+p.visible-1) do
        local item=p.items[i]
        local y=b.y+pad+(p.fixed and item.top or (i-p.first)*p.row)
        local label,key=p.label(i)
        local disabled=p.disabled and p.disabled(i)
        local checked=p.checked and p.checked(i)
        if p.fixed and item.divider then draw.box(c.edge,b.x+12,y-5,b.w-24,1) end
        if hover==i and not disabled then mouse.cursor='hand' end
        if (hover==i or p.cursor==i or checked) and not disabled then
            draw.box(hover==i and c.hover or c.selected,b.x+4,y,b.w-8,p.row,4)
        end
        local right=key and math.min(132,FONT.normal:getWidth(key)+10) or 0
        local left=p.checked and 34 or 14
        if checked then draw.icon('check',b.x+18,y+p.row/2,c.accent,14) end
        draw.text(label,b.x+left,y+p.row/2,disabled and c.dim or c.text,FONT.normal,b.w-left-right-14)
        if key then draw.text(key,b.x+b.w-right-14,y+p.row/2,c.muted,FONT.normal,right,'right') end
    end
    if not p.fixed and #p.items>p.visible then
        local scale=(b.h-2*pad)/#p.items
        draw.box(c.dim,b.x+b.w-5,b.y+pad+scale*(p.first-1),3,scale*p.visible,1)
    end
    love.graphics.pop()
end
return overlay
