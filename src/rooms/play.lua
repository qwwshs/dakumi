local AudioService = require('src.services.audioService')
local play = group:new('play')
local draw = require 'src.objects.workspace'
local shortcuts = require 'src.objects.play.shortcuts'
local ChartService = require("src.services.chartService")
local CoordinateService = require("src.services.coordinateService")
local ThemeService = require("src.services.themeService")
local editState = require("src.utils.editState")
local preview = require 'src.objects.play.demoPlay'
local direct = require 'src.objects.play.directEventEditing'
play.now_all_track_pos = {} --现在所有轨道的属性
local EffectService = require('src.services.effectService')
play.effect = {} -- 按轨道编号保存当前效果
play.layout = require 'config.layouts.play'
play.colors = require 'config.colors.play'
function play:get_all_track_pos()
    return play.now_all_track_pos
end

function play:get_effect(trackId)
    if not demo.open then return EffectService:defaults() end
    return self.effect[trackId] or EffectService:defaults()
end

function play:get_init_effect()
    return EffectService:defaults()
end

function play:load()
    self('load')
end

function play:mouseInPlay()
    local ly = self.layout
    local top = mouse.x < ly.edit.x-tabs.layout.plusW and tabs:previewTop() or ly.y
    return mouse.x >= ly.x and mouse.x < ly.x+ly.w and mouse.y >= top and mouse.y <= ly.y+ly.h
end

function play:mouseInEdit()
    return math.intersect(mouse.x, mouse.x, self.layout.edit.x, self.layout.edit.x + self.layout.edit.w) and
        math.intersect(mouse.y, mouse.y, self.layout.edit.y, self.layout.edit.y + self.layout.edit.h)
end

function play:mouseInDemo()
    return math.intersect(mouse.x, mouse.x, self.layout.slider.x + self.layout.slider.w, self.layout.demo.x + self.layout.demo.w) and
        math.intersect(mouse.y, mouse.y, self.layout.demo.y, self.layout.demo.y + self.layout.demo.h)
end

function play:update(dt)
    if self.pan then
        if not mouse.down then self.pan = nil else mouse.cursor = 'sizens' end
    end
    local press = self.rightPress
    if press and (not mouse.down or math.abs(mouse.x-press.x)+math.abs(mouse.y-press.y)>6) then
        self.rightPress = nil
    elseif press and love.timer.getTime()-press.time >= 0.4 then
        self.rightPress = nil
        shortcuts:show(press.x,press.y)
    end
    self('update', dt)
    self:updateTracks()
end

-- 编辑和全屏预览共用轨道位置与效果计算，各自只更新当前场景的控件。
function play:updateTracks()
    play.now_all_track_pos = {}
    local all_track = fTrack:track_get_all_track()
    play.effect = demo.open and EffectService:calculate(all_track, AudioService:getCurrentBeat()) or {}
    for i = 1, #all_track do
        local x, w = fEvent:get(all_track[i], AudioService:getCurrentBeat())
        local track_x, track_w = fTrack:to_play_track(x, w)
        play.now_all_track_pos[all_track[i]] = { x = x, w = w, track_x = track_x, track_w = track_w }
    end
end

function play:draw()
    -- 明暗主题共用深色谱面，保证自定义贴图及波形对比度。
    local demoColor = ThemeService:editorColor(settings.theme, 'demo_background')
    if demoColor or settings.theme == 'light' then
        draw.box(demoColor or {0.11,0.13,0.18}, self.layout.demo.x, self.layout.demo.y,
            self.layout.demo.w, self.layout.demo.h)
    end
    love.graphics.setColor(1, 1, 1, settings.bg_alpha / 100)

    if bg then -- 背景存在就显示
        --图像范围限制函数
        local function myStencilFunction()
            love.graphics.rectangle("fill", self.layout.demo.x, self.layout.demo.y, self.layout.demo.x +
                self.layout.demo.w, self.layout.demo.h)
        end

        love.graphics.stencil(myStencilFunction, "replace", 1)
        love.graphics.setStencilTest("greater", 0)

        local bg_width, bg_height = bg:getDimensions() -- 得到宽高
        local bg_scale_h = WINDOW.h / bg_height
        local bg_scale_w = bg_scale_h

        love.graphics.draw(bg, self.layout.x + self.layout.w / 2 - (bg_width * bg_scale_w) / 2, 0, 0, bg_scale_w,
            bg_scale_h) --居中显示

        love.graphics.setStencilTest()
    end


    self('draw')

    if ChartService:isEditingEffect() or not tabs:isSingle() then return end
    love.graphics.push('all')
    local top = tabs:previewTop()
    draw.clip(self.layout.slider.w, top, self.layout.demo.w-self.layout.slider.w,
        math.max(0, settings.judge_line_y-top))
    love.graphics.setLineJoin('bevel')
    love.graphics.setLineWidth(2)
    --event渲染 于demo侧
    for _, eventType in pairs(event_property_type) do
        love.graphics.setColor(self.colors.eventInDemo[eventType])
        if not ChartService:hasTrack(track.track) then
            break
        end
        local eventCount = ChartService:getTrackEventCount(track.track, eventType)
        for i = eventCount, 1, -1 do
            local isevent = ChartService:getTrackEvent(track.track, eventType, i)
            local y = CoordinateService:toY(isevent:getBeatValue())
            local y2 = CoordinateService:toY(isevent:getBeat2Value())
            if not (y2 > WINDOW.h or y < 0) then
                local from = fTrack:to_play_track_x(isevent:getFrom())
                local delta = fTrack:to_play_track_x(isevent:getTo()) - from
                local points = {}
                for k = 0, 100 do
                    points[#points+1] = from + fEvent:getTrans(isevent, k/100)*delta
                    points[#points+1] = y + (y2-y)*k/100
                end
                love.graphics.line(points)
            elseif y2 > WINDOW.h then
                break
            end
        end
    end

    --栅栏绘制
    local x_offset = ChartService:getPreferenceField('x_offset')
    local event_scale = ChartService:getPreferenceField('event_scale')
    local track_start_x = fTrack:to_play_track(-x_offset, 0)
    local track_end_x = fTrack:to_play_track(-x_offset + event_scale, 0)
    local track_width = track_end_x - track_start_x

    if track.fence > 0 then
        local spacing = track_width/track.fence
        if math.abs(spacing) >= 2 then
            for i = 0, track.fence do
                draw.box(self.colors.fence, math.floor(track_start_x + spacing*i), top, 1, WINDOW.h-top)
            end
        end
        if self:mouseInPlay() and self:mouseInDemo() then
            local selected = track_start_x + spacing*fTrack:track_get_near_fence()
            draw.box(self.colors.cyan_bright, selected, top, 1, WINDOW.h-top)
        end
    end
    love.graphics.pop()
end

function play:keypressed(key)
    if not math.intersect(mouse.x, mouse.x, self.layout.x, self.layout.x + self.layout.w) then --限制范围
        return
    end
    if tabs and tabs:isRenaming() then --重命名时按键只交给标签页
        return
    end
    self('keypressed', key)
end

function play:wheelmoved(x, y)
    if not math.intersect(mouse.x, mouse.x, self.layout.x, self.layout.x + self.layout.w) then --限制范围
        return
    end
    self('wheelmoved', x, y)
end

-- 编辑列可点选音符与事件，游玩区只编辑事件曲线。放置时未命中要保留起点。
function play:editAt(x, y, index, lane, placing)
    local single = tabs:isSingle()
    if lane then
        if not single and not tabs.list[index].edit[lane] then return false end
        local id = single and track.track or tabs:getTabTrack(tabs.list[index])
        local kind, hit
        if lane == 'note' then
            if ChartService:isEditingEffect() or ChartService:isEditingEventGroup() then return false end
            kind, hit = 'note', fNote:hitAt(y, id)
        else
            kind, hit = 'event', fEvent:hitAt(lane, y, id)
        end
        if not hit then
            if not placing then sidebar:to('nil') end
            return false
        end
        sidebar:to(kind, hit)
    elseif single and self:mouseInDemo() and y >= tabs:previewTop() and y <= settings.judge_line_y then
        local at = CoordinateService:yToBeat(y)
        if not direct:selectCurve(x, at) then
            -- 框选工具直接走下方切轨逻辑。放置工具仅检查音符占位，避免切轨时误放。
            if not placing or ChartService:isEditingEffect() or ChartService:isEditingEventGroup() then return false end
            if not preview:hasNoteAt(x, y, at) then return false end
            self:selectTrackAt(x, y)
        end
    else
        return false
    end
    fNote:holdCleanUp()
    fEvent:cleanUp()
    hold_place = false
    return true
end

function play:mousepressed(x, y, button, istouch, presses)
    --限制范围（包含标签条与拖动条）
    if not self:mouseInPlay() then
        return
    end
    if self.pan then return end
    if button == 3 then
        if y <= settings.judge_line_y and not love.mouse.isDown(1) then
            self.pan = {y=y, beat=AudioService:getCurrentBeat()}
        end
        return
    end
    if button == 2 then
        -- 以下层实际单选结果为准，不重复检测音符和事件。
        local click = {}
        self('mousepressed', x, y, button, istouch, presses, click)
        if not tabs:isRenaming() and not love.mouse.isDown(1) and y <= settings.judge_line_y then
            if click.handled then
                self.rightPress = {x=x,y=y,time=love.timer.getTime()}
            else shortcuts:show(x, y) end
        end
        return
    end
    self('mousepressed', x, y, button, istouch, presses)
    if button ~= 1 or direct.catch_point then return end
    if self:editAt(x, y, tabs:getLane(x, y)) then return end
    if not self:mouseInDemo() or not tabs:isSingle() then return end
    self:selectTrackAt(x, y)
end

function play:selectTrackAt(x, y)
    -- 直观模式按鼠标所在拍命中弯曲轨道，普通模式按判定线快照命中。
    local at = AudioService:getCurrentBeat()
    if editState.demoCaptured then
        if y > settings.judge_line_y then return end
        at = CoordinateService:yToBeat(y)
    end
    local hits, current = {}, 0
    for _, id in ipairs(fTrack:track_get_all_track()) do
        local left, width = fTrack:to_play_track(fEvent:get(id, at))
        local zero = width == 0 and ChartService:getTrackField(id, 'w0thenShow') == 1
        if (width ~= 0 and math.intersect(x, x, left, left+width)) or (zero and math.abs(x-left)<=3) then
            hits[#hits+1] = id
            if id == track.track then current = #hits end
        end
    end
    if #hits > 0 then
        local nextId = hits[current % #hits + 1]
        if nextId ~= track.track and track:to('track', nextId) ~= false
            and editState.demoCaptured and sidebar.displayed_content == 'event' then
            sidebar:to('nil')
        end
    end
end

function play:mousemoved(x,y,...)
    if self.pan then
        local beatValue = self.pan.beat + (y-self.pan.y)/(100*denom.scale)
        AudioService:setCurrentBeat(math.max(0,math.min(AudioService:getAllBeat(),beatValue)),{pause=true})
        return
    end
    self('mousemoved',x,y,...)
end

function play:mousereleased(x, y, button, istouch, presses)
    if button == 3 then self.pan = nil; return end
    if button == 2 then self.rightPress = nil end
    -- 输入路由已配对按下和释放，拖出窗口也必须结束框选。

    self('mousereleased', x, y, button, istouch, presses)
end

function play:settings()
    self('settings')
end

-- 核心对象留出层间隔，插件可在任意两层之间插入。
play:addObject(require 'src.objects.play.note', 10)
play:addObject(require 'src.objects.play.event', 20)
play:addObject(preview, 30)
play:addObject(require 'src.objects.play.demoInEdit', 40)
play:addObject(require 'src.objects.play.denomPlay', 50)
play:addObject(require 'src.objects.play.demoNowX', 60)
play:addObject(require 'src.objects.play.slider', 80)
hit = require 'src.objects.play.hit'
play:addObject(hit, 120)
play:addObject(direct, 130)
_G.directEventEditing = direct -- 兼容读取原对象的扩展
return play
