-- 轨道底板画好后、音符画出前绘制网格，避免重叠轨道遮住节拍线。
local Coordinate = require 'src.services.coordinateService'
local draw = require 'src.objects.workspace'
local denomPlay = object:new('denomPlay')

-- 12 等分时，6/12、4/12、3/12 分别与其它分度下的半拍、三连音、四分拍同色。
local keys = {[1]='beat',[2]='denomMid',[3]='denom3and4',[4]='denom2',[6]='denom6',[8]='denom8'}
function denomPlay:lineColor(part, step)
    local a, b = step, part
    while b ~= 0 do a, b = b, a % b end
    return play.colors[keys[step/a] or 'denom']
end

-- 缩小后只保留原有拍点的子集，不改变实际吸附精度。
function denomPlay:visibleStep()
    local step = denom.denom
    local limit = math.max(1, math.floor(denom.scale*100*WINDOW.scale/3))
    if step <= limit then return step end
    for n = limit, 2, -1 do
        if step % n == 0 then return n end
    end
    return 1
end

local function bounds(step, top)
    local bottom = math.min(WINDOW.h, settings.judge_line_y + 12)
    return math.ceil(Coordinate:yToBeat(bottom)*step), math.floor(Coordinate:yToBeat(top or play.layout.y)*step)
end

function denomPlay:drawLines(x, width, opacity, startY)
    local step = self:visibleStep()
    local first, last = bounds(step, startY)
    -- 对齐物理像素，避免小窗口下不足一像素的细线随滚动时隐时现。
    local scale = WINDOW.scale
    local _, top = love.graphics.transformPoint(0,0)
    local thickness = math.max(1, math.floor(scale+0.5))/scale
    local function screenY(value)
        return (math.floor(Coordinate:toY(value)*scale+top+0.5)-top)/scale
    end
    for i = first,last do
        local part = i % step
        local color = self:lineColor(part,step)
        local alpha = (color[4] or 1)*opacity
        if part ~= 0 then alpha = alpha*settings.denom_alpha/100 end
        love.graphics.setColor(color[1],color[2],color[3],alpha)
        love.graphics.rectangle('fill',x,screenY(i/step),width,thickness)
    end
    if play:mouseInPlay() and mouse.x >= play.layout.slider.w then
        local pos = beat:toNearby(Coordinate:yToBeat(mouse.y))
        draw.box(play.colors.white_half, x, screenY(pos), width, thickness)
    end
end

-- 拍号在最右侧单独绘制，多标签页共用同一列。
function denomPlay:draw()
    local first, last = bounds(1)
    local gap = math.max(1,math.ceil(22/(denom.scale*100)))
    for i = first,last do
        if i % gap == 0 then
            love.graphics.push('all')
            love.graphics.translate(play.layout.right_boundary+10, Coordinate:toY(i))
            love.graphics.rotate(math.pi/2)
            draw.text(i, -26, 0, draw.colors.muted, FONT.normal, 52, 'center')
            love.graphics.pop()
        end
    end
end

return denomPlay
