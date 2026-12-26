-- 判定线下方的实时读数保持固定位置，避免光标提示遮住其他信息。
local draw = require 'src.objects.workspace'
local Chart = require 'src.services.chartService'
local demoNowX = object:new('demoNowX')

function demoNowX:draw()
    if not tabs:isSingle() then return end
    local y = settings.judge_line_y + 48
    if y + 54 > WINDOW.h then return end
    local c = draw.colors
    local x, snapped = '—', '—'
    if play:mouseInPlay() and play:mouseInDemo() then
        x = math.roundToPrecision(fTrack:to_chart_track(mouse.x),100)
        snapped = math.roundToPrecision(fTrack:track_get_near_fence_x(),100)
    end
    love.graphics.push('all')
    draw.box(c.panel, 20, y, play.layout.demo.w-20, WINDOW.h-y)
    draw.box(c.edge, 20, y, play.layout.demo.w-20, 1)
    local function field(pos, title, value, tint)
        draw.text(title, pos, y+23, c.muted, FONT.normal)
        draw.text(value, pos, y+51, tint or c.text, FONT.title, 142)
    end
    field(52, i18n:get('note'), Chart:getNoteCount(), c.accent)
    field(210, i18n:get('event'), Chart:getEventCount(), c.blue)
    field(368, i18n:get('active track'), track.track)
    field(548, i18n:get('cursor')..'  X', x)
    field(714, i18n:get('snap')..'  X', snapped)
    if y+112 <= WINDOW.h then
        draw.box(c.edge, 52, y+82, 798, 1)
        draw.icon('music',62,y+109,c.muted,18)
        draw.text(menu:songTitle()..'   /   '..menu:chartTitle(), 86, y+109, c.muted, FONT.body, 730)
    end
    love.graphics.pop()
end

return demoNowX
