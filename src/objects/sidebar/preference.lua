local S=require 'src.ui.surface'
local selectBox = require 'src.ui.select'
-- 谱面信息中的偏好字段。由上层统一保存，保持一次撤销。
local ChartService = require("src.services.chartService")
local Gpreference = group:new('preference')
Gpreference.type = "preference"
Gpreference.layout = require('config.layouts.sidebar').preference
Gpreference.x_offset_v = {value = '0'}
Gpreference.event_scale_v = {value = '100'}
Gpreference.jumpMode = {value = 1}
Gpreference.jumpUnit = {value = 1}
function Gpreference:load()
    self.jumpMode.value=ChartService:getPreferenceField('jump_mode')=='cumulative' and 2 or 1
    self.jumpUnit.value=ChartService:getPreferenceField('jump_unit')=='ms' and 2 or 1
    self.x_offset_v = {value = tostring(ChartService:getPreferenceField('x_offset') or 0)}
    self.event_scale_v = {value = tostring(ChartService:getPreferenceField('event_scale') or 100)}
end
function Gpreference:Nui()
    S.row(self.layout.uiH, self.layout.cols)
    S.label(i18n:get"x_offset")
    ui:edit('field',self.x_offset_v)
    S.label(i18n:get"event_scale")
    ui:edit('field',self.event_scale_v)

    S.label(i18n:get('jump_mode'))
    selectBox.value(self.jumpMode,{i18n:get('jump_mode_current'),i18n:get('jump_mode_cumulative')})
    S.label(i18n:get('jump_unit'))
    selectBox.value(self.jumpUnit,{i18n:get('jump_unit_beat'),i18n:get('jump_unit_ms')})
end

function Gpreference:apply()
    ChartService:setPreferenceField('x_offset', tonumber(self.x_offset_v.value) or 0)
    local scale = tonumber(self.event_scale_v.value)
    ChartService:setPreferenceField('event_scale', scale and scale ~= 0 and scale or 100)
    ChartService:setPreferenceField('jump_mode', self.jumpMode.value==2 and 'cumulative' or 'current')
    ChartService:setPreferenceField('jump_unit', self.jumpUnit.value==2 and 'ms' or 'beat')
end

return Gpreference
