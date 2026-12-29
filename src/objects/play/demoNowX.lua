-- 判定线下方的实时读数保持固定位置，避免光标提示遮住其他信息。
local draw = require 'src.objects.workspace'
local Chart = require 'src.services.chartService'
local demoNowX = object:new('demoNowX')

function demoNowX:draw()
    if not tabs:isSingle() then return end
    local y = math.max(play.layout.y+22, settings.judge_line_y + play.layout.footerGap)
    local h = WINDOW.h - y
    if h < 28 then return end
    local c = draw.colors
    local x, snapped = '—', '—'
    if play:mouseInPlay() and play:mouseInDemo() then
        x = math.roundToPrecision(fTrack:to_chart_track(mouse.x),100)
        snapped = math.roundToPrecision(fTrack:track_get_near_fence_x(),100)
    end
    love.graphics.push('all')
    local left = play.layout.slider.w
    draw.box(c.panel, left, y, play.layout.demo.w-left, h)
    draw.box(c.edge, left, y, play.layout.demo.w-left, 1)
    local cy = y+h/2
    -- 统计与定位数据共用底栏。判定线较低时改成一行，保留所有五个读数。
    local function field(pos, width, title, value, color)
        if h >= 76 then
            draw.text(title, pos, cy-14, c.muted, FONT.normal, width)
            draw.text(value, pos, cy+14, color, FONT.title, width)
        else
            local labelW = math.min(FONT.normal:getWidth(title), width-64)
            draw.text(title, pos, cy, c.muted, FONT.normal, labelW)
            draw.text(value, pos+labelW+10, cy, color, FONT.body, width-labelW-10)
        end
    end
    field(left+24, 126, i18n:get('note'), Chart:getNoteCount(), c.text)
    field(left+164, 126, i18n:get('event'), Chart:getEventCount(), c.text)
    field(left+304, 148, i18n:get('active track'), track.track, c.accent)
    local divider = math.min(50, h-20)
    draw.box(c.edge, left+462, cy-divider/2, 1, divider)
    field(left+488, 166, i18n:get('cursor')..'  X', x, c.text)
    field(left+670, 168, i18n:get('snap')..'  X', snapped, c.accent)
    love.graphics.pop()
end

return demoNowX
