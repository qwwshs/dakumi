-- 在真实输入路由和 Nuklear 窗口上验证空白右键、单选优先级和菜单落点。
local Chart = require 'src.services.chartService'
local Audio = require 'src.services.audioService'
local Coord = require 'src.services.coordinateService'
local clipboard = require 'src.utils.clipboard'
local shortcuts = require 'src.objects.play.shortcuts'
local input = require 'src.utils.input'
local laneX, noteY, emptyY

local function item(action)
    for _, row in ipairs(shortcuts.rows) do
        if row.action == action then return row end
    end
end

local function press(point, x, y, button)
    point(x, y)
    love.mousepressed(mouse.x, mouse.y, button, false, 1)
end

local function release(button)
    love.mousereleased(mouse.x, mouse.y, button, false, 1)
end

local function pressAction(point, action)
    local row = assert(item(action), action)
    press(point, shortcuts.x+24, shortcuts.y+8+row.top+shortcuts.rowHeight/2, 1)
end

return function(step, point, tapKey)
    if step == 1 then
        directEventEditing.open = false
        sidebar:to('nil')
        clipboard.tab = table.copy(clipboard.meta)
        Chart:setChart({bpm_list={{bpm=120,beat={0,0,1}}}, event={},
            note={{type='note',track=1,beat={2,0,1}}}})
        Chart:load()
        Audio:seek(0, {pause=true})
        track:to('track',1)
        denom:to('scale',1)
        laneX = play.layout.edit.x + play.layout.edit.interval/2
        noteY, emptyY = Coord:toY(2), Coord:toY(3)+5
        -- 仅替换测试进程中的键位，不写用户配置。
        input:new('placeNote', {'r'})
    elseif step == 3 or step == 5 then
        press(point, laneX, noteY, 2)
        assert(not shortcuts.open and #clipboard.tab.note == (step == 3 and 1 or 0), '单选优先级错误')
    elseif step == 4 or step == 6 or step == 8 or step == 14 or step == 20 or step == 25 then
        release(2)
    elseif step == 7 or step == 13 then
        press(point, laneX, emptyY, 2)
        assert(not item('directEventEditing'))
        assert(shortcuts.open and item('placeNote') and not item('placeEvent'))
        assert(require('src.objects.workspace').key('placeNote') == 'R', '未显示当前键位')
    elseif step == 10 then
        pressAction(point, 'placeNote')
    elseif step == 11 or step == 17 or step == 23 then
        release(1)
    elseif step == 12 then
        assert(not shortcuts.open and Chart:getNoteCount() == 2 and fNote:click(emptyY,1), '放置落点错误')
        assert(Chart:getNote(2):getBeatValue() == beat:get(beat:toNearby(Coord:yToBeat(emptyY))))
        point(laneX, Coord:toY(4)+5)
        tapKey('r')
        assert(Chart:getNoteCount() == 3, '菜单动作未还原键盘输入')
        assert(redo:undo() and redo:undo())
    elseif step == 16 then
        press(point, 184, editTool.layout.y+27, 1)
        assert(not shortcuts.open)
    elseif step == 18 then
        assert(room.__type=='edit' and not edit.returnToLibrary, '菜单外点击穿透')
        tabs:addTab()
        tabs.list[2].track = 2
    elseif step == 19 then
        press(point, tabs:windowX(2)+play.layout.edit.interval/2, emptyY, 2)
    elseif step == 22 then
        pressAction(point, 'placeWipe')
    elseif step == 24 then
        assert(fNote:click(emptyY, 2) and not fNote:click(emptyY, 1), '多标签页轨道错误')
        press(point, tabs:windowX(2)+play.layout.edit.interval*1.5, emptyY, 2)
        assert(shortcuts.open and item('placeEvent') and not item('placeHold'), '事件列操作错误')
    elseif step == 26 then
        tapKey('escape')
        assert(not shortcuts.open, 'Esc 未关闭快捷菜单')
        tabs:closeTab(2)
        Chart:add(require('src.models.Event').new({type='x',track=1,beat={1,0,1},beat2={2,0,1},from=10,to=30}))
    elseif step == 28 then
        press(point, laneX+play.layout.edit.interval, Coord:toY(1.5), 2)
        assert(not shortcuts.open and #clipboard.tab.event == 1, '右键事件应优先单选')
    elseif step == 29 or step == 31 or step == 37 then
        release(2)
    elseif step == 30 then
        press(point, laneX+play.layout.edit.interval, emptyY, 2)
        assert(shortcuts.open and item('copy') and sidebar.displayed_content == 'events', '空白右键丢失选区')
    elseif step == 33 then
        pressAction(point, 'copy')
    elseif step == 34 then
        release(1)
    elseif step == 36 then
        assert(not shortcuts.open and clipboard.tab.type == 'copy', '菜单未执行复制')
        press(point, laneX, emptyY, 2)
    elseif step == 39 then
        assert(shortcuts.open)
        point(shortcuts.x+16, shortcuts.y+16)
        tapKey('r')
        assert(not shortcuts.open and fNote:click(emptyY,1), '改键后未在右键落点执行')
    elseif step == 41 then
        press(point, shortcuts.x+16, shortcuts.y+16, 2)
        assert(shortcuts.open, '已关闭的窗口吞掉了下一次右键')
    elseif step == 42 then
        release(2)
    elseif step == 44 then
        point(shortcuts.x+16, shortcuts.y+16)
        love.keypressed('lctrl','lctrl',false)
        tapKey('z')
        love.keyreleased('lctrl','lctrl')
        assert(not shortcuts.open and not fNote:click(emptyY,1), '菜单内组合键没有撤销')
        assert(not iskeyboard.ctrl and not input:getUIKeyboard().ctrl, '菜单关闭后修饰键未释放')
    elseif step == 46 then
        press(point, laneX, emptyY, 2)
    elseif step == 47 then
        release(2)
    elseif step == 49 then
        pressAction(point, 'demo')
    elseif step == 50 then
        release(1)
    elseif step == 52 then
        assert(not shortcuts.open and demo.open and room.__type == 'demo', '菜单预览未切换场景')
        point(500,400)
        tapKey('tab')
        assert(room.__type == 'edit', '菜单预览无法正常返回')
    elseif step >= 55 and step <= 70 then
        local menu = ({1,2,5,1,1,4,2,3})[math.floor((step-55)/2)+1]
        if step%2 == 1 then
            press(point, (menu-0.5)*78, 15, 1)
        else
            release(1)
            if step == 64 then
                assert(not editTool.menuOpen, '重复点击标题没有收起菜单')
            else
                assert(editTool.menuOpen == menu, '单击未直接切换菜单')
            end
        end
    elseif step == 72 then
        assert(editTool.menuOpen == 3, '谱面菜单未展开')
        press(point,210,49,1)
    elseif step == 73 then
        release(1)
    elseif step == 75 then
        assert(sidebar.displayed_content == 'chart info' and not editTool.menuOpen, '顶部菜单未打开谱面信息')
    elseif step == 77 or step == 85 then
        press(point,110,16,1)
    elseif step == 78 or step == 81 or step == 86 or step == 89 then
        release(1)
    elseif step == 80 or step == 88 then
        assert(editTool.menuOpen == 2)
        local menu=assert(require('src.ui.controls').popup)
        assert(menu.switchValue(3)==(step==88) and menu.switchValue(1)==nil)
        local label,key=menu.label(3)
        assert(label==i18n:get('keybind.action.directEventEditing') and key~='')
        press(point,step==80 and 101 or 145,117,1)
    elseif step == 83 then
        assert(directEventEditing.open and not editTool.menuOpen, '编辑菜单未开启直观编辑')
    elseif step == 91 then
        assert(not directEventEditing.open and not editTool.menuOpen, '编辑菜单未关闭直观编辑')
        print('PASS: 右键选中、快捷菜单、组合键、预览、多标签页及顶部菜单')
        clipboard.tab = table.copy(clipboard.meta)
        sidebar:to('nil')
        Audio:seek(0,{pause=true})
        local sound = love.sound.newSoundData(441000,44100,16,1)
        Audio:setSource(love.audio.newSource(sound,'static'))
        Audio:setSoundData(sound)
        settings.selection_mode = 'shift'
    elseif step == 93 or step == 96 or step == 99 then
        press(point,laneX,noteY+35,1)
    elseif step == 94 or step == 97 or step == 100 then
        point(laneX,noteY-35)
        if step == 97 then love.keypressed('lshift','lshift',false) end
        release(1)
        if step == 97 then love.keyreleased('lshift','lshift') end
        assert(#clipboard.tab.note==(step==94 and 0 or 1),'框选模式错误 '..step)
        if step == 97 then
            clipboard.tab = table.copy(clipboard.meta)
            settings.selection_mode = 'release'
        end
    elseif step == 102 or step == 109 or step == 118 then
        press(point,110,16,1)
    elseif step == 103 or step == 106 or step == 110 or step == 113 or step == 116 or step == 119 or step == 122 then
        release(1)
    elseif step == 105 then
        press(point,130,185,1)
    elseif step == 108 then
        assert(clipboard.tab.type=='copy','鼠标复制失败')
    elseif step == 112 then
        press(point,130,253,1)
    elseif step == 115 then
        assert(editTool.pendingPaste=='paste','鼠标粘贴未等待落点')
        press(point,laneX,emptyY,1)
    elseif step == 117 then
        assert(fNote:click(emptyY,1) and not editTool.pendingPaste, '粘贴落点错误')
    elseif step == 121 then
        press(point,130,355,1)
    elseif step == 124 then
        assert(#clipboard.tab.note==0, '取消选中失败')
        press(point,500,350,3)
        point(500,450)
        assert(math.abs(Audio:getCurrentBeat()-1)<0.01,'中键平移错误')
        release(3)
        assert(not play.pan)
        tapKey('tab')
        point(320,25)
    elseif step == 127 or step == 131 then
        press(point,320,25,1)
    elseif step == 128 or step == 132 then
        release(1)
    elseif step == 130 then
        assert(Audio:isPlaying(), '预览鼠标播放失败')
    elseif step == 134 then
        assert(not Audio:isPlaying(), '预览鼠标暂停失败')
        tapKey('tab')
        Audio:seek(0,{pause=true})
        point(100,108)
    elseif step == 137 then
        local before = denom.denom
        love.wheelmoved(0,1)
        assert(denom.denom==before+1,'未响应悬停滚轮')
        denom:to('denom',before)
        tabs:startRename(1)
    elseif step == 140 then
        tabs.list[1].renameBuf.value='35'
        press(point,1147,tabs.layout.tabBar.y+13,1)
    elseif step == 141 then
        release(1)
    elseif step == 143 then
        assert(not tabs:isRenaming() and track.track==1,'取消标签页改名失败')
        press(point,260,15,1)
    elseif step == 144 or step == 147 or step == 155 then
        release(1)
    elseif step == 146 then
        press(point,283,151,1)
    elseif step == 149 then
        assert(require('src.utils.editState').fastScroll)
        point(500,450)
        love.wheelmoved(0,1)
        assert(math.abs(Audio:getCurrentBeat()-settings.contact_roller*4/denom.denom)<0.01,'加速滚动失败')
        Audio:seek(0,{pause=true})
    elseif step == 150 then
        press(point,laneX,noteY,2)
        assert(play.rightPress and not shortcuts.open)
        play.rightPress.time = love.timer.getTime()-0.5
    elseif step == 152 then
        release(2)
        assert(shortcuts.open and item('delete'),'长按未打开删除入口')
    elseif step == 154 then
        pressAction(point,'delete')
    elseif step == 157 then
        assert(not fNote:click(noteY,1) and #clipboard.tab.note==0,'长按删除失败')
        print('PASS: 两种框选方式、菜单复制粘贴、取消选择、中键平移、预览播放暂停')
        local palette = require 'src.objects.editTool.palette'
        assert(palette.active == 'select')
        local function click(x,y)
            press(point,x,y,1)
            release(1)
        end
        local function tool(i)
            click(({448,532,616,685,739,793,847,914,994})[i],16)
        end
        local function place(b,offset)
            click(laneX+(offset or 0),Coord:toY(b))
        end
        -- 半拍间距为 50 像素，让第二个放置点在第一张贴图上方的空白处。
        local previousHeight = settings.note_height
        settings.note_height = 25
        local count = Chart:getNoteCount()
        tool(1)
        place(1)
        place(1.5)
        assert(Chart:getNoteCount()==count+2 and fNote:click(Coord:toY(1),1),'连续放置或整拍吸附失败')
        tool(2)
        place(2)
        assert(Chart:getNote(fNote:click(Coord:toY(2),1)):getType()=='wipe')
        tool(3)
        place(3.5)
        place(4)
        assert(Chart:getNote(fNote:click(Coord:toY(3.5),1)):isHold())
        place(4.5)
        tool(4)
        assert(fNote.hold_type==0)
        local events = Chart:getEventCount()
        for i,kind in ipairs({'x','w','lpos','rpos'}) do
            tool(i+3)
            assert(palette.active==kind)
            place(1,120)
            place(2,120)
            assert(Chart:getEventCount()==events+1 and Chart:getTrackEventCount(1,kind)>0,kind)
            tool(8)
            place(1.5,i*60)
            assert(Chart:getEventCount()==events,'删除事件失败 '..kind)
        end
        local oldFence = track.fence
        track.fence = 4
        tool(4)
        local left = fTrack:get_track_offset()
        click(left+26*settings.track_w_scale,Coord:toY(1))
        local from = fTrack:track_get_near_fence_x()
        assert(fEvent.hold_type==1 and fEvent.local_event:getFrom()==from and fEvent.local_event:getTo()==from)
        local placed = fEvent.local_event
        click(left+74*settings.track_w_scale,Coord:toY(2))
        assert(Chart:getEventCount()==events+1)
        assert(placed:getFrom()==from and placed:getTo()==fTrack:track_get_near_fence_x() and placed:getTo()~=from)
        track.fence = oldFence
        tool(8)
        place(1.5,60)
        place(2)
        assert(not fNote:click(Coord:toY(2),1),'删除工具失败')
        settings.note_height = previousHeight
        tool(9)
        assert(palette.active=='select')
        press(point,laneX,Coord:toY(0.75),1)
        point(laneX,Coord:toY(1.75))
        release(1)
        assert(#clipboard.tab.note==2,'切回框选失败')
        print('PASS: 顶部九种鼠标工具、两段放置和切换取消')
    elseif step == 160 then
        press(point,1178,16,1)
    elseif step == 161 or step == 164 or step == 168 or step == 175 or step == 178 then
        release(1)
    elseif step == 163 then
        assert(require('src.objects.editTool.palette').filterOpen)
        press(point,1080,82,1)
    elseif step == 167 then
        assert(not clipboard.boxTypes.note and clipboard.boxTypes.hold and #clipboard.tab.note==2)
        press(point,1178,16,1)
    elseif step == 170 then
        press(point,laneX,Coord:toY(0.75),1)
        point(laneX,Coord:toY(4.25))
        release(1)
        assert(#clipboard.tab.note==1 and clipboard.tab.note[1]:isHold(),'框选未过滤 Note')
        press(point,laneX,Coord:toY(1),2)
        release(2)
        assert(#clipboard.tab.note==2,'框选筛选干扰了右键')
    elseif step == 174 then
        press(point,1178,16,1)
    elseif step == 177 then
        press(point,1080,51,1)
    elseif step == 180 then
        assert(clipboard.boxTypes.note and clipboard.boxTypes.hold,'全选类型失败')
        press(point,1178,16,1)
    elseif step == 181 then
        release(1)
    elseif step == 183 then
        tabs:addTab()
        tabs.list[2].track = 2
        clipboard.boxTypes.note = false
    elseif step == 185 then
        press(point,tabs:windowX(1)+10,Coord:toY(0.75),1)
        point(tabs:windowX(2)+45,Coord:toY(4.25))
        release(1)
        assert(#clipboard.tab.note==2 and clipboard.tab.note_tabidx[1]==2
            and clipboard.tab.note_tabidx[2]==1,'跨标签筛选的轨道映射错误')
        clipboard.boxTypes.note = true
        print('PASS: 框选类型、保留选区、右键单选、恢复全部及跨标签框选')
        tabs:closeTab(2)
        sidebar:to('nil')
        clipboard:clearSelection()
        Chart:setChart({bpm_list={{bpm=120,beat={0,0,1}}}})
        Chart:load()
        Audio:seek(0,{pause=true})
        track:to('track',1)
        denom:to('scale',1)
        -- 同拍、同值的事件内容相等，侧栏必须选中刚放置的那一条。
        for i=1,4 do
            fEvent:place('x',Coord:toY(1),1,25)
            local added = fEvent.local_event
            fEvent:place('x',Coord:toY(3),1,75)
            assert(rawequal(Chart:getEvent(sidebar.incoming[1]),added))
            assert(rawequal(Chart:getTrackEvent(1,'x',i),added))
        end
        local page = sidebar:getGroup('event')
        page.fromv.value, page.tov.value = '23','78'
        page.transType.value, page.easings_index.value = 2,2
    elseif step == 186 then
        local selected = Chart:getEvent(4)
        assert(selected:getFrom()==23 and selected:getTo()==78 and selected:getEasings()==2)
        assert(Chart:getEvent(1):getFrom()==25 and Chart:getEvent(1):getTo()==75)
        assert(fEvent:get(1,2,true)==23+55*easings[2](0.5))
        local saved = dkjson.decode(Chart:encodeJson()).event[4]
        assert(saved.from==23 and saved.to==78 and saved.trans.easings==2)
        sidebar:to('nil')
        assert(fEvent:click('x',Coord:toY(2),1)==4)
        assert(sidebar:getGroup('event').fromv.value=='23')
        local page = sidebar:getGroup('event')
        page.transType.value, page.transv.value = 1,'0,0.5,1,1'
    elseif step == 187 then
        local selected = Chart:getEvent(4)
        assert(selected:getTransType()=='bezier' and selected:getTransData()[2]==0.5)
        sidebar:to('nil')
        assert(redo:undo() and Chart:getEvent(4):getTransType()=='easings')
        assert(redo:redoOne() and Chart:getEvent(4):getTransData()[2]==0.5)
        fEvent:place('x',Coord:toY(3),1,78)
        fEvent:place('x',Coord:toY(4),1,55)
        assert(fEvent:click('x',Coord:toY(3.05),1)==5,'相邻端点容差抢走了当前事件')
        assert(fEvent:click('x',Coord:toY(2.95),1)==4)
        print('PASS: 重叠事件的侧栏编辑、曲线、轨道取值、序列化及相邻端点选择')
        sidebar:to('nil')
        Chart:setChart({bpm_list={{bpm=120,beat={0,0,1}}},
            track={['1']={start_x=50,start_w=30},['2']={start_x=50,start_w=30}},
            note={{type='note',track=1,beat={1,0,1}},{type='wipe',track=1,beat={2,0,1}},
                {type='hold',track=1,beat={3,0,1},beat2={4,0,1}},
                {type='note',track=2,beat={1,0,1}}},
            event={{type='x',track=1,beat={1,0,1},beat2={3,0,1},from=20,to=80,
                trans={type='easings',easings=1,trans={0,0,1,1}}}}})
        Chart:load()
        play:updateTracks()
    elseif step == 188 then
        local palette = require 'src.objects.editTool.palette'
        -- 两条轨道重叠，左侧音符不能拦截切轨，也不能让放置工具误放。
        local function cycle(value,at)
            for _,id in ipairs({2,1}) do
                press(point,fTrack:to_play_track_x(value),Coord:toY(at),1)
                release(1)
                assert(track.track==id and sidebar.displayed_content~='note',
                    palette.active..' 在游玩区点到音符后未轮选到轨道 '..id)
                assert(fEvent.hold_type==0 and fNote.hold_type==0)
                assert(#clipboard.tab.note==0 and #clipboard.tab.event==0)
            end
        end
        local function hit(x,at,page,index)
            press(point,x,Coord:toY(at),1)
            release(1)
            assert(sidebar.displayed_content==page and sidebar.incoming[1]==index,palette.active..' '..page)
            assert(fEvent.hold_type==0 and fNote.hold_type==0)
        end
        for _,tool in ipairs({'placeNote','placeWipe','placeHold','x','w','lpos','rpos','select'}) do
            palette:choose(tool)
            hit(laneX,1+settings.note_height/200,'note',1)
            hit(laneX+60,2,'event',1)
            hit(laneX,2,'note',3)
            hit(laneX,3.5,'note',4)
            hit(fTrack:to_play_track_x(50),2,'event',1)
            cycle(50,1)   -- Note
            cycle(56,2)   -- Wipe，避开当前轨道的事件曲线
            cycle(50,3.5) -- Hold 中段
            assert(palette.active==tool and Chart:getNoteCount()==4 and Chart:getEventCount()==1)
        end
        -- 单击不选音符，仍能从 Hold 中间拖出选框。
        press(point,fTrack:to_play_track_x(48),Coord:toY(3.25),1)
        point(fTrack:to_play_track_x(52),Coord:toY(3.75))
        release(1)
        assert(clipboard.tab.pos=='play' and #clipboard.tab.note==1 and clipboard.tab.note[1]:isHold())
        clipboard:clearSelection()
        track:to('track',1)
        palette:choose('x')
        tapKey('capslock')
        assert(directEventEditing.open)
        hit(fTrack:to_play_track_x(50),2,'event',1)
        cycle(56,2)
        tapKey('capslock')
        assert(not directEventEditing.open)
        press(point,laneX+60,Coord:toY(3.1),1)
        release(1)
        assert(fEvent.hold_type==1,'事件端点外的空白应能放置')
        palette:choose('placeHold')
        press(point,laneX,Coord:toY(0.5),1)
        release(1)
        assert(fNote.hold_type==1)
        hit(laneX+60,2,'event',1)
        palette:choose('w')
        press(point,laneX+120,Coord:toY(1),1)
        release(1)
        assert(fEvent.hold_type==1)
        hit(laneX,1,'note',1)
        tabs:addTab()
        tabs.list[2].track=2
        hit(tabs:windowX(2)+30,1,'note',2)
        hit(tabs:windowX(1)+90,2,'event',1)
        tabs:closeTab(2)
        palette:choose('delete')
        press(point,laneX+60,Coord:toY(2),1)
        release(1)
        assert(Chart:getEventCount()==0 and sidebar.displayed_content~='event')
        press(point,laneX,Coord:toY(1),1)
        release(1)
        assert(Chart:getNoteCount()==3 and sidebar.displayed_content~='note')
        print('PASS: 游玩区单击音符轮选轨道，编辑列点选属性，空白处放置，删除工具直接删除')
        local palette = require 'src.objects.editTool.palette'
        palette:choose('placeHold')
        require('src.objects.editTool.effectMode'):toggle()
        assert(palette.active=='select')
    elseif step == 189 then
        local palette = require 'src.objects.editTool.palette'
        local function click(x,y)
            press(point,x,y,1)
            release(1)
        end
        local tools = {443,515,607,735,845}
        local initial = {1,0,100,100,0}
        for i,kind in ipairs({'scroll','jump','track_alpha','track_line_alpha','rotate'}) do
            click(tools[i],16)
            assert(palette.active==kind and fEvent.hold_type==0,kind)
            -- 特意点下一列的空白处，最后一个效果在 Play 区放置。
            local x = i==5 and 400 or laneX+i*play.layout.edit.interval
            click(x,Coord:toY(1))
            assert(fEvent.hold_type==1 and fEvent.local_event:getType()==kind)
            click(x,Coord:toY(2))
            local e = Chart:getEffect(i)
            assert(Chart:getEffectCount()==i and e.type==kind and e.from==initial[i] and e.to==initial[i],kind)
        end
        click(laneX,Coord:toY(1.5))
        assert(sidebar.displayed_content=='event' and Chart:getEvent(sidebar.incoming[1]):getType()=='scroll')
        assert(Chart:getEffectCount()==5 and fEvent.hold_type==0)
        click(918,16)
        click(laneX,Coord:toY(1.5))
        assert(Chart:getEffectCount()==4 and palette.active=='delete')
        click(994,16)
        assert(palette.active=='select')
        click(tools[2],16)
        click(laneX,Coord:toY(3))
        assert(fEvent.hold_type==1)
        click(tools[3],16)
        assert(fEvent.hold_type==0 and palette.active=='track_alpha')
        require('src.objects.editTool.effectMode'):toggle()
        assert(palette.active=='select' and Chart:getNoteCount()==3 and Chart:getEventCount()==0)
        click(448,16)
        assert(palette.active=='placeNote')
        print('PASS: 五种效果工具、跨列和预览区放置、单独编辑、删除及返回普通工具')
        clipboard.boxTypes.event=false
        require('src.objects.editTool.effectMode'):toggle()
    elseif step == 191 or step == 200 or step == 205 then
        press(point,1178,16,1)
    elseif step == 192 or step == 195 or step == 198 or step == 201 or step == 206 then
        release(1)
    elseif step == 194 then
        local menu=assert(require('src.ui.controls').popup)
        assert(#menu.items==6 and menu.checked(1))
        for i,key in ipairs({'lane.scroll','lane.jump','track_alpha','track_line_alpha','lane.rotate'}) do
            assert(menu.items[i+1]==i18n:get(key) and menu.checked(i+1),key)
        end
        press(point,1080,51,1) -- 取消全部效果
    elseif step == 197 then
        for _,kind in ipairs(Chart:getEffectLanes()) do assert(not clipboard.boxTypes[kind]) end
        press(point,1080,111,1) -- 只选跳跃
    elseif step == 203 then
        local function box(x)
            press(point,x+5,Coord:toY(0.75),1)
            point(x+play.layout.edit.interval*5-5,Coord:toY(2.25))
            release(1)
            assert(#clipboard.tab.event==1 and clipboard.tab.event[1]:getType()=='jump')
        end
        box(play.layout.edit.x)
        tabs:addTab()
        box(tabs:windowX(1))
        tabs:closeTab(2)
        local mode=require('src.objects.editTool.effectMode')
        mode:toggle()
        assert(not clipboard.boxTypes.event and clipboard.boxTypes.note and clipboard.boxTypes.event_group)
        mode:toggle()
        assert(clipboard.boxTypes.jump and not clipboard.boxTypes.rotate)
        mode:toggle()
    elseif step == 208 then
        local menu=assert(require('src.ui.controls').popup)
        assert(menu.items[2]=='Note' and menu.items[5]=='Event' and not menu.checked(5))
        clipboard.boxTypes.event=true
        print('PASS: 效果框选菜单、全选开关、单页和多页过滤、普通模式独立勾选')
        return true
    end
end
