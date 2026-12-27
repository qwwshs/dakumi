--[[
    模块名: directEventEditing
    描述: 单页游玩区的事件控制点、拖拽与曲线菜单。由 play 场景直接分发。
]]
local Chart = require 'src.services.chartService'
local Coord = require 'src.services.coordinateService'
local TimeOffset = require 'src.utils.timeOffset'
local editState = require 'src.utils.editState'
local draw = require 'src.objects.workspace'
local direct = object:new('directEventEditing')
local RADIUS = 20 -- 控制点半径（逻辑像素）

direct.open = false

local function selectedEvent()
    if sidebar.displayed_content == 'event' and sidebar.incoming[1] then
        return Chart:getEvent(sidebar.incoming[1])
    end
end

local function ends(event)
    return fTrack:to_play_track_x(event:getFrom()), Coord:toY(event:getBeatValue()),
        fTrack:to_play_track_x(event:getTo()), Coord:toY(event:getBeat2Value())
end

-- 贝塞尔参数按时间、数值存储。游玩区的纵轴是时间，横轴是数值。
local function points(event)
    local x, y, x2, y2 = ends(event)
    local result = {x, y}
    if event:getTransType() == 'bezier' then
        local data = event:getTransData()
        for i = 1, #data - 1, 2 do
            result[#result+1] = x + (x2 - x) * data[i+1]
            result[#result+1] = y + (y2 - y) * data[i]
        end
    end
    result[#result+1], result[#result+2] = x2, y2
    return result
end

local function relative(value, first, last, fallback)
    if first == last then return fallback end
    return math.roundToPrecision((value-first)/(last-first), 1000)
end

local function setPoint(event, index, x, y)
    local x1, y1, x2, y2 = ends(event)
    local data = table.copy(event:getTransData())
    index = index or #data + 1
    data[index] = relative(y, y1, y2, data[index] or 0.5)
    data[index+1] = relative(x, x1, x2, data[index+1] or 0.5)
    event:setTransData(data)
end

local function switchType(event)
    if event:getTransType() == 'bezier' then
        event:setTransType('easings')
        if not event:getEasings() then event:setEasings(1) end
    elseif event:getTransType() == 'easings' then
        event:setTransType('custom')
        if event:getCustomTrans() == '' then
            event:setCustomTrans(Chart:getCustomTransNames()[1] or '')
        end
    else
        event:setTransType('bezier')
        if not event:getTransData() then
            event:setTransData(table.copy(fEvent.bezier[transIndex.bezier] or {0, 0, 1, 1}))
        end
    end
end

local function switchCurve(event, step)
    local kind = event:getTransType()
    if kind == 'custom' then
        local names = Chart:getCustomTransNames()
        local index = step > 0 and 0 or #names+1
        for i, name in ipairs(names) do
            if name == event:getCustomTrans() then index = i; break end
        end
        if names[index+step] then event:setCustomTrans(names[index+step]) end
    elseif kind == 'bezier' then
        local index = transIndex.bezier + step
        if not fEvent.bezier[index] then return end
        transIndex.bezier = index
        event:setTransData(table.copy(fEvent.bezier[index]))
    elseif kind == 'easings' then
        local index = event:getEasings() + step
        if not easings[index] then return end
        transIndex.easings = index
        event:setEasings(index)
    end
end

local function removePoint(event)
    local data = table.copy(event:getTransData())
    if #data <= 2 then return end
    table.remove(data)
    table.remove(data)
    event:setTransData(data)
end

-- 使用编辑器共用的弹出菜单，新增控制点保留右键落点。
function direct:menuItems(x, y)
    if not self.open or not tabs:isSingle() or not play:mouseInDemo()
        or y < tabs:previewTop() or y > settings.judge_line_y or self.catch_point then return false end
    local event = selectedEvent()
    if not event then return false end
    local items = {}
    local function add(label, apply)
        items[#items+1] = {label=label, run=function()
            if not self.open or not rawequal(event, selectedEvent()) then return end
            Chart:change('history.edit_event', function() apply(event) end)
            sidebar:to('event', sidebar.incoming[1])
        end}
    end
    add('switch trans type', switchType)
    add('switch the curve to the next type', function(e) switchCurve(e, 1) end)
    add('switch the curve back to the previous type', function(e) switchCurve(e, -1) end)
    if event:getTransType() == 'bezier' then
        add('add control point', function(e) setPoint(e, nil, x, y) end)
        add('delete control point', removePoint)
    end
    return items
end

-- 控制点优先，其次选中当前轨道上可见的事件曲线，剩余点击交给轨道。
function direct:selectCurve(x, at)
    if Chart:isEditingEffect() then return false end
    local best, distance = nil, 6 -- 逻辑像素
    for i = 1, Chart:getEventCount() do
        local e = Chart:getEvent(i)
        if e:getTrack() == track.track and e:getType() ~= 'event_group' then
            local a, b = e:getBeatValue(), e:getBeat2Value()
            if a <= at and at <= b and b > a then
                local t = fEvent:getTrans(e, (at-a)/(b-a))
                local dx = math.abs(x-fTrack:to_play_track_x(e:getFrom()+(e:getTo()-e:getFrom())*t))
                if dx <= distance then best, distance = i, dx end
            end
        end
    end
    if not best then return false end
    if not rawequal(selectedEvent(), Chart:getEvent(best)) then sidebar:to('event', best) end
    return true
end

local function finishDrag(self)
    self.catch_point, self.drag_event = nil, nil
    editState.draggingEvent = false
end

function direct:keypressed()
    if not input('directEventEditing') then return end
    self.open = not self.open
    editState.demoCaptured = self.open
    if not self.open then
        finishDrag(self)
    end
    messageBox:add(self.open and 'direct event editing open' or 'direct event editing close')
end

function direct:draw()
    if not self.open or not tabs:isSingle() then return end
    local event = selectedEvent()
    if not event then return end

    local top = tabs:previewTop()
    local p = points(event)
    love.graphics.push('all')
    draw.clip(play.layout.slider.w, top, play.layout.demo.w-play.layout.slider.w, WINDOW.h-top)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.circle('line', p[1], p[2], RADIUS)
    love.graphics.circle('line', p[#p-1], p[#p], RADIUS)
    if event:getTransType() == 'bezier' then
        for i = 3, #p-2, 2 do love.graphics.circle('line', p[i], p[i+1], RADIUS, 4) end
        love.graphics.line(p)
    end
    love.graphics.pop()
end

function direct:mousepressed(x, y, button)
    if button ~= 1 or not self.open or not tabs:isSingle() or not play:mouseInDemo() then return end
    local event = selectedEvent()
    if not event then return end
    local p = points(event)
    local function hit(i)
        return (x-p[i])^2 + (y-p[i+1])^2 <= RADIUS^2
    end
    -- 端点与控制点重合时先拖动端点。
    if hit(1) then
        self.catch_point = 'head'
    elseif hit(#p-1) then
        self.catch_point = 'tail'
    else
        for i = 3, #p-2, 2 do
            if hit(i) then self.catch_point = i-2; break end
        end
    end
    if self.catch_point then
        self.drag_event = event
        editState.draggingEvent = true
    end
end

function direct:mousereleased(_, _, button)
    if button == 1 and self.catch_point then finishDrag(self) end
end

function direct:update()
    editState.demoCaptured = self.open
    local active = self.open and tabs:isSingle()
    local event = active and selectedEvent()
    if not self.catch_point then return end
    if not rawequal(event, self.drag_event) or not love.mouse.isDown(1) then
        finishDrag(self)
        return
    end

    if type(self.catch_point) == 'number' then
        setPoint(event, self.catch_point, mouse.x, mouse.y)
    else
        local snapped = beat:toNearby(Coord:yToBeat(mouse.y))
        local value = math.roundToPrecision(fTrack:track_get_near_fence_x(), 1000)
        if self.catch_point == 'head' then
            if beat:get(snapped) < event:getBeat2Value() then
                local old = event:getBeat()
                event:setBeat(TimeOffset.baseBeat(snapped, event:getTimeOffset()))
                if not Chart:canPlaceEvent(event, event) then event:setBeat(old) end
            end
            event:setFrom(value)
        else
            if beat:get(snapped) > event:getBeatValue() then
                local old = event:getBeat2()
                event:setBeat2(TimeOffset.baseBeat(snapped, event:getTimeOffset()))
                if not Chart:canPlaceEvent(event, event) then event:setBeat2(old) end
            end
            event:setTo(value)
        end
    end
    -- 刷新检查器，继续使用事件页的同一笔撤销事务。
    sidebar:to('event', sidebar.incoming[1])
end

return direct
