--[[
    模块名: trackPath
    描述: 为直观编辑生成判定线到可见顶部之间的左右轨道线。
    依赖: ChartService、CoordinateService 和游玩区共用的事件、轨道换算。
]]
local Chart = require 'src.services.chartService'
local Coord = require 'src.services.coordinateService'
local Path = {}
local STEP = 4 -- 曲线采样间隔上限（逻辑像素）

-- 收集本帧可见的事件起止点。每段内的活动事件数为零时，画一次直线即可。
local function changesInView(first, last)
    local changes = {}
    for i = 1, Chart:getChartEventCount() do
        local event = Chart:getChartEvent(i)
        local a, b = math.max(first, event:getBeatValue()), math.min(last, event:getBeat2Value())
        if a <= b then
            local id = event:getTrack()
            local times = changes[id] or {}
            changes[id] = times
            local moving = (event:getType() == 'event_group' or event:getFrom() ~= event:getTo()) and 1 or 0
            times[a] = (times[a] or 0) + moving
            times[b] = (times[b] or 0) - moving
        end
    end
    return changes
end

-- 父轨道和边界轨道的变化也会改变本轨道的位置。这里只合并分段点，
-- 具体位置仍由 fEvent:get 求值，保留初始值、事件组、父链和边界规则。
local function collect(id, changes, times, seen)
    if seen[id] then return end
    seen[id] = true
    if changes[id] then
        for t, delta in pairs(changes[id]) do times[t] = (times[t] or 0) + delta end
    end
    local parent = Chart:getTrackField(id, 'parent')
    if parent ~= 0 then collect(parent, changes, times, seen) end
    if Chart:getTrackField(id, 'boundary_type') == 'track' then
        for _, field in ipairs({'left_boundary', 'right_boundary'}) do
            local boundary = Chart:getTrackField(id, field)
            if Chart:hasTrackData(boundary) then collect(boundary, changes, times, seen) end
        end
    end
end

local function sample(id, at)
    return fTrack:to_play_track(fEvent:get(id, at))
end

local function section(path, id, a, b, moving, showZero)
    local bottom, top = Coord:toY(a), Coord:toY(b)
    local steps = moving and math.max(1, math.ceil((bottom-top)/STEP)) or 1
    local x, w = sample(id, a)
    local y, strip = bottom, nil
    for i = 1, steps do
        local nextY = bottom + (top-bottom)*i/steps
        local nx, nw = x, w
        if moving then
            -- 同拍跳变的两侧分别求值，避免将瞬移画成横跨游玩区的斜面。
            local t = i == steps and b - math.min(1e-9, (b-a)/2) or a + (b-a)*i/steps
            nx, nw = sample(id, t)
        end
        if w ~= 0 or nw ~= 0 or showZero then
            if not strip then
                strip = {left={x,y}, right={x+w,y}}
                path[#path+1] = strip
            end
            local left, right = strip.left, strip.right
            local n = #left
            left[n+1], left[n+2] = nx, nextY
            right[n+1], right[n+2] = nx+nw, nextY
        else
            strip = nil
        end
        x, w, y = nx, nw, nextY
    end
end

function Path.build(ids, top, bottom)
    local first, last = Coord:yToBeat(bottom), Coord:yToBeat(top)
    local changes = changesInView(first, last)
    local paths = {}
    for _, id in ipairs(ids) do
        local times = {}
        collect(id, changes, times, {})
        -- 视野内没有变化的轨道继续使用判定线快照。
        if next(times) then
            times[first], times[last] = times[first] or 0, times[last] or 0
            local keys = {}
            for t in pairs(times) do keys[#keys+1] = t end
            table.sort(keys)
            local active, path = 0, {}
            local showZero = Chart:getTrackField(id, 'w0thenShow') == 1
            for i = 1, #keys-1 do
                local t = keys[i]
                active = active + times[t]
                section(path, id, t, keys[i+1], active > 0, showZero)
            end
            paths[id] = path
        end
    end
    return paths
end

function Path.fill(path)
    for _, strip in ipairs(path) do
        local l, r = strip.left, strip.right
        for i = 1, #l-2, 2 do
            if l[i] ~= r[i] or l[i+2] ~= r[i+2] then
                love.graphics.polygon('fill', l[i],l[i+1], r[i],r[i+1], r[i+2],r[i+3], l[i+2],l[i+3])
            end
        end
    end
end

function Path.edges(path)
    for _, strip in ipairs(path) do
        love.graphics.line(strip.left)
        love.graphics.line(strip.right)
    end
end

-- 绘制和鼠标命中使用相同的轨道内边距。
function Path.noteWidth(width, spacing)
    return math.min(width, math.max(spacing, width-spacing))
end

-- 按相邻采样点裁出贴图片段，沿中心线倾斜。保留整张贴图的纵向坐标和九宫格。
local Skin = require 'src.services.noteSkin'
function Path.note(path, kind, image, y, height, spacing)
    local top, bottom = math.min(y, y+height), math.max(y, y+height)
    local g = love.graphics
    for _, strip in ipairs(path) do
        local l, r = strip.left, strip.right
        for i = 1, #l-2, 2 do
            local a, b = l[i+1], l[i+3]
            local lo, hi = math.max(top,b), math.min(bottom,a)
            if hi > lo then
                local x = (l[i]+r[i])/2
                local slope = ((l[i+2]+r[i+2])/2-x)/(b-a)
                local w1, w2 = r[i]-l[i], r[i+2]-l[i+2]
                local _, first = g.transformPoint(0,lo)
                local _, last = g.transformPoint(0,hi)
                first, last = math.floor(first+0.5), math.floor(last+0.5)
                -- 快速变宽时缩小切片，避免边沿出现明显台阶。
                local step = math.max(1, math.floor((a-b)*WINDOW.scale/math.max(1,math.abs(w2-w1))))
                for row = first, last-1, step do
                    local h = math.min(step,last-row)
                    local _, mid = g.inverseTransformPoint(0,row+h/2)
                    local w = w1+(w2-w1)*(mid-a)/(b-a)
                    if w > 0 then
                        w = Path.noteWidth(w, spacing)
                        g.push('all')
                        g.intersectScissor(0,row,WINDOW.nowW,h)
                        g.translate(x,a)
                        g.shear(slope,0)
                        Skin.draw(kind,image,-w/2,y-a,w,height)
                        g.pop()
                    end
                end
            end
        end
    end
end

return Path
