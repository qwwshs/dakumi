io.stdout:setvbuf('no')
function love.errorhandler(message)
    print(debug.traceback(tostring(message)))
    return function() return 1 end
end
local project = love.filesystem.getWorkingDirectory()
package.path = project .. '/?.lua;' .. project .. '/?/init.lua;' .. package.path
local nativefs = require('src.utils.nativefs')
assert(nativefs.mount(project))
local rawUnmount = nativefs.unmount
nativefs.unmount = function(path)
    if path == nil or path == project then return true end
    return rawUnmount(path)
end
local rawOpen = io.open
local dummyFile = {write = function() return true end, close = function() return true end}
io.open = function(path, mode)
    if mode and (mode:find('w') or mode:find('a')) then return dummyFile end
    if path:find('users[/\\]') then return nil end
    return rawOpen(path, mode)
end
nativefs.write = function() return true end
nativefs.createDirectory = function() return true end
nativefs.getDirectoryItemsInfo = function() return {} end
nativefs.remove = function() error('unexpected deletion') end
local rawRead, rawList = nativefs.read, nativefs.getDirectoryItems
nativefs.read = function(path, ...)
    if path:find('users[/\\]') then return nil end
    return rawRead(path, ...)
end
nativefs.getDirectoryItems = function(path)
    if path:find('users') then return {} end
    return rawList(path)
end
love.filesystem.getSource = function() return project end
love.filesystem.getSourceBaseDirectory = function() return project end
love.filesystem.isFused = function() return false end
love.window.setMode = function() return true end
love.window.showMessageBox = function() return 1 end
love.system.openURL = function() return true end
-- 保持测试主循环，不启用游戏的错误自动保存。
local run = love.run
local ok, err = xpcall(assert(loadfile(project .. '/main.lua')), debug.traceback)
if not ok then
    print(err)
    love.event.quit(1)
    return
end
love.run = run
local gameLoad, gameUpdate, gameDraw = love.load, love.update, love.draw
local frame = -19
function love.errorhandler(message)
    print(debug.traceback(tostring(message)))
    local report=rawOpen(project..'/.zcode/editor_input_love.txt','w')
    if report then report:write(debug.traceback(tostring(message))); report:close() end
    love.event.quit(1)
    return function() return 1 end
end

local slider = require('src.objects.play.slider')
local ChartService = require('src.services.chartService')
local AudioService = require('src.services.audioService')
local shortcutCase = require('tests.editor_input_love.shortcuts')
local results = {}
function love.load()
    gameLoad({})
    ChartService:setChart({bpm_list={{bpm=120,beat={0,0,1},linear_ramp=0}}, event={}, note={}})
    ChartService:load()
    local data = love.sound.newSoundData(882000, 44100, 16, 1)
    AudioService:setSource(love.audio.newSource(data, 'static'))
    AudioService:setSoundData(data)
    AudioService:seek(3)
    room:to('edit')
end
-- 隐藏窗口可能大于 CI 桌面，系统光标会被裁剪到屏幕边缘。
local pointerX, pointerY = 0, 0
function love.mouse.getPosition() return pointerX, pointerY end
local function point(x, y)
    pointerX, pointerY = x, y
    love.mousemoved(x, y, 0, 0, false)
end
local function pointTool(name)
    if demo.open and name == 'library' then
        local r = demo.layout.backButton
        return point(r.x+r.w/2,r.y+r.h/2)
    end
    local ly = editTool.layout
    for _, action in ipairs(ly.actions) do
        if action[1] == name then
            point(action[2]+action[3]/2, ly.y+ly.buttonY+ly.buttonH/2)
            return
        end
    end
    error('缺少工具栏按钮 '..name)
end

local function tapKey(key)
    love.keypressed(key, key, false)
    love.keyreleased(key, key)
end

function love.update(dt)
    frame = frame + 1
    if frame >= -7 and frame <= 0 then
        local style = ({'github','brutalist','dakumi','material'})[math.floor((frame+7)/2)+1]
        settings.ui_style = style
        setUiTheme(frame % 2 == 0 and 'dark' or 'light')
        local colors = require 'config.colors.theme'
        assert(colors.style == style and colors.widgetStyle().button.rounding ==
            ({github=6,brutalist=0,dakumi=0,material=16})[style])
    end
    Nui:frameBegin()
    gameUpdate(0.016)
    Nui:frameEnd()
    if frame == -18 then
        sidebar:to('settings')
    elseif frame == -17 then
        local ctx=require 'src.ui.controls'
        local page=sidebar:getGroup('settings')
        local field=page.setting_type[2]
        assert(field[1]=='ui_style')
        for _,item in ipairs(ctx.items) do
            if item.id:find(tostring(field),1,true) then
                point(item.x+20,item.y+item.h/2)
                love.mousepressed(mouse.x,mouse.y,1,false,1)
                love.mousereleased(mouse.x,mouse.y,1,false,1)
                break
            end
        end
    elseif frame == -16 then
        local popup=assert(require('src.ui.controls').popup,'settings select did not open')
        assert(#popup.items==4 and popup.bounds.y+popup.bounds.h<=WINDOW.h)
        point(popup.bounds.x+40,popup.bounds.y+popup.row*3+15)
        love.mousepressed(mouse.x,mouse.y,1,false,1)
        love.mousereleased(mouse.x,mouse.y,1,false,1)
    elseif frame == -15 then
        local field=sidebar:getGroup('settings').setting_type[2]
        assert(field.value==4 and not require('src.ui.controls').popup,'settings select not applied')
        field.value=1
        sidebar:to('nil')
        print('PASS: sidebar theme selection, same-frame click and popup bounds')
    elseif frame == -12 then
        AudioService:pause()
        point(102,110)
        love.mousepressed(mouse.x,mouse.y,1,false,1)
    elseif frame == -11 then
        love.mousereleased(mouse.x,mouse.y,1,false,1)
    elseif frame == -10 then
        assert(require('src.ui.controls').text==denom.useToDenom,'number entry did not acquire focus')
        tapKey('space')
        assert(not AudioService:isPlaying(),'text focus leaked Space to playback')
        pointTool('play pause')
        love.mousepressed(mouse.x,mouse.y,1,false,1)
        love.mousereleased(mouse.x,mouse.y,1,false,1)
    elseif frame == -9 then
        assert(AudioService:isPlaying() and not require('src.ui.controls').text,'button failed to clear text focus')
        AudioService:pause()
    elseif frame == -8 then
        assert(not require('src.ui.controls').text,'text focus returned without a click')
        print('PASS: text focus, shortcut isolation and pointer transfer')
    elseif frame == -4 then
        AudioService:pause()
        pointTool('play pause')
        love.mousepressed(mouse.x,mouse.y,1,false,1)
        point(700,70)
        love.mousereleased(mouse.x,mouse.y,1,false,1)
        assert(not AudioService:isPlaying(), 'dragging out should cancel playback')
    elseif frame == -3 then
        AudioService:pause()
        pointTool('play pause')
        love.mousepressed(mouse.x,mouse.y,1,false,1)
    elseif frame == -2 then
        assert(not AudioService:isPlaying(), 'toolbar triggered before release')
        love.mousereleased(mouse.x,mouse.y,1,false,1)
    elseif frame == -1 then
        assert(AudioService:isPlaying(), 'release toggled playback twice')
        AudioService:pause()
        pointTool('play pause')
        love.mousepressed(mouse.x,mouse.y,2,false,1)
        love.mousereleased(mouse.x,mouse.y,2,false,1)
    elseif frame == 0 then
        assert(not AudioService:isPlaying(), 'right click toggled playback')
        pointTool('play pause')
        love.mousepressed(mouse.x,mouse.y,1,false,1)
        love.mousereleased(mouse.x,mouse.y,1,false,1)
    elseif frame == 1 then
        assert(AudioService:isPlaying(), 'quick toolbar click did not play')
        pointTool('play pause')
        love.mousepressed(mouse.x,mouse.y,1,false,1)
        love.mousereleased(mouse.x,mouse.y,1,false,1)
    elseif frame == 2 then
        assert(not AudioService:isPlaying(), 'quick toolbar click did not pause')
        point(slider.x+10, slider.y+slider.h*0.5)
        love.mousepressed(mouse.x, mouse.y, 1, false, 1)
        results.dragStart = slider.down
        point(500, slider.y+slider.h*0.25)
    elseif frame == 3 then
        results.dragTime = AudioService:getCurrentTime()
        love.mousereleased(mouse.x, mouse.y, 1, false, 1)
    elseif frame == 4 then
        results.dragStopped = not slider.down
        point(1050, 500)
        results.singleBefore = AudioService:getCurrentBeat()
        love.wheelmoved(0, 1)
        results.singleAfter = AudioService:getCurrentBeat()
        tabs:addTab()
    elseif frame == 6 then
        point(1050, 500)
        results.tabsBefore = AudioService:getCurrentBeat()
        love.wheelmoved(0, 1)
        results.tabsAfter = AudioService:getCurrentBeat()
    elseif frame == 7 then
        sidebar:to('track')
        point(1500, 500)
        local before = AudioService:getCurrentBeat()
        love.wheelmoved(0, -1)
        results.sidebarNoSeek = AudioService:getCurrentBeat() == before
    elseif frame == 8 then
        for key, value in pairs(results) do print(key .. '=' .. tostring(value)) end
        assert(results.dragStart, 'progress drag did not start')
        assert(math.abs(results.dragTime - 15) < 0.001, 'progress drag did not follow the mouse')
        assert(results.dragStopped, 'progress drag remained active after release')
        assert(results.singleAfter > results.singleBefore, 'single edit wheel was blocked')
        assert(results.tabsAfter > results.tabsBefore, 'tabbed edit wheel was blocked')
        assert(results.sidebarNoSeek, 'sidebar wheel leaked into chart time')
        tabs:closeTab(2)
        assert(ChartService:putCustomTrans('context curve', 'return t*t'))
        local Event = require('src.models.Event')
        ChartService:add(Event.new({type='x', track=1, beat={10,0,1}, beat2={20,0,1},
            from=40, to=60, trans={type='easings', easings=1, trans={0,0,1,1}}}))
        sidebar:to('event', 1)
        assert(play:getObject('directEventEditing') == directEventEditing)
        assert(not PluginManager:getPlugin('directEventEditing'))
        point(500, 500)
        tapKey('capslock')
        assert(directEventEditing.open, 'CapsLock failed to open built-in direct editing')
        settings.wavfrom, settings.spectrogram = 1, 1
    elseif frame == 10 then
        point(slider.x+10, slider.y+slider.h*0.5)
        love.mousepressed(mouse.x, mouse.y, 1, false, 1)
        assert(slider.down, 'direct event editing host blocked the progress drag')
        point(500, slider.y+slider.h*0.25)
    elseif frame == 11 then
        assert(math.abs(AudioService:getCurrentTime() - 15) < 0.001)
        love.mousereleased(mouse.x, mouse.y, 1, false, 1)
    elseif frame == 12 then
        point(500, 500)
        local before = AudioService:getCurrentBeat()
        love.wheelmoved(0, 1)
        assert(AudioService:getCurrentBeat() > before, 'direct event editing host blocked the time wheel')
    elseif frame == 13 then
        point(500, 500)
        love.mousepressed(mouse.x, mouse.y, 2, false, 1)
        assert(not slider.down, 'right click unexpectedly started progress dragging')
    elseif frame == 14 then
        love.mousereleased(mouse.x, mouse.y, 2, false, 1)
    elseif frame == 15 then
        assert(require('src.objects.play.shortcuts').open, 'context menu did not open on right click')
    elseif frame == 16 then
        local menu = require('src.objects.play.shortcuts')
        local actions = {}
        for _, row in ipairs(menu.rows) do actions[row.action] = true end
        assert(actions.placeNote and actions.undo and actions.dragHead and actions.trackUp)
        assert(menu.rows[1].action.label == 'switch trans type')
        point(menu.x+20, menu.y+15)
        love.mousepressed(mouse.x, mouse.y, 1, false, 1)
    elseif frame == 18 then
        love.mousereleased(mouse.x, mouse.y, 1, false, 1)
        local event = ChartService:getEvent(1)
        assert(event:getTransType() == 'custom' and event:getCustomTrans() == 'context curve',
            'context menu did not switch to the custom transition')
        assert(math.abs(fEvent:getTrans(event, 0.5) - 0.25) < 0.00001)
    elseif frame == 20 then
        assert(not require('src.objects.play.shortcuts').open, 'context menu remained open after choosing an item')
        point(1050, 500)
        local before = AudioService:getCurrentBeat()
        love.wheelmoved(0, 1)
        assert(AudioService:getCurrentBeat() > before, 'time wheel remained blocked after closing the context menu')
        sidebar:getGroup('event').timeOffsetV.value = '125'
    elseif frame == 21 then
        local e = ChartService:getEvent(1)
        assert(e:getTimeOffset() == 125 and math.abs(e:getBeatValue() - 10.25) < 0.00001)
        sidebar:getGroup('event').timeOffsetV.value = '0'
    elseif frame == 22 then
        assert(ChartService:getEvent(1):getTimeOffset() == 125)
        assert(sidebar:getGroup('event').timeOffsetV.error == 'time_offset_invalid')
        sidebar:getGroup('event').timeOffsetV.value = ''
    elseif frame == 23 then
        assert(ChartService:getEvent(1):getTimeOffset() == 0)
        local Note = require('src.models.Note')
        ChartService:add(Note.new({type='hold',beat={10,0,1},beat2={12,0,1}}))
        sidebar:to('note', 1)
        sidebar:getGroup('note').timeOffsetV.value = '250'
    elseif frame == 24 then
        local n = ChartService:getNote(1)
        assert(n:getTimeOffset() == 250 and math.abs(n:getBeatValue() - 10.5) < 0.00001)
        sidebar:getGroup('note').timeOffsetV.value = ''
    elseif frame == 25 then
        assert(ChartService:getNote(1):getTimeOffset() == 0)
        require('tests.editor_input_love.offset_render')()
        require('tests.editor_input_love.direct_tracks')(point)
        print('PASS: progress drag, edit wheel, context menu and real Nuklear note/event time-offset fields')
    elseif frame == 26 then
        local mode=require('src.objects.editTool.effectMode')
        local Event=require('src.models.Event')
        ChartService:add(Event.new({type='x',beat={0,0,1},beat2={20,0,1},track=1,from=50,to=50}))
        mode:toggle()
        assert(ChartService:isEditingEffect())
        assert(table.concat(trackSequence,',')=='scroll,jump,track_alpha,track_line_alpha,rotate')
        assert(tabs.layout.lane[1]=='scroll' and tabs.layout.lane[5]=='rotate')
        local Coord=require('src.services.coordinateService')
        fEvent:place('scroll',Coord:toY(10),1)
        fEvent:place('scroll',Coord:toY(12),1)
        assert(ChartService:getEffectCount()==1 and ChartService:getChartEventCount()==1)
        assert(sidebar.displayed_content=='event')
        sidebar:getGroup('event').fromv.value='2'
        sidebar:getGroup('event').tov.value='3'
    elseif frame == 27 then
        local effect=ChartService:getEffect(1)
        assert(effect.type=='scroll' and effect.track==1 and effect.from==2 and effect.to==3)
        sidebar:getGroup('event').timeOffsetV.value='125'
    elseif frame == 28 then
        assert(ChartService:getEffect(1).time_offset==125)
        sidebar:to('nil')
        local before=ChartService:getEffect(1)
        redo:undo()
        assert(ChartService:getEffect(1).time_offset==nil and ChartService:getEffect(1).from==1)
        redo:redoOne()
        assert(table.eq(ChartService:getEffect(1),before))
        local cb=require('src.utils.clipboard')
        cb.tab=table.copy(cb.meta)
        cb.tab.type,cb.tab.pos='copy','edit'
        ctrl:copy_add(ChartService:getEvent(1),'event',1,1)
        point(play.layout.edit.x+5,require('src.services.coordinateService'):toY(14))
        local oldInput=input
        input=function(name) return name=='paste' end
        iskeyboard.ctrl=true
        ctrl:keypressed('v')
        input=oldInput; iskeyboard.ctrl=false
        assert(ChartService:getEffectCount()==2, 'effect paste did not write to effect')
        assert(ChartService:getChartEventCount()==1, 'effect paste changed ordinary events')
        cb.tab=table.copy(cb.meta)
        cb.tab.pos='edit'
        ctrl:copy_add(ChartService:getEvent(2),'event',1,1)
        input=function(name) return name=='deleteSelect' end
        iskeyboard.ctrl=true
        ctrl:keypressed('d')
        input=oldInput; iskeyboard.ctrl=false
        assert(ChartService:getEffectCount()==1, 'effect bulk delete failed')
        tabs:addTab()
        assert(tabs.list[2].edit.scroll and tabs:getLane(tabs:windowX(2)+1,tabs.layout.region.y+20))
        tabs:closeTab(2)
        require('src.objects.editTool.effectMode'):toggle()
        assert(not ChartService:isEditingEffect() and trackSequence[1]=='note' and trackSequence[5]=='rpos')
        assert(ChartService:getEventCount()==1 and ChartService:getEvent(1):getType()=='x')
        assert(ChartService:getEffectCount()==1)
        print('PASS: effect editor lanes, real placement/sidebar fields, time offset, undo/redo and exit isolation')
    elseif frame == 29 or frame == 32 then
        local bounds=require('src.objects.editTool.effectMode').buttonBounds
        assert(bounds and bounds.w>0 and bounds.h>0, 'effect toolbar button has no bounds')
        point(bounds.x+bounds.w/2,bounds.y+bounds.h/2)
        love.mousepressed(mouse.x,mouse.y,1,false,1)
    elseif frame == 30 or frame == 33 then
        love.mousereleased(mouse.x,mouse.y,1,false,1)
    elseif frame == 31 then
        assert(ChartService:isEditingEffect(), 'effect toolbar button did not enter editing')
    elseif frame == 34 then
        assert(not ChartService:isEditingEffect(), 'effect toolbar button did not exit editing')
        print('PASS: real Nuklear effect toolbar enter/exit buttons, copy/paste and bulk delete')
        sidebar:to('preference')
        local pref=sidebar:getGroup('preference')
        assert(pref.jumpMode.value==1)
        pref.jumpMode.value=2
        pref.jumpUnit.value=2
        results.oldTip=ui.tip
        ui.tip=function(self,text,...)
            if text==i18n:get('save') then return true end
            return results.oldTip(self,text,...)
        end
    elseif frame == 35 then
        ui.tip=results.oldTip
        assert(ChartService:getPreferenceField('jump_mode')=='cumulative')
        assert(ChartService:getPreferenceField('jump_unit')=='ms')
        redo:undo()
        assert(ChartService:getPreferenceField('jump_mode')=='current')
        assert(ChartService:getPreferenceField('jump_unit')=='beat')
        redo:redoOne()
        assert(ChartService:getPreferenceField('jump_mode')=='cumulative')
        assert(ChartService:getPreferenceField('jump_unit')=='ms')
        local json=dkjson.decode(ChartService:encodeJson())
        assert(json.preference.jump_mode=='cumulative')
        assert(json.preference.jump_unit=='ms')
        sidebar:to('preference')
        assert(sidebar:getGroup('preference').jumpMode.value==2)
        assert(sidebar:getGroup('preference').jumpUnit.value==2)
        print('PASS: real preference panel jump mode save, serialization, undo/redo and reopen')
        require('tests.editor_input_love.import_plugins')()
        ChartService:setChart({}); ChartService:load()
        sidebar:to('custom transitions')
        local page=sidebar:getGroup('custom transitions')
        page.name.value='UI curve'
        page.source.value='local a = t * t\nreturn a'
    elseif frame == 36 then
        local page=sidebar:getGroup('custom transitions')
        assert(page.codeBounds.h==sidebar.layout.custom_trans.code_height)
        point(page.codeBounds.x+20,page.codeBounds.y+20)
        love.mousepressed(mouse.x,mouse.y,1,false,1)
    elseif frame == 37 then
        love.mousereleased(mouse.x,mouse.y,1,false,1)
        love.keypressed('return','return',false)
    elseif frame == 38 then
        love.keyreleased('return','return')
    elseif frame == 39 then
        local page=sidebar:getGroup('custom transitions')
        local _,lines=page.source.value:gsub('\n','')
        assert(lines>=2,'Enter did not add a newline in the multi-line editor')
        page.source.value='local a = t * t\nreturn a'
        point(page.saveBounds.x+page.saveBounds.w/2,page.saveBounds.y+page.saveBounds.h/2)
        love.mousepressed(mouse.x,mouse.y,1,false,1)
    elseif frame == 40 then
        love.mousereleased(mouse.x,mouse.y,1,false,1)
    elseif frame == 41 then
        assert(ChartService:getCustomTrans('UI curve')=='local a = t * t\nreturn a')
        ChartService:addEvent(require('src.models.Event').new({track=1,type='x',beat={0,0,1},beat2={2,0,1},
            from=0,to=100,trans={type='custom',custom='UI curve'}}))
        sidebar:to('event',1)
        assert(sidebar:getGroup('event').transType.value==3)
    elseif frame == 42 then
        assert(ChartService:getEvent(1):getCustomTrans()=='UI curve')
        assert(math.abs(fEvent:getTrans(ChartService:getEvent(1),0.5)-0.25)<0.00001)
        sidebar:to('custom transitions')
        sidebar:getGroup('custom transitions'):select('UI curve')
        assert(sidebar:getGroup('custom transitions').source.value=='local a = t * t\nreturn a')
        print('PASS: real Nuklear multi-line custom transition, save button, event selection and reopen')
        sidebar:to('track edit',2)
    elseif frame == 43 then
        local page=sidebar:getGroup('track edit')
        assert(page.startValues.start_x.value=='')
        page.startValues.start_x.value='50'
        page.startValues.start_w.value='20'
    elseif frame == 44 then
        assert(ChartService:getTrackField(2,'start_x')==50 and ChartService:getTrackField(2,'start_w')==20)
        local x,w=fEvent:get(2,1)
        assert(x==50 and w==20)
        assert(dkjson.decode(ChartService:encodeJson()).track['2'].start_w==20)
        sidebar:to('nil')
        assert(redo:undo() and ChartService:getTrackField(2,'start_x')==nil)
        assert(redo:redoOne() and ChartService:getTrackField(2,'start_x')==50)
        sidebar:to('track edit',2)
        assert(sidebar:getGroup('track edit').startValues.start_w.value=='20')
    elseif frame == 45 then
        sidebar:getGroup('track edit').startValues.start_w.value=''
    elseif frame == 46 then
        assert(ChartService:getTrackField(2,'start_w')==nil)
        sidebar:to('nil')
        assert(redo:undo() and ChartService:getTrackField(2,'start_w')==20)
        print('PASS: real track initial fields, clear, reopen, display, serialization and undo/redo')
        assert(sidebar:getGroup('声部分离'), 'Demucs 插件未自动注册')
        sidebar:to('声部分离')
    elseif frame == 48 then
        assert(sidebar.displayed_content=='声部分离')
        sidebar:to('nil')
        print('PASS: real Demucs sidebar registration and rendering')
        -- 模拟取消，检查预览的返回按钮与曲库按钮重叠时，同一次点击只触发一层。
        results.prompts = 0
        love.window.showMessageBox = function()
            results.prompts = results.prompts + 1
            return 3
        end
        AudioService:seek(0, {pause=true})
        ChartService:add(require('src.models.Note').new({type='note', track=2, beat={4,0,1}}))
        sidebar:to('event', 1)
        directEventEditing.open = true
        results.tabs, results.track = tabs.list, track.track
        assert(room:findContainer('edit/demo') == demo, '原有预览插件路径失效')
        pointTool('preview')
        love.mousepressed(mouse.x, mouse.y, 1, false, 1)
    elseif frame == 49 or frame == 57 or frame == 60 then
        love.mousereleased(mouse.x, mouse.y, 1, false, 1)
    elseif frame == 51 then
        assert(demo.open and room:getRoom(room.__type) == demo, '全屏预览未接管场景')
        -- 新增的编辑对象无需了解预览，也不应该收到输入、更新或绘制。
        local function hidden() error('隐藏的编辑场景仍收到了分发') end
        results.probe = {update=hidden, draw=hidden, keypressed=hidden, mousemoved=hidden,
            mousepressed=hidden, mousereleased=hidden, wheelmoved=hidden, textinput=hidden}
        edit:addObject(results.probe)
        love.wheelmoved(0, 1)
        love.textinput('q')
        point(450, 350)
        local count = ChartService:getNoteCount()
        tapKey('q')
        assert(ChartService:getNoteCount() == count, '预览中触发了放置音符')
        tapKey('space')
        assert(AudioService:isPlaying(), '预览中无法播放')
        tapKey('space')
        assert(not AudioService:isPlaying(), '预览中无法暂停')
        love.mousepressed(mouse.x, mouse.y, 2, false, 1)
    elseif frame == 52 then
        love.mousereleased(mouse.x, mouse.y, 2, false, 1)
        pointTool('library')
    elseif frame == 53 then
        assert(not require('src.objects.play.shortcuts').open, '预览右键打开了编辑器菜单')
        love.mousepressed(mouse.x, mouse.y, 1, false, 1)
    elseif frame == 54 then
        point(450, 350)
        love.mousereleased(mouse.x, mouse.y, 1, false, 1)
        assert(demo.open and results.prompts == 0, '拖出返回按钮松开应取消')
        pointTool('library')
    elseif frame == 56 then
        love.mousepressed(mouse.x, mouse.y, 1, false, 1)
        assert(demo.open, '返回按钮未配对按下与释放')
        edit:deleteObject(results.probe)
    elseif frame == 59 then
        assert(not demo.open and room.__type == 'edit', '返回编辑未生效')
        assert(tabs.list == results.tabs and track.track == results.track and
            sidebar.displayed_content == 'event', '返回编辑重新加载了编辑状态')
        assert(results.prompts == 0 and not edit.returnToLibrary, '返回编辑的点击穿透到曲库')
        pointTool('library')
        love.mousepressed(mouse.x, mouse.y, 1, false, 1)
    elseif frame == 62 then
        assert(results.prompts == 1 and room.__type == 'edit', '单独点击曲库应弹出一次确认')
        point(450, 350)
        tapKey('tab')
        pointTool('library')
    elseif frame == 64 then
        assert(demo.open, 'Tab 未进入预览')
        tapKey('tab')
        assert(not demo.open and results.prompts == 1, '悬停返回按钮时 Tab 未正常退出预览')
        print('PASS: 预览返回按钮、曲库确认和全屏预览快捷键相互独立')
    elseif frame==65 then
        point(39,15)
        love.mousepressed(39,15,1,false,1)
        love.mousereleased(39,15,1,false,1)
    elseif frame==66 then
        local menu=assert(require('src.ui.controls').popup)
        assert(menu.label(2)==i18n:get('menu.render'))
        point(90,89)
        love.mousepressed(90,89,1,false,1)
        love.mousereleased(90,89,1,false,1)
    elseif frame==67 then
        assert(require('src.video.panel').open and not editTool.menuOpen,'文件菜单未打开渲染窗口')
        tapKey('tab')
        assert(not demo.open,'渲染窗口快捷键穿透')
    elseif frame==68 then
        tapKey('escape')
        assert(not require('src.video.panel').open,'渲染窗口未关闭')
    elseif frame > 68 and not results.pickerStart then
        if shortcutCase(frame-68, point, tapKey) then results.pickerStart=frame end
    elseif results.pickerStart and require('tests.editor_input_love.trans_picker')(frame-results.pickerStart,point,tapKey) then
        assert(results.prompts == 1, '菜单外点击触发曲库弹窗')
        local report=rawOpen(project..'/.zcode/editor_input_love.txt','w')
        if report then report:write('PASS: editor input, jump mode/unit, track initial values, history and transition picker\n'); report:close() end
        love.event.quit(0)
    end
end
function love.draw() gameDraw() end
function love.quit() end
