-- 编辑区左侧的全曲波形条。播放位置从下到上，拖动可离开条形区域。
local Audio = require 'src.services.audioService'
local draw = require 'src.objects.workspace'
local overview = require 'src.objects.play.overview'
local c = draw.colors
local palette = require 'config.colors.editTool'
local layout = require 'config.layouts.play'
local rect = layout.slider
local slider = object:new('slider')
slider.x, slider.y, slider.w, slider.h = rect.x, rect.y, rect.w, rect.h
slider.down = false

local function syncBounds()
    slider.y = tabs:previewTop()
    slider.h = rect.y+rect.h-slider.y
end

local function fraction(y)
    return math.max(0, math.min(1, (slider.y+slider.h-y)/slider.h))
end

local function seek(y)
    Audio:seek(fraction(y) * Audio:getDuration(), {pause=true})
end

function slider:contains(x,y)
    return x >= self.x and x < self.x+self.w and y >= self.y and y <= self.y+self.h
end

function slider:mousepressed(x, y, button)
    if button == 1 and self:contains(x,y) then
        self.down = true
        seek(y)
        return true
    end
end

function slider:mousereleased(_, _, button)
    if button == 1 then self.down = false end
end

function slider:update()
    syncBounds()
    if not mouse.down then self.down = false end
    if self.down then seek(mouse.y) end
    overview:update()
end

-- 由编辑场景在各标签页画完后统一绘制，横向滚动时始终固定在左侧。
function slider:drawBar()
    syncBounds() -- 新建、关闭标签页可能在本帧的更新之后发生
    local x, y, w, h = self.x, self.y, self.w, self.h
    local bottom, duration = y+h, Audio:getDuration()
    local ratio = duration > 0 and math.max(0, math.min(1, Audio:getCurrentTime()/duration)) or 0
    local head = bottom - math.floor(h*ratio)
    love.graphics.push('all')
    draw.box(palette.slider, x, y, w, h)
    draw.box(c.selected, x, head, w, bottom-head)
    for i, peak in ipairs(overview.peaks) do
        local top = bottom - math.floor(i*h/#overview.peaks)
        draw.box(top >= head and palette.progress or c.dim, x+w/2-peak, top, peak*2, 2)
    end
    draw.box(palette.sliderLine, x+w-1, y, 1, h)
    for i = 1,5 do
        draw.box(c.dim, x+w-5, y+math.floor(h*i/6), 5, 1)
    end
    head = math.max(y+2, math.min(bottom-3,head))
    draw.box(palette.progress, x, head-1, w, 2)
    draw.box(palette.progress, x+w-5, head-3, 5, 7, 1)
    if self.down or draw.inside(x,y,w,h) then
        mouse.cursor = 'sizens'
        local line = math.max(y, math.min(bottom-1, math.floor(mouse.y)))
        draw.box(c.text, x, line, w, 1)
        local topLimit, bottomLimit = y, bottom
        if not tabs:isSingle() then
            -- 多标签页的顶部读数和底部信息板由 Nuklear 最后绘制。
            topLimit = y+56
            bottomLimit = math.min(bottom, settings.judge_line_y+layout.footerGap-2)
        end
        local ty = math.max(topLimit,math.min(line-13,bottomLimit-26))
        draw.box(c.bar, x+w+5, ty, 68, 26, 4)
        draw.text(draw.time(duration*fraction(mouse.y)), x+w+5, ty+13, c.text, FONT.normal, 68, 'center')
    end
    love.graphics.pop()
end

return slider
