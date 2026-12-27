-- 自研控件共用布局、裁剪与事件上下文。无活动面板时保留插件兼容调用。
local S=require 'src.ui.surface'
local ctx=require 'src.ui.controls'
local widgets={}
local scope,clip,layer
function widgets.begin(name,bounds,z)
    scope,clip,layer=name,bounds,z or ctx.layer.panel
end
function widgets.finish()
    scope,clip,layer=nil,nil,nil
end

function widgets.bounds()
    if S.current then return S.bounds() end
    return Nui:widgetBounds()
end

local function register(id,drag)
    local p=S.current
    local scope,clip,layer=scope,clip,layer
    if p then scope,clip,layer=p.name,p.clip,p.layer end
    if not scope then return end
    local x,y,w,h=widgets.bounds()
    local left,top=x,y
    if clip then
        local right,bottom=math.min(x+w,clip.x+clip.w),math.min(y+h,clip.y+clip.h)
        x,y=math.max(x,clip.x),math.max(y,clip.y)
        w,h=right-x,bottom-y
    end
    if w<=0 or h<=0 then return end
    local key=scope..':'..tostring(id)..':'..left..':'..top
    ctx:add(key,x,y,w,h,layer,nil,drag)
    if not ctx.popup and mouse.x>=x and mouse.x<x+w and mouse.y>=y and mouse.y<y+h then
        mouse.cursor=drag and 'sizewe' or 'hand'
    end
    return key
end

function widgets.button(label,id,style)
    local key=register(id or label)
    local down=key and ctx.pressed and ctx.pressed.id==key
    if S.current then
        local x,y,w,h,visible=S.next()
        if visible then
            local draw=require 'src.objects.workspace'
            local hot=S.current.hot
            local fg=draw.colors.text
            if type(style)=='table' then
                S.fill(x,y,w,h,style[down and 3 or hot and 2 or 1])
            else
                S.emit(draw.control,x,y,w,h,nil,nil,style,hot,down)
                if style=='primary' then fg=draw.colors.ink end
            end
            if label~='' then S.emit(draw.text,label,x+4,y+h/2,fg,S.current.font,w-8,'center') end
        end
        return key and ctx:take(key) or false
    end
    if down then
        local draw=require 'src.objects.workspace'
        local color=draw.hex(draw.colors.controlDown)
        Nui:stylePush({button={normal=color,hover=color}})
    end
    local clicked=Nui:button(label)
    if down then Nui:stylePop() end
    if key then return ctx:take(key) end
    return clicked
end

function widgets.checkbox(label,state,id)
    if not S.current and not scope then return Nui:checkbox(label,state) end
    local key=register(id or state)
    local changed=key and ctx:take(key)
    local value=state
    if type(state)=='table' then value=state.value end
    if changed then value=not value end
    if S.current then
        local x,y,w,h,visible=S.next()
        if visible then
            local draw=require 'src.objects.workspace'
            local c=draw.colors
            local size=math.min(16,h-4)
            local top=y+(h-size)/2
            S.emit(draw.box,value and c.primary or S.current.hot and c.text or c.dim,x,top,size,size,3)
            if value then S.emit(draw.icon,'check',x+size/2,y+h/2,c.ink,size-2)
            else S.emit(draw.box,c.field,x+2,top+2,size-4,size-4,2) end
            if label~='' then S.emit(draw.text,label,x+size+6,y+h/2,c.text,S.current.font,w-size-6) end
        end
    else Nui:checkbox(label,value) end
    if type(state)=='table' then state.value=value; return changed end
    return value
end

local values=setmetatable({},{__mode='k'})
function widgets.slider(low,state,high,step)
    if not S.current and not scope then return Nui:slider(low,state,high,step) end
    local x,_,w=widgets.bounds()
    register(state,function(px)
        local t=math.max(0,math.min(1,(px-x-8)/math.max(1,w-16)))
        values[state]=math.min(high,low+math.floor(t*(high-low)/step+0.5)*step)
    end)
    local value=values[state]
    values[state]=nil
    local changed=value~=nil and state.value~=value
    if changed then state.value=value end
    if S.current then
        local left,y,width,h,visible=S.next()
        if visible then
            local draw=require 'src.objects.workspace'
            local c=draw.colors
            local t=math.max(0,math.min(1,(state.value-low)/math.max(1,high-low)))
            local size=(width-16)*t
            S.emit(draw.box,c.edge,left+8,y+h/2-2,width-16,4,2)
            S.emit(draw.box,c.accent,left+8,y+h/2-2,size,4,2)
            S.emit(draw.box,S.current.hot and c.bright or c.accent,left+size,y+h/2-8,16,16,8)
        end
    else Nui:slider(low,state.value,high,step) end
    return changed
end
local function image(img,x,y,scale)
    love.graphics.setColor(1,1,1,1)
    love.graphics.draw(img,x,y,0,scale,scale)
end
function widgets.image(img,pad)
    local x,y,w,h=S.bounds()
    local clicked=widgets.button('',img)
    local iw,ih=img:getDimensions()
    local scale=(math.min(w,h)-2*(pad or 5))/math.max(iw,ih)
    if scale>0 then S.emit(image,img,x+(w-iw*scale)/2,y+(h-ih*scale)/2,scale) end
    return clicked
end
return widgets
