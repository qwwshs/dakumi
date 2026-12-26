-- 工具栏音符选项共用一个多选下拉框。
local draw = require 'src.objects.workspace'
local noteOptions = object:new('noteOptions')
noteOptions.type = 'custom'
noteOptions.layout = require 'config.layouts.editTool'
noteOptions.controls = {
    require 'src.objects.editTool.noteFake',
    require 'src.objects.editTool.holdNoteHead',
    require 'src.objects.editTool.holdWipeHead',
}

function noteOptions:update(dt)
    for _, control in ipairs(self.controls) do
        control:update(dt)
    end
end

function noteOptions:Nui()
    local ly = self.layout
    local active = {}
    for _, control in ipairs(self.controls) do
        if control.value then active[#active+1] = i18n:get(control.text) end
    end
    local title = #active == 0 and i18n:get('note options') or table.concat(active, '  /  ')
    local panel = draw.hex(draw.colors.panel)
    Nui:stylePush({
        window={background=panel, ['fixed background']=panel, padding={x=10,y=6}, spacing={x=0,y=0}},
        checkbox={border=1,['border color']=settings.theme=='light' and '#8995AB' or '#536079'},
    })
    Nui:layoutSpacePush(ly.optionsX, ly.fieldY, ly.optionW, ly.fieldH)
    self.open = Nui:comboboxBegin(title, nil, ly.optionW, ly.fieldH * #self.controls + 18)
    if self.open then
        Nui:layoutRow('dynamic', ly.fieldH, 1)
        for _, control in ipairs(self.controls) do
            if Nui:checkbox(i18n:get(control.text), control) then control:to(control.value) end
        end
        Nui:comboboxEnd()
    end
    Nui:stylePop()
end

return noteOptions
