-- 验证两端吸附、等距取左、坐标偏移和关闭栅栏。
local Track = require 'src.utils.track'
local prefs = {event_scale=100, x_offset=0}
Track:init({demoWidth=function() return play.layout.demo.w end,chart={getPreferenceField=function(_, key) return prefs[key] end}})
play = {layout={demo={w=900}}}
settings = {track_w_scale=8}
track = {fence=10}
mouse = {}
local function check(x, index, value)
    mouse.x = x
    assert(Track:track_get_near_fence()==index)
    assert(math.abs(Track:track_get_near_fence_x()-value)<1e-8)
end
check(0,0,0)
check(50,0,0)
check(90,0,0)
check(91,1,10)
check(450,5,50)
check(850,10,100)
check(900,10,100)
prefs.x_offset, prefs.event_scale = 40, 80
check(50,0,-40)
check(850,10,40)
track.fence = 1
check(450,0,-40)
check(451,1,40)
track.fence = 0
check(120,0,-33)
assert(Track:to_play_track_x(Track:to_chart_track(120))==120)
print('PASS: fence origin, both bounds, offset and continuous placement')
