local AudioService = require('src.services.audioService')
--[[
    模块名: ctrl
    描述: 复制/粘贴/框选管理模块
    作者: qwwshs
    依赖: object, mouse, input, beat, fTrack, fEvent, fNote, chart, sidebar, track, trackSequence, messageBox,
          clipboard (核心, require), eventBus (核心, require)

    实现了 note 和 event 的复制、剪切、粘贴、框选删除功能。
    剪贴板数据本体与纯变换在核心模块 src/utils/clipboard.lua，本插件只承担交互与渲染；
    内部模块不得引用本插件全局，渲染顺序经事件总栈（tabs:edit_content_drawn）衔接。
    支持：
    - 单选（右键点击）
    - 框选（Shift + 左键拖拽）
    - 复制/剪切/粘贴（Ctrl+C/X/V）
    - 取反粘贴（Ctrl+B）
    - 包含 event 的粘贴（Ctrl+A+V）
    - 删除所选（Ctrl+D）
]]

local editState = require 'src.utils.editState'
local ctrl = object:new('ctrl')
local ChartService = require("src.services.chartService")
local Note = require("src.objects.Note")
local Event = require("src.objects.Event")
local CoordinateService = require("src.services.coordinateService")
local NoteSkin = require("src.services.noteSkin")
local clipboard = require("src.utils.clipboard") -- 剪贴板数据本体（核心）
local eventBus = require("src.utils.eventBus")

--- 深拷贝可能包含 Note/Event 对象的表
local function deepCopyWithNotes(tab)
    if tab._data then return tab:copy() end
    local result = {}
    for k, v in pairs(tab) do
        if type(v) == 'table' then
            if v._data then
                result[k] = v:copy()
            else
                result[k] = deepCopyWithNotes(v)
            end
        else
            result[k] = v
        end
    end
    return result
end

-- ============================================================
-- 剪贴板操作辅助函数
-- ============================================================

--- 从剪贴板中移除指定元素
-- @tparam table new_table 要移除的元素
-- @tparam string istype 类型 ("note" 或 "event")
function ctrl:copy_sub(new_table, istype)
    -- 数据本体在核心 clipboard 模块；保留方法供插件间调用与测试兼容
    return clipboard:sub(new_table, istype)
end

--- 向剪贴板添加元素（去重）
-- @tparam table new_table 要添加的元素
-- @tparam string istype 类型 ("note" 或 "event")
-- @tparam number|nil track 元素所在实际轨道
-- @tparam number|nil tabidx 元素所在标签页下标
function ctrl:copy_add(new_table, istype, track, tabidx)
    return clipboard:add(new_table, istype, track, tabidx)
end

--- 检查元素是否在剪贴板中
-- @tparam table new_table 要检查的元素
-- @tparam string istype 类型 ("note" 或 "event")
-- @treturn boolean 是否存在
function ctrl:copy_exist(new_table, istype)
    return clipboard:exist(new_table, istype)
end

--- 获取剪贴板数据
-- @treturn table 剪贴板数据
function ctrl:get_copy()
    return clipboard:get()
end

--- 多标签页收起为单标签页后，改用 demo 区域的跨轨道复制规则。
function ctrl:convertTabsClipboardToPlay()
    return clipboard:convertTabsToPlay()
end

-- ============================================================
-- 粘贴内容变换（粘贴与粘贴预览共用）
-- ============================================================

--- 计算粘贴目标内容：深拷贝剪贴板并应用与 handlePaste 相同的 beat/track 变换
-- 粘贴预览与真实粘贴共用本函数，保证预览位置与粘贴结果一致
-- @tparam boolean flip 是否对 event 数值取反（Ctrl+B）
-- @tparam boolean all 是否包含 event（Ctrl+A+V）
-- @treturn table items 变换后的内容，含 note/event 与各自目标标签页下标
function ctrl:getPasteItems(flip, all)
    local copy_tab2 = deepCopyWithNotes(clipboard.tab)
    local items = {
        note = copy_tab2.note,
        event = copy_tab2.event,
        tabidx_note = {},   -- 与 note 并行的目标标签页下标（仅跨标签页粘贴时使用）
        tabidx_event = {},  -- 与 event 并行的目标标签页下标
    }
    if #items.note == 0 and #items.event == 0 then return items end

    local to_beat = beat:toNearby(CoordinateService:yToBeat(mouse.y))

    -- 粘贴平移基础节拍并保留毫秒偏移；不能用偏移后的排序猜测最早基础节拍。
    local first_beat, firstValue
    for _, kind in ipairs({'note', 'event'}) do
        if kind ~= 'event' or copy_tab2.pos ~= 'play' or all or #items.note == 0 then
            for _, item in ipairs(items[kind]) do
                local value = beat:get(item:getBeat())
                if not firstValue or value < firstValue then first_beat, firstValue = item:getBeat(), value end
            end
        end
    end

    -- 跨标签页粘贴：以鼠标所在标签页为锚点，按标签页下标整体平移。
    -- 鼠标标签页参与了框选 → 内容保持各自原标签页不动；
    -- 未参与 → 最左框选内容平移到鼠标标签页，其余内容依次顺移到后续标签页；
    -- 目标标签页不存在的内容不粘贴；鼠标不在任何标签页上时保持各自原标签页
    local is_tabs_paste = copy_tab2.pos == 'tabs'
    if is_tabs_paste then
        local mouse_ti
        if tabs and not tabs:isSingle() then
            mouse_ti = tabs:getTabAtMouse()
        end
        -- 参照标签页：鼠标标签页参与了框选则以它自身为参照，否则取最左框选标签页
        local ref_ti
        if mouse_ti then
            for i = 1, #items.note do
                if copy_tab2.note_tabidx[i] == mouse_ti then
                    ref_ti = mouse_ti
                    break
                end
            end
            if not ref_ti then
                for i = 1, #items.event do
                    if copy_tab2.event_tabidx[i] == mouse_ti then
                        ref_ti = mouse_ti
                        break
                    end
                end
            end
        end
        if not ref_ti then
            for i = 1, #items.note do
                local t = copy_tab2.note_tabidx[i] or 1
                if not ref_ti or t < ref_ti then ref_ti = t end
            end
            for i = 1, #items.event do
                local t = copy_tab2.event_tabidx[i] or 1
                if not ref_ti or t < ref_ti then ref_ti = t end
            end
        end
        local shift = ref_ti and mouse_ti and (mouse_ti - ref_ti) or 0
        -- 每个内容平移到目标标签页（下标 + 位移），目标标签页不存在则不粘贴
        local function mapTabs(items2, tabidxs)
            local out, outidxs = {}, {}
            for i = 1, #items2 do
                local ti = (tabidxs[i] or 1) + shift
                local tab = tabs and tabs.list[ti]
                if tab then
                    items2[i]:setTrack(tabs:getTabTrack(tab))
                    out[#out + 1] = items2[i]
                    outidxs[#outidxs + 1] = ti
                end
            end
            return out, outidxs
        end
        items.note, items.tabidx_note = mapTabs(items.note, copy_tab2.note_tabidx)
        items.event, items.tabidx_event = mapTabs(items.event, copy_tab2.event_tabidx)
    end

    -- 调整 note 的 beat 和 track
    for i = 1, #items.note do
        local n = items.note[i]
        if copy_tab2.pos ~= 'play' and not is_tabs_paste then
            n:setTrack(track.track)
        end
        n:setBeat(beat:add(beat:sub(n:getBeat(), first_beat), to_beat))
        if n:isHold() then
            n:setBeat2(beat:add(beat:sub(n:getBeat2(), first_beat), to_beat))
        end
    end

    -- 调整 event 的 beat、track 和翻转
    for i = 1, #items.event do
        local isevent = items.event[i]
        if copy_tab2.pos ~= 'play' and not is_tabs_paste then
            isevent:setTrack(track.track)
        end
        isevent:setBeat(beat:add(beat:sub(isevent:getBeat(), first_beat), to_beat))
        isevent:setBeat2(beat:add(beat:sub(isevent:getBeat2(), first_beat), to_beat))
        local need_flip_event = { 'x', 'lpos', 'rpos' }
        if flip and table.find(need_flip_event, isevent:getType()) then
            local center = 2 * (ChartService:getPreferenceField('x_offset') + ChartService:getPreferenceField('event_scale') / 2)
            isevent:setFrom(center - isevent:getFrom())
            isevent:setTo(center - isevent:getTo())
        elseif flip and isevent:getType() == 'event_group' then
            isevent:setFlipHorizontally(1 - isevent:getFlipHorizontally())
        end
    end

    return items
end

-- ============================================================
-- 生命周期方法
-- ============================================================

--- 每帧更新：重置鼠标按下状态
function ctrl:update(dt)
    if not mouse.down then
        clipboard.mouse_start_pos.down = false
    end
end

--- 绘制框选区域和剪贴板标记
function ctrl:draw(drawInTabs)
    -- 多标签页的 edit 内容在 play 之后绘制，选区交由 tabs 在内容之后绘制。
    if tabs and not tabs:isSingle() and not drawInTabs then return end

    local note_h = settings.note_height
    local note_w = play.layout.edit.noteW

    -- 绘制框选矩形
    if clipboard.mouse_start_pos.down then
        love.graphics.setColor(play.colors.cyan_fade)
        love.graphics.rectangle("fill", clipboard.mouse_start_pos.x, clipboard.mouse_start_pos.y,
            mouse.x - clipboard.mouse_start_pos.x, mouse.y - clipboard.mouse_start_pos.y)
        love.graphics.setColor(play.colors.cyan)
        love.graphics.rectangle("line", clipboard.mouse_start_pos.x, clipboard.mouse_start_pos.y,
            mouse.x - clipboard.mouse_start_pos.x, mouse.y - clipboard.mouse_start_pos.y)
    end

    -- 绘制剪贴板中的选中标记
    if clipboard.tab.type ~= "cut" then
        love.graphics.setColor(play.colors.cyan_half)
    else
        love.graphics.setColor(play.colors.white_half)
    end

    -- 标记 edit 区域中的 note
    if tabs and not tabs:isSingle() then
        -- 多标签页：按标签页位置绘制（仅记录过标签页下标的项）
        for i = 1, #clipboard.tab.note do
            local n = clipboard.tab.note[i]
            local ti = clipboard.tab.note_tabidx[i]
            if ti then
                local y = CoordinateService:toY(n:getBeatValue())
                local y2 = y - note_h
                if n:isHold() then
                    y2 = CoordinateService:toY(n:getBeat2Value())
                end
                if y > 0 - note_h and y2 < WINDOW.h + note_h then
                    love.graphics.rectangle("fill", tabs:windowX(ti), y2, note_w, y - y2)
                end
            end
        end
    else
        for i = 1, #clipboard.tab.note do
            local n = clipboard.tab.note[i]
            local y = CoordinateService:toY(n:getBeatValue())
            local y2 = y - note_h
            if n:isHold() then
                y2 = CoordinateService:toY(n:getBeat2Value())
            end
            if n:getTrack() == track.track then
                if y > 0 - note_h and y2 < WINDOW.h + note_h then
                    love.graphics.rectangle("fill", play.layout.edit.x, y2, note_w, y - y2)
                end
            end
        end
    end

    -- 标记 play 区域中的 note
    if clipboard.tab.pos == "play" then
        local all_track_pos = play:get_all_track_pos()
        for i = 1, #clipboard.tab.note do
            local n = clipboard.tab.note[i]
            local trackPos = all_track_pos[n:getTrack()]
            local x, w = fTrack:to_play_track(trackPos.x, trackPos.w)
            local y = CoordinateService:toY(n:getBeatValue())
            local y2 = y
            if n:isHold() then
                y2 = CoordinateService:toY(n:getBeat2Value())
            end
            if y < 0 - note_h then break end
            if math.intersect(y, y2, settings.judge_line_y + note_h, 0 - note_h) and
                (not (y > settings.judge_line_y and n:isFakeNote())) then
                if y ~= y2 and y > settings.judge_line_y then y = settings.judge_line_y end
                if not n:isHold() then
                    love.graphics.rectangle("fill", x, y - note_h, w, note_h)
                else
                    love.graphics.rectangle("fill", x, y, w, y2 - y)
                end
            end
        end
    end

    -- 标记 edit 区域中的 event
    if tabs and not tabs:isSingle() then
        -- 多标签页：按标签页位置与事件类型轨道绘制
        for i = 1, #clipboard.tab.event do
            local e = clipboard.tab.event[i]
            local ti = clipboard.tab.event_tabidx[i]
            if ti then
                local lane_k
                for k = 1, #tabs.layout.lane do
                    if tabs.layout.lane[k] == e:getType() then
                        lane_k = k
                        break
                    end
                end
                if lane_k or e:getType() == 'event_group' then
                    local y = CoordinateService:toY(e:getBeatValue())
                    local y2 = CoordinateService:toY(e:getBeat2Value())
                    local x_pos = tabs:windowX(ti) + play.layout.edit.interval *
                        (e:getType() == 'event_group' and 1 or lane_k - 1)
                    local width = e:getType() == 'event_group' and play.layout.edit.interval * 4 or note_w
                    if math.intersect(y, y2, 0 - note_h, WINDOW.h + note_h) then
                        love.graphics.rectangle('fill', x_pos, y2, width, y - y2)
                    end
                end
            end
        end
    else
        for i = 1, #clipboard.tab.event do
            local e = clipboard.tab.event[i]
            local y = CoordinateService:toY(e:getBeatValue())
            local y2 = CoordinateService:toY(e:getBeat2Value())
            local x_pos = trackSequence:getRange(e:getType())
            if e:getTrack() == track.track then
                if math.intersect(y, y2, 0 - note_h, WINDOW.h + note_h) then
                    local width = e:getType() == 'event_group' and play.layout.edit.interval * 4 or note_w
                    love.graphics.rectangle('fill', x_pos, y2, width, y - y2)
                end
            end
        end
    end

    -- 粘贴预览：复制表有内容时，在粘贴目标位置显示 50% 透明度的 ghost
    if #clipboard.tab.note > 0 or #clipboard.tab.event > 0 then
        self:drawPastePreview()
    end
end

-- ============================================================
-- 粘贴预览绘制
-- ============================================================

--- 绘制粘贴预览：在粘贴目标位置以 50% 透明度显示剪贴板内容的 ghost
-- 目标位置与 handlePaste 共用 getPasteItems 的变换，跟随鼠标（目标 beat/轨道），
-- 支持单编辑窗、多标签页窗口与 play 区域来源三种情况
function ctrl:drawPastePreview()
    local all = input('pasteAll') or input('flipPasteAll')
    local flip = input('flipPaste') or input('flipPasteAll')
    local items = self:getPasteItems(flip, all)

    local note_h = settings.note_height
    local interval = play.layout.edit.interval
    local note_w = interval
    local img_note = isImage.note
    local img_wipe = isImage.wipe
    local img_hold = isImage.hold_head
    local img_body = isImage.hold_body
    local img_tail = isImage.hold_tail
    local is_tabs_paste = clipboard.tab.pos == 'tabs' and tabs and not tabs:isSingle()

    love.graphics.setColor(1, 1, 1, settings.paste_preview_alpha / 100)

    -- note ghost：跟随鼠标 beat，显示在预测的粘贴窗口/轨道上
    for i = 1, #items.note do
        local n = items.note[i]
        local x, w = nil, note_w
        if clipboard.tab.pos == 'play' and not is_tabs_paste then
            -- play 区域来源：保持原轨道，映射到 demo 区 x
            local trackPos = play:get_all_track_pos()[n:getTrack()]
            if trackPos then
                x, w = fTrack:to_play_track(trackPos.x, trackPos.w)
            end
        elseif is_tabs_paste then
            -- 跨标签页粘贴：画在目标标签页窗口上
            local ti = items.tabidx_note[i]
            if ti and tabs and tabs.list[ti] then x = tabs:windowX(ti) end
        else
            -- 单编辑窗：目标轨道为当前轨道
            x = play.layout.edit.x
        end
        if x then
            local y = CoordinateService:toY(n:getBeatValue())
            local y2 = y - note_h
            if n:isHold() then
                y2 = CoordinateService:toY(n:getBeat2Value())
            end
            if math.intersect(y, y2, WINDOW.h + note_h, -note_h) then
                if is_tabs_paste then
                    local r = tabs.layout.region
                    love.graphics.setScissor(tabs:windowX(items.tabidx_note[i]), r.y, tabs.layout.tabW, r.h)
                end
                if n:isNote() then
                    NoteSkin.draw('note', img_note, x, y - note_h, w, note_h)
                elseif n:isWipe() then
                    NoteSkin.draw('wipe', img_wipe, x, y - note_h, w, note_h)
                else -- hold：头/身/尾
                    NoteSkin.draw('hold_head', img_hold, x, y - note_h, w, note_h)
                    local body_h = y - y2 - note_h * 2
                    if body_h > 0 then
                        NoteSkin.draw('hold_body', img_body, x, y2 + note_h, w, body_h)
                    end
                    NoteSkin.draw('hold_tail', img_tail, x, y2, w, note_h)
                end
            end
        end
    end

    -- event ghost：仅在 edit 窗口目标显示（play 区域粘贴 event 仅 pasteAll 时发生且 demo 区不渲染 event 详情，跳过）
    if clipboard.tab.pos ~= 'play' then
        for i = 1, #items.event do
            local e = items.event[i]
            local x
            if is_tabs_paste then
                local ti = items.tabidx_event[i]
                if ti and tabs and tabs.list[ti] then x = tabs:windowX(ti) end
            else
                x = play.layout.edit.x
            end
            if x then
                local y = CoordinateService:toY(e:getBeatValue())
                local y2 = CoordinateService:toY(e:getBeat2Value())
                if math.intersect(y, y2, WINDOW.h + note_h, -note_h) then
                    if is_tabs_paste then
                        local r = tabs.layout.region
                        love.graphics.setScissor(tabs:windowX(items.tabidx_event[i]), r.y, tabs.layout.tabW, r.h)
                    end
                    local lx = x + interval * ((trackSequence[e:getType()] or trackSequence.x) - 1)
                    if e:getType() == 'event_group' then
                        love.graphics.rectangle('fill', lx, y2, interval * 4, y - y2)
                        love.graphics.printf(e:getEventGroup(), lx, y2, interval * 4, 'center')
                    else
                    NoteSkin.draw('hold_head', img_hold, lx, y - note_h, note_w, note_h)
                    love.graphics.printf(e:getFrom(), lx, y - note_h, interval, 'center')
                    local body_h = y - y2 - note_h * 2
                    if body_h > 0 then
                        NoteSkin.draw('hold_body', img_body, lx, y2 + note_h, note_w, body_h)
                    end
                    NoteSkin.draw('hold_tail', img_tail, lx, y2, note_w, note_h)
                    love.graphics.printf(e:getTo(), lx, y2, interval, 'center')
                    end
                end
            end
        end
    end

    if is_tabs_paste then
        love.graphics.setScissor()
    end
    love.graphics.setColor(1, 1, 1)
end

-- ============================================================
-- 鼠标事件处理
-- ============================================================

-- 仅在真正命中可选对象时修改选区。空白点击留给编辑区的右键菜单。
local function selectAt(x, y)
    local index, lane = tabs:getLane(x, y)
    if not lane then return false end
    local multi = not tabs:isSingle()
    local tab = tabs.list[index]
    if multi and not tab.copy[lane] then return false end
    local trackId = multi and tabs:getTabTrack(tab) or track.track
    local kind, item
    if lane == 'note' then
        local pos = fNote:click(y, trackId)
        if not pos then return false end
        kind, item = 'note', ChartService:getNote(pos)
    else
        local pos = fEvent:click(lane, y, trackId, true)
        if not pos then return false end
        kind, item = 'event', ChartService:getEvent(pos)
    end
    if multi then clipboard.tab.pos = 'tabs' end
    if clipboard:exist(item, kind) then
        clipboard:sub(item, kind)
        messageBox:add('deselected')
    else
        clipboard:add(item, kind, trackId, index)
        messageBox:add('selected')
    end
    if #clipboard.tab.event > 0 then sidebar:to('events') end
    return true
end

function ctrl:mousepressed(x, y, button, istouch, presses, click)
    if y < play.layout.y and (not tabs:isSingle() or y < tabs:previewTop()) then return end
    if button == 2 then
        if selectAt(x, y) and click then click.handled = true end
    elseif button == 1 and y <= settings.judge_line_y then
        if editState.demoCaptured and tabs:isSingle() and play:mouseInDemo() then return end
        clipboard.mouse_start_pos = { x = x, y = y, down = true, shift = input('select') }
    end
end

-- ============================================================
-- 框选辅助函数
-- ============================================================

--- 在 play 区域框选 note 和 event
-- @tparam number min_x 最小屏幕 x 坐标
-- @tparam number max_x 最大屏幕 x 坐标
-- @tparam number min_y_beat 最小 beat 值
-- @tparam number max_y_beat 最大 beat 值
local function selectInPlayArea(min_x, max_x, min_y_beat, max_y_beat)
    clipboard.tab.pos = 'play'

    -- 按当前轨道位置找水平选区；无事件或首个事件较晚的轨道也要参与。
    local local_track = {}
    local checked_track = {}
    local function checkTrack(track_id)
        if checked_track[track_id] then return end
        checked_track[track_id] = true
        local track_x, track_w = fTrack:to_play_track(fEvent:get(track_id, AudioService:getCurrentBeat()))
        if math.intersect(min_x, max_x, track_x, track_x + track_w) then
            local_track[track_id] = true
        end
    end
    for i = 1, ChartService:getNoteCount() do
        checkTrack(ChartService:getNote(i):getTrack())
    end
    for i = 1, ChartService:getEventCount() do
        checkTrack(ChartService:getEvent(i):getTrack())
    end

    -- 框选 note
    for i = 1, ChartService:getNoteCount() do
        local n = ChartService:getNote(i)
        local isbeat = n:getBeatValue()
        local isbeat2 = isbeat
        if n:isHold() then
            isbeat2 = n:getBeat2Value()
        end
        if math.intersect(min_y_beat, max_y_beat, isbeat, isbeat2) and local_track[n:getTrack()] and clipboard:canBoxSelect(n) then
            clipboard.tab.note[#clipboard.tab.note + 1] = n
        end
        if isbeat > max_y_beat then break end
    end

    -- 框选 event（用于完全复制）
    for i = 1, ChartService:getEventCount() do
        local e = ChartService:getEvent(i)
        local isbeat = e:getBeatValue()
        local isbeat2 = e:getBeat2Value()
        if math.intersect(min_y_beat, max_y_beat, isbeat, isbeat2) and local_track[e:getTrack()] and clipboard:canBoxSelect(e) then
            clipboard.tab.event[#clipboard.tab.event + 1] = e
        end
        if e:getBeatValue() > max_y_beat then break end
    end
end

--- 在 note 轨道框选
-- @tparam number min_y_beat 最小 beat 值
-- @tparam number max_y_beat 最大 beat 值
local function selectInNoteTrack(min_y_beat, max_y_beat)
    if ChartService:isEditingEffect() then return end
    for i = 1, ChartService:getNoteCount() do
        local n = ChartService:getNote(i)
        local isbeat = n:getBeatValue()
        local isbeat2 = isbeat
        if n:isHold() then
            isbeat2 = n:getBeat2Value()
        end
        if math.intersect(min_y_beat, max_y_beat, isbeat, isbeat2) and track.track == n:getTrack() and clipboard:canBoxSelect(n) then
            clipboard.tab.note[#clipboard.tab.note + 1] = n
        end
        if isbeat > max_y_beat then break end
    end
end

--- 在 event 轨道框选
-- @tparam number x 鼠标 x 坐标
-- @tparam number start_x 鼠标起始 x 坐标
-- @tparam number min_y_beat 最小 beat 值
-- @tparam number max_y_beat 最大 beat 值
local function selectInEventTrack(x, start_x, min_y_beat, max_y_beat)
    for i = 1, ChartService:getEventCount() do
        local e = ChartService:getEvent(i)
        local event_x_min,event_x_max
        if trackSequence[e:getType()] or e:getType()=='event_group' then
            event_x_min,event_x_max=trackSequence:getRange(e:getType())
        end
        if event_x_min and math.intersect(x, start_x, event_x_min, event_x_max) then
            local isbeat = e:getBeatValue()
            local isbeat2 = e:getBeat2Value()
            if math.intersect(min_y_beat, max_y_beat, isbeat, isbeat2) and track.track == e:getTrack() and clipboard:canBoxSelect(e) then
                clipboard.tab.event[#clipboard.tab.event + 1] = e
            end
        end
        if e:getBeatValue() > max_y_beat then break end
    end
end

--- 在多标签页 edit 区域框选（可跨标签页，仅可复制的轨道参与）
-- @tparam number selx1 框选左 x（原始屏幕坐标）
-- @tparam number selx2 框选右 x（原始屏幕坐标）
-- @tparam number min_y_beat 最小 beat 值
-- @tparam number max_y_beat 最大 beat 值
local function selectInTabs(selx1, selx2, min_y_beat, max_y_beat)
    clipboard.tab.pos = 'tabs'
    local interval = play.layout.edit.interval
    for ti = 1, #tabs.list do
        local tab = tabs.list[ti]
        local istrack = tabs:getTabTrack(tab)
        local wx = tabs:windowX(ti)
        for k = 1, 5 do
            local lane = tabs.layout.lane[k]
            local lx1 = wx + interval * (k - 1)
            local lx2 = wx + interval * k
            if math.intersect(selx1, selx2, lx1, lx2) then
                if lane == 'note' then
                    if tab.copy.note then
                        for i = 1, ChartService:getNoteCount() do
                            local n = ChartService:getNote(i)
                            local isbeat = n:getBeatValue()
                            local isbeat2 = isbeat
                            if n:isHold() then isbeat2 = n:getBeat2Value() end
                            if math.intersect(min_y_beat, max_y_beat, isbeat, isbeat2) and istrack == n:getTrack() and clipboard:canBoxSelect(n) then
                                ctrl:copy_add(n, 'note', istrack, ti)
                            end
                            if isbeat > max_y_beat then break end
                        end
                    end
                else
                    if tab.copy[lane] then
                        for i = 1, ChartService:getEventCount() do
                            local e = ChartService:getEvent(i)
                            local isbeat = e:getBeatValue()
                            local isbeat2 = e:getBeat2Value()
                            if math.intersect(min_y_beat, max_y_beat, isbeat, isbeat2) and istrack == e:getTrack() and
                                (e:getType() == lane or e:getType() == 'event_group') and clipboard:canBoxSelect(e) then
                                ctrl:copy_add(e, 'event', istrack, ti)
                            end
                            if e:getBeatValue() > max_y_beat then break end
                        end
                    end
                end
            end
        end
    end
end

--- 鼠标释放：确认框选
function ctrl:mousereleased(x, y, button)
    local start = clipboard.mouse_start_pos
    if not start.down or (button and button ~= 1) then return end
    local shift = input('select') or start.shift
    start.down = false
    if not shift and settings.selection_mode ~= 'release' then return end
    -- 轻微手抖仍按单击处理，保留原选区。
    if math.abs(x-start.x) < 5 and math.abs(y-start.y) < 5 then
        if not button then start.down, start.shift = true, true end
        return
    end
    messageBox:add('select')
    clipboard.tab = table.copy(clipboard.meta)

    local min_x = fTrack:to_play_track(fTrack:to_chart_track(math.min(x, clipboard.mouse_start_pos.x)), 1)
    local max_x = fTrack:to_play_track(fTrack:to_chart_track(math.max(x, clipboard.mouse_start_pos.x)), 1)
    local min_y_beat = CoordinateService:yToBeat(math.max(y, clipboard.mouse_start_pos.y))
    local max_y_beat = CoordinateService:yToBeat(math.min(y, clipboard.mouse_start_pos.y))

    local edit_start = play.layout.edit.x
    local edit_end = play.layout.edit.x + play.layout.edit.interval * 5
    local note_track_end = play.layout.edit.x + play.layout.edit.interval
    local event_track_start = play.layout.edit.x + (ChartService:isEditingEffect() and 0 or play.layout.edit.interval)

    if tabs and not tabs:isSingle() then
        -- 多标签页：跨标签页框选，demo 区域不可交互
        local selx1 = math.min(x, clipboard.mouse_start_pos.x)
        local selx2 = math.max(x, clipboard.mouse_start_pos.x)
        selectInTabs(selx1, selx2, min_y_beat, max_y_beat)
        if #clipboard.tab.event > 0 then
            sidebar:to('events')
        end
        return
    end

    if not math.intersect(x, clipboard.mouse_start_pos.x, edit_start, edit_end) then
        -- 在 play 区域框选
        if not ChartService:isEditingEffect() then selectInPlayArea(min_x, max_x, min_y_beat, max_y_beat) end
        return
    end

    if math.intersect(x, clipboard.mouse_start_pos.x, edit_start, note_track_end) then
        -- 在 note 轨道框选
        selectInNoteTrack(min_y_beat, max_y_beat)
    end

    if math.intersect(x, clipboard.mouse_start_pos.x, event_track_start, edit_end) then
        -- 在 event 轨道框选
        selectInEventTrack(x, clipboard.mouse_start_pos.x, min_y_beat, max_y_beat)
    end

    if #clipboard.tab.event > 0 then
        sidebar:to('events')
    end
end

-- ============================================================
-- 滚轮事件处理
-- ============================================================

--- 鼠标滚轮：调整 beat 位置（仅框选过程中）
function ctrl:wheelmoved(x, y)
    if not clipboard.mouse_start_pos.down then return end
    local temp = settings.contact_roller
    if input('accelerate') or editState.fastScroll then
        temp = temp * 4
    end
    AudioService:pause()
    if y > 0 then
        temp = temp / denom.denom
    else
        temp = -temp / denom.denom
    end
    local y_beat = temp
    clipboard.mouse_start_pos.y = clipboard.mouse_start_pos.y + CoordinateService:toY(0) - CoordinateService:toY(y_beat)
end

-- ============================================================
-- 键盘事件处理：拆分为独立的处理函数
-- ============================================================

--- 处理复制操作
local function handleCopy()
    clipboard.tab.type = "copy"
    messageBox:add("copy")
end

--- 处理剪切操作
local function handleCut()
    clipboard.tab.type = "cut"
    messageBox:add("cut")
end

--- 处理删除所选操作
local function handleDelete()
    sidebar:to("nil")
    local all = input('deleteAllSelect')
    ChartService:push()

    -- 选区保留谱面对象引用；批量删除在 pop 时统一提交。
    for _, note in ipairs(clipboard.tab.note) do
        ChartService:delete(note)
    end

    -- 删除选中的 event（仅在非 play 模式或全部删除时）
    if ChartService:isEditingEffect() or clipboard.tab.pos ~= 'play' or all then
        for _, event in ipairs(clipboard.tab.event) do
            ChartService:delete(event)
        end
    end

    ChartService:pop('history.batch_delete')
    clipboard.tab = table.copy(clipboard.meta)
end

--- 处理粘贴操作
local function handlePaste()
    local all = input('pasteAll') or input('flipPasteAll')
    local flip = input('flipPaste') or input('flipPasteAll')
    local copy_tab2 = ctrl:getPasteItems(flip, all) -- 变换后的粘贴内容（与粘贴预览共用）
    local actionKey
    if clipboard.tab.type == 'copy' then
        actionKey = flip and 'history.paste_flipped' or 'history.paste'
    else
        actionKey = flip and 'history.move_paste_flipped' or 'history.move_paste'
    end

    sidebar:to("nil")
    local includeEvents = ChartService:isEditingEffect() or clipboard.tab.pos ~= 'play' or all
    if includeEvents then
        local ignored = {}
        if clipboard.tab.type ~= 'copy' then
            for _, original in ipairs(clipboard.tab.event) do ignored[original] = true end
        end
        for i, candidate in ipairs(copy_tab2.event) do
            if not ChartService:canPlaceEvent(candidate, ignored) then
                messageBox:add('illegal operation')
                return
            end
            for j = 1, i - 1 do
                local other = copy_tab2.event[j]
                if candidate:getTrack() == other:getTrack() and
                    (candidate:getType() == 'event_group' or other:getType() == 'event_group') and
                    candidate:getBeatValue() < other:getBeat2Value() and
                    candidate:getBeat2Value() > other:getBeatValue() then
                    messageBox:add('illegal operation')
                    return
                end
            end
        end
    end
    ChartService:push()

    -- 移动时先把旧事件加入待删除表，后续冲突检查才不会与它自身相撞。
    if clipboard.tab.type ~= 'copy' and includeEvents then
        for _, original in ipairs(clipboard.tab.event) do ChartService:delete(original) end
    end

    -- 写入谱面
    for i = 1, #copy_tab2.note do
        ChartService:add(copy_tab2.note[i]:copy())
    end
    if includeEvents then
        for i = 1, #copy_tab2.event do
            ChartService:add(copy_tab2.event[i]:copy())
        end
    end

    if clipboard.tab.type == "copy" then
        ChartService:pop(actionKey)
        return
    end

    -- 剪切模式：删除原始数据
    for _, note in ipairs(clipboard.tab.note) do
        ChartService:delete(note)
    end
    -- event 原件已在添加前加入待删除表。
    ChartService:pop(actionKey)
end

--- 键盘事件主入口
function ctrl:keypressed(key)
    -- Shift + 鼠标按下时确认框选
    if input('select') and mouse.down and clipboard.mouse_start_pos.down then
        self:mousereleased(mouse.x, mouse.y)
    end

    -- Escape 取消框选
    if key == 'escape' then
        clipboard:clearSelection()
    end

    if input('copy') then
        handleCopy()
    elseif input('cut') then
        handleCut()
    elseif input('deleteSelect') or input('deleteAllSelect') then
        handleDelete()
    elseif input('paste') or input('flipPaste') or input('pasteAll') or input('flipPasteAll') then
        handlePaste()
    end
end

-- 多标签页 edit 内容绘制完成后叠加框选标记与粘贴预览；
-- 渲染顺序经事件总栈衔接，核心 tabs 模块不再反向引用本插件。
eventBus:on('tabs:edit_content_drawn', function()
    if tabs and not tabs:isSingle() then ctrl:draw(true) end
end)

-- 注册信息由 plugins/init.lua 读取；生命周期仍使用对象的冒号方法。
ctrl.plugin = {
    name = 'ctrl',
    version = '1.0.0',
    target = 'edit/play',
    layer = 110,
    export = 'ctrl', -- 保留编辑器现有对象引用
}

return ctrl
