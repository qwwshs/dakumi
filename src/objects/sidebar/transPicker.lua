--[[
    模块名: transPicker
    描述: 事件过渡下拉框和大图。选项只更新侧栏字段，由事件页统一提交。
    依赖: 自研弹层、谱面自定义过渡库及受限脚本执行器。
]]
local S = require 'src.ui.surface'
local ctx = require 'src.ui.controls'
local overlay = require 'src.ui.overlay'
local selectBox = require 'src.ui.select'
local draw = require 'src.objects.workspace'
local Chart = require 'src.services.chartService'
local Custom = require 'src.utils.customTransition'
local easings = require 'src.utils.easings'
local layout = require('config.layouts.sidebar').event.trans
local presets = require('src.utils.event').bezier
local Picker = {presets = #presets>0 and presets or {{0,0,1,1}}}
local STEPS = 96 -- 含两端点，共 97 个采样点。
local directions = {'linear', 'in', 'out', 'in_out'}
-- 按界面顺序排列，第二列是该组缓入函数在谱面中的编号。
local families = {
    {'Sine',14}, {'Quad',2}, {'Cubic',5}, {'Quart',8}, {'Quint',11},
    {'Expo',17}, {'Circ',20}, {'Back',23}, {'Bounce',26},
}
local cache = {}

function Picker.reset()
    if ctx.popup and ctx.popup.id == Picker then ctx:close() end
    cache = {}
end

-- 缓动按编号、贝塞尔按坐标、自定义按源码缓存。只对可见项采样。
local function samples(kind, value)
    local key = value
    if kind == 'custom' then
        key = Chart:getCustomTrans(value)
        if not key then return samples('easings', 1) end
    elseif kind == 'bezier' then
        key = table.concat(value, ',')
    end
    local bucket = cache[kind] or {}
    cache[kind] = bucket
    if bucket[key] then return bucket[key] end
    local ys = {}
    if kind == 'custom' then
        ys = Custom.sample(key, STEPS)
        if not ys then
            bucket[key] = samples('easings', 1)
            return bucket[key]
        end
    else
        for i = 0, STEPS do
            local t = i / STEPS
            local y = kind == 'bezier' and bezier(0,1,0,1,value,t) or easings[value](t)
            ys[i+1] = y == y and math.abs(y) < math.huge and y or t
        end
    end
    ys.low, ys.high = 0, 1
    for _,y in ipairs(ys) do
        ys.low, ys.high = math.min(ys.low,y), math.max(ys.high,y)
    end
    bucket[key] = ys
    return ys
end

-- 回退、弹跳和自定义曲线可以越过端点。比较两条曲线时共用纵轴范围。
local function graph(x,y,w,h,ys,other,axis,color)
    local c,g = draw.colors,love.graphics
    local low,high = ys.low,ys.high
    if other then low,high = math.min(low,other.low),math.max(high,other.high) end
    local scale = h/(high-low)
    local zero = y+high*scale
    axis = axis or c.dim
    draw.box(axis,x,y,1,h)
    draw.box(axis,x,zero,w,1)
    local function line(values,color,width)
        local points = {}
        for i,v in ipairs(values) do
            points[2*i-1],points[2*i] = x+w*(i-1)/STEPS,zero-v*scale
        end
        g.setColor(color)
        g.setLineWidth(width)
        g.line(points)
    end
    g.push('all')
    g.setLineJoin('bevel')
    if other and other ~= ys then line(other,c.dim,1.5) end
    line(ys,color or c.curve,2)
    g.pop()
end

function Picker.preview(kind,value,compare)
    S.row(math.max(80,math.min(S.current.w-8,S.remaining()-8)),1)
    local x,y,w,h,visible = S.next()
    if not visible then return end
    local pad = layout.graphPadding
    S.emit(graph,x+pad,y+pad,w-2*pad,h-2*pad,samples(kind,value),compare and samples(kind,compare))
end

local function card(item,kind,selected,hot,x,y,w,h)
    local c = draw.colors
    draw.box(hot and c.text or selected and c.curve or c.edge,x,y,w,h,4)
    draw.box(selected and c.selected or hot and c.hover or c.base,x+1,y+1,w-2,h-2,3)
    local height = item.second and 36 or 26
    local width = math.min(w-16,(h-height-12)*1.55)
    graph(x+(w-width)/2,y+8,width,h-height-12,samples(kind,item.value),nil,
        (selected or hot) and c.dim or c.edge,hot and c.text or c.curve)
    local fg = selected and c.onSelected or c.text
    local font = kind=='easings' and FONT.body or FONT.normal
    draw.text(item.label,x+3,y+h-(item.second and 27 or 14),fg,font,w-6,'center')
    if item.second then draw.text(item.second,x+3,y+h-11,fg,font,w-6,'center') end
end

-- 长名称和高精度控制点在卡片里可能被截断，悬停时在检查器左侧展示全文。
local function showFullLabel(item,left,y,w,h)
    local font = FONT.normal
    if font:getWidth(item.label)<=w-6 and (not item.second or font:getWidth(item.second)<=w-6) then return end
    local text = item.second and item.label..'  '..item.second or item.label
    local width,lines = font:getWrap(text,layout.popupWidth-20)
    local lineHeight = font:getHeight()+3
    local height = lineHeight*#lines+12
    local top = math.max(0,math.min(WINDOW.h-height,y+(h-height)/2))
    local x = left-width-20-layout.gap
    local c,g = draw.colors,love.graphics
    g.push('all')
    g.setScissor()
    draw.box(c.edge,x,top,width+20,height,5)
    draw.box(c.panel,x+1,top+1,width+18,height-2,4)
    for i,line in ipairs(lines) do
        draw.text(line,x+10,top+6+(i-0.5)*lineHeight,c.text,font)
    end
    g.pop()
end

local function directionLabel(i)
    return i18n:get('trans.'..directions[i])
end

local function easingTitle(index)
    for _,family in ipairs(families) do
        local offset = index-family[2]
        if offset>=0 and offset<3 then
            return index..' · '..directionLabel(offset+2)..' '..family[1]
        end
    end
    return '1 · '..directionLabel(1)
end

local function easingItems(p,index)
    -- 方向按钮以三次曲线示意，只切换下方预览，点具体函数后才写入。
    for i,id in ipairs({1,5,6,7}) do
        p.items[i] = {label=directionLabel(i),value=id}
    end
    local function update(direction)
        p.direction = direction
        p.selected = nil
        for i,family in ipairs(families) do
            local id = family[2]+direction-2
            p.items[4+i] = {label=family[1],value=id}
            if index==id then p.selected=4+i end
        end
    end
    update(index==1 and 3 or 2+(index-2)%3)
    if index==1 then p.direction,p.selected=nil,1 end
    p.multi = true
    p.changeDirection = update
end

local function pointLabel(x,y)
    return '('..x..','..y..')'
end

function Picker.field(kind,value,choose)
    local title
    if kind=='easings' then title=easingTitle(value)
    elseif kind=='bezier' then title=table.concat(value,', ')
    else title=value~='' and value or i18n:get('custom_trans.none') end
    local anchor,active = selectBox.button(Picker,title)
    if active then overlay.place(active); return end
    if not anchor then return end

    local p = {id=Picker,anchor=anchor,width=layout.popupWidth,gap=layout.gap,
        columns=layout.columns,row=layout.row,items={}}
    if kind=='easings' then
        easingItems(p,value)
    elseif kind=='bezier' then
        p.row = layout.pointRow
        for i,points in ipairs(Picker.presets) do
            p.items[i] = {label=pointLabel(points[1],points[2]),second=pointLabel(points[3],points[4]),value=points}
            if table.eq(points,value) then p.selected=i end
        end
    else
        p.columns = layout.nameColumns
        p.items[1] = {label=i18n:get('custom_trans.none'),value=''}
        if value=='' then p.selected=1 end
        for i,name in ipairs(Chart:getCustomTransNames()) do
            p.items[i+1] = {label=name,value=name}
            if name==value then p.selected=i+1 end
        end
    end
    p.drawItem = function(i,hot,x,y,w,h)
        card(p.items[i],kind,p.selected==i or p.direction==i,hot,x,y,w,h)
        if hot and kind~='easings' then showFullLabel(p.items[i],p.bounds.x,y,w,h) end
    end
    p.choose = function(i)
        if p.changeDirection then
            if i>=2 and i<=4 then p.changeDirection(i); return end
            ctx:close()
        end
        choose(p.items[i].value,i)
    end
    if #p.items>0 then overlay.show(p) end
end

return Picker
