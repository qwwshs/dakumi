-- 用真实事件求值验证直观编辑的分段、父链、偏移与零宽显示。
WINDOW = {w=1600,h=900}
require 'src.utils.room'
require 'src.utils.table'
require 'src.utils.math'
require 'src.objects.meta'
require 'src.utils.beat'
easings = require 'src.utils.easings'
log = function() end
local Chart = require 'src.services.chartService'
local Coord = require 'src.services.coordinateService'
require('src.services.audioService').getCurrentBeat = function() return 0 end
fEvent = require 'src.utils.event'
fEvent:init({chart=Chart, event=require 'src.models.Event', coordinates=Coord})
fTrack = require 'src.utils.track'
fTrack:init({chart=Chart, demoWidth=function() return play.layout.demo.w end})
settings = {judge_line_y=700, track_w_scale=8}
denom = {scale=1}
play = {layout={demo={w=900}}}
local Path = require 'src.objects.play.trackPath'
Chart:setChart({bpm_list={{bpm=120,beat={0,0,1}}},
    track={['1']={start_x=20,start_w=10}, ['2']={parent=1,start_x=10,start_w=20},
        ['3']={parent=1,start_w=0}, ['4']={parent=1,start_w=0,w0thenShow=1}},
    event={{track=1,type='x',beat={1,0,1},beat2={3,0,1},time_offset=250,
        from=40,to=80,trans={type='easings',easings=2}}}})
Chart:load()
local paths = Path.build({1,2,3,4},200,700)
assert(#paths[3]==0 and #paths[4]>0)
assert(#paths[1]==3 and paths[1][1].left[4]==550 and paths[1][2].left[2]==550)
assert(paths[1][1].left[3] ~= paths[1][2].left[1], '瞬移被连接')
local curve = paths[2][2]
for i=1,#curve.left-2,2 do
    local x,w = fTrack:to_play_track(fEvent:get(2,Coord:yToBeat(curve.left[i+1])))
    assert(math.abs(x-curve.left[i])<1e-6 and math.abs(x+w-curve.right[i])<1e-6)
end
Chart:getEvent(1):setFrom(60)
assert(Path.build({2},200,700)[2][2].left[1] ~= curve.left[1])
print('PASS: direct track paths, time offset, jumps, parent, zero width and live edits')
