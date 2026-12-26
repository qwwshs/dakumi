-- 工具栏横向音符选项。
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
    Nui:stylePush({checkbox={border=1,['border color']=settings.theme=='light' and '#8995AB' or '#536079'}})
    for i, control in ipairs(self.controls) do
        Nui:layoutSpacePush(ly.optionsX + (i-1) * ly.optionW, ly.fieldY, ly.optionW, ly.fieldH)
        Nui:checkbox(i18n:get(control.text), control)
    end
    Nui:stylePop()
end

return noteOptions
