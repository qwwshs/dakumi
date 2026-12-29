-- 兼容现有 Nuklear 窗口排版。控件绘制沿用宿主，命中和点击由统一上下文配对。
local ctx=require 'src.ui.controls'
local widgets={}
local scope,clip,layer
function widgets.begin(name,bounds,z)
    scope,clip,layer=name,bounds,z or ctx.layer.panel
end
function widgets.finish()
    scope,clip,layer=nil,nil,nil
end

local function register(id,drag)
    if not scope then return end
    local x,y,w,h=Nui:widgetBounds()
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

function widgets.button(label,id)
    local key=register(id or label)
    local down=key and ctx.pressed and ctx.pressed.id==key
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
    if not scope then return Nui:checkbox(label,state) end
    local key=register(id or state)
    local changed=key and ctx:take(key)
    local value=state
    if type(state)=='table' then value=state.value end
    if changed then value=not value end
    Nui:checkbox(label,value)
    if type(state)=='table' then state.value=value; return changed end
    return value
end

local values=setmetatable({},{__mode='k'})
function widgets.slider(low,state,high,step)
    if not scope then return Nui:slider(low,state,high,step) end
    local x,_,w=Nui:widgetBounds()
    register(state,function(px)
        local t=math.max(0,math.min(1,(px-x-8)/math.max(1,w-16)))
        values[state]=math.min(high,low+math.floor(t*(high-low)/step+0.5)*step)
    end)
    local value=values[state]
    values[state]=nil
    local changed=value~=nil and state.value~=value
    if changed then state.value=value end
    Nui:slider(low,state.value,high,step)
    return changed
end
return widgets
