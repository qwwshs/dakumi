-- 所有弹层在根视口最后绘制，先于底层窗口接收输入。
local ctx = require 'src.ui.controls'
local layout = require 'src.ui.layout'
local overlay = {}
local pad=6

-- 网格的首项始终在行首。可见数量和滚动范围按整行计算，末行允许留空。
local function scrollGrid(p,rows,selected)
    local cols=p.columns
    local first=math.floor((p.first-1)/cols)+1+rows
    first=layout.visible(first,math.ceil(#p.items/cols),p.visible/cols,
        selected and math.ceil(selected/cols))
    p.first=1+(first-1)*cols
end

function overlay.show(p)
    ctx:close()
    ctx.pressed=nil
    p.first=1
    p.row=p.row or 30
    ctx.popup=p
    overlay.place(p)
    if p.columns then scrollGrid(p,0,p.selected) end
end

function overlay.place(p)
    local bounds = p.fixed or layout.popup(p.anchor,p.width or p.anchor.w,
        math.ceil(#p.items/(p.columns or 1))*p.row+2*pad,WINDOW.w,WINDOW.h)
    p.bounds=bounds
    p.visible=math.max(1,math.floor((bounds.h-2*pad)/p.row))
    if p.columns then
        local height=math.min(bounds.h,p.visible*p.row+2*pad)
        if bounds.up then bounds.y=bounds.y+bounds.h-height end
        bounds.h=height
        p.visible=p.visible*p.columns
        p.columnWidth=(bounds.w-2*pad)/p.columns
        scrollGrid(p,0)
    else
        p.first=math.max(1,math.min(p.first,#p.items-p.visible+1))
    end
    p.seen=true
end

function overlay.cell(p,i)
    local b,gap,n=p.bounds,p.gap or 0,i-p.first
    return b.x+pad+(n%p.columns)*p.columnWidth+gap/2,
        b.y+pad+math.floor(n/p.columns)*p.row+gap/2,p.columnWidth-gap,p.row-gap
end

local function indexAt(p,x,y)
    local b=p.bounds
    if x<b.x or x>=b.x+b.w or y<b.y or y>=b.y+b.h then return end
    local top=y-b.y-pad
    if p.columns then
        local col=math.floor((x-b.x-pad)/p.columnWidth)
        local i=p.first+math.floor(top/p.row)*p.columns+col
        if col>=0 and col<p.columns and i>=p.first and i<p.first+p.visible and i<=#p.items then
            local left,y0,w,h=overlay.cell(p,i)
            if x>=left and x<left+w and y>=y0 and y<y0+h then return i end
        end
    elseif p.fixed then
        for i,item in ipairs(p.items) do
            if top>=item.top and top<item.top+p.row then return i end
        end
    elseif top>=0 and top<p.visible*p.row then
        local i=p.first+math.floor(top/p.row)
        if i<=#p.items then return i end
    end
    return false
end

-- 保留父菜单作为宿主，子菜单靠右展开；空间不足时翻到左侧。
local function deepest(p)
    while p and p.child do p=p.child end
    return p
end

local function activate(p,i)
    if not i or (p.disabled and p.disabled(i)) then return end
    local child=p.children and p.children[i]
    if child then
        local b=p.bounds
        local w=math.min(child.width or b.w,WINDOW.w)
        local h=math.min(#child.items*(child.row or p.row)+2*pad,WINDOW.h)
        local x=b.x+b.w
        if x+w>WINDOW.w then x=math.max(0,b.x-w) end
        local y=math.min(b.y+(i-p.first)*p.row,WINDOW.h-h)
        p.cursor=i
        child.row=child.row or p.row
        child.first,child.cursor,child.child,child.down=1,nil,nil,nil
        child.parent=p
        child.bounds={x=x,y=y,w=w,h=h}
        child.visible=math.max(1,math.floor((h-2*pad)/child.row))
        p.child=child
    else
        if not p.multi then ctx:close() end
        p.choose(i)
    end
end

function overlay.press(x,y,button)
    local root=ctx.popup
    if not root then return false end
    local p=deepest(root)
    while p.parent and indexAt(p,x,y)==nil do
        p=p.parent
        p.child=nil
    end
    local i=indexAt(p,x,y)
    if i==nil or button~=1 then
        if root.menu and y>=0 and y<root.anchor.h and x>=0 and x<root.menu and button==1 then return false end
        ctx:close()
        if root.fixed and button==2 then return false end
    else
        p.down=i
    end
    return true
end

function overlay.release(x,y)
    local p=deepest(ctx.popup)
    if not p then return end
    local i=p.down
    p.down=nil
    if i and i==indexAt(p,x,y) then activate(p,i) end
end

function overlay.wheel(dy)
    local p=deepest(ctx.popup)
    if not p then return false end
    if p.columns and dy~=0 then
        scrollGrid(p,dy>0 and -1 or 1)
        p.cursor,p.down=nil,nil
    elseif dy~=0 then
        p.first=p.first+(dy>0 and -1 or 1)*3
        p.first=math.max(1,math.min(p.first,#p.items-p.visible+1))
        p.cursor=nil
    end
    return true
end

function overlay.key(key)
    local p=deepest(ctx.popup)
    if not p then return false end
    if p.parent and (key=='escape' or key=='left') then
        p.parent.child=nil
        return true
    end
    if key=='escape' then ctx:close(); return true end
    if p.fixed then return false end
    if p.columns and (key=='down' or key=='up' or key=='left' or key=='right') then
        local step=({down=p.columns,up=-p.columns,left=-1,right=1})[key]
        local last=math.min(#p.items,p.first+p.visible-1)
        local cursor=p.cursor or p.selected
        if cursor and cursor>=p.first and cursor<=last then
            p.cursor=math.max(1,math.min(#p.items,cursor+step))
        else
            p.cursor=step<0 and last or p.first
        end
        scrollGrid(p,0,p.cursor)
    elseif key=='down' or key=='up' then
        p.cursor=math.max(1,math.min(#p.items,(p.cursor or (key=='up' and #p.items+1 or 0))+(key=='up' and -1 or 1)))
        p.first=math.max(1,math.min(p.cursor,math.max(p.first,p.cursor-p.visible+1)))
    elseif key=='right' and p.children and p.children[p.cursor] then
        activate(p,p.cursor)
    elseif key=='return' or key=='kpenter' then
        activate(p,p.cursor)
    end
    return true
end

local function drawPanel(p)
    local draw=require 'src.objects.workspace'
    local c,b=draw.colors,p.bounds
    love.graphics.push('all')
    draw.box(c.edge,b.x,b.y,b.w,b.h,8)
    draw.box(c.panel,b.x+1,b.y+1,b.w-2,b.h-2,7)
    draw.clip(b.x+1,b.y+1,b.w-2,b.h-2)
    local hover=indexAt(p,mouse.x,mouse.y)
    for i=p.first,p.fixed and #p.items or math.min(#p.items,p.first+p.visible-1) do
        if p.columns then
            if hover==i then mouse.cursor='hand' end
            p.drawItem(i,hover==i or p.cursor==i,overlay.cell(p,i))
            goto continue
        end
        local item=p.items[i]
        local y=b.y+pad+(p.fixed and item.top or (i-p.first)*p.row)
        local label,key=p.label(i)
        if p.children and p.children[i] then key='>' end
        local disabled=p.disabled and p.disabled(i)
        local checked=p.checked and p.checked(i)
        if p.fixed and item.divider then draw.box(c.edge,b.x+12,y-5,b.w-24,1) end
        if hover==i and not disabled then mouse.cursor='hand' end
        if (hover==i or p.cursor==i or checked) and not disabled then
            draw.box(hover==i and c.hover or c.selected,b.x+4,y,b.w-8,p.row,4)
        end
        local right=key and math.min(132,FONT.normal:getWidth(key)+10) or 0
        local left=p.checked and 34 or 14
        -- 开关与菜单项共用整行点击区域，nil 表示普通命令。
        local on=p.switchValue and p.switchValue(i)
        if on~=nil then
            local x,cy=b.x+14,y+p.row/2
            love.graphics.setColor(on and c.primary or c.dim)
            love.graphics.rectangle('fill',x,cy-8,30,16,8,8,12)
            love.graphics.setColor(on and c.ink or c.panel)
            love.graphics.circle('fill',x+(on and 22 or 8),cy,6)
            left=52
        end
        if checked then draw.icon('check',b.x+18,y+p.row/2,c.accent,14) end
        draw.text(label,b.x+left,y+p.row/2,disabled and c.dim or c.text,FONT.normal,b.w-left-right-14)
        if key then draw.text(key,b.x+b.w-right-14,y+p.row/2,c.muted,FONT.normal,right,'right') end
        ::continue::
    end
    if not p.fixed and #p.items>p.visible then
        local cols=p.columns or 1
        local scale=(b.h-2*pad)/(math.ceil(#p.items/cols)*cols)
        draw.box(c.dim,b.x+b.w-5,b.y+pad+scale*(p.first-1),3,scale*p.visible,1)
    end
    love.graphics.pop()
end
function overlay.draw()
    local p=ctx.popup
    while p do
        drawPanel(p)
        p=p.child
    end
end
return overlay
