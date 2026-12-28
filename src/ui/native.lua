-- 文本输入和外部插件保留 Nuklear 后端，坐标由自研布局决定。
local controls=require 'src.ui.controls'
local native={}
local style={window={background='#00000000',['fixed background']='#00000000',
    padding={x=0,y=0},spacing={x=0,y=0},border=0}}
function native.field(p,x,y,w,h,kind,model)
    local r=p.clip
    if not p.host then
        local name='fields-'..p.name
        Nui:stylePush(style)
        Nui:windowSetBounds(name,r.x,r.y,r.w,r.h)
        p.host=true
        p.open=Nui:windowBegin(name,r.x,r.y,r.w,r.h)
        if p.open then Nui:layoutSpaceBegin('static',r.h,10000) end
    end
    if not p.open then return 'inactive',false end
    Nui:layoutSpacePush(x-r.x,y-r.y,w,h)
    local point=controls.focusPoint
    if point and point.x>=x and point.x<x+w and point.y>=y and point.y<y+h
        and point.x>=r.x and point.x<r.x+r.w and point.y>=r.y and point.y<r.y+r.h then
        controls.focusPoint=nil
        if controls.text~=model then
            Nui:windowSetFocus('fields-'..p.name)
            Nui:editFocus()
        end
    end
    if p.focus then
        Nui:windowSetFocus('fields-'..p.name)
        Nui:editFocus()
        Nui:editSetSelection(0,p.focus)
        p.focus=nil
    end
    local state,changed=require('src.ui.textField').edit(kind,model)
    if controls.text==model then
        local scale=WINDOW.scale
        local left=(WINDOW.nowW-WINDOW.w*scale)/2+x*scale
        local top=(WINDOW.nowH-WINDOW.h*scale)/2+y*scale
        if native.active~=model or left~=native.left or top~=native.top or scale~=native.scale then
            love.keyboard.setTextInput(true,left,top,w*scale,h*scale)
            native.active,native.left,native.top,native.scale=model,left,top,scale
        end
    elseif native.active==model then native.active=nil end
    return state,changed
end
function native.finish(p)
    p.host=false
    if p.open then Nui:layoutSpaceEnd() end
    Nui:windowEnd()
    Nui:stylePop()
end
function native.plugin(name,r,cols,callback)
    Nui:windowSetBounds(name,r.x,r.y,r.w,r.h)
    if Nui:windowBegin(name,r.x,r.y,r.w,r.h,'scrollbar','background') then
        Nui:layoutRow('dynamic',32,cols)
        callback()
    end
    Nui:windowEnd()
end
return native
