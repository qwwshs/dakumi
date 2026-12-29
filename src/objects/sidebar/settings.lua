local S=require 'src.ui.surface'
local widgets = require 'src.ui.widgets'
local draw = require 'src.objects.workspace'
local selectBox = require 'src.ui.select'
-- 读取设置文件
local SpectrogramConfig = require('src.services.spectrogramConfig')
local KeyCapture = require('src.services.keyCapture')
local file = io.open(PATH.usersPath.settings .. 'settings.json', "r")
if file then
    settings = dkjson.decode(file:read("*a"))
    file:close()
end
if type(settings) ~= "table" then
    settings = {}
end
setmetatable(settings, meta_settings)

table.fill(settings, meta_settings.__index)
SpectrogramConfig.sanitize(settings)


--setting界面
local Gsettings = group:new('settings')
Gsettings.type = "settings"
Gsettings.layout = require('config.layouts.sidebar').settings
Gsettings.keybindingsExpanded = false

function Gsettings:leave()
    KeyCapture:cancel()
end

local default_trans_index = 1
if settings.default_trans_type == 'bezier' then
    default_trans_index = 2
end
--排版模式：属性，ui类型，后续内容combobox的选项，combobox的索引
Gsettings.setting_type = { --类型
    { 'language',       "combobox",        i18n:get_languages_table(), i18n:get_now_language_in_table(settings.language) },
    { 'ui_style', 'combobox', {'material','github','brutalist','dakumi'} },
    { 'theme',           "combobox",        { 'dark', 'light' }, settings.theme == 'light' and 2 or 1 },
    { '',               'separator' },
    {'selection_mode', 'combobox', {'shift','release'}, settings.selection_mode == 'release' and 2 or 1},
    { '', 'keybindings' },
    { 'hit',            "switch" },
    { 'hit_sound',      "switch" },
    { 'hit_volume',     "PercentageSlider" },
    { 'hit_time',       "edit" },
    { 'hit_light_time', "edit" },
    { '',               'separator' },
    { 'wavfrom',        "switch" },
    { 'spectrogram',    "switch" },
    { 'spectrogram_mode', 'combobox', {'transient', 'balanced', 'harmonics', 'bass'} },
    { 'spectrogram_window', 'combobox', {'hann', 'blackman_harris'} },
    { 'spectrogram_scale', 'combobox', {'pitch', 'log', 'linear'} },
    { 'spectrogram_min_hz', 'edit' },
    { 'spectrogram_max_hz', 'edit' },
    { 'spectrogram_floor_db', 'edit' },
    { 'spectrogram_ceiling_db', 'edit' },
    { 'spectrogram_gain_db', 'edit' },
    { 'spectrogram_opacity', 'PercentageSlider' },
    { 'spectrogram_ruler', 'switch' },
    { 'contact_roller', "edit" },
    { 'auto_save',      "switch" },
    { 'default_trans_type', "combobox", { 'easings', 'bezier' }, default_trans_index },
    {'beep_volume', "PercentageSlider"},
    { '',               'separator' },
    { 'bg_alpha',       "PercentageSlider" },
    { 'denom_alpha',    "PercentageSlider" },
    {'paste_preview_alpha', "PercentageSlider"},
    { '',               'separator' },
    { 'music_volume',   "PercentageSlider" },
    { 'track_w_scale',  "edit" },
    { 'note_height',    "edit" },
    { 'judge_line_y',   "edit" },
    { 'angle',          "edit" },
    { '',               'separator' },
    { 'window_width',   "edit" },
    { 'window_height',  "edit" },
}
for i, v in ipairs(Gsettings.setting_type) do
    if v[2] == "edit" then
        v.value = tostring(settings[v[1]])
    elseif v[2] == "switch" then
        v.value = settings[v[1]]
    elseif v[2] == "combobox" then
        v.items = v[3]
        v.value = v[4] or 1
        if v[1] == 'ui_style' or v[1]:match('^spectrogram_') then
            for index, item in ipairs(v.items) do if item == settings[v[1]] then v.value = index end end
        end
    elseif v[2] == "PercentageSlider" then --百分比滑块
        v.value = settings[v[1]]
    end
end

-- 声纹图即时预览；频率尺修改范围后，设置框也应同步，不能在保存时覆盖回旧值。
local function syncSpectrogramField(v)
    local value = settings[v[1]]
    if v.externalValue == value then return end
    if v[2] == 'edit' then
        v.value = type(value) == 'number' and string.format('%.8g', value) or tostring(value)
    elseif v[2] == 'combobox' then
        for index, item in ipairs(v.items) do if item == value then v.value = index end end
    else v.value = value end
    v.externalValue = value
end

local function drawKeybindings(self)
    S.row(28, 1)
    if widgets.button(i18n:get(self.keybindingsExpanded and 'keybind.collapse' or 'keybind.expand')) then
        self.keybindingsExpanded = not self.keybindingsExpanded
    end
    if self.keybindingsExpanded then
        for _, action in ipairs(input:getBindingNames()) do
            S.row(27, {0.55, 0.45})
            local labelKey = 'keybind.action.' .. action
            local label = i18n:get(labelKey)
            S.label(label == labelKey and action or label)
            if widgets.button(KeyCapture:format(input:getBinding(action))) then
                KeyCapture:begin(action)
            end
        end
    end
end

function Gsettings:Nui()
    S.row(self.layout.uiH, self.layout.cols)
    for i, v in ipairs(self.setting_type) do
        local spectral = v[1] == 'spectrogram' or v[1]:match('^spectrogram_')
        if spectral then syncSpectrogramField(v) end
        if not v[1]:match('^spectrogram_') or settings.spectrogram == 1 then
            if v[1] ~= "" then
                S.label(i18n:get(v[1]))
            end
            if v[2] == "edit" then
                ui:edit('field', v)

            elseif v[2] == "switch" then
                local temp = widgets.checkbox('',v.value == 1,v)
                if temp then
                    v.value = 1
                else
                    v.value = 0
                end
            elseif v[2] == "combobox" then
                if v[1] == 'selection_mode' then
                    selectBox.value(v, {i18n:get('selection.shift'),i18n:get('selection.release')})
                    settings.selection_mode = v.items[v.value]
                elseif v[1] == 'ui_style' then
                    selectBox.value(v, {'Material Design', 'GitHub', 'Brutalist', 'Dakumi'})
                elseif v[1] == 'theme' then
                    selectBox.value(v, { i18n:get('dark'), i18n:get('light') })
                elseif spectral then
                    local labels = {}
                    for index, item in ipairs(v.items) do labels[index] = i18n:get('spectrogram_choice_' .. item) end
                    selectBox.value(v, labels)
                else
                    selectBox.value(v, v.items)
                end

            elseif v[2] == "PercentageSlider" then
                widgets.slider(0, v, 100, 1)

            elseif v[2] == 'keybindings' then
                drawKeybindings(self)
                S.row(self.layout.uiH, self.layout.cols)
            elseif v[2] == "separator" then
                -- 获取当前widget的边界
                S.row(1, 1)
                local x, y, width, height = S.bounds()
                -- 绘制水平线
                local edge=draw.hex(draw.colors.edge)
                S.fill(x,y,width,1,edge)
                S.next()
                S.row(self.layout.uiH, self.layout.cols)
            end
            if spectral then
                local value = v.value
                if v[2] == 'edit' then value = tonumber(value)
                elseif v[2] == 'combobox' then value = v.items[value] end
                if value ~= nil then settings[v[1]] = value end
                v.externalValue = settings[v[1]]
            end
        end
    end

    if ui:tip(i18n:get('save')) then
        for i, v in ipairs(self.setting_type) do
            if v[2] == "switch" then
                settings[v[1]] = v.value
            elseif v[2] == "combobox" then
                settings[v[1]] = v.items[v.value]
            elseif v[2] == "PercentageSlider" then
                settings[v[1]] = v.value
            elseif v[2] == "edit" then
                settings[v[1]] = tonumber(v.value) or 0
            end
        end
        SpectrogramConfig.sanitize(settings)
        for _, v in ipairs(self.setting_type) do
            if v[1]:match('^spectrogram_') then syncSpectrogramField(v) end
        end
        if setUiTheme then setUiTheme(settings.theme) end
        save(dkjson.encode(settings, { indent = true }), PATH.usersPath.settings .. 'settings.json')
        room('settings')
    end
end

-- 侧边栏窗口结束后绘制小窗口，使录入提示保持在最上层。
function Gsettings:NuiNext()
    if not KeyCapture:isActive() then return end
    local width=math.min(420,WINDOW.w-32)
    local height=KeyCapture.error and 228 or 196
    local box={x=(WINDOW.w-width)/2,y=(WINDOW.h-height)/2,w=width,h=height}
    S.modalStart=S.count+1
    S.fill(0,0,WINDOW.w,WINDOW.h,{0,0,0,0.45})
    S.begin('keybinding-capture',box,{layer=require('src.ui.controls').layer.modal,
        px=16,py=12,border=draw.colors.edge,fill=draw.colors.panel})
    S.row(28,1)
    S.label(i18n:get('keybind.capture_title'),'left',draw.colors.accent)
    S.row(26,1)
    S.label(i18n:get('keybind.capture_instruction'))
    S.label(KeyCapture:getDisplay() ~= '' and KeyCapture:getDisplay() or i18n:get('keybind.waiting'))
    S.label(KeyCapture:isReady() and i18n:get('keybind.ready') or i18n:get('keybind.release_hint'))
    if KeyCapture.error then S.label(i18n:get('keybind.save_failed')) end
    S.row(30,2)
    if widgets.button(i18n:get('keybind.confirm'),nil,'primary') and KeyCapture:isReady() then KeyCapture:confirm() end
    if widgets.button(i18n:get('keybind.cancel')) then KeyCapture:cancel() end
    S.finish()
    S.modalEnd=S.count
end

return Gsettings
