-- 曲库与全曲波形的纯内存回归。测试不加载音频文件或写入用户目录。
require 'src.utils.room'
require 'src.utils.string'
local draw = require 'src.objects.workspace'
local layout = require('config.layouts.tab').overview
local audio = {revision=1, duration=12, reads=0}
local data = {}
function data:getSampleCount() return 9000 end
function data:getSampleRate() return 900 end
function data:getChannelCount() return 2 end
function data:getSample(i, channel)
    assert(i >= 0 and i < self:getSampleCount())
    audio.reads = audio.reads+1
    return channel == 2 and -1 or 0
end
function audio:getSoundData() return data end
function audio:getRevision() return self.revision end
function audio:getDuration() return self.duration end
function audio:getRawDuration() return 10 end
function audio:seek(seconds, options)
    assert(options.pause)
    self.time = seconds
end
package.loaded['src.services.audioService'] = audio
mouse = {x=0,y=0,down=false}
local overview = require 'src.objects.play.overview'
overview:update()
local reads, peaks = audio.reads, overview.peaks
assert(reads > 0 and peaks[1] == 1 and peaks[#peaks] > 1, 'positive offset or stereo sample missing')
overview:update()
assert(audio.reads == reads, 'waveform sampled again on an unchanged frame')
audio.duration = 9
overview:update()
assert(overview.peaks[1] > 1 and audio.reads > reads, 'negative offset did not invalidate waveform')
audio.revision = 2
reads = audio.reads
overview:update()
assert(audio.reads > reads, 'new audio did not invalidate waveform')
assert(not overview:mousepressed(layout.x, layout.y, 2))
assert(not overview:mousepressed(layout.x-1, layout.y, 1))
assert(overview:mousepressed(layout.x+layout.w/2, layout.y, 1) and audio.time == 4.5)
mouse.down, mouse.x = true, layout.x + layout.w + 30
overview:update()
assert(audio.time == 9)
mouse.x = -5
overview:update()
assert(audio.time == 0)
mouse.down, mouse.x = false, 520
overview:update()
assert(audio.time == 0 and not overview.drag)

local count = 0
draw.begin()
mouse.x,mouse.y = 4,4
draw.target(0,0,30,30,function(presses) count=count+presses end)
draw.press(1)
mouse.x = 40
draw.release(1,1)
assert(count == 0, 'releasing outside a control activated it')
mouse.x = 4
draw.press(1)
draw.release(1,2)
assert(count == 2)
draw.modal = true
draw.press(1)
draw.release(1,1)
assert(count == 2, 'modal click reached the library')
assert(draw.time(65.125,true)=='01:05.125')

package.loaded['src.objects.menu.view'] = {}
menu = {chartTab={'First song','浮光','Third song'},selectMusicPos=1,select_music=function() end}
local songs = require 'src.objects.menu.select_music'
songs:filter('SONG')
assert(#songs.matches == 2 and songs.matches[2] == 3)
songs:move(1)
assert(menu.selectMusicPos == 3)
songs.focused = true
songs:filter('')
songs:textinput('浮光')
assert(#songs.matches == 1 and songs.matches[1] == 2)
songs:searchKey('return')
assert(not songs.focused and menu.selectMusicPos == 2)
songs:filter('missing')
songs:move(1)
assert(menu.selectMusicPos == 2, 'empty filtered list changed the song')
print('PASS: library filter and input, waveform caching, offsets and scrubbing')
