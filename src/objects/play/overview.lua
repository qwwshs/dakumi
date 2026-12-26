-- 全曲概览。采样预算固定，不保留 SoundData，换歌或切换声部后自动失效。
local Audio = require 'src.services.audioService'
local rect = require('config.layouts.play').slider
local overview = {peaks={}}

local function sample(peaks, data, duration)
    if not data or duration <= 0 then return end
    local channels, count = data:getChannelCount(), data:getSampleCount()
    local offset = duration - Audio:getRawDuration()
    local rate, columns = data:getSampleRate(), math.floor(rect.h / 3)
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
        peaks[i] = math.max(1, math.floor(level*(rect.w-4)/2))
    end
end

function overview:update()
    local revision, duration = Audio:getRevision(), Audio:getDuration()
    if revision ~= self.revision or duration ~= self.duration then
        self.peaks, self.revision, self.duration = {}, revision, duration
        sample(self.peaks, Audio:getSoundData(), duration)
    end
end

return overview
