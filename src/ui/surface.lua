-- 布局、绘制和命中共用根视口逻辑坐标。绘制命令留到当前场景完成后执行。
local ctx=require 'src.ui.controls'
local S={scroll={},panels={},commands={},count=0}
local stack,hexes={},{}
function S.color(v)
    if type(v)~='string' then return v end
    if not hexes[v] then
        hexes[v]={tonumber(v:sub(2,3),16)/255,tonumber(v:sub(4,5),16)/255,
            tonumber(v:sub(6,7),16)/255,(tonumber(v:sub(8,9),16) or 255)/255}
    end
    return hexes[v]
end
function S.reset()
    S.count=0
    S.modalStart,S.modalEnd=nil,nil
    for i=#S.panels,1,-1 do S.panels[i]=nil end
end
function S.emit(fn,...)
    S.count=S.count+1
    local cmd=S.commands[S.count] or {}
    S.commands[S.count]=cmd
    cmd.fn,cmd.clip=fn,S.current and S.current.clip
    local n=select('#',...)
    for i=1,n do cmd[i]=select(i,...) end
    for i=n+1,cmd.n or 0 do cmd[i]=nil end
    cmd.n=n
end
function S.render(modal)
    if modal and not S.modalStart then return end
    local draw=require 'src.objects.workspace'
    local g=love.graphics
    g.push('all')
    local sx,sy,sw,sh=g.getScissor()
    local last
    local first=modal and S.modalStart or 1
    local lastIndex=modal and S.modalEnd or S.count
    for i=first,lastIndex do
        if not modal and S.modalStart and i>=S.modalStart and i<=S.modalEnd then goto skip end
        local cmd=S.commands[i]
        if last~=cmd.clip then
            if sx then g.setScissor(sx,sy,sw,sh) else g.setScissor() end
            last=cmd.clip
            if last then draw.clip(last.x,last.y,last.w,last.h) end
        end
        cmd.fn(unpack(cmd,1,cmd.n))
        ::skip::
    end
    for i=#S.commands,S.count+1,-1 do S.commands[i]=nil end
    g.pop()
end
function S.begin(name,r,o)
    o=o or {}
    if S.current then
        -- 嵌套列表有独立的输入宿主。Nuklear 同一时刻只能有一个活动窗口。
        if S.current.host then require('src.ui.native').finish(S.current) end
        stack[#stack+1]=S.current
    end
    local px,py=o.px or 0,o.py or 0
    local offset=o.scroll and S.scroll[name] or 0
    local p={name=name,x=r.x+px,y=r.y+py-offset,w=r.w-2*px-(o.scroll and 12 or 0),
        gap=o.gap or 6,dx=o.dx or 8,offset=offset,scroll=o.scroll,step=o.step or 36,
        clip=r,layer=o.layer or ctx.layer.panel,py=py,font=o.font or FONT.normal}
    S.current=p
    S.panels[#S.panels+1]=p
    local draw=require 'src.objects.workspace'
    if o.border then
        S.emit(o.fill and draw.box or draw.outline,S.color(o.border),r.x,r.y,r.w,r.h,0)
    end
    local d=o.border and 1 or 0
    if o.fill then S.emit(draw.box,S.color(o.fill),r.x+d,r.y+d,r.w-d*2,r.h-d*2) end
    return p
end
function S.row(h,cols)
    local p=S.current
    if p.col and p.col>1 then p.y=p.y+p.h+p.gap end
    p.h,p.cols,p.col=h,cols,1
    p.n=type(cols)=='number' and cols or #cols
    p.available=p.w-(p.n-1)*p.dx
    p.left=p.x
end
function S.at(x,y,w,h)
    local p=S.current
    p.explicit={p.clip.x+x,p.clip.y+y,w,h}
end
function S.bounds()
    local p=S.current
    if p.explicit then return unpack(p.explicit) end
    local ratio=type(p.cols)=='table' and p.cols[p.col] or 1/p.n
    return p.left,p.y,math.max(1,p.available*ratio),p.h
end
function S.next()
    local p=S.current
    local x,y,w,h=S.bounds()
    if p.explicit then p.explicit=nil
    elseif p.col==p.n then
        p.y,p.col,p.left=p.y+p.h+p.gap,1,p.x
    else p.col,p.left=p.col+1,x+w+p.dx end
    local r=p.clip
    p.hot=mouse.x>=x and mouse.x<x+w and mouse.y>=y and mouse.y<y+h and
        mouse.x>=r.x and mouse.x<r.x+r.w and mouse.y>=r.y and mouse.y<r.y+r.h and not ctx.popup
    return x,y,w,h,y+h>r.y and y<r.y+r.h and x+w>r.x and x<r.x+r.w
end
function S.remaining()
    local p=S.current
    return math.max(1,p.clip.y+p.clip.h-p.py-p.y)
end
function S.label(value,align,fg)
    if value==S then value,align=align,nil end
    local x,y,w,h,visible=S.next()
    if visible and value~='' then
        local draw=require 'src.objects.workspace'
        S.emit(draw.text,value,x,y+h/2,S.color(fg) or draw.colors.text,S.current.font,w,align=='centered' and 'center' or align)
    end
end
function S.fill(x,y,w,h,fg)
    S.emit(require('src.objects.workspace').box,S.color(fg),x,y,w,h)
end
local function primitive(kind,fg,...)
    love.graphics.setColor(fg)
    love.graphics[kind](...)
end
function S:line(...) S.emit(primitive,'line',{love.graphics.getColor()},...) end
function S:polygon(...) S.emit(primitive,'polygon',{love.graphics.getColor()},...) end
function S:text(label,x,y,w,h)
    local draw=require 'src.objects.workspace'
    S.emit(draw.text,label,x,y+h/2,draw.colors.text,S.current.font,w)
end
function S:layoutRow(_,h,cols) S.row(h,cols) end
function S:widgetBounds() return S.bounds() end
function S.finish()
    local p=S.current
    if p.host then require('src.ui.native').finish(p) end
    if p.scroll then
        local r=p.clip
        local bottom=p.y+(p.col and p.col>1 and p.h+p.gap or 0)
        p.limit=math.max(0,bottom+p.offset+p.py-r.y-r.h)
        S.scroll[p.name]=math.min(S.scroll[p.name] or 0,p.limit)
        if p.limit>0 then
            local draw=require 'src.objects.workspace'
            local h=math.min(r.h,math.max(26,r.h*r.h/(r.h+p.limit)))
            local y=r.y+(r.h-h)*S.scroll[p.name]/p.limit
            S.emit(draw.box,draw.colors.dim,r.x+r.w-8,y,6,h,3)
            local item=ctx:add('scroll:'..p.name,r.x+r.w-12,r.y,12,r.h,p.layer+1)
            local grab
            item.drag=function(_,my)
                grab=grab or (my>=y and my<y+h and my-y or h/2)
                S.scroll[p.name]=math.max(0,math.min(p.limit,(my-r.y-grab)*p.limit/math.max(1,r.h-h)))
            end
        end
    end
    S.current=table.remove(stack)
end
function S.wheel(x,y,dy)
    for i=#S.panels,1,-1 do
        local p=S.panels[i]
        local r=p.clip
        if p.scroll and x>=r.x and x<r.x+r.w and y>=r.y and y<r.y+r.h then
            S.scroll[p.name]=math.min(p.limit,math.max(0,(S.scroll[p.name] or 0)-dy*p.step))
            return true
        end
    end
end
return S
