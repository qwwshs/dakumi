-- 单标签页全曲概览。采样预算固定，不保留 SoundData，换歌或切换声部后自动失效。
local Audio = require 'src.services.audioService'
local draw = require 'src.objects.workspace'
local c = draw.colors
local rect = require('config.layouts.tab').overview
local overview = {peaks={}}

local function sample(peaks, data, duration)
    if not data or duration <= 0 then return end
    local channels, count = data:getChannelCount(), data:getSampleCount()
    local offset = duration - Audio:getRawDuration()
    local rate, columns = data:getSampleRate(), math.floor(rect.w / 3)
    local span = duration * rate / columns
    local step = math.max(1, math.ceil(span / 64))
    for i = 1, columns do
        local first = math.floor((i-1)*span - offset*rate)
        local last = math.min(count-1, math.ceil(i*span-offset*rate)-1)
        local peak, power, n = 0, 0, 0
        for pos = math.max(0, first), last, step do
            local level = math.abs(data:getSample(pos, 1))
            if channels > 1 then level = math.max(level, math.abs(data:getSample(pos, 2))) end
            peak, power, n = math.max(peak,level), power+level*level, n+1
        end
        -- 兼顾瞬态峰值和平均响度，避免高响度音频在概览里连成整块。
        local energy = n > 0 and math.sqrt(power/n) or 0
        local level = math.min(1,0.45*peak+0.9*energy)
        peaks[i] = math.max(1, math.floor(level*(rect.h-4)/2))
    end
end

local function seek(x)
    local ratio = math.max(0, math.min(1, (x-rect.x)/rect.w))
    Audio:seek(ratio * Audio:getDuration(), {pause=true})
end

function overview:mousepressed(x, y, button)
    if button == 1 and x >= rect.x and x <= rect.x+rect.w and y >= rect.y and y <= rect.y+rect.h+18 then
        self.drag = true
        seek(x)
        return true
    end
end

function overview:update()
    if not mouse.down then self.drag = false end
    if self.drag then seek(mouse.x) end
    local revision, duration = Audio:getRevision(), Audio:getDuration()
    if revision ~= self.revision or duration ~= self.duration then
        self.peaks, self.revision, self.duration = {}, revision, duration
        sample(self.peaks, Audio:getSoundData(), duration)
    end
end

function overview:draw()
    local x, y, w, h = rect.x, rect.y, rect.w, rect.h
    local duration = Audio:getDuration()
    local ratio = duration > 0 and math.max(0, math.min(1, Audio:getCurrentTime() / duration)) or 0
    local head = x + math.floor(w*ratio)
    love.graphics.push('all')
    draw.box(c.field, x, y, w, h, 4)
    draw.box(c.selected, x, y, head-x, h)
    for i, peak in ipairs(self.peaks) do
        local left = x + (i-1)*3
        draw.box(left <= head and c.accent or c.dim, left, y+h/2-peak, 2, 2*peak)
    end
    for i = 0, 6 do
        local left = x + math.floor(w*i/6)
        draw.box(c.edge, left, y+h, 1, 5)
        draw.text(draw.time(duration*i/6), math.max(x,math.min(x+w-46,left-23)), y+h+14,
            c.muted, FONT.normal, 46, 'center')
    end
    draw.box(c.accent, head-1, y-2, 2, h+5)
    draw.box(c.accent, head-4, y-4, 8, 5, 1)
    if draw.inside(x, y, w, h+18) then
        mouse.cursor = 'hand'
        draw.box(c.text, math.floor(mouse.x), y, 1, h)
        local tx = math.min(x+w-68, math.max(x, mouse.x-34))
        draw.box(c.bar, tx, y+10, 68, 26, 4)
        draw.text(draw.time(duration*(mouse.x-x)/w), tx, y+23, c.text, FONT.normal, 68, 'center')
    end
    love.graphics.pop()
end

return overview
