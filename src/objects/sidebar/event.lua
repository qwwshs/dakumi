local S=require 'src.ui.surface'
local widgets = require 'src.ui.widgets'
local selectBox = require 'src.ui.select'
local Picker = require 'src.objects.sidebar.transPicker'
local TimeOffsetField = require('src.objects.timeOffsetField')
local AudioService = require('src.services.audioService')
local safeInput = require("src.utils.safeInput")
--event界面
local ChartService = require("src.services.chartService")
local editState = require("src.utils.editState") -- 直观编辑拖拽状态
local Gevent = group:new('event')
Gevent.type = "event"
Gevent.layout = require 'config.layouts.sidebar'.event
Gevent.timeOffsetV = TimeOffsetField.new()
Gevent.transv = {value = '1,1,1,1'}
Gevent.transType = {value = 1}
Gevent.customName={value=''}
Gevent.fromv = {value = '0'}
Gevent.tov = {value = '0'}
Gevent.bezier_index = {value = 1}
Gevent.bezier = Picker.presets
Gevent.easings_index = {value = 1}
Gevent.groupNameV = {value = ''}
Gevent.groupChoice = {value = 1}
Gevent.flipH = {value = false}
Gevent.flipV = {value = false}
local Incoming_event --传入的事件 
local Incoming_event_before_arrival  --传入的事件 传入前
local Incoming_event_index --传入的事件索引

-- 手填坐标和预设使用同一解析规则，允许直观编辑添加额外控制点。
local function parsePoints(text)
    local points = {}
    for part in text:gmatch("[^,]+") do
        points[#points+1] = tonumber(part) or 0
    end
    return points
end

local function loadTransition(self,v)
    if self.transType.value == 1 then
        local points = v:getTransData() or self.bezier[1]
        self.transv.value = table.concat(points, ",")
        self.bezier_index.value = transIndex.bezier
        for i,preset in ipairs(self.bezier) do
            if table.eq(preset,points) then self.bezier_index.value = i; break end
        end
    elseif self.transType.value == 2 then
        local index = tonumber(v:getEasings()) or 1
        self.easings_index.value = easings[index] and index or 1
        self.transv.value = tostring(self.easings_index.value)
    else
        self.customName.value = v:getCustomTrans()
    end
end

function Gevent:to(event_index)
    Incoming_event_index = event_index
    local v = ChartService:getEvent(event_index)
    if not v then log("Sidebar group event not found! event index: "..event_index) log(v) sidebar:to("nil") return end
    self.timeOffsetV:load(v)
    Incoming_event = v
    Incoming_event_before_arrival = v:copy()
    self.fromv.value = tostring(v:getFrom())
    self.tov.value = tostring(v:getTo())
    self.groupNameV.value = v:getEventGroup() or ''
    self.groupChoice.value = 1
    for index, name in ipairs(ChartService:getEventGroupNames()) do
        if name == self.groupNameV.value then self.groupChoice.value = index + 1; break end
    end
    self.flipH.value = v:getFlipHorizontally() == 1
    self.flipV.value = v:getFlipVertically() == 1
    self.transType.value = ({bezier=1, easings=2, custom=3})[v:getTransType()] or 1
    loadTransition(self,v)
    -- 打开页面事务：页面期间的实体修改（含拖拽）全部累积，leave 时合并为一条记录
    ChartService:beginChange()
end

local function stepButtons(self,index,count)
    S.row(self.layout.uiH, self.layout.trans.cols)
    local before = index.value
    if ui:imageButton(isImage.add) then index.value = math.min(index.value+1,count) end
    if ui:imageButton(isImage.sub) then index.value = math.max(index.value-1,1) end
    return before ~= index.value
end

function Gevent:transTypeIsBezier()
    Picker.field('bezier',parsePoints(self.transv.value),function(points,i)
        self.bezier_index.value,transIndex.bezier = i,i
        self.transv.value = table.concat(points,',')
    end)
    S.label(i18n:get('trans.points'))
    ui:edit('field',self.transv)
    S.row(self.layout.uiH, self.layout.trans.cols)
    local changed = widgets.slider(1,self.bezier_index,#self.bezier,1)
    if widgets.button(i18n:get("endow")) then
        self.transv.value = table.concat(self.bezier[self.bezier_index.value],',')
    end
    if stepButtons(self,self.bezier_index,#self.bezier) or changed then
        transIndex.bezier = self.bezier_index.value
    end
    Picker.preview('bezier',parsePoints(self.transv.value),self.bezier[self.bezier_index.value])
end

function Gevent:transTypeIsEasings()
    Picker.field('easings',self.easings_index.value,function(index)
        self.easings_index.value = index
    end)
    S.row(self.layout.uiH,1)
    widgets.slider(1,self.easings_index,#easings,1)
    stepButtons(self,self.easings_index,#easings)
    self.transv.value = tostring(self.easings_index.value)
    transIndex.easings = self.easings_index.value
    Picker.preview('easings',self.easings_index.value)
end

function Gevent:Nui()
    self.timeOffsetV:draw(self.layout.uiH)
    S.row(self.layout.uiH, self.layout.cols)
    S.label(i18n:get("from"))
    ui:edit('field',self.fromv)
    if widgets.button(i18n:get("same_as_below")) then --同下
        self.fromv.value = self.tov.value
    end

    S.label(i18n:get("to"))
    ui:edit('field',self.tov)
    if widgets.button(i18n:get("ditto")) then --同上
        self.tov.value = self.fromv.value
    end

    if Incoming_event and Incoming_event:getType() == 'event_group' then
        local names = ChartService:getEventGroupNames()
        local choices = {i18n:get('event_group.none')}
        for _, name in ipairs(names) do choices[#choices + 1] = name end
        S.row(self.layout.uiH, 2)
        S.label(i18n:get('event_group.reference'))
        if selectBox.value(self.groupChoice, choices) then
            self.groupNameV.value = names[self.groupChoice.value - 1] or ''
        end
        S.label(i18n:get('event_group.name'))
        ui:edit('field', self.groupNameV)
        widgets.checkbox(i18n:get('event_group.flip_h'), self.flipH)
        widgets.checkbox(i18n:get('event_group.flip_v'), self.flipV)
        return
    end
    
    S.row(self.layout.uiH, self.layout.trans.cols)
    S.label(i18n:get("trans_type"))
    if selectBox.value(self.transType,{'bezier','easings',i18n:get('custom_trans.title')}) then
        loadTransition(self,Incoming_event)
    end

    S.row(self.layout.uiH, self.layout.trans.field)
    S.label(i18n:get('trans'))
    if self.transType.value == 1 then
        self:transTypeIsBezier()
    elseif self.transType.value == 2 then
        self:transTypeIsEasings()
    else
        Picker.field('custom',self.customName.value,function(name) self.customName.value = name end)
        S.label(i18n:get('custom_trans.name'))
        ui:edit('field',self.customName)
        Picker.preview('custom',self.customName.value)
    end
end

function Gevent:applyFields() --更新信息
    local v = ChartService:getEvent(sidebar.incoming[1])
    if not v then return end
    self.timeOffsetV:apply(v, ChartService)

    if v:getType() == 'event_group' then
        local from, to = tonumber(self.fromv.value), tonumber(self.tov.value)
        if from and from == from and math.abs(from) < math.huge then v:setFrom(from) end
        if to and to == to and math.abs(to) < math.huge then v:setTo(to) end
        local name = self.groupNameV.value
        if type(name) == 'string' and #name <= 128 and not name:find('[%c/\\]') then
            v:setEventGroup(name)
        end
        v:setFlipHorizontally(self.flipH.value and 1 or 0)
        v:setFlipVertically(self.flipV.value and 1 or 0)
        return
    end

    if require('src.utils.input'):getUIKeyboard()['return'] then --对from以及to进行计算
        local x, w = fEvent:get(track.track, AudioService:getCurrentBeat(), true)
        local vars = {now = {x = x, w = w, lpos = x - w / 2, rpos = x + w / 2}}
        local from = safeInput.evaluateExpression(self.fromv.value, vars)
        local to = safeInput.evaluateExpression(self.tov.value, vars)
        if from then self.fromv.value = tostring(from) end
        if to then self.tov.value = tostring(to) end

    end

    local from, to = tonumber(self.fromv.value), tonumber(self.tov.value)
    if from and from == from and math.abs(from) ~= math.huge then v:setFrom(from) end
    if to and to == to and math.abs(to) ~= math.huge then v:setTo(to) end
    if self.transType.value == 1 then
        v:setTransType('bezier')
    elseif self.transType.value == 2 then
        v:setTransType('easings')
    elseif self.transType.value==3 then
        v:setTransType('custom')
        v:setCustomTrans(self.customName.value)
    end

    if v:getTransType() == 'bezier' then
        local td = parsePoints(self.transv.value)
        if not table.eq(td, v:getTransData()) then v:setTransData(td) end
    elseif v:getTransType() == 'easings' then
        local value = tonumber(self.transv.value) or 1
        v:setEasings(value)
    end
end

function Gevent:NuiNext()
    if ChartService:isEditingEffect() then
        ChartService:changeEffectFields(function() self:applyFields() end)
    else self:applyFields() end
end

function Gevent:leave()
    Picker.reset()
    local actionKey = self.historyAction or (ChartService:isEditingEffect() and 'history.edit_effect' or 'history.edit_event')
    self.historyAction = nil
    -- directEventEditing 拖拽期间每帧 sidebar:to 会刷新本页面：
    -- 刷新时不提交（页面事务继续，离开页面时统一合并为一条记录）
    if editState.draggingEvent then return end
    -- 非法落点：页面编辑实时生效，非法时回退到进入页面前的值（回退本身不产生记录）
    if Incoming_event and Incoming_event_before_arrival and
        not ChartService:canPlaceEvent(Incoming_event, Incoming_event) then
        ChartService:suspend(function()
            Incoming_event:setBeat(Incoming_event_before_arrival:getBeat())
            Incoming_event:setBeat2(Incoming_event_before_arrival:getBeat2())
            local offset = Incoming_event_before_arrival:getTimeOffset()
            Incoming_event:setTimeOffset(offset > 0 and offset or nil)
            Incoming_event:setTrack(Incoming_event_before_arrival:getTrack())
            Incoming_event:setType(Incoming_event_before_arrival:getType())
            Incoming_event:setFrom(Incoming_event_before_arrival:getFrom())
            Incoming_event:setTo(Incoming_event_before_arrival:getTo())
            Incoming_event:setTrans(table.copy(Incoming_event_before_arrival:getTrans()))
            Incoming_event:setEventGroup(Incoming_event_before_arrival:getEventGroup())
            Incoming_event:setFlipHorizontally(Incoming_event_before_arrival:getFlipHorizontally())
            Incoming_event:setFlipVertically(Incoming_event_before_arrival:getFlipVertically())
        end)
        ChartService:abortChange()
        fEvent:sort()
        messageBox:add('illegal operation')
        return
    end
    -- 提交页面事务：进入页面以来的全部变更合并为一条记录（无差异则不产生记录）
    ChartService:commitChange(actionKey)
end
return Gevent
