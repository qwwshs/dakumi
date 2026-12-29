-- 曲库与全曲波形的纯内存回归。测试不加载音频文件或写入用户目录。
require 'src.utils.room'
require 'src.utils.string'
local draw = require 'src.objects.workspace'
local layout = require('config.layouts.play').slider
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
demo, tabs = {open=false}, {isSingle=function() return true end}
function tabs:previewTop() return self:isSingle() and 100 or layout.y end
local overview = require 'src.objects.play.overview'
local slider = require 'src.objects.play.slider'
slider:update()
local reads, peaks = audio.reads, overview.peaks
assert(reads > 0 and peaks[1] == 1 and peaks[#peaks] > 1, 'positive offset or stereo sample missing')
slider:update()
assert(audio.reads == reads, 'waveform sampled again on an unchanged frame')
audio.duration = 9
slider:update()
assert(overview.peaks[1] > 1 and audio.reads > reads, 'negative offset did not invalidate waveform')
audio.revision = 2
reads = audio.reads
slider:update()
assert(audio.reads > reads, 'new audio did not invalidate waveform')
assert(not slider:mousepressed(layout.x, layout.y, 2))
assert(not slider:mousepressed(layout.x-1, layout.y, 1))
assert(slider.y == 100 and slider:contains(15,130))
assert(slider:mousepressed(layout.x+layout.w/2, slider.y+slider.h/2, 1) and audio.time == 4.5)
mouse.down, mouse.y = true, slider.y - 30
slider:update()
assert(audio.time == 9)
mouse.y = layout.y + layout.h + 30
slider:update()
assert(audio.time == 0)
mouse.down, mouse.x = false, 520
slider:update()
assert(audio.time == 0 and not slider.down)

assert(not slider:mousepressed(400,130,1), 'old waveform still receives clicks')
tabs.isSingle = function() return false end
slider:update()
assert(slider.y == layout.y and not slider:contains(15,130), 'waveform overlapped tabs')
assert(slider:mousepressed(12,500,1), 'tabbed view lost its waveform')
assert(not slider:mousepressed(require('config.layouts.tab').gutter,500,1), 'waveform took a tab click')
slider:mousereleased(0,0,1)
play = {colors=require 'config.colors.play'}
local grid = require 'src.objects.play.denomPlay'
assert(grid:lineColor(6,12) == grid:lineColor(1,2))
assert(grid:lineColor(4,12) == grid:lineColor(1,3))
assert(grid:lineColor(3,12) == grid:lineColor(1,4))
local colors = {}
for _, step in ipairs({1,2,3,4,6,8,12}) do
    local color = draw.hex(grid:lineColor(1,step))
    assert(not colors[color], 'grid colors overlap')
    colors[color] = true
end

local changes = {}
love = {mouse = {
    getSystemCursor=function(name) return name end,
    setCursor=function(name) changes[#changes+1] = name or 'default' end,
}}
local cursor = require 'src.utils.cursor'
for _, style in ipairs({'','sizewe','sizewe','hand','hand','',''}) do cursor:apply(style) end
assert(table.concat(changes, ',') == 'sizewe,hand,default', 'cursor reset during hover')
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
