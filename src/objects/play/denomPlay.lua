-- 以判定线为基准绘制整拍、半拍和细分线。过密时仅省略不可分辨的辅助线。
local Coordinate = require 'src.services.coordinateService'
local draw = require 'src.objects.workspace'
local denomPlay = object:new('denomPlay')

local function subdivision(i, d, colors)
    if d % 2 == 0 then
        if i == d/2 then return colors.denomMid end
        if i % 2 == 0 then return colors.denom2 end
    end
    if d % 3 == 0 and d % 4 ~= 0 then return colors.denom3and4 end
    return colors.denom
end

function denomPlay:draw()
    local c, ly = play.colors, play.layout
    local bottom, step = math.min(WINDOW.h, settings.judge_line_y + 12), denom.denom
    local pixels = denom.scale * 100
    if pixels/step < 3 then step = 1 end
    local start = math.ceil(Coordinate:yToBeat(bottom)*step)
    local last = math.floor(Coordinate:yToBeat(ly.y)*step)
    local right = ly.right_boundary
    for i = start,last do
        local part = i % step
        local y = math.floor(Coordinate:toY(i/step)+0.5)
        if part == 0 then
            local integer = i/step
            draw.box(c.beat, ly.left_boundary, y, ly.w, 1)
            if integer % math.max(1,math.ceil(22/pixels)) == 0 then
                love.graphics.push('all')
                love.graphics.translate(right+10, y)
                love.graphics.rotate(math.pi/2)
                draw.text(integer, -26, 0, draw.colors.muted, FONT.normal, 52, 'center')
                love.graphics.pop()
            end
        else
            local color = subdivision(part, step, c)
            love.graphics.setColor(color[1],color[2],color[3], (color[4] or 1)*settings.denom_alpha/100)
            love.graphics.rectangle('fill',ly.left_boundary,y,ly.w,1)
        end
    end
    if play:mouseInPlay() then
        local pos = beat:toNearby(Coordinate:yToBeat(mouse.y))
        draw.box(c.white_half, ly.left_boundary, math.floor(Coordinate:toY(pos)), ly.w, 1)
    end
end

return denomPlay
