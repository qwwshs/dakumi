-- 共用右键菜单。直观编辑按当前事件补充曲线操作。
local direct = require 'src.objects.play.directEventEditing'
local input = require 'src.utils.input'
local clipboard = require 'src.utils.clipboard'
local Chart = require 'src.services.chartService'
local Coord = require 'src.services.coordinateService'
local draw = require 'src.objects.workspace'
local controls = require 'src.ui.controls'
local overlay = require 'src.ui.overlay'
local shortcuts = {open=false}
local width, padding, gap = 302, 7, 9

local function groupsAt(x, y)
    local groups = {}
    local curves = direct:menuItems(x, y)
    if curves then groups[1] = curves end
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
    overlay.show({
        id=self, fixed={x=self.x,y=self.y,w=width,h=self.h},items=self.rows,row=self.rowHeight,
        label=function(i)
            local action=self.rows[i].action
            if type(action)=='table' then return i18n:get(action.label) end
            return i18n:get(action=='clearSelection' and action or 'keybind.action.'..action),draw.key(action)
        end,
        choose=function(i)
            self:perform(self.rows[i].action)
            if room.__type=='edit' then play:updateTracks() end
        end,
        onClose=function() self.open=false end,
    })
    self.open=true
end

function shortcuts:close()
    if controls.popup and controls.popup.id==self then controls:close() end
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
                if type(row.action)=='string' and row.action ~= 'clearSelection' and input:matches(row.action, keys) then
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
    if type(action)=='table' then return action.run() end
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
    if self.open and controls.popup and controls.popup.id==self then controls.popup.seen=true end
end

return shortcuts
