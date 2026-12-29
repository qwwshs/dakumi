-- 下拉框由宿主布局定位，列表脱离滚动容器绘制。选择结果在所属控件更新时提交。
local widgets=require 'src.ui.widgets'
local ctx = require 'src.ui.controls'
local overlay = require 'src.ui.overlay'
local selectBox = {}
local pending = setmetatable({}, {__mode='k'})

-- 普通列表和预览网格共用按钮与锚点，弹层内容可在点击时再构造。
function selectBox.button(id,title)
    local x,y,w,h=widgets.bounds()
    local p=ctx.popup
    local active=p and p.id==id
    local draw=require 'src.objects.workspace'
    local caption=draw.fit(FONT.normal,tostring(title or ''),math.max(1,w-36))
    local clicked=widgets.button(caption..(active and '  ▲' or '  ▼'),id)
    if active then
        p.anchor.x,p.anchor.y,p.anchor.w,p.anchor.h=x,y,w,h
        return nil,p
    elseif clicked then
        return {x=x,y=y,w=w,h=h}
    end
end

function selectBox.field(id,title,items,checked,choose,multi,popupWidth)
    local anchor,p=selectBox.button(id,title)
    if p then
        p.items,p.checked,p.choose,p.width=items,checked,choose,popupWidth
        overlay.place(p)
    elseif anchor and #items>0 then
        overlay.show({id=id,width=popupWidth,anchor=anchor,items=items,checked=checked,choose=choose,multi=multi,
            label=function(i) return ctx.popup.items[i] end})
        return true
    end
    return p~=nil
end

function selectBox.value(state,items)
    local picked=pending[state]
    pending[state]=nil
    local changed=picked and items[picked]~=nil and picked~=state.value
    if changed then state.value=picked end
    selectBox.field(state,items[state.value],items,function(i) return state.value==i end,
        function(i) pending[state]=i end)
    return changed or false
end
return selectBox
