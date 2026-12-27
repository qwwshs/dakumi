local widgets = require 'src.ui.widgets'
local AudioService = require('src.services.audioService')
--chartInfo界面
local ChartService = require("src.services.chartService")
local BpmMeasure = require('src.services.bpmMeasureService')
local preference = require 'src.objects.sidebar.preference'
local draw = require 'src.objects.workspace'
local GchartInfo = group:new('chart info')
GchartInfo.listName = 'chart-bpm-list'
GchartInfo.type = "chart info"
GchartInfo.layout = require('config.layouts.sidebar').chartInfo

GchartInfo.chartor_v = {value = '0'}
GchartInfo.artist_v = {value = '0'}
GchartInfo.chart_name_v = {value = '0'}
GchartInfo.song_name_v = {value = '0'}
GchartInfo.offset = {value = '0'}
GchartInfo.bpmList = {}

local function editTextField(field)
    field.value = sanitizeUtf8(field.value)

    -- Do not allow invalid input from an OS clipboard or a malformed import to
    -- bring down the editor while Nuklear's native UTF-8 editor is running.
    local ok, event, changed = pcall(Nui.edit, Nui, 'field', field)
    if not ok then
        log('Skipped invalid chart-info text: ' .. sanitizeUtf8(event, 512))
        field.value = ''
        return nil, false
    end
    return event, changed
end

function GchartInfo:load()
    preference:load()
    self.chartor_v.value = sanitizeUtf8(ChartService:getInfoField('chartor'))
    self.artist_v.value = sanitizeUtf8(ChartService:getInfoField('artist'))
    self.chart_name_v.value = sanitizeUtf8(ChartService:getInfoField('chart_name'))
    self.song_name_v.value = sanitizeUtf8(ChartService:getInfoField('song_name'))
    self.offset.value = tostring(ChartService:getOffset()) or "0"

    -- 整份重建：本页每次进入都会 load，残留上一次的多余条目会让保存把已删除的 BPM 写回谱面
    self.bpmList = {}
    for i = 1, ChartService:getBpmCount() do
        local v = ChartService:getBpm(i)
        self.bpmList[i] = {
            bpm = {value = tostring(v.bpm)},
            beat = {
                {value = tostring(v.beat[1])},
                {value = tostring(v.beat[2])},
                {value = tostring(v.beat[3])}
            },
            linear_ramp = v.linear_ramp or 0
        }
    end
end

local function readBeat(entry)
    local fields = entry.beat
    local d = tonumber(fields[3].value)
    return {tonumber(fields[1].value) or 0, tonumber(fields[2].value) or 0, d and d > 0 and d or 1}
end

local function position(entry)
    local b = readBeat(entry)
    return b[1]+b[2]/b[3]
end

function GchartInfo:save()
    ChartService:change('history.edit_chart_info', function()
        ChartService:setInfoField('chartor', sanitizeUtf8(self.chartor_v.value))
        ChartService:setInfoField('artist', sanitizeUtf8(self.artist_v.value))
        ChartService:setInfoField('chart_name', sanitizeUtf8(self.chart_name_v.value))
        ChartService:setInfoField('song_name', sanitizeUtf8(self.song_name_v.value))
        ChartService:setOffset(tonumber(self.offset.value) or 0)
        preference:apply()
        local list = {}
        for i, entry in ipairs(self.bpmList) do
            local bpm = tonumber(entry.bpm.value)
            list[i] = {
                bpm = bpm and bpm > 0 and bpm or 120,
                beat = readBeat(entry),
                linear_ramp = entry.linear_ramp,
            }
        end
        ChartService:setBpmList(list)
        ChartService:sortBpmList()
    end)
end

function GchartInfo:headerAction()
    if ui:tip(i18n:get('save')) then self:save() end
end

function GchartInfo:Nui()
    local accent = draw.hex(draw.colors.accent)
    Nui:layoutRow('dynamic', self.layout.uiH, self.layout.cols)
    Nui:label(i18n:get'chartor')
    editTextField(self.chartor_v)
    Nui:label(i18n:get'artist')
    editTextField(self.artist_v)
    Nui:label(i18n:get'chart')
    editTextField(self.chart_name_v)
    Nui:label(i18n:get'music')
    editTextField(self.song_name_v)
    Nui:label(i18n:get'offset(ms)')
    ui:edit('field',self.offset)

    Nui:layoutRow('dynamic', 30, 1)
    if widgets.button(i18n:get(BpmMeasure:isBusy() and 'bpm_measure_busy' or 'bpm_measure')) and not BpmMeasure:isBusy() then
        BpmMeasure:start(function(bpm, offset)
            -- 仅更新测量字段，保留本页其它尚未保存的输入。
            self.offset.value = tostring(offset)
            self.bpmList[1] = self.bpmList[1] or {
                bpm = {value = ''}, beat = {{value = '0'}, {value = '0'}, {value = '1'}}, linear_ramp = 0,
            }
            self.bpmList[1].bpm.value = tostring(bpm)
        end)
    end

    Nui:layoutRow('dynamic', 31, 1)
    Nui:label(i18n:get('preference'), 'left', accent)
    preference:Nui()

    Nui:layoutRow('dynamic', 32, {0.66,0.34})
    Nui:label(i18n:get('bpmlist')..'   '..#self.bpmList, 'left', accent)
    if widgets.button('+  '..i18n:get('add')) then
        local near = beat:toNearby(AudioService:getCurrentBeat())
        local entry = {
            bpm = {value = '120'},
            beat = {{value = tostring(near[1])}, {value = tostring(near[2])}, {value = tostring(near[3])}},
            linear_ramp = 0,
        }
        self.bpmList[#self.bpmList+1] = entry
        table.sort(self.bpmList, function(a,b) return position(a) < position(b) end)
        for i, item in ipairs(self.bpmList) do
            if item == entry then
                Nui:groupSetScroll(self.listName, 0, (i-1)*2*(self.layout.bpmList.uiH+sidebar.layout.rowGap))
                break
            end
        end
    end

    local muted = draw.hex(draw.colors.muted)
    Nui:layoutRow('dynamic', 20, self.layout.bpmList.cols)
    Nui:label('#', 'centered', muted)
    Nui:label('BPM', 'centered', muted)
    Nui:label(i18n:get('beat'), 'centered', muted)
    Nui:label(i18n:get('bpm.numerator'), 'centered', muted)
    Nui:label(i18n:get('bpm.denominator'), 'centered', muted)
    Nui:label('')
end

function GchartInfo:NuiList()
    local layout = self.layout.bpmList
    local remove
    for i,v in ipairs(self.bpmList) do
        Nui:layoutRow('dynamic', layout.uiH, layout.cols)
        Nui:label(tostring(i))
        ui:edit('field', v.bpm)
        ui:edit('field', v.beat[1])
        ui:edit('field', v.beat[2])
        ui:edit('field', v.beat[3])
        if widgets.button(i18n:get('sub')) then remove = i end
        Nui:layoutRow('dynamic', layout.uiH, 2)
        Nui:label(i18n:get('linear_ramp_to_the_next'))
        v.rampChoice = v.rampChoice or {}
        v.rampChoice.value = v.linear_ramp + 1
        if require('src.ui.select').value(v.rampChoice, {'OFF', 'ON'}) then
            v.linear_ramp = v.rampChoice.value - 1
        end
    end
    if remove then table.remove(self.bpmList,remove) end
end

return GchartInfo
