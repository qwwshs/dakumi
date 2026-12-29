-- 普通右键菜单。单选和直观编辑先处理右键，菜单只接收剩余的谱面空白区。
local input = require 'src.utils.input'
local clipboard = require 'src.utils.clipboard'
local Chart = require 'src.services.chartService'
local Coord = require 'src.services.coordinateService'
local draw = require 'src.objects.workspace'
local colors = draw.colors
local shortcuts = {open=false}
local width, padding, gap = 302, 7, 9

local function groupsAt(x, y)
    local groups = {}
    local index, lane = tabs:getLane(x, y)
    local single = tabs:isSingle()
    local enabled = lane and (single or tabs.list[index].edit[lane])
    local noteArea = (single and play:mouseInDemo()) or (enabled and lane == 'note')
    local ordinaryChart = not Chart:isEditingEffect() and not Chart:isEditingEventGroup()
    if noteArea and ordinaryChart then
        groups[#groups+1] = {'placeNote', 'placeWipe', 'placeHold', 'delete'}
    elseif enabled and lane ~= 'note' then
        local events = {'placeEvent'}
        if ordinaryChart then
            events[#events+1] = 'placeEventGroup'
        end
        events[#events+1] = 'delete'
        groups[#groups+1] = events
    end
    local selected = clipboard.tab
    if #selected.note + #selected.event > 0 then
        groups[#groups+1] = {'copy','cut','paste','flipPaste','deleteSelect','clearSelection'}
        if selected.pos == 'play' and #selected.event > 0 then
            groups[#groups+1] = {'pasteAll','flipPasteAll','deleteAllSelect'}
        end
    end
    if sidebar.displayed_content == 'event' then
        local event = Chart:getEvent(sidebar.incoming[1])
        if event then
            local actions = {'dragHead','dragTail','adjustEventValue','flipEvent','flipUpsideDownEvent'}
            if event:getType() ~= 'event_group' then actions[#actions+1] = 'cutEventOrHold' end
            groups[#groups+1] = actions
        end
    elseif sidebar.displayed_content == 'note' then
        local note = Chart:getNote(sidebar.incoming[1])
        if note then groups[#groups+1] = note:isHold() and {'dragHead','dragTail'} or {'dragHead'} end
    end
    groups[#groups+1] = {'undo','redoing'}
    groups[#groups+1] = {'trackDown','trackUp','denomDown','denomUp'}
    groups[#groups+1] = {'play','demo','save'}
    return groups
end

function shortcuts:show(x, y)
    self.anchorX, self.beat = x, Coord:yToBeat(y)
    self.rows = {}
    local groups = groupsAt(x, y)
    local count = 0
    for _, group in ipairs(groups) do count = count+#group end
    self.rowHeight = math.min(30, math.floor((WINDOW.h-padding*4-2-gap*(#groups-1))/count))
    local top = 0
    for _, group in ipairs(groups) do
        if top > 0 then top = top + gap end
        for i, action in ipairs(group) do
            self.rows[#self.rows+1] = {action=action, top=top, divider=i == 1 and top > 0}
            top = top + self.rowHeight
        end
    end
    self.h = top + padding*2 + 2
    -- 尽量避开落点和检查器，靠近右侧边缘时在鼠标左边展开。
    self.x = x+width+padding <= play.layout.w and x+padding or x-width-padding
    self.y = math.max(padding, math.min(y, WINDOW.h-self.h-padding))
    self.open = true
end

function shortcuts:close()
    self.open = false
end

function shortcuts:inputBeforeUI(method, key, _, button)
    if method == 'keypressed' then
        if key == 'escape' then
            self:close()
        else
            -- 窗口悬停时 Nuklear 会消费按键，按 UI 的原生键盘状态匹配当前菜单。
            local keys = input:getUIKeyboard()
            for _, row in ipairs(self.rows) do
                if row.action ~= 'clearSelection' and input:matches(row.action, keys) then
                    self:perform(row.action)
                    break
                end
            end
        end
        return true
    end
    if method == 'mousepressed' and (button ~= 1 or not draw.inside(self.x, self.y, width, self.h)) then
        self:close()
        -- 另一处右键交回原有命中流程，可以直接选中 Note 或换位置打开菜单。
        return button ~= 2
    end
    return false
end

-- 既有放置、粘贴等命令读取鼠标位置。只在执行命令时还原右键时的列与节拍。
function shortcuts:perform(action)
    self:close()
    if action == 'clearSelection' then
        clipboard:clearSelection()
        if sidebar.displayed_content == 'events' then sidebar:to('nil') end
        return
    end
    local x, y = mouse.x, mouse.y
    mouse.x, mouse.y = self.anchorX, Coord:toY(self.beat)
    local ok, err = pcall(input.runAction, input, action, edit.keypressed, edit, '')
    mouse.x, mouse.y = x, y
    if not ok then error(err, 0) end
end

function shortcuts:update()
    if not self.open then return end
    -- 整行共用一个按钮，右侧按当前用户配置对齐显示快捷键。
    local chosen
    Nui:stylePush({
        window={padding={x=padding,y=padding},spacing={x=0,y=0},background='#00000000',
            ['fixed background']=draw.hex(colors.panel),['border color']=draw.hex(colors.edge)},
        button={normal='#00000000',hover=draw.hex(colors.hover),active=draw.hex(colors.selected),border=0},
    })
    Nui:windowSetBounds('edit-shortcuts', self.x,self.y,width,self.h)
    local visible = Nui:windowBegin('edit-shortcuts', self.x,self.y,width,self.h,'border')
    if visible then
        Nui:windowSetFocus('edit-shortcuts')
        local w, rowHeight = width-2*padding-2, self.rowHeight
        Nui:layoutSpaceBegin('static',self.h-2*padding-2,#self.rows*3)
        for _, row in ipairs(self.rows) do
            local top = row.top
            if row.divider then
                local left, y = Nui:layoutSpaceToScreen(8,top-5)
                local edge = draw.hex(colors.edge)
                Nui:rectMultiColor(left,y,w-16,1,edge,edge,edge,edge)
            end
            Nui:layoutSpacePush(0,top,w,rowHeight)
            if Nui:button('') then chosen = row.action end
            if Nui:widgetIsHovered() then mouse.cursor = 'hand' end
            local binding = draw.key(row.action)
            local keyW = math.min(132, FONT.normal:getWidth(binding)+6)
            Nui:layoutSpacePush(9,top,w-keyW-22,rowHeight)
            Nui:label(draw.fit(FONT.normal,i18n:get(row.action=='clearSelection' and row.action or 'keybind.action.'..row.action),w-keyW-26))
            Nui:layoutSpacePush(w-keyW-9,top,keyW,rowHeight)
            Nui:label(draw.fit(FONT.normal,binding,keyW-4),'right',draw.hex(colors.muted))
        end
        Nui:layoutSpaceEnd()
    end
    Nui:windowEnd()
    Nui:stylePop()
    if chosen then
        Nui:windowClose('edit-shortcuts')
        self:perform(chosen)
        -- 菜单在编辑区更新后才处理点击，新轨道上的首个音符也需要本帧的位置。
        play:updateTracks()
    end
end

return shortcuts
