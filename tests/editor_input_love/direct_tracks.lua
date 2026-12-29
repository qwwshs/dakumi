-- 真实输入路由下验证控制点、事件曲线和轨道的点击优先级。
return function(point)
    local Chart = require 'src.services.chartService'
    local Audio = require 'src.services.audioService'
    local Coord = require 'src.services.coordinateService'
    local saved = track.track
    Chart:setChart({bpm_list={{bpm=120,beat={0,0,1}}},
        track={['1']={start_w=20},['2']={start_x=50,start_w=20}},
        note={{type='hold',track=1,beat={1,0,1},beat2={3,0,1}}},
        event={{track=1,type='x',beat={1,0,1},beat2={3,0,1},from=20,to=80,
            trans={type='easings',easings=1}}}})
    Chart:load()
    Audio:seek(0,{pause=true})
    track:to('track',1)
    local function click(value, at, expected)
        point(fTrack:to_play_track_x(value), Coord:toY(at))
        love.mousepressed(mouse.x,mouse.y,1,false,1)
        assert(directEventEditing.catch_point == expected)
        love.mousereleased(mouse.x,mouse.y,1,false,1)
    end
    click(50,2)
    assert(sidebar.displayed_content=='event' and track.track==1)
    click(20,1,'head')
    assert(track.track==1)
    click(56,2)
    assert(track.track==2 and sidebar.displayed_content=='nil', '直观编辑中 Hold 拦截了切轨')
    click(56,2)
    assert(track.track==1 and sidebar.displayed_content=='nil', '重叠轨道没有按鼠标所在拍轮选')
    -- 模拟按住左键，从事件头拖到最左侧栅栏附近。
    click(50,2)
    local oldFence, held = track.fence, love.mouse.isDown
    track:to('fence',10)
    point(fTrack:to_play_track_x(20),Coord:toY(1))
    love.mousepressed(mouse.x,mouse.y,1,false,1)
    point(fTrack:to_play_track_x(1),Coord:toY(1))
    love.mouse.isDown = function(button) return button==1 end
    directEventEditing:update()
    love.mouse.isDown = held
    love.mousereleased(mouse.x,mouse.y,1,false,1)
    assert(Chart:getEvent(1):getFrom()==0 and Coord:getNearFence()==0, '左侧栅栏未吸附')
    sidebar:to('nil')
    track:to('fence',oldFence)
    track:to('track',saved)
    Chart:setChart({bpm_list={{bpm=120,beat={0,0,1}}}})
    Chart:load()
    print('PASS: direct editing curve, handles and overlapping track clicks')
end
